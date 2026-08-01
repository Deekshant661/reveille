package dev.reveille.alarm

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log

/**
 * Owns alarm sound and vibration.
 *
 * Plays on STREAM_ALARM so the alarm ignores media volume — a user who muted
 * a video at 11pm must still be woken at 6am. Volume ramps over 20 seconds
 * rather than starting at full blast, which wakes people more gently without
 * sacrificing reliability, because it always reaches the configured maximum.
 *
 * This is a singleton object rather than a service: the audio must outlive the
 * BroadcastReceiver that started it and be stoppable from RingActivity, and a
 * process-scoped object is the simplest thing that satisfies both.
 */
object AlarmAudio {

    private const val TAG = "AlarmAudio"
    private const val RAMP_DURATION_MS = 20_000L
    private const val RAMP_STEPS = 20

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var rampThread: Thread? = null

    @Synchronized
    fun start(context: Context, soundAsset: String, volumePercent: Int, vibrate: Boolean) {
        stop(context)

        try {
            val uri = if (soundAsset.isBlank()) {
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            } else {
                android.net.Uri.parse(soundAsset)
            }

            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                setDataSource(context, uri)
                isLooping = true
                setVolume(0f, 0f)
                prepare()
                start()
            }

            startRamp(volumePercent)
            if (vibrate) startVibration(context)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start alarm audio", e)
            // Last resort: a bare system alarm tone beats silence.
            fallbackTone(context)
        }
    }

    private fun startRamp(targetPercent: Int) {
        val target = (targetPercent.coerceIn(0, 100)) / 100f
        rampThread = Thread {
            try {
                for (step in 1..RAMP_STEPS) {
                    if (Thread.currentThread().isInterrupted) return@Thread
                    val v = target * (step.toFloat() / RAMP_STEPS)
                    synchronized(this) { player?.setVolume(v, v) }
                    Thread.sleep(RAMP_DURATION_MS / RAMP_STEPS)
                }
            } catch (_: InterruptedException) {
                // Stopped early; nothing to do.
            } catch (e: Exception) {
                Log.e(TAG, "Ramp failed", e)
            }
        }.also { it.start() }
    }

    private fun startVibration(context: Context) {
        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vm.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

        val pattern = longArrayOf(0, 500, 500)
        val effect = VibrationEffect.createWaveform(pattern, 0)

        // USAGE_ALARM matters: it is what exempts the vibration from Do Not
        // Disturb and from the system's "vibrate on ring" preference.
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                vibrator?.vibrate(
                    effect,
                    VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(
                    effect,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .build(),
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "Vibration failed", e)
        }
    }

    private fun fallbackTone(context: Context) {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.setStreamVolume(
                AudioManager.STREAM_ALARM,
                am.getStreamMaxVolume(AudioManager.STREAM_ALARM),
                0,
            )
            RingtoneManager
                .getRingtone(context, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
                ?.play()
        } catch (e: Exception) {
            Log.e(TAG, "Fallback tone failed", e)
        }
    }

    @Synchronized
    fun stop(context: Context) {
        rampThread?.interrupt()
        rampThread = null

        player?.let {
            try {
                if (it.isPlaying) it.stop()
                it.release()
            } catch (e: Exception) {
                Log.e(TAG, "Error releasing player", e)
            }
        }
        player = null

        vibrator?.cancel()
        vibrator = null
    }

    val isPlaying: Boolean
        get() = player?.isPlaying == true
}
