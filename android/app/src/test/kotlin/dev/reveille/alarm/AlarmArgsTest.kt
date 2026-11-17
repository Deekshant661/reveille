package dev.reveille.alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * The `schedule` arguments as the channel codec actually delivers them.
 *
 * The codec hands over an `Int` when a number fits 32 bits and a `Long`
 * otherwise, so the same field changes type with its value. Reading either
 * with a plain cast throws at the moment the user saves an alarm.
 */
class AlarmArgsTest {

    private fun args(vararg overrides: Pair<String, Any?>): Map<String, Any?> = mapOf(
        "id" to 3,
        "triggerAtMs" to 1_800_000_000_000L,
        "label" to "Gym",
        "soundAsset" to "content://alarm/3",
        "volumePercent" to 70,
        "vibrate" to false,
        "exercise" to "kneePushup",
        "repTarget" to 8,
        "repeatDays" to listOf(1, 3, 5),
    ) + overrides

    @Test
    fun `maps every field of the contract`() {
        assertEquals(
            AlarmSpec(
                id = 3,
                triggerAtMs = 1_800_000_000_000L,
                label = "Gym",
                soundAsset = "content://alarm/3",
                volumePercent = 70,
                vibrate = false,
                exercise = "kneePushup",
                repTarget = 8,
                repeatDays = listOf(1, 3, 5),
            ),
            AlarmArgs.toSpec(args()),
        )
    }

    @Test
    fun `accepts a trigger time sent as an Int and an id sent as a Long`() {
        val spec = AlarmArgs.toSpec(args("triggerAtMs" to 60_000, "id" to 3L))

        assertEquals(60_000L, spec?.triggerAtMs)
        assertEquals(3, spec?.id)
    }

    @Test
    fun `an empty repeatDays is a one-off`() {
        assertEquals(true, AlarmArgs.toSpec(args("repeatDays" to emptyList<Int>()))?.isOneOff)
    }

    @Test
    fun `refuses arguments with no id or no trigger time`() {
        assertNull(AlarmArgs.toSpec(null))
        assertNull(AlarmArgs.toSpec(args("id" to null)))
        assertNull(AlarmArgs.toSpec(args("triggerAtMs" to null)))
    }
}
