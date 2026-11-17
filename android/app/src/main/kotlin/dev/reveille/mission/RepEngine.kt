package dev.reveille.mission

import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Kotlin port of the Dart rep engine in `lib/domain/rep/`.
 *
 * The Dart version is the reference implementation. This must produce
 * identical rep counts and hint sequences given identical landmark input, and
 * `test/fixtures/rep_parity.json` is the contract both run against. **A
 * divergence is a bug in this file, not in the fixture** — the build plan is
 * explicit about that, and adjusting the fixture to make a port pass would
 * destroy the only cross-platform guarantee the project has.
 *
 * Structural note: the Dart side was deliberately settled before this was
 * written (form logic unified, signal provider injected), so this is a port of
 * the final shape rather than of an intermediate one.
 */

// ---------------------------------------------------------------- landmarks

/** Named indices, matching the 33-point BlazePose / ML Kit topology. */
object Lm {
    const val NOSE = 0
    const val LEFT_EYE = 2
    const val RIGHT_EYE = 5
    const val LEFT_SHOULDER = 11
    const val RIGHT_SHOULDER = 12
    const val LEFT_ELBOW = 13
    const val RIGHT_ELBOW = 14
    const val LEFT_WRIST = 15
    const val RIGHT_WRIST = 16
    const val LEFT_HIP = 23
    const val RIGHT_HIP = 24
    const val LEFT_KNEE = 25
    const val RIGHT_KNEE = 26
    const val LEFT_ANKLE = 27
    const val RIGHT_ANKLE = 28
    const val COUNT = 33
}

data class Landmark(val x: Double, val y: Double, val confidence: Double)

data class PoseFrame(val landmarks: List<Landmark>, val timestampMs: Long) {
    operator fun get(index: Int): Landmark = landmarks[index]

    fun minConfidence(indices: Set<Int>): Double {
        var lowest = 1.0
        for (i in indices) {
            val c = landmarks[i].confidence
            if (c < lowest) lowest = c
        }
        return lowest
    }
}

/**
 * Interior angle at [b] in degrees, or null when the points are degenerate.
 *
 * Null rather than NaN, matching the Dart original: an occluded landmark the
 * detector collapses onto its neighbour must force the caller to handle the
 * case rather than silently poisoning arithmetic downstream.
 */
fun angleAt(a: Landmark, b: Landmark, c: Landmark): Double? {
    val v1x = a.x - b.x
    val v1y = a.y - b.y
    val v2x = c.x - b.x
    val v2y = c.y - b.y

    val mag1 = sqrt(v1x * v1x + v1y * v1y)
    val mag2 = sqrt(v2x * v2x + v2y * v2y)

    val epsilon = 1e-6
    if (mag1 < epsilon || mag2 < epsilon) return null

    var cosine = (v1x * v2x + v1y * v2y) / (mag1 * mag2)
    if (cosine > 1.0) cosine = 1.0
    if (cosine < -1.0) cosine = -1.0

    return Math.toDegrees(acos(cosine))
}

fun distance(a: Landmark, b: Landmark): Double {
    val dx = a.x - b.x
    val dy = a.y - b.y
    return sqrt(dx * dx + dy * dy)
}

// ------------------------------------------------------------------- hints

/** Stable keys, never display text. Dart maps them to copy. */
object Hint {
    const val OUT_OF_FRAME = "out_of_frame"
    const val TOO_FAST = "too_fast"
    const val TOO_SLOW = "too_slow"
    const val NOT_DEEP_ENOUGH = "not_deep_enough"
    const val BACK_NOT_STRAIGHT = "back_not_straight"
    const val HIPS_SAGGING = "hips_sagging"
    const val HIPS_PIKING = "hips_piking"
    const val SIGNALS_DISAGREE = "signals_disagree"
    const val LOW_LIGHT = "low_light"
    const val NO_PERSON = "no_person"
    const val GET_INTO_POSITION = "get_into_position"
    const val ARMS_NOT_UP = "arms_not_up"
    const val FEET_NOT_APART = "feet_not_apart"
    const val PHONE_TOO_LOW = "phone_too_low"
    const val PHONE_WRONG_ANGLE = "phone_wrong_angle"
    const val FEET_NOT_IN_FRAME = "feet_not_in_frame"
}

