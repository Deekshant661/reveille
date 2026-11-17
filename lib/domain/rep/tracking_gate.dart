import 'exercise_profile.dart';
import 'joint_angle.dart';

/// Which landmarks a frame is judged on.
///
/// The gate used to be "the weakest of every required landmark, both sides".
/// For a side-on pushup that made the hidden far arm — the one the side lock
/// exists to ignore — able to fail every frame. Profiles that set
/// `gatesOnBetterSide` are judged on one side only: the locked one once there
/// is a lock, otherwise whichever side is currently seen best.
abstract final class TrackingGate {
  /// Left landmarks are odd indices and right even, from the shoulders down.
  /// The head (below index 11) belongs to both sides.
  static bool _onSide(int index, BodySide side) =>
      index < Lm.leftShoulder || index.isOdd == (side == BodySide.left);

  static List<int> _side(ExerciseProfile profile, BodySide side) => <int>[
    for (final i in profile.requiredLandmarks)
      if (_onSide(i, side)) i,
  ];

  /// How well one side's required landmarks are seen: its weakest.
  static double sideConfidence(
    ExerciseProfile profile,
    PoseFrame frame,
    BodySide side,
  ) => frame.minConfidence(_side(profile, side));

  static Iterable<int> landmarks(
    ExerciseProfile profile,
    PoseFrame frame, {
    BodySide? lockedSide,
  }) {
    if (!profile.gatesOnBetterSide) return profile.requiredLandmarks;
    if (lockedSide != null) return _side(profile, lockedSide);
    final left = sideConfidence(profile, frame, BodySide.left);
    final right = sideConfidence(profile, frame, BodySide.right);
    return _side(profile, left >= right ? BodySide.left : BodySide.right);
  }

  static double confidence(
    ExerciseProfile profile,
    PoseFrame frame, {
    BodySide? lockedSide,
  }) => frame.minConfidence(landmarks(profile, frame, lockedSide: lockedSide));
}
