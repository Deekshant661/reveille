package dev.reveille.mission

/**
 * Kotlin port of `lib/domain/rep/tracking_gate.dart`: which landmarks a frame
 * is judged on.
 *
 * Profiles with `gatesOnBetterSide` are judged on one side only — the locked
 * one once there is a lock, otherwise whichever is currently seen best — so a
 * far arm hidden behind the body cannot fail every frame.
 */
object TrackingGate {
    /** Left is odd and right even from the shoulders down; the head is both. */
    private fun onSide(index: Int, side: BodySide) =
        index < Lm.LEFT_SHOULDER || (index % 2 == 1) == (side == BodySide.LEFT)

    private fun side(profile: ExerciseProfile, side: BodySide): List<Int> =
        profile.requiredLandmarks.filter { onSide(it, side) }

    /** How well one side's required landmarks are seen: its weakest. */
    fun sideConfidence(
        profile: ExerciseProfile,
        frame: PoseFrame,
        side: BodySide,
    ): Double = frame.minConfidence(side(profile, side))

    fun landmarks(
        profile: ExerciseProfile,
        frame: PoseFrame,
        lockedSide: BodySide? = null,
    ): Collection<Int> {
        if (!profile.gatesOnBetterSide) return profile.requiredLandmarks
        if (lockedSide != null) return side(profile, lockedSide)
        val left = sideConfidence(profile, frame, BodySide.LEFT)
        val right = sideConfidence(profile, frame, BodySide.RIGHT)
        return side(profile, if (left >= right) BodySide.LEFT else BodySide.RIGHT)
    }

    fun confidence(
        profile: ExerciseProfile,
        frame: PoseFrame,
        lockedSide: BodySide? = null,
    ): Double = frame.minConfidence(landmarks(profile, frame, lockedSide))
}
