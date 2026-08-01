package dev.reveille.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Re-registers alarms after any event that clears them.
 *
 * AlarmManager registrations do not survive reboot, and several OEMs clear them
 * on app update or after aggressive battery management kicks in. Re-registering
 * is cheap; a missed alarm is not, so we hook every event that could plausibly
 * have dropped one.
 *
 * Note: this deliberately does NOT start the Flutter engine. It reads the
 * lightweight AlarmStore mirror instead, because starting Dart at boot is slow
 * and unreliable on constrained devices.
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        Log.i(TAG, "Reconciling after $action")

        when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_LOCALE_CHANGED,
            "android.intent.action.QUICKBOOT_POWERON",
            -> {
                val pending = goAsync()
                try {
                    AlarmScheduler(context).reconcile()
                } finally {
                    pending.finish()
                }
            }
        }
    }

    private companion object {
        const val TAG = "BootReceiver"
    }
}
