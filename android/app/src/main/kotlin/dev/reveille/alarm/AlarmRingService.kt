package dev.reveille.alarm

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.ServiceCompat

/**
 * Keeps the app process alive while an alarm is ringing.
 *
 * Without it, once AlarmReceiver returns the process is merely "cached", and on
 * the CPH2613 (ColorOS, Android 16) the low-memory killer took it 2.5 s after
 * the alarm started — the sound died with it, so alarms only rang while the
 * app was open. Android 16 also mutes background playback that no foreground
 * component owns. A foreground service fixes both. Type `systemExempted` is the
 * one Android allows for apps holding USE_EXACT_ALARM to keep an alarm going.
 */
class AlarmRingService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val source = intent ?: return START_NOT_STICKY
        val id = source.getIntExtra(AlarmScheduler.EXTRA_ID, -1)
        val notification = AlarmReceiver.buildNotification(this, source, id)
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED
        } else {
            0
        }
        ServiceCompat.startForeground(this, id, notification, type)
        AlarmAudio.start(
            this,
            source.getStringExtra(AlarmScheduler.EXTRA_SOUND) ?: "",
            source.getIntExtra(AlarmScheduler.EXTRA_VOLUME, 100),
            source.getBooleanExtra(AlarmScheduler.EXTRA_VIBRATE, true),
        )
        // Not sticky: a restarted service would ring with no alarm behind it.
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        AlarmAudio.stop(this)
        super.onDestroy()
    }

    companion object {
        private const val TAG = "AlarmRingService"

        /** Returns false if Android refused, so the caller can ring without it. */
        fun start(context: Context, alarmIntent: Intent): Boolean = try {
            val service = Intent(alarmIntent).setClass(context, AlarmRingService::class.java)
            androidx.core.content.ContextCompat.startForegroundService(context, service)
            true
        } catch (e: Exception) {
            Log.e(TAG, "Could not start ring service; ringing unprotected", e)
            false
        }

        /** Silences the alarm and drops the notification with the service. */
        fun stop(context: Context) {
            context.stopService(Intent(context, AlarmRingService::class.java))
            AlarmAudio.stop(context)
        }
    }
}
