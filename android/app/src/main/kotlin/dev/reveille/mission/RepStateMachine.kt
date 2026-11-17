package dev.reveille.mission

import kotlin.math.abs
import kotlin.math.min

/**
 * Kotlin port of `lib/domain/rep/side_lock.dart`.
 *
 * Picks the body side the camera can genuinely see and locks it for the
 * session. Averaging left and right would poison the signal, because on a
 * prone body the detector confidently hallucinates the occluded limbs.
 */
class SideLock {
    private var leftAccum = 0.0
    private var rightAccum = 0.0
    private var samples = 0
    private var locked: BodySide? = null

    val lockedSide: BodySide? get() = locked
    val isLocked: Boolean get() = locked != null

    /** Confidence gap between the chosen and rejected side, for the HUD. */
    val margin: Double
        get() {
            if (samples == 0) return 0.0
            return abs(leftAccum / samples - rightAccum / samples)
        }

    fun observe(frame: PoseFrame) {
        if (locked != null) return
        var l = 0.0
        var r = 0.0
        for (i in LEFT_CHAIN) l += frame[i].confidence
        for (i in RIGHT_CHAIN) r += frame[i].confidence
        leftAccum += l / LEFT_CHAIN.size
        rightAccum += r / RIGHT_CHAIN.size
        samples++
    }

    fun commit(): BodySide? {
        if (samples == 0) return null
        locked = if (leftAccum >= rightAccum) BodySide.LEFT else BodySide.RIGHT
        return locked
    }

    fun reset() {
        leftAccum = 0.0
        rightAccum = 0.0
        samples = 0
        locked = null
    }

    fun shoulder(s: BodySide) =
        if (s == BodySide.LEFT) Lm.LEFT_SHOULDER else Lm.RIGHT_SHOULDER

    fun elbow(s: BodySide) =
        if (s == BodySide.LEFT) Lm.LEFT_ELBOW else Lm.RIGHT_ELBOW

    fun wrist(s: BodySide) =
        if (s == BodySide.LEFT) Lm.LEFT_WRIST else Lm.RIGHT_WRIST

    fun hip(s: BodySide) = if (s == BodySide.LEFT) Lm.LEFT_HIP else Lm.RIGHT_HIP

    fun knee(s: BodySide) =
        if (s == BodySide.LEFT) Lm.LEFT_KNEE else Lm.RIGHT_KNEE

    private companion object {
        val LEFT_CHAIN = listOf(
            Lm.LEFT_SHOULDER, Lm.LEFT_ELBOW, Lm.LEFT_WRIST,
            Lm.LEFT_HIP, Lm.LEFT_KNEE,
        )
        val RIGHT_CHAIN = listOf(
            Lm.RIGHT_SHOULDER, Lm.RIGHT_ELBOW, Lm.RIGHT_WRIST,
            Lm.RIGHT_HIP, Lm.RIGHT_KNEE,
        )
    }
}

/** Port of `FusedReading`. */
data class FusedReading(
    val normalisedDepth: Double,
    val elbowAngle: Double?,
    val displacement: Double?,
    val bodyLineAngle: Double?,
    val confidence: Double,
    val disagree: Boolean,
)

