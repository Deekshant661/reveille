package dev.reveille.mission

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * Foreground service that owns the camera for the duration of a mission.
 *
 * STUB — task S-1 created this so the manifest resolves and the project builds.
 * Task P2-7 puts the real CameraX + ML Kit pipeline behind it.
 *
 * The one thing that is already real and must not be softened: this service is
 * typed `camera`, and Android 14+ refuses to let a camera-typed foreground
 * service start from the background. It may only ever be started from the
 * already-visible RingActivity. Starting it from AlarmReceiver or BootReceiver
 * throws SecurityException on a modern device, which is exactly the failure the
 * ordering in docs/05_NATIVE_CONTRACTS.md exists to prevent.
 */
class MissionService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        startInForeground()
        Log.i(TAG, "MissionService started (stub — P2-7 implements the pipeline)")
        return START_NOT_STICKY
    }

    private fun startInForeground() {
        val notification: Notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentTitle("Mission in progress")
            .setContentText("Counting your reps")
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun ensureChannel() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Mission",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shown while the camera is counting your reps."
                setSound(null, null)
                enableVibration(false)
            },
        )
    }

    override fun onDestroy() {
        Log.i(TAG, "MissionService destroyed")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "MissionService"
        const val CHANNEL_ID = "reveille_mission"
        const val NOTIFICATION_ID = 0x5EED
    }
}
