package dev.reveille.mission

import kotlin.math.abs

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
        val scale = torsoScale
        var top = topShoulderY
        if (top != null && scale != null) {
            // The baseline was one frame; if the athlete has since pressed
            // higher, drift towards it. (Too high is the stall rebaseline's.)
            if (sh.y < top) {
                top += ExerciseProfile.BASELINE_FOLLOW * (sh.y - top)
                topShoulderY = top
            }
            displacement = (sh.y - top) / scale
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
        var fused = if (totalWeight > 0) depth / totalWeight else 0.0

        var disagree = false
        if (depthFromElbow != null &&
            depthFromDisplacement != null &&
            elbowConf >= profile.confidenceFloor &&
            dispConf >= profile.confidenceFloor
        ) {
            // A real rep bends the elbow *and* lowers the shoulder; jitter
            // moves one at a time, so the weaker signal caps the fused depth.
            val weaker = if (depthFromElbow < depthFromDisplacement) {
                depthFromElbow
            } else {
                depthFromDisplacement
            }
            val cap = weaker + ExerciseProfile.PUSHUP_CORROBORATION_SLACK
            if (fused > cap) fused = cap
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
