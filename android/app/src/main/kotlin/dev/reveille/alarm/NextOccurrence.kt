package dev.reveille.alarm

import java.util.Calendar
import java.util.TimeZone

/**
 * Native next-occurrence calculation, used **only** at fire time.
 *
 * Dart owns scheduling — `domain/scheduling/next_occurrence.dart` is the
 * reference implementation and is tested against real DST transitions. This
 * exists for the one moment Dart cannot be relied on: the instant an alarm
 * fires. [AlarmReceiver] runs in a background process that may have no Flutter
 * engine, and it has to re-register a repeating alarm *before* the mission is
 * attempted rather than after it succeeds.
 *
 * That ordering is the fix for review item 1 in DECISIONS.md. The seeded
 * receiver removed the alarm from the mirror on fire and left re-registration
 * to Dart once the mission completed, so an abort, a flat battery or an OEM
 * process kill lost a repeating alarm permanently and silently.
 *
 * Deliberately simpler than the Dart version: it advances by calendar day in
 * the device's current zone and lets [Calendar] resolve DST. The result is
 * corrected by Dart at the next app foreground through reconciliation, so a
 * one-hour discrepancy across a transition self-heals. Being an hour out once
 * a year is recoverable; losing the alarm is not.
 */
object NextOccurrence {

    /**
     * The next fire time strictly after [afterMs] for an alarm repeating on
     * [repeatDays], at the wall-clock time of [lastTriggerMs].
     *
     * @return null for a one-off alarm, which is spent once it has fired.
     */
    fun compute(
        lastTriggerMs: Long,
        repeatDays: List<Int>,
        afterMs: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Long? {
        if (repeatDays.isEmpty()) return null

        val previous = Calendar.getInstance(timeZone).apply {
            timeInMillis = lastTriggerMs
        }
        val hour = previous.get(Calendar.HOUR_OF_DAY)
        val minute = previous.get(Calendar.MINUTE)

        // Start from the day containing `afterMs` and walk forward. Eight days,
        // not seven: an alarm repeating only on today, whose time has passed,
        // is due the same weekday next week.
        for (offset in 0..7) {
            val candidate = Calendar.getInstance(timeZone).apply {
                timeInMillis = afterMs
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }

            if (candidate.timeInMillis <= afterMs) continue
            if (isoWeekday(candidate) !in repeatDays) continue

            return candidate.timeInMillis
        }

        return null
    }

    /**
     * [Calendar.DAY_OF_WEEK] is Sunday = 1. The rest of the system — the Dart
     * `Weekday` enum, `DateTime.weekday`, the stored mirror — is ISO, Monday =
     * 1. Converting here rather than at each call site is what stops an
     * off-by-one from firing an alarm on the wrong day.
     */
    fun isoWeekday(calendar: Calendar): Int =
        when (val dow = calendar.get(Calendar.DAY_OF_WEEK)) {
            Calendar.SUNDAY -> 7
            else -> dow - 1
        }
}
