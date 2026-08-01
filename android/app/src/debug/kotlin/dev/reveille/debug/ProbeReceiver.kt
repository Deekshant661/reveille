package dev.reveille.debug

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import dev.reveille.alarm.AlarmProbe

/**
 * Debug-only entry point for the P0-12 alarm spike.
 *
 * Lives under `src/debug/` so it is compiled into debug builds and is **absent
 * from release** — an exported receiver that can schedule an alarm is not
 * something to ship, and putting it in a debug source set means that is
 * enforced by the build rather than by remembering.
 *
 * ```
 * adb shell am broadcast -a dev.reveille.PROBE_ALARM
 * adb shell am broadcast -a dev.reveille.PROBE_ALARM_CANCEL
 * ```
 */
class ProbeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_FIRE -> {
                val reason = AlarmProbe.fire(context)
                Log.i(TAG, "probe fire -> ${reason ?: "scheduled"}")
            }
            ACTION_CANCEL -> {
                Log.i(TAG, "probe cancel -> ${AlarmProbe.cancel(context)}")
            }
        }
    }

    private companion object {
        const val TAG = "ProbeReceiver"
        const val ACTION_FIRE = "dev.reveille.PROBE_ALARM"
        const val ACTION_CANCEL = "dev.reveille.PROBE_ALARM_CANCEL"
    }
}
