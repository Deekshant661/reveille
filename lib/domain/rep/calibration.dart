import 'exercise_profile.dart';
import 'joint_angle.dart';
import 'rep_state_machine.dart' show Hint;
import 'tracking_gate.dart';

/// What calibration currently thinks of the frame.
class CalibrationStatus {
  const CalibrationStatus({
    required this.ready,
    required this.holdProgress,
    this.hint,
  });

  /// The stable hold completed; counting may begin.
  final bool ready;

  /// 0..1 towards the required hold. Drives the silhouette filling, so the
  /// user gets continuous feedback rather than a binary pass/fail — you cannot
  /// tap a screen from a plank, and holding position *is* the confirmation.
  final double holdProgress;

  /// Why we are not ready yet. Null once [ready].
  final String? hint;

  static const CalibrationStatus start = CalibrationStatus(
    ready: false,
    holdProgress: 0,
  );
}

/// Decides whether the athlete is framed well enough to start counting.
///
/// Separate from [RepStateMachine] because the two answer different questions:
/// the machine asks "did a rep happen", this asks "can we see enough to tell".
/// Keeping them apart is what lets the guidance be tuned in Phase 5 without
/// touching the counter.
///
/// **The hold is measured in milliseconds, not frames.** The seeded version
/// counted 45 frames and commented "~1.5s at 30fps"; on the Redmi-class
/// hardware the product spec actually budgets for, the accurate pose model
/// runs nearer 15 FPS and that same constant becomes a three-second hold. A
/// user standing still for three seconds at 5am concludes the app is broken.
/// Frame timestamps are already carried for exactly this reason.
class CalibrationEvaluator {
  CalibrationEvaluator(this.profile);

  final ExerciseProfile profile;

  int? _stableSinceMs;

  /// The stable hold, from the single tuning block.
  static const int requiredHoldMs = calibrationHoldMs;

  static const double lowLightCeiling = lowLightConfidenceCeiling;

  static const double maxBodyHeightFraction = tooCloseBodyHeightFraction;

  void reset() => _stableSinceMs = null;

  CalibrationStatus evaluate(PoseFrame frame) {
    final hint = _fault(frame);

    if (hint != null) {
      // Any fault restarts the hold. A user who drifts out of frame halfway
      // through and back has not held a stable position.
      _stableSinceMs = null;
      return CalibrationStatus(ready: false, holdProgress: 0, hint: hint);
    }

    _stableSinceMs ??= frame.timestampMs;
    final held = frame.timestampMs - _stableSinceMs!;

    if (held >= requiredHoldMs) {
      return const CalibrationStatus(ready: true, holdProgress: 1);
    }

    return CalibrationStatus(
      ready: false,
      holdProgress: (held / requiredHoldMs).clamp(0.0, 1.0),
      hint: Hint.getIntoPosition,
    );
  }

  /// The most useful single thing to say about this frame, or null if it is
  /// good enough to count from.
  ///
  /// Ordered by what the user should fix first: no point telling someone to
  /// step back if the room is dark enough that we cannot see them at all.
  String? _fault(PoseFrame frame) {
    final lowest = TrackingGate.confidence(profile, frame);
    if (lowest <= noPersonConfidenceCeiling) return Hint.noPerson;

    // Judged on the AVERAGE, not the minimum. A dark room drags every landmark
    // down together; a single occluded ankle drags one. Using the minimum told
    // a well-lit user with their feet out of shot to turn a light on, which is
    // both wrong and unactionable.
    if (_meanConfidence(frame) < lowLightCeiling) return Hint.lowLight;

    return profile.type.isPushup ? _pushupFault(frame) : _uprightFault(frame);
  }

  double _meanConfidence(PoseFrame frame) {
    var total = 0.0;
    var count = 0;
    for (final index in TrackingGate.landmarks(profile, frame)) {
      total += frame[index].confidence;
      count++;
    }
    return total / count;
  }

  /// Squats and jumping jacks: an upright body, whole.
  ///
  /// The readiness gate is **required-landmark confidence**, which is exactly
  /// what "the full body is in frame" means for this exercise — the profile
  /// already names the landmarks counting depends on. The geometric checks
  /// below only refine *which* hint to show once something is already wrong;
  /// they do not gate on their own.
  ///
  /// Making body-height gate as well was tried and rejected: it is a proxy for
  /// distance rather than a fact about whether we can see the joints, and a
  /// user standing slightly closer than expected would be refused a start with
  /// every landmark tracked perfectly. Refusing to begin when we *can* see
  /// them is the one failure this screen must not have — the alarm is ringing.
  String? _uprightFault(PoseFrame frame) {
    final missing = _lowConfidenceLandmarks(frame);
    if (missing.isEmpty) return null;

    // Feet specifically, because "step back" is the fix and it is by far the
    // most common framing error for a phone propped on the floor.
    final feetMissing =
        missing.contains(Lm.leftAnkle) || missing.contains(Lm.rightAnkle);
    if (feetMissing) return Hint.feetNotInFrame;

    // A body filling almost the whole frame with joints dropping out is too
    // close, which is a different fix from "step into frame".
    final height = _bodyHeightFraction(frame);
    if (height != null && height > maxBodyHeightFraction) {
      return Hint.feetNotInFrame;
    }

    return Hint.outOfFrame;
  }

