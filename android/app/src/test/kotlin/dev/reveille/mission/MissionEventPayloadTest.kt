package dev.reveille.mission

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The debug block must not cross the channel in a release build.
 *
 * This is the half of P2-13's "absent in release" that can actually be
 * executed: whatever the Dart side does with the fields, a release payload
 * must not contain them in the first place. A test binary is always a debug
 * binary, so the flag is exercised directly rather than inferred from the
 * build type.
 */
class MissionEventPayloadTest {

    private fun payload() = MissionEventPayload(
        type = "phase",
        phase = "down",
        reps = 3,
        remaining = 17,
        confidence = 0.8,
        hint = null,
        landmarks = doubleArrayOf(0.1, 0.2, 0.9),
        fps = 24.0,
        angle = 118.4,
        depth = 0.62,
        gates = mapOf(Gate.TRACKING to true, Gate.DEPTH to false),
        landmarkConfidence = mapOf("23" to 0.91),
        lockedSide = "left",
        sideMargin = 0.21,
        signals = mapOf("elbow" to 96.5),
        displacement = 0.34,
    )

    private val debugKeys = listOf(
        "fps", "depth", "gates", "landmarkConfidence",
        "lockedSide", "sideMargin", "signals", "displacement",
    )

    @Test
    fun `a release payload carries none of the debug fields`() {
        val map = payload().toMap(includeDebugFields = false)

        for (key in debugKeys) {
            assertFalse("release payload leaked \"$key\"", map.containsKey(key))
        }
    }

    @Test
    fun `a release payload still carries everything the UI needs`() {
        val map = payload().toMap(includeDebugFields = false)

        assertEquals("phase", map["type"])
        assertEquals("down", map["phase"])
        assertEquals(3, map["reps"])
        assertEquals(17, map["remaining"])
        assertEquals(0.8, map["confidence"])
        // Landmarks are the skeleton overlay, which ships. Not a debug field.
        assertTrue(map.containsKey("landmarks"))
        // And the primary angle ships too: P2-20's per-user calibration derives
        // a range of motion from it, so a release build without it would offer
        // a setup flow that silently never worked.
        assertEquals(118.4, map["angle"])
    }

    @Test
    fun `a debug payload carries all of them`() {
        val map = payload().toMap(includeDebugFields = true)

        for (key in debugKeys) {
            assertTrue("debug payload is missing \"$key\"", map.containsKey(key))
        }
        assertEquals(24.0, map["fps"])
        assertEquals(0.62, map["depth"])
        assertEquals("left", map["lockedSide"])
        assertEquals(0.21, map["sideMargin"])
        assertEquals(0.34, map["displacement"])
    }

    @Test
    fun `landmark confidence keys are strings, not ints`() {
        // The standard message codec has no integer-keyed map. Letting it
        // stringify on one side only is how the HUD shows an empty confidence
        // table on a device while looking fine in a JVM test.
        val map = payload().toMap(includeDebugFields = true)

        @Suppress("UNCHECKED_CAST")
        val confidence = map["landmarkConfidence"] as Map<Any?, Any?>
        for (key in confidence.keys) {
            assertTrue("key $key is not a String", key is String)
        }
    }

    @Test
    fun `gate names match the Dart keys`() {
        // The HUD reads these by name across the channel. A rename on one side
        // is a panel that reports the wrong gate failing, which is worse than
        // no panel.
        assertEquals("tracking", Gate.TRACKING)
        assertEquals("depth", Gate.DEPTH)
        assertEquals("timing", Gate.TIMING)
        assertEquals("form", Gate.FORM)
        assertEquals("agreement", Gate.AGREEMENT)
    }
}
