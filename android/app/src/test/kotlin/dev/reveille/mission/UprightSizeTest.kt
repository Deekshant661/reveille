package dev.reveille.mission

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Landmarks are normalised by the frame size, and ML Kit reports them in the
 * upright frame. Get this wrong and every angle the rep engine measures is
 * computed in a squashed coordinate space.
 */
class UprightSizeTest {

    @Test
    fun `a sideways sensor frame swaps width and height`() {
        assertEquals(480 to 640, UprightSize.of(640, 480, 90))
        assertEquals(480 to 640, UprightSize.of(640, 480, 270))
    }

    @Test
    fun `an upright or upside-down frame keeps them`() {
        assertEquals(640 to 480, UprightSize.of(640, 480, 0))
        assertEquals(640 to 480, UprightSize.of(640, 480, 180))
    }
}
