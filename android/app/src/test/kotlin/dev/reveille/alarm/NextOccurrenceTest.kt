package dev.reveille.alarm

import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Tests the native roll-forward used at fire time.
 *
 * This is the code path that decides whether a repeating alarm survives a
 * mission the user aborts. Getting it wrong loses the alarm permanently, which
 * the product spec calls the worst outcome available.
 */
class NextOccurrenceTest {

    private val utc: TimeZone = TimeZone.getTimeZone("UTC")

    private fun at(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 0,
        minute: Int = 0,
        zone: TimeZone = utc,
    ): Long = Calendar.getInstance(zone).apply {
        clear()
        set(year, month - 1, day, hour, minute, 0)
    }.timeInMillis

    private fun fieldsOf(ms: Long, zone: TimeZone = utc): Calendar =
        Calendar.getInstance(zone).apply { timeInMillis = ms }

    @Test
    fun `a one-off alarm has no next occurrence`() {
        val next = NextOccurrence.compute(
            lastTriggerMs = at(2026, 8, 1, 6, 30),
            repeatDays = emptyList(),
            afterMs = at(2026, 8, 1, 6, 30),
            timeZone = utc,
        )

        assertNull(next)
    }

    @Test
    fun `a daily alarm rolls to tomorrow at the same wall clock time`() {
        val fired = at(2026, 8, 1, 6, 30)

        val next = NextOccurrence.compute(
            lastTriggerMs = fired,
            repeatDays = listOf(1, 2, 3, 4, 5, 6, 7),
            afterMs = fired,
            timeZone = utc,
        )!!

        val c = fieldsOf(next)
        assertEquals(2, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(6, c.get(Calendar.HOUR_OF_DAY))
        assertEquals(30, c.get(Calendar.MINUTE))
    }

    @Test
    fun `a weekday alarm firing on Friday rolls to Monday`() {
        // 2026-08-07 is a Friday.
        val friday = at(2026, 8, 7, 6, 30)

        val next = NextOccurrence.compute(
            lastTriggerMs = friday,
            repeatDays = listOf(1, 2, 3, 4, 5),
            afterMs = friday,
            timeZone = utc,
        )!!

        val c = fieldsOf(next)
        assertEquals(10, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(1, NextOccurrence.isoWeekday(c))
    }

    @Test
    fun `an alarm repeating only on one day rolls a full week`() {
        // 2026-08-01 is a Saturday. This is why the search runs to day 7.
        val saturday = at(2026, 8, 1, 6, 30)

        val next = NextOccurrence.compute(
            lastTriggerMs = saturday,
            repeatDays = listOf(6),
            afterMs = saturday,
            timeZone = utc,
        )!!

        val c = fieldsOf(next)
        assertEquals(8, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(6, NextOccurrence.isoWeekday(c))
    }

    @Test
    fun `the next occurrence is always strictly in the future`() {
        val fired = at(2026, 8, 1, 6, 30)

        for (days in listOf(listOf(1), listOf(3, 5), listOf(1, 2, 3, 4, 5, 6, 7))) {
            val next = NextOccurrence.compute(
                lastTriggerMs = fired,
                repeatDays = days,
                afterMs = fired,
                timeZone = utc,
            )!!

            assertTrue("days=$days produced a past time", next > fired)
        }
    }

    @Test
    fun `the rolled time always lands on a requested weekday`() {
        val fired = at(2026, 8, 1, 6, 30)

        for (day in 1..7) {
            val next = NextOccurrence.compute(
                lastTriggerMs = fired,
                repeatDays = listOf(day),
                afterMs = fired,
                timeZone = utc,
            )!!

            assertEquals(day, NextOccurrence.isoWeekday(fieldsOf(next)))
        }
    }

    @Test
    fun `ISO weekday conversion matches the Dart side`() {
        // Calendar is Sunday = 1; everything else in this system is ISO,
        // Monday = 1. An off-by-one here fires the alarm on the wrong day.
        // 2026-08-03 is a Monday, 2026-08-09 a Sunday.
        assertEquals(1, NextOccurrence.isoWeekday(fieldsOf(at(2026, 8, 3))))
        assertEquals(6, NextOccurrence.isoWeekday(fieldsOf(at(2026, 8, 8))))
        assertEquals(7, NextOccurrence.isoWeekday(fieldsOf(at(2026, 8, 9))))
    }

    @Test
    fun `rolling forward preserves the wall clock time across a month end`() {
        val fired = at(2026, 8, 31, 6, 30)

        val next = NextOccurrence.compute(
            lastTriggerMs = fired,
            repeatDays = listOf(1, 2, 3, 4, 5, 6, 7),
            afterMs = fired,
            timeZone = utc,
        )!!

        val c = fieldsOf(next)
        assertEquals(9, c.get(Calendar.MONTH) + 1)
        assertEquals(1, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(6, c.get(Calendar.HOUR_OF_DAY))
        assertEquals(30, c.get(Calendar.MINUTE))
    }

    @Test
    fun `keeps the wall clock time across a DST spring forward`() {
        // Europe/London springs forward on 2026-03-29. A daily 06:30 alarm must
        // still be 06:30 the next morning, not 05:30 or 07:30 — which is what
        // adding a fixed 24 hours would produce.
        val london = TimeZone.getTimeZone("Europe/London")
        val fired = at(2026, 3, 28, 6, 30, london)

        val next = NextOccurrence.compute(
            lastTriggerMs = fired,
            repeatDays = listOf(1, 2, 3, 4, 5, 6, 7),
            afterMs = fired,
            timeZone = london,
        )!!

        val c = fieldsOf(next, london)
        assertEquals(29, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(6, c.get(Calendar.HOUR_OF_DAY))
        assertEquals(30, c.get(Calendar.MINUTE))
    }

    @Test
    fun `keeps the wall clock time across a DST fall back`() {
        val london = TimeZone.getTimeZone("Europe/London")
        val fired = at(2026, 10, 24, 6, 30, london)

        val next = NextOccurrence.compute(
            lastTriggerMs = fired,
            repeatDays = listOf(1, 2, 3, 4, 5, 6, 7),
            afterMs = fired,
            timeZone = london,
        )!!

        val c = fieldsOf(next, london)
        assertEquals(25, c.get(Calendar.DAY_OF_MONTH))
        assertEquals(6, c.get(Calendar.HOUR_OF_DAY))
        assertEquals(30, c.get(Calendar.MINUTE))
    }

    @Test
    fun `a long outage still produces a future occurrence`() {
        // Phone off for three weeks. The roll must not return a time in the
        // past, which AlarmManager would fire immediately.
        val fired = at(2026, 8, 1, 6, 30)
        val muchLater = at(2026, 8, 22, 9, 0)

        val next = NextOccurrence.compute(
            lastTriggerMs = fired,
            repeatDays = listOf(1, 2, 3, 4, 5),
            afterMs = muchLater,
            timeZone = utc,
        )!!

        assertTrue(next > muchLater)
        assertTrue(NextOccurrence.isoWeekday(fieldsOf(next)) in 1..5)
    }
}
