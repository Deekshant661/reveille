package dev.reveille.alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * JVM tests for the native alarm mirror's codec.
 *
 * This is the glue that decides whether alarms survive a reboot. A decoding bug
 * here loses them silently, only for users who reboot, which is close to
 * impossible to catch by hand — so it is tested rather than eyeballed.
 *
 * `AlarmStore` itself is not tested here: it needs `SharedPreferences`, which
 * would mean Robolectric or an instrumented run, and the part carrying the
 * actual risk is the encoding.
 */
class AlarmSpecCodecTest {

    private fun spec(
        id: Int = 1,
        triggerAtMs: Long = 1_800_000_000_000L,
        repeatDays: List<Int> = emptyList(),
    ) = AlarmSpec(
        id = id,
        triggerAtMs = triggerAtMs,
        label = "Gym",
        soundAsset = "content://alarm/3",
        volumePercent = 70,
        vibrate = false,
        exercise = "kneePushup",
        repTarget = 8,
        repeatDays = repeatDays,
    )

    @Test
    fun `round trips every field`() {
        val original = spec(repeatDays = listOf(1, 2, 3, 4, 5))

        val decoded = AlarmSpecCodec.decode(AlarmSpecCodec.encode(listOf(original)))

        assertEquals(1, decoded.size)
        assertEquals(original, decoded.first())
    }

    @Test
    fun `round trips several alarms preserving order`() {
        val specs = listOf(spec(id = 1), spec(id = 2), spec(id = 3))

        val decoded = AlarmSpecCodec.decode(AlarmSpecCodec.encode(specs))

        assertEquals(listOf(1, 2, 3), decoded.map { it.id })
    }

    @Test
    fun `a one-off alarm round trips as an empty repeat set`() {
        val decoded = AlarmSpecCodec.decode(AlarmSpecCodec.encode(listOf(spec())))

        assertTrue(decoded.first().isOneOff)
        assertTrue(decoded.first().repeatDays.isEmpty())
    }

    @Test
    fun `a repeating alarm survives the round trip`() {
        // The whole point of adding repeatDays: after a reboot the mirror must
        // still know this alarm repeats, or it gets dropped once it has fired.
        val decoded = AlarmSpecCodec.decode(
            AlarmSpecCodec.encode(listOf(spec(repeatDays = listOf(6, 7)))),
        )

        assertTrue(decoded.first().isRepeating)
        assertEquals(listOf(6, 7), decoded.first().repeatDays)
    }

    @Test
    fun `a large trigger time is not truncated to Int`() {
        // Epoch millis overflow a 32-bit int. Reading this back as an Int
        // would schedule the alarm somewhere in 1970.
        val far = 4_102_444_800_000L // 2100-01-01
        val decoded = AlarmSpecCodec.decode(
            AlarmSpecCodec.encode(listOf(spec(triggerAtMs = far))),
        )

        assertEquals(far, decoded.first().triggerAtMs)
    }

    @Test
    fun `empty and null input decode to an empty list`() {
        assertTrue(AlarmSpecCodec.decode(null).isEmpty())
        assertTrue(AlarmSpecCodec.decode("").isEmpty())
        assertTrue(AlarmSpecCodec.decode("   ").isEmpty())
    }

    @Test
    fun `an unreadable blob decodes to empty rather than throwing`() {
        // This runs inside BOOT_COMPLETED. Throwing would take the receiver
        // down and lose every alarm anyway, with a crash on top.
        assertTrue(AlarmSpecCodec.decode("not json at all").isEmpty())
        assertTrue(AlarmSpecCodec.decode("{\"not\":\"an array\"}").isEmpty())
    }

    @Test
    fun `one corrupt entry does not discard the others`() {
        // Losing one alarm is bad. Losing all of them because a single row is
        // malformed is much worse.
        val raw = """
            [
              {"id":1,"triggerAtMs":1800000000000},
              {"garbage":true},
              {"id":3,"triggerAtMs":1800000000000}
            ]
        """.trimIndent()

        val decoded = AlarmSpecCodec.decode(raw)

        assertEquals(listOf(1, 3), decoded.map { it.id })
    }

    @Test
    fun `missing optional fields fall back to defaults`() {
        val raw = """[{"id":9,"triggerAtMs":1800000000000}]"""

        val decoded = AlarmSpecCodec.decode(raw).single()

        assertEquals(9, decoded.id)
        assertEquals("", decoded.label)
        assertEquals(100, decoded.volumePercent)
        assertEquals(true, decoded.vibrate)
        assertEquals("squat", decoded.exercise)
        assertEquals(10, decoded.repTarget)
        assertTrue(decoded.repeatDays.isEmpty())
    }

    @Test
    fun `an entry without an id is skipped, not defaulted to zero`() {
        // A zero id would collide with a real alarm's PendingIntent request
        // code and cancel it.
        val raw = """[{"triggerAtMs":1800000000000},{"id":2,"triggerAtMs":1}]"""

        assertEquals(listOf(2), AlarmSpecCodec.decode(raw).map { it.id })
    }

    @Test
    fun `repeat day parsing tolerates junk and normalises`() {
        assertEquals(listOf(1, 2, 3), AlarmSpecCodec.parseDays("3,1,2"))
        assertEquals(listOf(1, 5), AlarmSpecCodec.parseDays(" 5 , 1 "))
        assertEquals(listOf(2), AlarmSpecCodec.parseDays("2,2,2"))
        assertEquals(emptyList<Int>(), AlarmSpecCodec.parseDays(""))
        assertEquals(emptyList<Int>(), AlarmSpecCodec.parseDays("nonsense"))
    }

    @Test
    fun `out of range weekday numbers are dropped`() {
        // ISO weekdays are 1..7. A 0 or an 8 would never match
        // DateTime.weekday on the Dart side and would silently never fire.
        assertEquals(listOf(1, 7), AlarmSpecCodec.parseDays("0,1,7,8,99,-3"))
    }

    @Test
    fun `encoding an empty list produces a decodable empty array`() {
        val encoded = AlarmSpecCodec.encode(emptyList())

        assertTrue(AlarmSpecCodec.decode(encoded).isEmpty())
    }
}
