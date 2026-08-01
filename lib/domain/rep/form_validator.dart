import 'exercise_profile.dart';
import 'joint_angle.dart';
import 'rep_state_machine.dart' show Hint;

/// The outcome of checking one frame's secondary joints.
class FormVerdict {
  const FormVerdict({this.hint, this.measured});

  /// Null when the form is acceptable.
  final String? hint;

  /// The angle that was checked, for the tuning HUD in P2-13. Null when the
  /// landmarks needed were not usable.
  final double? measured;

  bool get isOk => hint == null;

  static const FormVerdict ok = FormVerdict();

  /// The joints could not be read at all. Distinct from [ok]: we are not
  /// saying the form is fine, only that we cannot tell.
  static const FormVerdict unknown = FormVerdict();
}

/// Checks the secondary joints that decide whether a rep is *well formed*,
/// separately from whether it happened at all.
///
/// Split out of the state machine because the two are tuned on different
/// schedules and by different evidence. Depth thresholds move when the counter
/// misses reps; form tolerances move when it rejects reps a human coach would
/// accept. Keeping them in one function meant a Phase 5 change to either risked
/// the other.
///
/// Every check returns a hint key, never prose — the UI maps it through
/// `l10n/strings.dart`, so the Kotlin and Swift ports never carry copy.
abstract final class FormValidator {
  /// Checks [frame] against [profile]'s secondary joint rule.
  static FormVerdict check(
    ExerciseProfile profile,
    PoseFrame frame, {
    BodySide? lockedSide,
  }) => switch (profile.type) {
    ExerciseType.squat => _squatTorso(profile, frame),
    ExerciseType.jumpingJack => _jackArms(profile, frame),
    ExerciseType.pushup ||
    ExerciseType.kneePushup ||
    ExerciseType.inclinePushup => _pushupBodyLine(
      profile,
      frame,
      lockedSide ?? BodySide.left,
    ),
  };

  /// Squats: the shoulder–hip–knee angle.
  ///
  /// Catches the classic fault of folding forward at the hip rather than
  /// sitting down. A deep squat legitimately leans, so the tolerance is
  /// generous — this is meant to catch a good-morning, not to police posture.
  static FormVerdict _squatTorso(ExerciseProfile profile, PoseFrame frame) {
    final torso = angleAt(
      frame[Lm.leftShoulder],
      frame[Lm.leftHip],
      frame[Lm.leftKnee],
    );
    if (torso == null) return FormVerdict.unknown;

    final floor = _uprightTorso - profile.formJointTolerance;
    return torso < floor
        ? FormVerdict(hint: Hint.backNotStraight, measured: torso)
        : FormVerdict(measured: torso);
  }

  /// Jumping jacks: are the arms actually going overhead, and the feet apart.
  ///
  /// Two checks rather than one because the two halves fail independently —
  /// people tire out of the arms long before the legs.
  static FormVerdict _jackArms(ExerciseProfile profile, PoseFrame frame) {
    final leftWrist = frame[Lm.leftWrist];
    final rightWrist = frame[Lm.rightWrist];
    final nose = frame[Lm.nose];

    // y grows downward, so "above the head" means a smaller y than the nose.
    final armsUp = leftWrist.y < nose.y && rightWrist.y < nose.y;

    final ankleGap = (frame[Lm.leftAnkle].x - frame[Lm.rightAnkle].x).abs();
    final shoulderGap = (frame[Lm.leftShoulder].x - frame[Lm.rightShoulder].x)
        .abs();

    // Normalised against shoulder width so it is invariant to how far away the
    // athlete stands.
    final feetApart = shoulderGap > 1e-4
        ? ankleGap / shoulderGap >= _jackAnkleSpreadRatio
        : false;

    if (!armsUp) {
      return FormVerdict(hint: Hint.armsNotUp, measured: nose.y - leftWrist.y);
    }
    if (!feetApart) {
      return FormVerdict(hint: Hint.feetNotApart, measured: ankleGap);
    }
    return FormVerdict(measured: ankleGap);
  }

  /// Pushups: the shoulder–hip–knee body line, on the locked side only.
  ///
  /// This is the *form* signal and never the counting signal — see
  /// docs/06_PUSHUP_STRATEGY.md. It catches the two universal pushup failures,
  /// sagging hips and piking upward, which are opposite errors and must be
  /// reported as such: telling someone with sagging hips to lower them would
  /// make it worse.
  static FormVerdict _pushupBodyLine(
    ExerciseProfile profile,
    PoseFrame frame,
    BodySide side,
  ) {
    final shoulder =
        frame[side == BodySide.left ? Lm.leftShoulder : Lm.rightShoulder];
    final hip = frame[side == BodySide.left ? Lm.leftHip : Lm.rightHip];
    final knee = frame[side == BodySide.left ? Lm.leftKnee : Lm.rightKnee];

    final line = angleAt(shoulder, hip, knee);
    if (line == null) return FormVerdict.unknown;

    // A straight body reads near 180° at shoulder–hip–knee.
    final deviation = _straightBodyLine - line;

    if (deviation > profile.formJointTolerance) {
      return FormVerdict(hint: Hint.hipsSagging, measured: line);
    }
    if (deviation < -profile.formJointTolerance) {
      return FormVerdict(hint: Hint.hipsPiking, measured: line);
    }
    return FormVerdict(measured: line);
  }

  /// A torso in line with the thigh reads 90° at the hip when upright.
  static const double _uprightTorso = 90;

  /// A straight shoulder–hip–knee line.
  static const double _straightBodyLine = 180;

  /// Ankles must be at least this multiple of shoulder width apart to count as
  /// a jumping jack's open position.
  static const double _jackAnkleSpreadRatio = jackAnkleSpreadRatio;
}
