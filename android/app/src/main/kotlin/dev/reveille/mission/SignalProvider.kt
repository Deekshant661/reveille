package dev.reveille.mission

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

    /** Take [frame] as the new rest: a "rep" stuck at depth is a bad baseline. */
    fun rebaseline(frame: PoseFrame)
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

    override fun rebaseline(frame: PoseFrame) = calibrate(frame)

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

    /** Hip-to-ankle height when standing; drifts up towards taller readings. */
    private var standingLeg: Double? = null

    override val lastPrimaryAngle: Double? get() = lastAngle
    override val lastSignals: Map<String, Double> get() = emptyMap()

    override fun calibrate(frame: PoseFrame) {
        standingLeg = legHeight(frame)
    }

    override fun rebaseline(frame: PoseFrame) = calibrate(frame)
    override fun observe(frame: PoseFrame) = Unit

    override fun reset() {
        lastAngle = null
        standingLeg = null
    }

    override fun read(frame: PoseFrame): SignalReading {
        val angle = primaryAngle(frame)
        lastAngle = angle
        if (angle == null) return SignalReading()

        val span = profile.upThreshold - profile.downThreshold
        val travelled = if (profile.countsUpward) {
            angle - profile.downThreshold
        } else {
            profile.upThreshold - angle
        }
        var depth = (travelled / span).coerceIn(0.0, 1.0)

        // Whichever signal sees more depth wins: front-on the knee angle
        // barely moves and the hips are the only honest witness.
        val hipDrop = if (profile.usesHipDrop) hipDropDepth(frame) else null
        if (hipDrop != null && hipDrop > depth) depth = hipDrop

        return SignalReading(
            depth = depth,
            confidence = frame.minConfidence(profile.requiredLandmarks),
        )
    }

    /**
     * Left and right readings weighted by how well each side is seen. A side
     * under the confidence floor gets no say, unless neither clears it.
     */
    private inline fun weighted(
        frame: PoseFrame,
        measure: (JointTriple) -> Double?,
    ): Double? {
        var total = 0.0
        var weight = 0.0
        var fallback: Double? = null
        for (triple in profile.primaryJoints) {
            val value = measure(triple) ?: continue
            if (fallback == null) fallback = value
            val conf = frame.minConfidence(listOf(triple.a, triple.b, triple.c))
            if (conf < profile.confidenceFloor) continue
            total += value * conf
            weight += conf
        }
        return if (weight > 0) total / weight else fallback
    }

    private fun primaryAngle(frame: PoseFrame): Double? =
        weighted(frame) { angleAt(frame[it.a], frame[it.b], frame[it.c]) }

    /** Vertical hip-to-ankle distance. Each primary triple is hip-knee-ankle. */
    private fun legHeight(frame: PoseFrame): Double? =
        weighted(frame) { frame[it.c].y - frame[it.a].y }

    private fun hipDropDepth(frame: PoseFrame): Double? {
        val leg = legHeight(frame) ?: return null
        var standing = standingLeg
        if (standing == null) {
            standing = leg
        } else if (leg > standing) {
            standing += ExerciseProfile.BASELINE_FOLLOW * (leg - standing)
        }
        standingLeg = standing
        if (standing < 1e-4) return null
        return ((1 - leg / standing) / ExerciseProfile.SQUAT_HIP_DROP_AT_DEPTH)
            .coerceIn(0.0, 1.0)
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

    override fun rebaseline(frame: PoseFrame) = fusion.calibrateBaseline(frame)

    override fun reset() {
        sideLock.reset()
        fusion.reset()
        last = null
    }

    override fun read(frame: PoseFrame): SignalReading {
        val reading = fusion.read(frame)
        last = reading
        // Disagreement no longer discards the frame: the fusion already holds
        // the depth to what the weaker signal corroborates. Hint only.
        return SignalReading(
            depth = reading.normalisedDepth,
            confidence = reading.confidence,
            hint = if (reading.disagree) Hint.SIGNALS_DISAGREE else null,
        )
    }
}
