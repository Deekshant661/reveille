package dev.reveille.mission

import org.junit.Assert.assertEquals
import org.junit.Test
import kotlin.math.cos
import kotlin.math.sin

/**
 * The flat-phone pushup, on the engine that actually runs on the device.
 * Mirrors `test/domain/floor_pushup_test.dart`.
 *
 * This mode used to count how far apart the eyes looked. Two recorded sets of
 * 22 and 23 real reps counted zero: the eye gap barely moves, because ML Kit's
 * eye points come from a whole-body pose model and sit a few pixels apart at
 * that range. The same recordings show the elbow opening and closing once per
 * rep, so that is the signal now.
 */
class FloorPushupTest {
    private val top = 175.0
    private var ms = 0L
    private val profile = ExerciseProfile.of("floorPushup")
    private val sm = RepStateMachine(profile, 3)

    /** An arm seen from a phone lying on the floor underneath the athlete. */
    private fun feed(elbowDegrees: Double, frames: Int = 10, confidence: Double = 0.9) {
        val rad = Math.toRadians(elbowDegrees)
        repeat(frames) {
            ms += 100
            val shoulder = Landmark(0.5, 0.35, confidence)
            val elbow = Landmark(0.5, 0.5, confidence)
            val wrist = Landmark(0.5 + 0.15 * sin(rad), 0.5 - 0.15 * cos(rad), confidence)
            val landmarks = (0 until Lm.COUNT).map { i ->
                when (i) {
                    Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER -> shoulder
                    Lm.LEFT_WRIST, Lm.RIGHT_WRIST -> wrist
                    else -> elbow
                }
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
    fun `the threshold is the foreshortened one, not the side-on one`() {
        assertEquals(125.0, profile.downThreshold, 1e-9)
        assertEquals(155.0, profile.upThreshold, 1e-9)
    }

    @Test
    fun `bending the elbow and straightening counts a rep`() {
        calibrate()
        feed(100.0)
        feed(top)
        assertEquals(1, sm.reps)
    }

    @Test
    fun `a shallow dip does not count`() {
        calibrate()
        feed(150.0)
        feed(top)
        assertEquals(0, sm.reps)
    }

    @Test
    fun `a rep does not survive losing tracking`() {
        // Right when the mode counted apparent face size — a face a hand's
        // width from the lens cannot be tracked. Counting the elbow, the arms
        // do not vanish at the bottom, and carrying a descent across a blind
        // gap let the engine re-acquire in a different pose and count it.
        calibrate()
        feed(100.0)
        feed(100.0, frames = 20, confidence = 0.0)
        feed(top)
        assertEquals(0, sm.reps)
    }
}
