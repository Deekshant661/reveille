package dev.reveille.mission

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * The flat-phone pushup, on the engine that actually runs on the device.
 * Mirrors `test/domain/floor_pushup_test.dart`.
 */
class FloorPushupTest {
    private val top = 0.10
    private var ms = 0L
    private val sm = RepStateMachine(ExerciseProfile.of("floorPushup"), 3)

    private fun feed(eyeGap: Double, frames: Int = 10, confidence: Double = 0.9) {
        repeat(frames) {
            ms += 100
            val landmarks = (0 until Lm.COUNT).map { i ->
                val x = when (i) {
                    Lm.LEFT_EYE -> 0.5 - eyeGap / 2
                    Lm.RIGHT_EYE -> 0.5 + eyeGap / 2
                    else -> 0.5
                }
                Landmark(x, 0.5, confidence)
            }
            sm.process(PoseFrame(landmarks, ms))
        }
    }

    private fun calibrate() {
        sm.begin()
        feed(top, frames = 20)
        assertEquals(RepPhase.READY, sm.phase)
    }

    @Test
    fun `coming down to the phone and back up counts a rep`() {
        calibrate()
        feed(top * 2)
        feed(top)
        assertEquals(1, sm.reps)
    }

    @Test
    fun `a shallow dip does not count`() {
        calibrate()
        feed(top * 1.4)
        feed(top)
        assertEquals(0, sm.reps)
    }

    @Test
    fun `losing the face at the bottom does not lose the rep`() {
        calibrate()
        feed(top * 2)
        feed(top * 2, confidence = 0.0)
        feed(top)
        assertEquals(1, sm.reps)
    }
}