enum class RepPhase { IDLE, CALIBRATING, READY, DOWN, UP, COMPLETE, ABORTED;

    /** Lowercase name, matching the Dart enum on the wire. */
    val wire: String get() = name.lowercase()
}

enum class BodySide { LEFT, RIGHT }

data class RepEvent(
    val phase: RepPhase,
    val reps: Int,
    val remaining: Int,
    val confidence: Double,
    val hint: String? = null,
    val repCounted: Boolean = false,
)

// ---------------------------------------------------------------- profiles

data class JointTriple(val a: Int, val b: Int, val c: Int)

/**
 * Mirrors `lib/domain/rep/exercise_profile.dart`.
 *
 * **Every number here is duplicated from Dart.** Phase 5 tuning edits the Dart
 * block and these must be updated to match, which the parity fixture will
 * catch if they are not — that is one of the things the fixture is for.
 */
data class ExerciseProfile(
    val type: String,
    val downThreshold: Double,
    val upThreshold: Double,
    val minRepMs: Long,
    val maxRepMs: Long,
    val confidenceFloor: Double,
    val requiredLandmarks: Set<Int>,
    val formJointTolerance: Double,
    val primaryJoints: List<JointTriple> = emptyList(),
    val requiresSideLock: Boolean = false,
    val usesSignalFusion: Boolean = false,
    val elbowWeight: Double = 0.0,
    val displacementWeight: Double = 0.0,
    val usesApparentSize: Boolean = false,
    val holdsDownThroughLoss: Boolean = false,
) {
    companion object {
        // Tuning constants, mirrored from exercise_profile.dart.
        const val NO_PERSON_CONFIDENCE_CEILING = 0.05
        const val PARTIAL_DESCENT_HINT_FLOOR = 0.35
        const val JACK_ANKLE_SPREAD_RATIO = 1.3

        /** Milliseconds, not frames — see CalibrationEvaluator in Dart. */
        const val CALIBRATION_HOLD_MS = 1500L
        const val LOW_LIGHT_CONFIDENCE_CEILING = 0.25
        const val TOO_CLOSE_BODY_HEIGHT_FRACTION = 0.98
        const val PRONE_TILT_CEILING_DEGREES = 40.0
        const val PRONE_MIN_TORSO_TO_SHOULDER_RATIO = 0.8
        const val PRONE_MIN_HEIGHT_FRACTION = 0.12
        const val PUSHUP_FULL_DISPLACEMENT_TORSO_FRACTION = 0.45
        const val PUSHUP_SIGNAL_DISAGREEMENT_LIMIT = 0.45

        private val SQUAT_LANDMARKS = setOf(
            Lm.LEFT_HIP, Lm.RIGHT_HIP, Lm.LEFT_KNEE, Lm.RIGHT_KNEE,
            Lm.LEFT_ANKLE, Lm.RIGHT_ANKLE, Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER,
        )
        private val JACK_LANDMARKS = setOf(
            Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER, Lm.LEFT_ELBOW, Lm.RIGHT_ELBOW,
            Lm.LEFT_WRIST, Lm.RIGHT_WRIST, Lm.LEFT_HIP, Lm.RIGHT_HIP,
            Lm.LEFT_ANKLE, Lm.RIGHT_ANKLE,
        )
        private val PUSHUP_LANDMARKS = setOf(
            Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER, Lm.LEFT_ELBOW, Lm.RIGHT_ELBOW,
            Lm.LEFT_WRIST, Lm.RIGHT_WRIST, Lm.LEFT_HIP, Lm.RIGHT_HIP,
            Lm.LEFT_KNEE, Lm.RIGHT_KNEE, Lm.LEFT_ANKLE, Lm.RIGHT_ANKLE,
        )
        private val KNEE_PUSHUP_LANDMARKS = setOf(
            Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER, Lm.LEFT_ELBOW, Lm.RIGHT_ELBOW,
            Lm.LEFT_WRIST, Lm.RIGHT_WRIST, Lm.LEFT_HIP, Lm.RIGHT_HIP,
            Lm.LEFT_KNEE, Lm.RIGHT_KNEE,
        )

        private val profiles: Map<String, ExerciseProfile> = mapOf(
            "squat" to ExerciseProfile(
                type = "squat",
                downThreshold = 100.0,
                upThreshold = 160.0,
                minRepMs = 700,
                maxRepMs = 8000,
                confidenceFloor = 0.5,
                requiredLandmarks = SQUAT_LANDMARKS,
                formJointTolerance = 35.0,
                primaryJoints = listOf(
                    JointTriple(Lm.LEFT_HIP, Lm.LEFT_KNEE, Lm.LEFT_ANKLE),
                    JointTriple(Lm.RIGHT_HIP, Lm.RIGHT_KNEE, Lm.RIGHT_ANKLE),
                ),
            ),
            "jumpingJack" to ExerciseProfile(
                type = "jumpingJack",
                downThreshold = 30.0,
                upThreshold = 140.0,
                minRepMs = 400,
                maxRepMs = 5000,
                confidenceFloor = 0.5,
                requiredLandmarks = JACK_LANDMARKS,
                formJointTolerance = 45.0,
                primaryJoints = listOf(
                    JointTriple(Lm.LEFT_HIP, Lm.LEFT_SHOULDER, Lm.LEFT_WRIST),
                    JointTriple(Lm.RIGHT_HIP, Lm.RIGHT_SHOULDER, Lm.RIGHT_WRIST),
                ),
            ),
            "pushup" to ExerciseProfile(
                type = "pushup",
                downThreshold = 100.0,
                upThreshold = 155.0,
                minRepMs = 800,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = PUSHUP_LANDMARKS,
                formJointTolerance = 25.0,
                requiresSideLock = true,
                usesSignalFusion = true,
                elbowWeight = 0.5,
                displacementWeight = 0.5,
            ),
            "kneePushup" to ExerciseProfile(
                type = "kneePushup",
                downThreshold = 100.0,
                upThreshold = 155.0,
                minRepMs = 800,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = KNEE_PUSHUP_LANDMARKS,
                formJointTolerance = 30.0,
                requiresSideLock = true,
                usesSignalFusion = true,
                elbowWeight = 0.5,
                displacementWeight = 0.5,
            ),
            "inclinePushup" to ExerciseProfile(
                type = "inclinePushup",
                downThreshold = 105.0,
                upThreshold = 155.0,
                minRepMs = 700,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = PUSHUP_LANDMARKS,
                formJointTolerance = 35.0,
                requiresSideLock = true,
                usesSignalFusion = true,
                elbowWeight = 0.6,
                displacementWeight = 0.4,
            ),
            // Phone flat under the face; see the Dart profile for the why.
            "floorPushup" to ExerciseProfile(
                type = "floorPushup",
                downThreshold = 55.0,
                upThreshold = 87.0,
                minRepMs = 600,
                maxRepMs = 10000,
                confidenceFloor = 0.5,
                requiredLandmarks = setOf(Lm.NOSE, Lm.LEFT_EYE, Lm.RIGHT_EYE),
                formJointTolerance = 0.0,
                primaryJoints = listOf(
                    JointTriple(Lm.LEFT_EYE, Lm.NOSE, Lm.RIGHT_EYE),
                ),
                usesApparentSize = true,
                holdsDownThroughLoss = true,
            ),
        )

        fun of(wireName: String): ExerciseProfile =
            profiles[wireName] ?: profiles.getValue("squat")

        val all: Collection<ExerciseProfile> get() = profiles.values
    }
}
