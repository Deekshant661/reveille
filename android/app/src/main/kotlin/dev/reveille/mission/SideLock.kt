package dev.reveille.mission

import kotlin.math.abs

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
