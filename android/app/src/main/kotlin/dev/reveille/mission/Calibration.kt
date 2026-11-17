package dev.reveille.mission

import kotlin.math.min

/** Port of `lib/domain/rep/calibration.dart`. */
data class CalibrationStatus(
    val ready: Boolean,
    val holdProgress: Double,
    val hint: String? = null,
)

/**
 * Decides whether the athlete is framed well enough to start counting.
 *
 * The hold is measured in **milliseconds**, not frames. The seeded version
 * counted 45 frames assuming 30fps; at the 15fps this app budgets for on
 * Redmi-class hardware that silently became a three-second hold.
 */
class CalibrationEvaluator(private val profile: ExerciseProfile) {

    private var stableSinceMs: Long? = null

    fun reset() {
        stableSinceMs = null
    }

    fun evaluate(frame: PoseFrame): CalibrationStatus {
        val hint = fault(frame)

        if (hint != null) {
            stableSinceMs = null
            return CalibrationStatus(false, 0.0, hint)
        }

        if (stableSinceMs == null) stableSinceMs = frame.timestampMs
        val held = frame.timestampMs - stableSinceMs!!

        if (held >= ExerciseProfile.CALIBRATION_HOLD_MS) {
            return CalibrationStatus(true, 1.0)
        }

        return CalibrationStatus(
            ready = false,
            holdProgress = (held.toDouble() / ExerciseProfile.CALIBRATION_HOLD_MS)
                .coerceIn(0.0, 1.0),
            hint = Hint.GET_INTO_POSITION,
        )
    }

    private fun fault(frame: PoseFrame): String? {
        val lowest = TrackingGate.confidence(profile, frame)
        if (lowest <= ExerciseProfile.NO_PERSON_CONFIDENCE_CEILING) {
            return Hint.NO_PERSON
        }

        // Mean, not minimum: a dark room drags every landmark down together, a
        // single occluded ankle drags one. Using the minimum told a well-lit
        // user with their feet out of shot to turn a light on.
        if (meanConfidence(frame) < ExerciseProfile.LOW_LIGHT_CONFIDENCE_CEILING) {
            return Hint.LOW_LIGHT
        }

        return if (profile.usesSignalFusion) pushupFault(frame)
        else uprightFault(frame)
    }

    private fun meanConfidence(frame: PoseFrame): Double {
        var total = 0.0
        var count = 0
        for (i in TrackingGate.landmarks(profile, frame)) {
            total += frame[i].confidence
            count++
        }
        return total / count
    }

    private fun uprightFault(frame: PoseFrame): String? {
        val missing = lowConfidenceLandmarks(frame)
        if (missing.isEmpty()) return null

        if (missing.contains(Lm.LEFT_ANKLE) || missing.contains(Lm.RIGHT_ANKLE)) {
            return Hint.FEET_NOT_IN_FRAME
        }

        val height = bodyHeightFraction(frame)
        if (height != null &&
            height > ExerciseProfile.TOO_CLOSE_BODY_HEIGHT_FRACTION
        ) {
            return Hint.FEET_NOT_IN_FRAME
        }

        return Hint.OUT_OF_FRAME
    }

    private fun pushupFault(frame: PoseFrame): String? {
        val missing = lowConfidenceLandmarks(frame)
        if (missing.isNotEmpty()) {
            val anklesRequired =
                profile.requiredLandmarks.contains(Lm.LEFT_ANKLE) ||
                    profile.requiredLandmarks.contains(Lm.RIGHT_ANKLE)
            val feetMissing = anklesRequired &&
                (missing.contains(Lm.LEFT_ANKLE) || missing.contains(Lm.RIGHT_ANKLE))
            return if (feetMissing) Hint.FEET_NOT_IN_FRAME else Hint.OUT_OF_FRAME
        }

        // Before the tilt gate, and the order is load-bearing. Seen head-on
        // the torso projects to almost nothing, so the shoulder-hip line reads
        // as near-vertical and the tilt gate would tell someone already in a
        // plank to get into a plank. Standing bodies have a long torso and
        // pass this check untouched.
        val foreshortening = torsoToShoulderRatio(frame)
        if (foreshortening != null &&
            foreshortening < ExerciseProfile.PRONE_MIN_TORSO_TO_SHOULDER_RATIO
        ) {
            return Hint.PHONE_WRONG_ANGLE
        }

        val tilt = shoulderHipTiltDegrees(frame) ?: return Hint.OUT_OF_FRAME
        if (tilt > profile.tiltCeilingDegrees) {
            return Hint.GET_INTO_POSITION
        }

        val height = bodyHeightFraction(frame)
        if (height != null && height < ExerciseProfile.PRONE_MIN_HEIGHT_FRACTION) {
            return Hint.PHONE_TOO_LOW
        }

        return null
    }

    /** Shoulder-to-hip distance as a multiple of shoulder width. */
    private fun torsoToShoulderRatio(frame: PoseFrame): Double? {
        val shoulderWidth =
            distance(frame[Lm.LEFT_SHOULDER], frame[Lm.RIGHT_SHOULDER])
        if (shoulderWidth < 1e-4) return null

        val torso = distance(
            midpointOf(frame[Lm.LEFT_SHOULDER], frame[Lm.RIGHT_SHOULDER]),
            midpointOf(frame[Lm.LEFT_HIP], frame[Lm.RIGHT_HIP]),
        )
        return torso / shoulderWidth
    }

    private fun lowConfidenceLandmarks(frame: PoseFrame): List<Int> =
        TrackingGate.landmarks(profile, frame).filter {
            frame[it].confidence < profile.confidenceFloor
        }

    private fun bodyHeightFraction(frame: PoseFrame): Double? {
        var top = 1.0
        var bottom = 0.0
        var seen = 0

        for (i in profile.requiredLandmarks) {
            val lm = frame[i]
            if (lm.confidence < profile.confidenceFloor) continue
            if (lm.y < top) top = lm.y
            if (lm.y > bottom) bottom = lm.y
            seen++
        }

        if (seen < 2) return null
        return bottom - top
    }

    private fun shoulderHipTiltDegrees(frame: PoseFrame): Double? {
        val shoulder = midpointOf(frame[Lm.LEFT_SHOULDER], frame[Lm.RIGHT_SHOULDER])
        val hip = midpointOf(frame[Lm.LEFT_HIP], frame[Lm.RIGHT_HIP])
        val horizontal = Landmark(hip.x + 1, hip.y, 1.0)

        val angle = angleAt(shoulder, hip, horizontal) ?: return null
        return if (angle > 90) 180 - angle else angle
    }

    private fun midpointOf(a: Landmark, b: Landmark) = Landmark(
        (a.x + b.x) / 2,
        (a.y + b.y) / 2,
        min(a.confidence, b.confidence),
    )
}
