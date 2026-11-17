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
    ExerciseType.jumpingJack => _jackHalfRep(profile, frame),
    ExerciseType.pushup ||
    ExerciseType.kneePushup ||
    ExerciseType.inclinePushup => _pushupBodyLine(
      profile,
      frame,
      lockedSide ?? BodySide.left,
    ),
    // Only a face is in shot; there is no body line to judge.
    ExerciseType.floorPushup => FormVerdict.ok,
  };

  /// Squats: the shoulder–hip–knee angle.
  ///
  /// Catches the classic fault of folding forward at the hip rather than
  /// sitting down. A deep squat legitimately leans, so the tolerance is
  /// generous — this is meant to catch a good-morning, not to police posture.
  static FormVerdict _squatTorso(ExerciseProfile profile, PoseFrame frame) {
    // Read from whichever side the camera sees better. It was always the
    // left, which from the athlete's right is the side hidden behind them.
    double conf(int a, int b, int c) => frame.minConfidence(<int>[a, b, c]);
    final left =
        conf(Lm.leftShoulder, Lm.leftHip, Lm.leftKnee) >=
        conf(Lm.rightShoulder, Lm.rightHip, Lm.rightKnee);
    final torso = angleAt(
      frame[left ? Lm.leftShoulder : Lm.rightShoulder],
      frame[left ? Lm.leftHip : Lm.rightHip],
      frame[left ? Lm.leftKnee : Lm.rightKnee],
    );
    if (torso == null) return FormVerdict.unknown;

    final shoulderGap = (frame[Lm.leftShoulder].x - frame[Lm.rightShoulder].x)
        .abs();
    final torsoLength = distance(
      frame[left ? Lm.leftShoulder : Lm.rightShoulder],
      frame[left ? Lm.leftHip : Lm.rightHip],
    );
    if (shoulderGap >= squatSideOnShoulderRatio * torsoLength) {
      return FormVerdict(measured: torso);
    }

    final floor = _uprightTorso - profile.formJointTolerance;
    return torso < floor
        ? FormVerdict(hint: Hint.backNotStraight, measured: torso)
        : FormVerdict(measured: torso);
  }

  /// Jumping jacks: did the *other half* of the movement happen.
  ///
  /// The subtlety is that shoulder abduction is already the **primary**
  /// counting signal, so re-checking "are the arms up" as a form rule would
  /// duplicate it — and would fire on every frame at rest, where arms-down is
  /// the correct position rather than a fault. Telling someone standing ready
  /// to put their arms up is nonsense.
  ///
  /// What is genuinely worth catching is a *half* jack, where one half of the
  /// body moves and the other does not:
  ///
  /// - arms overhead, feet still together → `feet_not_apart`
  /// - feet apart, arms still down       → `arms_not_up`
  /// - neither                            → at rest, say nothing
  /// - both                               → a real jack
  ///
  /// The arms-only case matters most: it passes the primary gate, so without
  /// this check it would count as a rep.
  static FormVerdict _jackHalfRep(ExerciseProfile profile, PoseFrame frame) {
    final nose = frame[Lm.nose];

    // y grows downward, so a wrist above the head has the smaller y.
    final armsUp =
        frame[Lm.leftWrist].y < nose.y && frame[Lm.rightWrist].y < nose.y;

    // Feet are the first thing to leave a propped phone's frame. Judging a
    // jack on ankles nobody can see invented half-rep faults all set long.
    if (!frame[Lm.leftAnkle].isReliable || !frame[Lm.rightAnkle].isReliable) {
      return armsUp ? FormVerdict.ok : const FormVerdict(hint: Hint.armsNotUp);
    }

    final ankleGap = (frame[Lm.leftAnkle].x - frame[Lm.rightAnkle].x).abs();
    final shoulderGap = (frame[Lm.leftShoulder].x - frame[Lm.rightShoulder].x)
        .abs();

    // Normalised against shoulder width so it does not depend on how far from
    // the camera the athlete stands.
    final feetApart =
        shoulderGap > 1e-4 && ankleGap / shoulderGap >= jackAnkleSpreadRatio;

    if (armsUp && !feetApart) {
      return FormVerdict(hint: Hint.feetNotApart, measured: ankleGap);
    }
    if (feetApart && !armsUp) {
      return FormVerdict(
        hint: Hint.armsNotUp,
        measured: nose.y - frame[Lm.leftWrist].y,
      );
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
}