/** Kotlin port of `lib/domain/rep/signal_fusion.dart`. */
class SignalFusion(
    private val profile: ExerciseProfile,
    private val sideLock: SideLock,
) {
    private var topShoulderY: Double? = null
    private var torsoScale: Double? = null

    private val hasBaseline: Boolean
        get() = topShoulderY != null && torsoScale != null

    fun calibrateBaseline(frame: PoseFrame) {
        val side = sideLock.lockedSide ?: return
        val sh = frame[sideLock.shoulder(side)]
        val hp = frame[sideLock.hip(side)]
        topShoulderY = sh.y
        val scale = distance(sh, hp)
        torsoScale = if (scale > 1e-4) scale else null
    }

    fun reset() {
        topShoulderY = null
        torsoScale = null
    }

    fun read(frame: PoseFrame): FusedReading {
        val side = sideLock.lockedSide
            ?: return FusedReading(0.0, null, null, null, 0.0, false)

        val sh = frame[sideLock.shoulder(side)]
        val el = frame[sideLock.elbow(side)]
        val wr = frame[sideLock.wrist(side)]
        val hp = frame[sideLock.hip(side)]
        val kn = frame[sideLock.knee(side)]

        // Signal A: elbow flexion.
        val elbow = angleAt(sh, el, wr)
        var depthFromElbow: Double? = null
        if (elbow != null) {
            val span = profile.upThreshold - profile.downThreshold
            depthFromElbow =
                ((profile.upThreshold - elbow) / span).coerceIn(0.0, 1.0)
        }
        val elbowConf = (sh.confidence + el.confidence + wr.confidence) / 3

        // Signal B: normalised shoulder displacement.
        var displacement: Double? = null
        var depthFromDisplacement: Double? = null
        if (hasBaseline) {
            displacement = (sh.y - topShoulderY!!) / torsoScale!!
            depthFromDisplacement = (
                displacement /
                    ExerciseProfile.PUSHUP_FULL_DISPLACEMENT_TORSO_FRACTION
                ).coerceIn(0.0, 1.0)
        }
        val dispConf = (sh.confidence + hp.confidence) / 2

        // Signal C: body line — form only, never counting.
        val bodyLine = angleAt(sh, hp, kn)

        val wElbow = profile.elbowWeight * elbowConf
        val wDisp = profile.displacementWeight * dispConf

        var depth = 0.0
        var totalWeight = 0.0
        if (depthFromElbow != null && elbowConf >= profile.confidenceFloor) {
            depth += depthFromElbow * wElbow
            totalWeight += wElbow
        }
        if (depthFromDisplacement != null &&
            dispConf >= profile.confidenceFloor
        ) {
            depth += depthFromDisplacement * wDisp
            totalWeight += wDisp
        }
        val fused = if (totalWeight > 0) depth / totalWeight else 0.0

        var disagree = false
        if (depthFromElbow != null &&
            depthFromDisplacement != null &&
            elbowConf >= profile.confidenceFloor &&
            dispConf >= profile.confidenceFloor
        ) {
            disagree = abs(depthFromElbow - depthFromDisplacement) >
                ExerciseProfile.PUSHUP_SIGNAL_DISAGREEMENT_LIMIT
        }

        return FusedReading(
            normalisedDepth = fused,
            elbowAngle = elbow,
            displacement = displacement,
            bodyLineAngle = bodyLine,
            confidence = if (totalWeight > 0) (elbowConf + dispConf) / 2 else 0.0,
            disagree = disagree,
        )
    }
}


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
        val lowest = frame.minConfidence(profile.requiredLandmarks)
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
        for (i in profile.requiredLandmarks) total += frame[i].confidence
        return total / profile.requiredLandmarks.size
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
        if (tilt > ExerciseProfile.PRONE_TILT_CEILING_DEGREES) {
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
        profile.requiredLandmarks.filter {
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

/** Port of `FormVerdict`. */
data class FormVerdict(val hint: String? = null, val measured: Double? = null)

/** Kotlin port of `lib/domain/rep/form_validator.dart`. */
object FormValidator {
    private const val UPRIGHT_TORSO = 90.0
    private const val STRAIGHT_BODY_LINE = 180.0

    fun check(
        profile: ExerciseProfile,
        frame: PoseFrame,
        lockedSide: BodySide?,
    ): FormVerdict = when (profile.type) {
        "squat" -> squatTorso(profile, frame)
        "jumpingJack" -> jackHalfRep(frame)
        "floorPushup" -> FormVerdict()
        else -> pushupBodyLine(profile, frame, lockedSide ?: BodySide.LEFT)
    }

    private fun squatTorso(
        profile: ExerciseProfile,
        frame: PoseFrame,
    ): FormVerdict {
        val torso = angleAt(
            frame[Lm.LEFT_SHOULDER],
            frame[Lm.LEFT_HIP],
            frame[Lm.LEFT_KNEE],
        ) ?: return FormVerdict()

        val floor = UPRIGHT_TORSO - profile.formJointTolerance
        return if (torso < floor) {
            FormVerdict(Hint.BACK_NOT_STRAIGHT, torso)
        } else {
            FormVerdict(null, torso)
        }
    }

    /**
     * Catches a *half* jack. Re-checking "are the arms up" would duplicate the
     * primary abduction gate and fire on every frame at rest, where arms-down
     * is correct rather than a fault.
     */
    private fun jackHalfRep(frame: PoseFrame): FormVerdict {
        val nose = frame[Lm.NOSE]
        val armsUp = frame[Lm.LEFT_WRIST].y < nose.y &&
            frame[Lm.RIGHT_WRIST].y < nose.y

        val ankleGap = abs(frame[Lm.LEFT_ANKLE].x - frame[Lm.RIGHT_ANKLE].x)
        val shoulderGap =
            abs(frame[Lm.LEFT_SHOULDER].x - frame[Lm.RIGHT_SHOULDER].x)
        val feetApart = shoulderGap > 1e-4 &&
            ankleGap / shoulderGap >= ExerciseProfile.JACK_ANKLE_SPREAD_RATIO

        if (armsUp && !feetApart) {
            return FormVerdict(Hint.FEET_NOT_APART, ankleGap)
        }
        if (feetApart && !armsUp) {
            return FormVerdict(
                Hint.ARMS_NOT_UP,
                nose.y - frame[Lm.LEFT_WRIST].y,
            )
        }
        return FormVerdict(null, ankleGap)
    }

    private fun pushupBodyLine(
        profile: ExerciseProfile,
        frame: PoseFrame,
        side: BodySide,
    ): FormVerdict {
        val shoulder = frame[
            if (side == BodySide.LEFT) Lm.LEFT_SHOULDER else Lm.RIGHT_SHOULDER,
        ]
        val hip = frame[if (side == BodySide.LEFT) Lm.LEFT_HIP else Lm.RIGHT_HIP]
        val knee =
            frame[if (side == BodySide.LEFT) Lm.LEFT_KNEE else Lm.RIGHT_KNEE]

        val line = angleAt(shoulder, hip, knee) ?: return FormVerdict()
        val deviation = STRAIGHT_BODY_LINE - line

        if (deviation > profile.formJointTolerance) {
            return FormVerdict(Hint.HIPS_SAGGING, line)
        }
        if (deviation < -profile.formJointTolerance) {
            return FormVerdict(Hint.HIPS_PIKING, line)
        }
        return FormVerdict(null, line)
    }
}

/** Port of `SignalReading`. */
data class SignalReading(
    val depth: Double? = null,
    val hint: String? = null,
    val confidence: Double = 0.0,
)

/**
 * Port of `lib/domain/rep/signal_provider.dart`.
 *
 * Keeps the state machine free of exercise-specific branches, exactly as on
 * the Dart side.
 */
interface SignalProvider {
    fun calibrate(frame: PoseFrame)
    fun observe(frame: PoseFrame)
    fun reset()
    fun read(frame: PoseFrame): SignalReading

    /** Primary joint angle from the most recent [read], in degrees. */
    val lastPrimaryAngle: Double?

    /** Raw signal values and fusion weights from the most recent [read]. */
    val lastSignals: Map<String, Double>

    companion object {
        fun forProfile(
            profile: ExerciseProfile,
            sideLock: SideLock,
        ): SignalProvider = if (profile.usesSignalFusion) {
            FusedSignalProvider(profile, sideLock)
        } else if (profile.usesApparentSize) {
            ApparentSizeSignalProvider(profile)
        } else {
            SingleAngleSignalProvider(profile)
        }
    }
}

/** Port of Dart's `ApparentSizeSignalProvider`: phone flat under the face. */
class ApparentSizeSignalProvider(
    private val profile: ExerciseProfile,
) : SignalProvider {
    private var baseline: Double? = null
    private var lastPercent: Double? = null

    override val lastPrimaryAngle: Double? get() = lastPercent
    override val lastSignals: Map<String, Double> get() = emptyMap()

    override fun observe(frame: PoseFrame) = Unit

    override fun calibrate(frame: PoseFrame) {
        baseline = size(frame)
    }

    override fun reset() {
        baseline = null
        lastPercent = null
    }

    override fun read(frame: PoseFrame): SignalReading {
        val size = size(frame)
        val base = baseline
        if (size == null || base == null) {
            lastPercent = null
            return SignalReading()
        }

        val percent = 100 * base / size
        lastPercent = percent

        val span = profile.upThreshold - profile.downThreshold
        val depth = ((profile.upThreshold - percent) / span).coerceIn(0.0, 1.0)

        return SignalReading(
            depth = depth,
            confidence = frame.minConfidence(profile.requiredLandmarks),
        )
    }

    private fun size(frame: PoseFrame): Double? {
        val pair = profile.primaryJoints.first()
        val size = distance(frame[pair.a], frame[pair.c])
        return if (size < 1e-4) null else size
    }
}

class SingleAngleSignalProvider(
    private val profile: ExerciseProfile,
) : SignalProvider {
    private var lastAngle: Double? = null

    override val lastPrimaryAngle: Double? get() = lastAngle
    override val lastSignals: Map<String, Double> get() = emptyMap()

    override fun calibrate(frame: PoseFrame) = Unit
    override fun observe(frame: PoseFrame) = Unit

    override fun reset() {
        lastAngle = null
    }

    override fun read(frame: PoseFrame): SignalReading {
        val angle = primaryAngle(frame)
        lastAngle = angle
        if (angle == null) return SignalReading()

        val span = profile.upThreshold - profile.downThreshold
        val depth = ((profile.upThreshold - angle) / span).coerceIn(0.0, 1.0)

        return SignalReading(
            depth = depth,
            confidence = frame.minConfidence(profile.requiredLandmarks),
        )
    }

    private fun primaryAngle(frame: PoseFrame): Double? {
        val readings = mutableListOf<Double>()
        for (t in profile.primaryJoints) {
            angleAt(frame[t.a], frame[t.b], frame[t.c])?.let(readings::add)
        }
        if (readings.isEmpty()) return null
        return readings.sum() / readings.size
    }
}

class FusedSignalProvider(
    private val profile: ExerciseProfile,
    private val sideLock: SideLock,
) : SignalProvider {
    private val fusion = SignalFusion(profile, sideLock)
    private var last: FusedReading? = null

    override val lastPrimaryAngle: Double? get() = last?.elbowAngle

    override val lastSignals: Map<String, Double>
        get() {
            val r = last ?: return emptyMap()
            return buildMap {
                r.elbowAngle?.let { put("elbow", it) }
                r.displacement?.let { put("displacement", it) }
                r.bodyLineAngle?.let { put("bodyLine", it) }
                put("elbowWeight", profile.elbowWeight)
                put("displacementWeight", profile.displacementWeight)
            }
        }

    override fun observe(frame: PoseFrame) = sideLock.observe(frame)

    override fun calibrate(frame: PoseFrame) {
        sideLock.commit()
        fusion.calibrateBaseline(frame)
    }

    override fun reset() {
        sideLock.reset()
        fusion.reset()
        last = null
    }

    override fun read(frame: PoseFrame): SignalReading {
        val reading = fusion.read(frame)
        last = reading
        if (reading.disagree) {
            return SignalReading(hint = Hint.SIGNALS_DISAGREE)
        }
        return SignalReading(
            depth = reading.normalisedDepth,
            confidence = reading.confidence,
        )
    }
}

/** Port of `lib/domain/rep/diagnostics.dart`'s gate keys. */
object Gate {
    const val TRACKING = "tracking"
    const val DEPTH = "depth"
    const val TIMING = "timing"
    const val FORM = "form"
    const val AGREEMENT = "agreement"
}

/** Port of `RepDiagnostics`. Everything the Phase 5 tuning HUD needs. */
data class RepDiagnostics(
    val phase: RepPhase,
    val depth: Double? = null,
    val primaryAngle: Double? = null,
    val gates: Map<String, Boolean> = emptyMap(),
    val signals: Map<String, Double> = emptyMap(),
    val displacement: Double? = null,
    val lockedSide: String? = null,
    val sideMargin: Double? = null,
    val landmarkConfidence: Map<Int, Double> = emptyMap(),
)

/**
 * Kotlin port of `lib/domain/rep/rep_state_machine.dart`.
 *
 * Line-for-line with the Dart original wherever possible, deliberately: this
 * is a port, and cleverness here buys nothing and risks divergence.
 */
class RepStateMachine(
    private val profile: ExerciseProfile,
    private val repTarget: Int,
) {
    private val sideLock = SideLock()
    private val signal: SignalProvider =
        SignalProvider.forProfile(profile, sideLock)

    private var currentPhase = RepPhase.IDLE
    private var repCount = 0
    private var descentStartMs: Long? = null
    private val calibration = CalibrationEvaluator(profile)

    /** 0..1 towards the stable hold, for the framing silhouette. */
    var calibrationProgress = 0.0
        private set
    private var lastConfidence = 0.0
    private var formBrokenThisRep = false
    private var pendingFormHint: String? = null
    private var maxDepthSinceTop = 0.0

    val phase: RepPhase get() = currentPhase
    val reps: Int get() = repCount
    val lockedSide: BodySide? get() = sideLock.lockedSide

    private var currentDiagnostics = RepDiagnostics(RepPhase.IDLE)

    /**
     * The last frame's internals, for the Phase 5 tuning HUD.
     *
     * Recorded on every frame rather than behind a debug flag: an engine that
     * behaves differently when observed is an engine whose tuning does not
     * transfer to the build that ships. The payload drops these fields at the
     * channel boundary instead.
     */
    val diagnostics: RepDiagnostics get() = currentDiagnostics

    private fun landmarkConfidence(frame: PoseFrame): Map<Int, Double> =
        profile.requiredLandmarks.associateWith { frame[it].confidence }

    private fun record(
        frame: PoseFrame,
        tracking: Boolean,
        depth: Double? = null,
        depthGate: Boolean? = null,
        formGate: Boolean? = null,
        agreementGate: Boolean? = null,
    ) {
        currentDiagnostics = RepDiagnostics(
            phase = currentPhase,
            depth = depth,
            primaryAngle = signal.lastPrimaryAngle,
            gates = buildMap {
                put(Gate.TRACKING, tracking)
                depthGate?.let { put(Gate.DEPTH, it) }
                formGate?.let { put(Gate.FORM, it) }
                agreementGate?.let { put(Gate.AGREEMENT, it) }
            },
            signals = signal.lastSignals,
            displacement = signal.lastSignals["displacement"],
            lockedSide = sideLock.lockedSide?.name?.lowercase(),
            sideMargin = if (sideLock.isLocked) sideLock.margin else null,
            landmarkConfidence = landmarkConfidence(frame),
        )
    }

    /**
     * Records the timing gate on the frame just snapshotted. Separate because
     * timing is only knowable at the end of a rep, after [record] has run.
     */
    private fun setTiming(passed: Boolean) {
        currentDiagnostics = currentDiagnostics.copy(
            phase = currentPhase,
            gates = currentDiagnostics.gates + (Gate.TIMING to passed),
        )
    }

    fun begin() {
        currentPhase = RepPhase.CALIBRATING
        repCount = 0
        descentStartMs = null
        calibration.reset()
        formBrokenThisRep = false
        maxDepthSinceTop = 0.0
        signal.reset()
    }

    fun abort() {
        currentPhase = RepPhase.ABORTED
    }

    fun recalibrate() {
        currentPhase = RepPhase.CALIBRATING
        calibration.reset()
        signal.reset()
    }

    fun process(frame: PoseFrame): RepEvent? {
        if (currentPhase == RepPhase.COMPLETE ||
            currentPhase == RepPhase.ABORTED
        ) {
            return null
        }

        val conf = frame.minConfidence(profile.requiredLandmarks)
        lastConfidence = conf

        if (conf < profile.confidenceFloor) {
            calibration.reset()
            if (currentPhase == RepPhase.DOWN && !profile.holdsDownThroughLoss) {
                currentPhase = RepPhase.READY
                descentStartMs = null
            }
            // They may well have been deep enough; we simply stopped seeing.
            maxDepthSinceTop = 0.0
            record(frame, tracking = false)
            return emit(
                hint = if (conf <= ExerciseProfile.NO_PERSON_CONFIDENCE_CEILING) {
                    Hint.NO_PERSON
                } else {
                    Hint.OUT_OF_FRAME
                },
            )
        }

        return when (currentPhase) {
            RepPhase.CALIBRATING -> {
                record(frame, tracking = true)
                calibrate(frame)
            }
            RepPhase.READY, RepPhase.UP, RepPhase.DOWN -> count(frame)
            else -> null
        }
    }

    private fun calibrate(frame: PoseFrame): RepEvent? {
        signal.observe(frame)

        val status = calibration.evaluate(frame)
        calibrationProgress = status.holdProgress

        if (!status.ready) return emit(hint = status.hint)

        signal.calibrate(frame)
        currentPhase = RepPhase.READY
        return emit()
    }

    private fun depthOf(frame: PoseFrame): Double? {
        val reading = signal.read(frame)
        pendingFormHint = reading.hint
            ?: FormValidator.check(profile, frame, sideLock.lockedSide).hint
        return reading.depth
    }

    private fun count(frame: PoseFrame): RepEvent? {
        val depth = depthOf(frame)

        val downGate = 1.0
        val upGate = 0.0

        record(
            frame,
            tracking = true,
            depth = depth,
            depthGate = depth != null && depth >= downGate,
            formGate = pendingFormHint == null,
            agreementGate = pendingFormHint != Hint.SIGNALS_DISAGREE,
        )

        if (depth == null) {
            return emit(hint = pendingFormHint ?: Hint.OUT_OF_FRAME)
        }

        if (currentPhase == RepPhase.READY || currentPhase == RepPhase.UP) {
            if (depth >= downGate) {
                currentPhase = RepPhase.DOWN
                descentStartMs = frame.timestampMs
                formBrokenThisRep = pendingFormHint != null
                maxDepthSinceTop = depth
                return emit()
            }

            if (depth <= upGate &&
                maxDepthSinceTop >= ExerciseProfile.PARTIAL_DESCENT_HINT_FLOOR
            ) {
                maxDepthSinceTop = 0.0
                return emit(hint = Hint.NOT_DEEP_ENOUGH)
            }

            if (depth > maxDepthSinceTop) maxDepthSinceTop = depth
            return emit(hint = pendingFormHint)
        }

        // DOWN
        if (pendingFormHint != null) formBrokenThisRep = true

        val start = descentStartMs
        if (start != null && frame.timestampMs - start > profile.maxRepMs) {
            currentPhase = RepPhase.READY
            descentStartMs = null
            setTiming(false)
            return emit(hint = Hint.TOO_SLOW)
        }

        if (depth <= upGate) {
            val elapsed = if (start == null) 0L else frame.timestampMs - start
            currentPhase = RepPhase.UP
            descentStartMs = null
            maxDepthSinceTop = 0.0

            if (elapsed < profile.minRepMs) {
                setTiming(false)
                return emit(hint = Hint.TOO_FAST)
            }
            setTiming(true)
            if (formBrokenThisRep) {
                val hint = pendingFormHint ?: Hint.BACK_NOT_STRAIGHT
                formBrokenThisRep = false
                return emit(hint = hint)
            }

            repCount++
            formBrokenThisRep = false
            maxDepthSinceTop = 0.0
            if (repCount >= repTarget) {
                currentPhase = RepPhase.COMPLETE
                return emit(repCounted = true)
            }
            return emit(repCounted = true)
        }

        return emit(hint = pendingFormHint)
    }

    private fun emit(hint: String? = null, repCounted: Boolean = false) =
        RepEvent(
            phase = currentPhase,
            reps = repCount,
            remaining = (repTarget - repCount).coerceIn(0, repTarget),
            confidence = lastConfidence,
            hint = hint,
            repCounted = repCounted,
        )

}
