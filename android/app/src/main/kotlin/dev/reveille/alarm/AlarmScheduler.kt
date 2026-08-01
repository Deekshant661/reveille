package dev.reveille.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Registers alarms with the OS.
 *
 * Uses setAlarmClock() rather than setExactAndAllowWhileIdle() deliberately:
 * it is the most Doze-resistant path, it surfaces the alarm in system UI, and
 * it signals genuine alarm-clock intent to the platform. The cost is that the
 * next alarm becomes visible in the status bar, which for an alarm app is a
 * feature rather than a leak.
 *
 * Repeating alarms are modelled as a single next occurrence, re-registered
 * after each fire. setRepeating() is inexact on modern Android and would defeat
 * the entire purpose of the product.
 */
class AlarmScheduler(private val context: Context) {

    private val alarmManager: AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    companion object {
        private const val TAG = "AlarmScheduler"
        const val REASON_EXACT_DENIED = "exact_alarm_denied"
        const val REASON_UNKNOWN = "unknown"

        const val EXTRA_ID = "alarm_id"
        const val EXTRA_LABEL = "alarm_label"
        const val EXTRA_SOUND = "alarm_sound"
        const val EXTRA_VOLUME = "alarm_volume"
        const val EXTRA_VIBRATE = "alarm_vibrate"
        const val EXTRA_EXERCISE = "alarm_exercise"
        const val EXTRA_REP_TARGET = "alarm_rep_target"
    }

    /** True when the OS will accept an exact alarm from us right now. */
    fun canScheduleExact(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }

    /**
     * @return null on success, otherwise a stable reason string that Dart maps
     *         to a typed failure and routes into the permission wizard.
     */
    fun schedule(spec: AlarmSpec): String? {
        if (!canScheduleExact()) {
            Log.w(TAG, "Exact alarms not permitted; id=${spec.id}")
            return REASON_EXACT_DENIED
        }

        return try {
            // Carries the same extras as the fire intent. The seed built this
            // from a bare Intent, so a user tapping the alarm in the system
            // status bar reached RingActivity with id = -1 and no exercise or
            // rep target — see review item 6 in DECISIONS.md.
            val showIntent = PendingIntent.getActivity(
                context,
                spec.id,
                ringIntent(spec),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val info = AlarmManager.AlarmClockInfo(spec.triggerAtMs, showIntent)
            alarmManager.setAlarmClock(info, firePendingIntent(spec))
            AlarmStore(context).put(spec)
            Log.i(TAG, "Scheduled id=${spec.id} at=${spec.triggerAtMs}")
            null
        } catch (e: SecurityException) {
            Log.e(TAG, "SecurityException scheduling id=${spec.id}", e)
            REASON_EXACT_DENIED
        } catch (e: Exception) {
            Log.e(TAG, "Failed scheduling id=${spec.id}", e)
            REASON_UNKNOWN
        }
    }

    fun cancel(id: Int): Boolean = try {
        alarmManager.cancel(firePendingIntentForCancel(id))
        AlarmStore(context).remove(id)
        true
    } catch (e: Exception) {
        Log.e(TAG, "Failed cancelling id=$id", e)
        false
    }

    fun scheduledIds(): List<Int> = AlarmStore(context).all().map { it.id }

    /**
     * Re-registers everything we believe should be scheduled. Called on boot,
     * package replace, timezone change, and every app foreground.
     *
     * This reconciliation is our main defence against OEM battery managers
     * silently dropping alarms. It is cheap; missing an alarm is not.
     */
    fun reconcile(): Int {
        var restored = 0
        val now = System.currentTimeMillis()
        for (spec in AlarmStore(context).all()) {
            if (spec.triggerAtMs <= now) continue
            if (schedule(spec) == null) restored++
        }
        Log.i(TAG, "Reconciled $restored alarms")
        return restored
    }

    /**
     * The intent that opens the ring screen for [spec].
     *
     * Shared by the status-bar show-intent and by AlarmReceiver's full-screen
     * intent, so the two cannot drift apart in what they carry.
     */
    fun ringIntent(spec: AlarmSpec): Intent =
        Intent(context, RingActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
            putExtra(EXTRA_ID, spec.id)
            putExtra(EXTRA_LABEL, spec.label)
            putExtra(EXTRA_EXERCISE, spec.exercise)
            putExtra(EXTRA_REP_TARGET, spec.repTarget)
        }

    private fun firePendingIntent(spec: AlarmSpec): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = "dev.reveille.ALARM_FIRE"
            putExtra(EXTRA_ID, spec.id)
            putExtra(EXTRA_LABEL, spec.label)
            putExtra(EXTRA_SOUND, spec.soundAsset)
            putExtra(EXTRA_VOLUME, spec.volumePercent)
            putExtra(EXTRA_VIBRATE, spec.vibrate)
            putExtra(EXTRA_EXERCISE, spec.exercise)
            putExtra(EXTRA_REP_TARGET, spec.repTarget)
        }
        return PendingIntent.getBroadcast(
            context,
            spec.id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /**
     * Must match firePendingIntent's component and request code exactly, or the
     * cancel silently does nothing. Extras are not part of PendingIntent
     * equality, which is why this minimal version is sufficient.
     */
    private fun firePendingIntentForCancel(id: Int): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = "dev.reveille.ALARM_FIRE"
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

data class AlarmSpec(
    val id: Int,
    val triggerAtMs: Long,
    val label: String,
    val soundAsset: String,
    val volumePercent: Int,
    val vibrate: Boolean,
    val exercise: String,
    val repTarget: Int,
    /**
     * ISO weekday numbers this alarm repeats on (Mon = 1 ... Sun = 7), matching
     * the Dart side's `Repeat.isoDays`. Empty means a one-off alarm.
     *
     * Added by P1-7. Without it the native mirror could not tell a repeating
     * alarm from a one-off, so a repeat that fired but whose mission was never
     * completed was dropped permanently — see review item 1 in DECISIONS.md.
     */
    val repeatDays: List<Int> = emptyList(),
) {
    val isOneOff: Boolean get() = repeatDays.isEmpty()
    val isRepeating: Boolean get() = repeatDays.isNotEmpty()
}
