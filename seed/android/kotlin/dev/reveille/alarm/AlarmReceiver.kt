package dev.reveille.alarm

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
 *   2. Start audio immediately — before any UI. If the screen fails to wake for
 *      any reason, the alarm must still make noise. Sound is the product.
 *   3. Post a full-screen-intent notification, which launches RingActivity.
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
            val volume = intent.getIntExtra(AlarmScheduler.EXTRA_VOLUME, 100)
            val vibrate = intent.getBooleanExtra(AlarmScheduler.EXTRA_VIBRATE, true)
            val sound = intent.getStringExtra(AlarmScheduler.EXTRA_SOUND) ?: ""

            AlarmAudio.start(context, sound, volume, vibrate)

            ensureChannel(context)
            postFullScreenNotification(context, intent, id)

            // The one-shot has fired; drop it from the mirror so reconciliation
            // does not resurrect a stale alarm. Repeats are re-registered by
            // Dart once the mission completes.
            AlarmStore(context).remove(id)
        } catch (e: Exception) {
            Log.e(TAG, "Failure handling alarm id=$id", e)
        } finally {
            // RingActivity holds its own wake lock from here. Releasing ours in
            // a finally block guarantees we never leak it on an exception path.
            if (wakeLock.isHeld) wakeLock.release()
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

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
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

        val nm = NotificationManagerCompat.from(context)
        try {
            nm.notify(id, notification)
        } catch (e: SecurityException) {
            // POST_NOTIFICATIONS revoked. Audio is already playing, so the alarm
            // still works; the user just does not get the full-screen UI.
            Log.e(TAG, "Notification permission missing", e)
        }

        // On Android 14+ full-screen intent can be revoked independently. When
        // that happens the notification above degrades to a heads-up, which is
        // why audio starts first and independently.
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
    }
}
