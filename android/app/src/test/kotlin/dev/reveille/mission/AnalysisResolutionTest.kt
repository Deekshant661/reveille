package dev.reveille.mission

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * P2-14's policy half.
 *
 * Measuring FPS needs a device. Deciding what to do about a low measurement
 * does not, and this is the piece that must not be first exercised at 5am on a
 * Redmi with an alarm going off.
 */
class AnalysisResolutionTest {

    private val top = AnalysisResolution.default

    @Test
    fun `the ladder descends and starts at the documented default`() {
        assertEquals(AnalysisResolution.Rung(480, 640), top)

        var previous = Int.MAX_VALUE
        for (rung in AnalysisResolution.ladder) {
            assertTrue("ladder is not descending", rung.area < previous)
            previous = rung.area
        }
    }

    @Test
    fun `stepping down goes one rung, and stops at the bottom`() {
        val second = AnalysisResolution.stepDown(top)
        assertEquals(AnalysisResolution.Rung(360, 480), second)

        val third = AnalysisResolution.stepDown(second!!)
        assertEquals(AnalysisResolution.Rung(240, 320), third)

        assertNull("walked off the bottom of the ladder", AnalysisResolution.stepDown(third!!))
    }

    @Test
    fun `a resolution the device chose off-ladder falls to the next smaller rung`() {
        // CameraX may hand back something we never asked for. Refusing to act
        // would leave a slow device slow forever.
        val odd = AnalysisResolution.Rung(400, 500)

        assertEquals(AnalysisResolution.Rung(360, 480), AnalysisResolution.stepDown(odd))
    }

    @Test
    fun `healthy framerate never changes the resolution`() {
        val governor = ResolutionGovernor()

        repeat(20) {
            assertNull(governor.observe(30.0, top))
        }
    }

    @Test
    fun `a single slow window is not enough`() {
        // One bad second is a garbage collection or a notification, not a
        // device that cannot keep up. Dropping resolution for it would degrade
        // hardware that was fine.
        val governor = ResolutionGovernor()

        assertNull(governor.observe(9.0, top))
        assertNull(governor.observe(9.0, top))
    }

    @Test
    fun `three sustained slow windows step the ladder down once`() {
        val governor = ResolutionGovernor()

        assertNull(governor.observe(9.0, top))
        assertNull(governor.observe(11.0, top))
        assertEquals(AnalysisResolution.Rung(360, 480), governor.observe(12.0, top))
    }

    @Test
    fun `a recovery resets the run of slow windows`() {
        val governor = ResolutionGovernor()

        governor.observe(9.0, top)
        governor.observe(9.0, top)
        governor.observe(22.0, top)
        assertEquals(0, governor.consecutiveSlowWindows)

        assertNull("the earlier slow windows leaked", governor.observe(9.0, top))
    }

    @Test
    fun `exactly at the floor counts as healthy`() {
        val governor = ResolutionGovernor()

        repeat(5) { assertNull(governor.observe(AnalysisResolution.FPS_FLOOR, top)) }
    }

    @Test
    fun `it steps down at most once per session`() {
        // Stepping repeatedly on a genuinely slow device would reach the
        // bottom rung within seconds and leave the athlete counting against
        // 240x320 for the rest of the set.
        val governor = ResolutionGovernor()
        var current = top

        repeat(3) { governor.observe(8.0, current) }
        current = AnalysisResolution.Rung(360, 480)

        repeat(20) {
            assertNull("stepped down twice", governor.observe(8.0, current))
        }
    }

    @Test
    fun `a reset allows a fresh session to step down again`() {
        val governor = ResolutionGovernor()
        repeat(3) { governor.observe(8.0, top) }

        governor.reset()

        assertNull(governor.observe(8.0, top))
        assertNull(governor.observe(8.0, top))
        assertEquals(AnalysisResolution.Rung(360, 480), governor.observe(8.0, top))
    }
}
