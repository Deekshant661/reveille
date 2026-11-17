package dev.reveille.mission

import kotlin.math.abs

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
        // Whichever side the camera sees better; it was always the left.
        val left = frame.minConfidence(
            listOf(Lm.LEFT_SHOULDER, Lm.LEFT_HIP, Lm.LEFT_KNEE),
        ) >= frame.minConfidence(
            listOf(Lm.RIGHT_SHOULDER, Lm.RIGHT_HIP, Lm.RIGHT_KNEE),
        )
        val shoulder = frame[if (left) Lm.LEFT_SHOULDER else Lm.RIGHT_SHOULDER]
        val hip = frame[if (left) Lm.LEFT_HIP else Lm.RIGHT_HIP]
        val knee = frame[if (left) Lm.LEFT_KNEE else Lm.RIGHT_KNEE]
        val torso = angleAt(shoulder, hip, knee) ?: return FormVerdict()

        // Only judged side-on: from the front the thigh points at the lens
        // and the hip angle is noise.
        val shoulderGap =
            abs(frame[Lm.LEFT_SHOULDER].x - frame[Lm.RIGHT_SHOULDER].x)
        if (shoulderGap >=
            ExerciseProfile.SQUAT_SIDE_ON_SHOULDER_RATIO * distance(shoulder, hip)
        ) {
            return FormVerdict(null, torso)
        }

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

        // Feet are the first thing to leave a propped phone's frame. Judging
        // a jack on ankles nobody can see invented half-rep faults all set.
        if (!frame[Lm.LEFT_ANKLE].isReliable || !frame[Lm.RIGHT_ANKLE].isReliable) {
            return if (armsUp) FormVerdict() else FormVerdict(Hint.ARMS_NOT_UP)
        }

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
