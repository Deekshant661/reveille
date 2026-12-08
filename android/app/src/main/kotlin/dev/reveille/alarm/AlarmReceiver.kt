package dev.reveille.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Fired by AlarmManager at alarm time.
 *
 * Ordering here is load-bearing and must not be rearranged:
 *   1. Take a wake lock so the CPU survives the rest of this method.
 *   2. Start AlarmRingService, a foreground service that starts the audio and
 *      posts the full-screen-intent notification (which launches RingActivity).
 *      It keeps the process alive; without it the OEM killed the app — and the
 *      sound — seconds after this method returned. If Android refuses the
 *      service, audio and notification start directly from here instead.
 *
 * The camera foreground service is NOT started here. Android 14+ forbids
 * starting a camera-typed foreground service from the background, and doing so
 * throws SecurityException. It is started later, from the visible RingActivity.
 */
class AlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(AlarmScheduler.EXTRA_ID, -1)
        if (id < 0) return

        Log.i(TAG, "Alarm fired id=$id")

        @Suppress("DEPRECATION")
        val wakeLock = (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                    PowerManager.ACQUIRE_CAUSES_WAKEUP or
                    PowerManager.ON_AFTER_RELEASE,
                "reveille:alarm",
            )
        wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)

        try {
            ensureChannel(context)
            // The service owns sound + notification so the process outlives
            // this method. If Android refuses it, ring from here regardless.
            if (!AlarmRingService.start(context, intent)) {
                AlarmAudio.start(
                    context,
                    intent.getStringExtra(AlarmScheduler.EXTRA_SOUND) ?: "",
                    intent.getIntExtra(AlarmScheduler.EXTRA_VOLUME, 100),
                    intent.getBooleanExtra(AlarmScheduler.EXTRA_VIBRATE, true),
                )
                postFullScreenNotification(context, intent, id)
            }
            warnIfFullScreenIntentDenied(context)

            rollForward(context, id)
        } catch (e: Exception) {
            Log.e(TAG, "Failure handling alarm id=$id", e)
        } finally {
            // RingActivity holds its own wake lock from here. Releasing ours in
            // a finally block guarantees we never leak it on an exception path.
            if (wakeLock.isHeld) wakeLock.release()
        }
    }

    /**
     * Advances a repeating alarm to its next occurrence, or retires a one-off.
     *
     * **Called at fire time, before the mission is attempted.** That ordering is
     * the whole point. The seeded version dropped the alarm from the mirror here
     * and left re-registration to Dart once the mission completed, which meant
     * an abort, a flat battery, or an OEM process kill lost a repeating alarm
     * permanently — and silently, since nothing surfaces a schedule that simply
     * is not there any more. See review item 1 in DECISIONS.md.
     *
     * The product spec is blunt about why this matters: an alarm that misses
     * once is worse than no alarm, because by then the user has stopped setting
     * a backup.
     */
    private fun rollForward(context: Context, id: Int) {
        val store = AlarmStore(context)
        val spec = store.all().firstOrNull { it.id == id }

        if (spec == null) {
            Log.w(TAG, "Fired id=$id has no mirror entry; nothing to roll forward")
            return
        }

        if (spec.isOneOff) {
            store.remove(id)
            Log.i(TAG, "One-off id=$id retired")
            return
        }

        val next = NextOccurrence.compute(
            lastTriggerMs = spec.triggerAtMs,
            repeatDays = spec.repeatDays,
            afterMs = System.currentTimeMillis(),
        )

        if (next == null) {
            Log.w(TAG, "Repeating id=$id produced no next occurrence; keeping as-is")
            return
        }

        // Re-registers with AlarmManager and updates the mirror in one step.
        val reason = AlarmScheduler(context).schedule(spec.copy(triggerAtMs = next))
        if (reason == null) {
            Log.i(TAG, "Repeating id=$id rolled forward to $next")
        } else {
            // Leave the mirror entry alone so foreground reconciliation gets
            // another attempt. Dropping it here would lose the alarm for good.
            Log.e(TAG, "Could not roll id=$id forward: $reason")
        }
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return

        val channel = NotificationChannel(
            CHANNEL_ID,
            "Alarms",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Your alarms. Must be allowed to interrupt."
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            setBypassDnd(true)
            enableVibration(false) // AlarmAudio owns vibration
            setSound(null, null) // AlarmAudio owns sound, on STREAM_ALARM
        }
        nm.createNotificationChannel(channel)
    }

    private fun postFullScreenNotification(context: Context, source: Intent, id: Int) {
        try {
            NotificationManagerCompat.from(context).notify(id, buildNotification(context, source, id))
        } catch (e: SecurityException) {
            // POST_NOTIFICATIONS revoked. Audio is already playing, so the alarm
            // still works; the user just does not get the full-screen UI.
            Log.e(TAG, "Notification permission missing", e)
        }
    }

    /** Without full-screen intent the notification degrades to a heads-up. */
    private fun warnIfFullScreenIntentDenied(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (!manager.canUseFullScreenIntent()) {
                Log.w(TAG, "Full-screen intent not permitted; heads-up only")
            }
        }
    }

    companion object {
        private const val TAG = "AlarmReceiver"
        const val CHANNEL_ID = "reveille_alarms"
        private const val WAKE_LOCK_TIMEOUT_MS = 60_000L

        /** The ringing notification; its full-screen intent opens RingActivity. */
        fun buildNotification(context: Context, source: Intent, id: Int): Notification {
            val ringIntent = Intent(context, RingActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
                putExtra(AlarmScheduler.EXTRA_ID, id)
                putExtra(
                    AlarmScheduler.EXTRA_EXERCISE,
                    source.getStringExtra(AlarmScheduler.EXTRA_EXERCISE) ?: "squat",
                )
                putExtra(
                    AlarmScheduler.EXTRA_REP_TARGET,
                    source.getIntExtra(AlarmScheduler.EXTRA_REP_TARGET, 10),
                )
                putExtra(
                    AlarmScheduler.EXTRA_LABEL,
                    source.getStringExtra(AlarmScheduler.EXTRA_LABEL) ?: "",
                )
            }
            val pending = PendingIntent.getActivity(
                context,
                id,
                ringIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            return NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle("Time to move")
                .setContentText("Complete your reps to stop the alarm")
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setAutoCancel(false)
                .setFullScreenIntent(pending, true)
                .setContentIntent(pending)
                .build()
        }
    }
}
