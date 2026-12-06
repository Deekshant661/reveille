import 'exercise_profile.dart';
import 'joint_angle.dart';

/// Whether a raw frame describes something a body can actually do.
///
/// ML Kit reports landmark confidence as "is this point inside the frame",
/// not "is this point right", so a scrambled limb arrives at confidence 1.00
/// and walks straight through the tracking gate. One recorded set has a left
/// elbow at 168, 7, 8 and 142 degrees across 0.4 seconds while the right read
/// 133: no arm does that. Averaged, the two give about 70 degrees — exactly
/// the bottom of a real pushup — and a person who only turned to look behind
/// them was credited with a rep.
///
/// Runs on the **raw** frame, before smoothing. Checked after smoothing it
/// does nothing useful: the filter turns 168, 7, 8, 142 into a gentle dip,
/// which makes a glitch look *more* like a rep, not less.
abstract final class JointPlausibility {
  /// False when the frame should be treated as the pose model losing sight of
  /// the athlete. Profiles that do not opt in always pass.
  static bool ok(ExerciseProfile profile, PoseFrame frame) {
    if (!profile.checksJointPlausibility) return true;

    final angles = <double>[];
    for (final t in profile.primaryJoints) {
      final a = angleAt(frame[t.a], frame[t.b], frame[t.c]);
      if (a == null) continue;
      if (a < jointAnatomicalFloorDegrees) return false;
      angles.add(a);
    }

    if (angles.length < 2) return true;
    var lo = angles.first;
    var hi = angles.first;
    for (final a in angles) {
      if (a < lo) lo = a;
      if (a > hi) hi = a;
    }
    return hi - lo <= bilateralDisagreementDegrees;
  }
}