  /// Pushups: a prone body, at the enforced placement.
  ///
  /// docs/06_PUSHUP_STRATEGY.md is emphatic that placement is the single
  /// biggest lever on accuracy — roughly 61% at arbitrary placement against
  /// 86% at a diagonal view around 90cm — so calibration refuses to start
  /// until the phone is somewhere usable rather than hoping.
  String? _pushupFault(PoseFrame frame) {
    final missing = _lowConfidenceLandmarks(frame);
    if (missing.isNotEmpty) {
      final anklesRequired =
          profile.requiredLandmarks.contains(Lm.leftAnkle) ||
          profile.requiredLandmarks.contains(Lm.rightAnkle);
      final feetMissing =
          anklesRequired &&
          (missing.contains(Lm.leftAnkle) || missing.contains(Lm.rightAnkle));
      return feetMissing ? Hint.feetNotInFrame : Hint.outOfFrame;
    }

    // Checked **before** the tilt gate, and the order is load-bearing. Seen
    // head-on the torso projects to almost nothing, so the shoulder-hip line
    // reads as near-vertical and the tilt gate would call it "get into
    // position" — telling someone already in a plank to get into a plank.
    // Standing bodies have a long torso and pass this check untouched, so they
    // still reach the tilt gate and still get the right hint.
    final foreshortening = _torsoToShoulderRatio(frame);
    if (foreshortening != null && foreshortening < proneMinTorsoRatio) {
      return Hint.phoneWrongAngle;
    }

    final tilt = _shoulderHipTiltDegrees(frame);
    if (tilt == null) return Hint.outOfFrame;

    // A prone body's shoulder-to-hip vector runs roughly horizontal. A steep
    // one means either they are still standing up or the phone is on its side.
    if (tilt > profile.tiltCeilingDegrees) return Hint.getIntoPosition;

    // Seen from too low, the body foreshortens and the near limbs occlude the
    // far ones badly. A phone flat on the floor is the classic case.
    final height = _bodyHeightFraction(frame);
    if (height != null && height < proneMinHeight) {
      return Hint.phoneTooLow;
    }

    return null;
  }

  static const double proneTiltCeiling = proneTiltCeilingDegrees;

  static const double proneMinHeight = proneMinHeightFraction;

  static const double proneMinTorsoRatio = proneMinTorsoToShoulderRatio;

  List<int> _lowConfidenceLandmarks(PoseFrame frame) => <int>[
    for (final index in TrackingGate.landmarks(profile, frame))
      if (frame[index].confidence < profile.confidenceFloor) index,
  ];

  /// Vertical extent of the tracked body, as a fraction of frame height.
  double? _bodyHeightFraction(PoseFrame frame) {
    var top = 1.0;
    var bottom = 0.0;
    var seen = 0;

    for (final index in profile.requiredLandmarks) {
      final lm = frame[index];
      if (lm.confidence < profile.confidenceFloor) continue;
      if (lm.y < top) top = lm.y;
      if (lm.y > bottom) bottom = lm.y;
      seen++;
    }

    if (seen < 2) return null;
    return bottom - top;
  }

  /// Shoulder-to-hip distance as a multiple of shoulder width.
  ///
  /// Scale-invariant by construction: both terms grow and shrink together as
  /// the phone moves, so the ratio measures viewing angle and nothing else.
  double? _torsoToShoulderRatio(PoseFrame frame) {
    final shoulderWidth = distance(
      frame[Lm.leftShoulder],
      frame[Lm.rightShoulder],
    );
    if (shoulderWidth < 1e-4) return null;

    final torso = distance(
      midpoint(frame[Lm.leftShoulder], frame[Lm.rightShoulder]),
      midpoint(frame[Lm.leftHip], frame[Lm.rightHip]),
    );
    return torso / shoulderWidth;
  }

  /// Angle of the shoulder–hip line away from horizontal, in degrees.
  double? _shoulderHipTiltDegrees(PoseFrame frame) {
    final shoulder = midpoint(frame[Lm.leftShoulder], frame[Lm.rightShoulder]);
    final hip = midpoint(frame[Lm.leftHip], frame[Lm.rightHip]);

    final horizontal = Landmark(x: hip.x + 1, y: hip.y, confidence: 1);

    final angle = angleAt(shoulder, hip, horizontal);
    if (angle == null) return null;

    // Fold to 0..90: we care how far from horizontal, not which way.
    return angle > 90 ? 180 - angle : angle;
  }
}
