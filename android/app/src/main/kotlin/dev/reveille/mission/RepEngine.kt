package dev.reveille.mission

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

    /**
     * The hints that mean "that was not a rep", as opposed to "that was a
     * rep, done poorly". A half jack is not a jack; sagging hips in a pushup
     * still moved the body down and back up, and refusing to count it leaves
     * someone at 5am doing pushups at an alarm that will not stop.
     */
    val REP_VOIDING = setOf(ARMS_NOT_UP, FEET_NOT_APART)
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
    val holdsDownThroughLoss: Boolean = false,
    /** Rest is [downThreshold] and the rep moves the angle up: jumping jacks. */
    val countsUpward: Boolean = false,
    /** Judge tracking on the side the camera can see, not on both. */
    val gatesOnBetterSide: Boolean = false,
    /** Also read depth from how far the hips drop towards the ankles. */
    val usesHipDrop: Boolean = false,
    val partialRepHint: String = Hint.NOT_DEEP_ENOUGH,
    val tiltCeilingDegrees: Double = PRONE_TILT_CEILING_DEGREES,
    /** Refuse frames no body can produce; pushups only. See JointPlausibility. */
    val checksJointPlausibility: Boolean = false,
    /** Flat-phone only: a rep counts only if the hands stayed planted. */
    val requiresPlantedHands: Boolean = false,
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
        const val PUSHUP_FULL_DISPLACEMENT_TORSO_FRACTION = 0.28
        const val PUSHUP_CORROBORATION_SLACK = 0.30
        const val BASELINE_FOLLOW = 0.05

        /**
         * How quickly the standing baseline follows a SHORTER reading.
         *
         * It used to rise and never fall, which assumes the athlete's
         * apparent size never changes. Step back from the camera and the legs
         * measure shorter for the rest of the set, so `1 - leg/standing`
         * stays large and depth sticks at 1.0: a recorded session read depth
         * 1.00 while standing upright at a 174 degree knee, and counted 1 rep
         * out of 20. Ten times slower than the rise, so the squat itself
         * cannot drag it down.
         */
        const val BASELINE_DECAY = 0.005

        /** An elbow cannot close past this; below it, the landmarks are wrong. */
        const val JOINT_ANATOMICAL_FLOOR_DEGREES = 35.0

        /**
         * Left and right elbows agree within 7 degrees typically in sets the
         * athlete confirmed; scrambled frames disagree by 70 to 126.
         */
        const val BILATERAL_DISAGREEMENT_DEGREES = 60.0

        /**
         * How far the hands may move during a flat-phone pushup, in shoulder
         * widths. Real reps 0.02 to 0.08, hand-only fakes 0.60 to 2.04.
         */
        const val PUSHUP_MAX_HAND_TRAVEL = 0.3

        // Cycle detection (RepCycle.kt), on the 0..1 depth scale.
        const val CYCLE_ENTER_PROMINENCE = 0.45
        const val CYCLE_MIN_PEAK_DEPTH = 0.85
        const val CYCLE_RETURN_FRACTION = 0.35
        const val CYCLE_RETURN_CEILING = 0.5
        const val CYCLE_NEAR_TOP = 0.1
        const val TRACKING_LOSS_GRACE_MS = 400L
        const val FORM_FAULT_HOLD_MS = 300L

        // Landmark smoothing (LandmarkSmoother.kt): a One Euro filter.
        const val SMOOTHING_MIN_CUTOFF_HZ = 1.0
        const val SMOOTHING_BETA = 3.0
        const val SMOOTHING_DERIVATIVE_CUTOFF_HZ = 1.0
        const val SMOOTHING_RESET_CONFIDENCE = 0.1

        const val SQUAT_HIP_DROP_AT_DEPTH = 0.25
        const val SQUAT_SIDE_ON_SHOULDER_RATIO = 0.35
        const val INCLINE_TILT_CEILING_DEGREES = 60.0
        const val PUSHUP_SIGNAL_DISAGREEMENT_LIMIT = 0.45

        private val SQUAT_LANDMARKS = setOf(
            Lm.LEFT_HIP, Lm.RIGHT_HIP, Lm.LEFT_KNEE, Lm.RIGHT_KNEE,
            Lm.LEFT_ANKLE, Lm.RIGHT_ANKLE, Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER,
        )
        /** Phone flat on the floor: the arms are what it can measure. */
        private val FLOOR_PUSHUP_LANDMARKS = setOf(
            Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER, Lm.LEFT_ELBOW, Lm.RIGHT_ELBOW,
            Lm.LEFT_WRIST, Lm.RIGHT_WRIST,
        )

        private val JACK_LANDMARKS = setOf(
            Lm.LEFT_SHOULDER, Lm.RIGHT_SHOULDER, Lm.LEFT_ELBOW, Lm.RIGHT_ELBOW,
            Lm.LEFT_WRIST, Lm.RIGHT_WRIST, Lm.LEFT_HIP, Lm.RIGHT_HIP,
            // Not the ankles: a phone on the floor crops feet constantly, and
            // the arms are what the count is read from. The form check still
            // uses them when it can see them.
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
                formJointTolerance = 55.0,
                primaryJoints = listOf(
                    JointTriple(Lm.LEFT_HIP, Lm.LEFT_KNEE, Lm.LEFT_ANKLE),
                    JointTriple(Lm.RIGHT_HIP, Lm.RIGHT_KNEE, Lm.RIGHT_ANKLE),
                ),
                gatesOnBetterSide = true,
                usesHipDrop = true,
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
                countsUpward = true,
                partialRepHint = Hint.ARMS_NOT_UP,
            ),
            "pushup" to ExerciseProfile(
                type = "pushup",
                checksJointPlausibility = true,
                downThreshold = 100.0,
                upThreshold = 155.0,
                minRepMs = 550,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = PUSHUP_LANDMARKS,
                formJointTolerance = 25.0,
                requiresSideLock = true,
                usesSignalFusion = true,
                gatesOnBetterSide = true,
                elbowWeight = 0.5,
                displacementWeight = 0.5,
            ),
            "kneePushup" to ExerciseProfile(
                type = "kneePushup",
                checksJointPlausibility = true,
                downThreshold = 100.0,
                upThreshold = 155.0,
                minRepMs = 550,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = KNEE_PUSHUP_LANDMARKS,
                formJointTolerance = 30.0,
                requiresSideLock = true,
                usesSignalFusion = true,
                gatesOnBetterSide = true,
                elbowWeight = 0.5,
                displacementWeight = 0.5,
            ),
            "inclinePushup" to ExerciseProfile(
                type = "inclinePushup",
                checksJointPlausibility = true,
                downThreshold = 105.0,
                upThreshold = 155.0,
                minRepMs = 550,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = PUSHUP_LANDMARKS,
                formJointTolerance = 35.0,
                tiltCeilingDegrees = INCLINE_TILT_CEILING_DEGREES,
                requiresSideLock = true,
                usesSignalFusion = true,
                gatesOnBetterSide = true,
                elbowWeight = 0.6,
                displacementWeight = 0.4,
            ),
            // Phone flat under the face; see the Dart profile for the why.
            "floorPushup" to ExerciseProfile(
                type = "floorPushup",
                checksJointPlausibility = true,
                requiresPlantedHands = true,
                // 125, not the side-on 100: the camera is underneath the
                // athlete and the forearm is foreshortened, so a full rep
                // measures shallower. From two recorded sets of 22 and 23.
                downThreshold = 125.0,
                upThreshold = 155.0,
                minRepMs = 550,
                maxRepMs = 10000,
                confidenceFloor = 0.4,
                requiredLandmarks = FLOOR_PUSHUP_LANDMARKS,
                formJointTolerance = 0.0,
                primaryJoints = listOf(
                    JointTriple(Lm.LEFT_SHOULDER, Lm.LEFT_ELBOW, Lm.LEFT_WRIST),
                    JointTriple(Lm.RIGHT_SHOULDER, Lm.RIGHT_ELBOW, Lm.RIGHT_WRIST),
                ),
                gatesOnBetterSide = true,
            ),
        )

        fun of(wireName: String): ExerciseProfile =
            profiles[wireName] ?: profiles.getValue("squat")

        val all: Collection<ExerciseProfile> get() = profiles.values
    }
}
