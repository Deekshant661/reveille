package dev.reveille.mission

/**
 * Whether a raw frame describes something a body can actually do.
 * Port of `lib/domain/rep/joint_plausibility.dart`.
 *
 * ML Kit's confidence is "is this point inside the frame", not "is this point
 * right", so a scrambled limb arrives at 1.00 and walks through the tracking
 * gate. One recorded set has an elbow at 168, 7, 8 and 142 degrees in 0.4s
 * while the other arm read 133; averaged, that is the bottom of a real pushup,
 * and someone who only turned to look behind them was credited with a rep.
 *
 * Runs on the RAW frame. After smoothing it is useless: the filter turns
 * 168, 7, 8, 142 into a gentle dip, which looks more like a rep, not less.
 */
object JointPlausibility {
    fun ok(profile: ExerciseProfile, frame: PoseFrame): Boolean {
        if (!profile.checksJointPlausibility) return true
        val angles = ArrayList<Double>(2)
        for (t in profile.primaryJoints) {
            val a = angleAt(frame[t.a], frame[t.b], frame[t.c]) ?: continue
            if (a < ExerciseProfile.JOINT_ANATOMICAL_FLOOR_DEGREES) return false
            angles.add(a)
        }
        if (angles.size < 2) return true
        var lo = angles[0]
        var hi = angles[0]
        for (a in angles) {
            if (a < lo) lo = a
            if (a > hi) hi = a
        }
        return hi - lo <= ExerciseProfile.BILATERAL_DISAGREEMENT_DEGREES
    }
}
