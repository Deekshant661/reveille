import 'joint_angle.dart';

enum ExerciseType {
  squat,
  jumpingJack,
  pushup,
  kneePushup,
  inclinePushup;

  bool get isPushup =>
      this == ExerciseType.pushup ||
      this == ExerciseType.kneePushup ||
      this == ExerciseType.inclinePushup;

  String get wireName => name;

  static ExerciseType fromWire(String s) =>
      ExerciseType.values.firstWhere((e) => e.name == s);
}

/// Three landmarks whose interior angle at [b] is a counting signal.
class JointTriple {
  const JointTriple(this.a, this.b, this.c);

  final int a;
  final int b;
  final int c;
}

/// Which body side the primary joint chain is read from.
enum BodySide { left, right }

/// Thresholds and gates for one exercise.
///
/// IMPORTANT: every numeric threshold in the constants block below is a STATED
/// GUESS awaiting Phase 5 tuning against a real corpus. They are grouped in one
/// place deliberately so that tuning is a single-file edit and the test suite
/// immediately reports collateral damage to other exercises.
class ExerciseProfile {
  const ExerciseProfile({
    required this.type,
    required this.downThreshold,
    required this.upThreshold,
    required this.minRepMs,
    required this.maxRepMs,
    required this.confidenceFloor,
    required this.requiredLandmarks,
    required this.formJointTolerance,
    this.primaryJoints = const <JointTriple>[],
    this.requiresSideLock = false,
    this.usesSignalFusion = false,
    this.elbowWeight = 0.0,
    this.displacementWeight = 0.0,
  });

  final ExerciseType type;

  /// Primary joint angle below which we consider the athlete "down".
  final double downThreshold;

  /// Primary joint angle above which we consider them "up" again. Must be
  /// meaningfully higher than [downThreshold] — the gap is the hysteresis band
  /// that stops landmark jitter at a single threshold double-counting a rep.
  final double upThreshold;

  final int minRepMs;
  final int maxRepMs;
  final double confidenceFloor;
  final Set<int> requiredLandmarks;

  /// Permitted deviation, in degrees, of the secondary form joint before the
  /// rep is rejected with a form hint.
  final double formJointTolerance;

  /// The joint triples the primary counting angle is read from, averaged.
  ///
  /// Data rather than a `switch` in the signal provider: adding an exercise
  /// should be a profile entry and nothing else. Empty for the pushup
  /// variants, which fuse two signals instead — see [usesSignalFusion].
  final List<JointTriple> primaryJoints;

  final bool requiresSideLock;
  final bool usesSignalFusion;
  final double elbowWeight;
  final double displacementWeight;

  double get hysteresisGap => upThreshold - downThreshold;

  bool get isConsistent =>
      hysteresisGap > 0 &&
      minRepMs < maxRepMs &&
      downThreshold >= 0 &&
      upThreshold <= 180 &&
      requiredLandmarks.isNotEmpty &&
      (usesSignalFusion == primaryJoints.isEmpty) &&
      (!usesSignalFusion ||
          (elbowWeight + displacementWeight - 1.0).abs() < 1e-9);

  static ExerciseProfile of(ExerciseType type) => _profiles[type]!;

  /// The same profile with a different range of motion.
  ///
  /// Only the two thresholds move. Personal calibration (P2-20) is about one
  /// person's range, not about how well their phone can see them, so the
  /// confidence floor, the required landmarks and the timing gates are
  /// deliberately not parameters here — widening this method is how a
  /// per-user setting would quietly become a way to disable the form checks.
  ExerciseProfile copyWithThresholds({
    required double downThreshold,
    required double upThreshold,
  }) => ExerciseProfile(
    type: type,
    downThreshold: downThreshold,
    upThreshold: upThreshold,
    minRepMs: minRepMs,
    maxRepMs: maxRepMs,
    confidenceFloor: confidenceFloor,
    requiredLandmarks: requiredLandmarks,
    formJointTolerance: formJointTolerance,
    primaryJoints: primaryJoints,
    requiresSideLock: requiresSideLock,
    usesSignalFusion: usesSignalFusion,
    elbowWeight: elbowWeight,
    displacementWeight: displacementWeight,
  );
}

// ---------------------------------------------------------------------------
// TUNING CONSTANTS — all stated guesses. Phase 5 task P5-2 and P5-3 replace
// these with measured values. Do not scatter magic numbers elsewhere.
// ---------------------------------------------------------------------------

const _squatDown = 100.0; // knee angle at bottom of a parallel squat
const _squatUp = 160.0; // knee angle standing, allowing soft lock
const _pushupDown = 100.0; // elbow angle at bottom
const _pushupUp = 155.0; // elbow angle at top
const _jackDown = 30.0; // shoulder abduction, arms at sides
const _jackUp = 140.0; // shoulder abduction, arms overhead

/// A full pushup moves the shoulder roughly 0.35-0.6 torso lengths. This is the
/// figure the normalised displacement signal is divided by to reach a 0..1
/// depth, and it is one of the two numbers P5-3 is most likely to move.
/// Below this confidence, we assume nobody is in front of the camera at all
/// rather than that a tracked person drifted out of frame. It decides between
/// the `no_person` and `out_of_frame` hints, and telling someone to "step into
/// frame" when they are not there is worse than saying nothing useful.
const noPersonConfidenceCeiling = 0.05;

/// How far into a rep the athlete must get before an aborted descent is worth
/// commenting on. Below this they are simply standing still, and telling
/// someone to "go lower" when they have not started moving is noise.
const partialDescentHintFloor = 0.35;

/// Ankles must be at least this multiple of shoulder width apart before a
/// jumping jack counts as open. Normalised so it does not depend on how far
/// from the camera the athlete stands.
const jackAnkleSpreadRatio = 1.3;

/// How long a stable, fully-detected position must hold before counting
/// starts. Milliseconds, not frames — the seeded version counted 45 frames and
/// assumed 30fps, which becomes a three-second hold at the 15fps the product
/// spec actually budgets for on Redmi-class hardware.
const calibrationHoldMs = 1500;

/// Below this confidence the room is too dark to trust the detector at all,
/// as distinct from a person simply being out of shot. Different fix, so a
/// different hint.
const lowLightConfidenceCeiling = 0.25;

/// A body filling more than this fraction of frame height, with landmarks
/// dropping out, is too close rather than out of position.
const tooCloseBodyHeightFraction = 0.98;

/// Beyond this many degrees off horizontal, a shoulder-hip line is not a prone
/// body — they are still standing, or the phone is on its side.
const proneTiltCeilingDegrees = 40.0;

/// A prone body viewed from a sensible height fills at least this much frame.
/// Below it the phone is flat on the floor and the body is foreshortened, the
/// placement docs/06_PUSHUP_STRATEGY.md identifies as the main accuracy lever.
const proneMinHeightFraction = 0.12;

/// Shoulder-to-hip distance as a multiple of shoulder width, below which the
/// camera is looking down the body's own axis.
///
/// This is the head-on / foot-on view, the placement docs/06_PUSHUP_STRATEGY.md
/// blames for ~61% detection against ~86% at a diagonal — the near limbs
/// occlude the far ones completely and the side lock becomes a coin toss. The
/// fix is to move the phone to the side, a different instruction from propping
/// it higher, so it gets its own hint.
///
/// A ratio rather than a raw frame fraction, because the two quantities scale
/// together with distance: how far the phone sits from the athlete cancels out,
/// exactly as it does for the displacement signal. Seen from the side the torso
/// is long and the shoulders nearly coincide; seen head-on the torso projects
/// to almost nothing while the shoulders are at their widest.
const proneMinTorsoToShoulderRatio = 0.8;

/// P2-20 personal calibration.
///
/// Robust extremes rather than the outright minimum and maximum: one bad frame
/// at the moment of deepest flexion — a mis-detected wrist, a hand crossing the
/// elbow — would otherwise set a user's threshold permanently.
const calibrationPercentile = 0.1;

/// Narrowest derived range, as a multiple of the profile's own. Below it the
/// samples were noise rather than motion, and storing them would leave the user
/// with an exercise they can never complete — the failure that matters, because
/// the alarm is ringing while they try.
const calibrationMinRangeMultiple = 0.4;

/// Widest derived range, same reasoning in the other direction.
const calibrationMaxRangeMultiple = 2.0;

/// A rep must move the joint at least this far for the recording to be a
/// recording of anything.
const calibrationMinRangeDegrees = 25.0;

/// How far inside the observed extremes the derived thresholds sit. Without it
/// the user must match their single best rep exactly, every rep, forever.
const calibrationMarginDegrees = 5.0;

const pushupFullDisplacementTorsoFraction = 0.45;

/// How far the elbow-flexion and shoulder-displacement depths may diverge
/// before the frame is treated as `signals_disagree` and refused.
///
/// The other number P5-3 is most likely to move. Raising it counts more reps
/// and admits more false positives; lowering it is stricter and misses more.
/// A false positive is worse — it sends the user back to bed having done
/// nothing — so err low.
const pushupSignalDisagreementLimit = 0.45;

const _squatLandmarks = <int>{
  Lm.leftHip,
  Lm.rightHip,
  Lm.leftKnee,
  Lm.rightKnee,
  Lm.leftAnkle,
  Lm.rightAnkle,
  Lm.leftShoulder,
  Lm.rightShoulder,
};

const _jackLandmarks = <int>{
  Lm.leftShoulder,
  Lm.rightShoulder,
  Lm.leftElbow,
  Lm.rightElbow,
  Lm.leftWrist,
  Lm.rightWrist,
  Lm.leftHip,
  Lm.rightHip,
  Lm.leftAnkle,
  Lm.rightAnkle,
};

const _pushupLandmarks = <int>{
  Lm.leftShoulder,
  Lm.rightShoulder,
  Lm.leftElbow,
  Lm.rightElbow,
  Lm.leftWrist,
  Lm.rightWrist,
  Lm.leftHip,
  Lm.rightHip,
  Lm.leftKnee,
  Lm.rightKnee,
  Lm.leftAnkle,
  Lm.rightAnkle,
};

/// Knee pushups do not require ankles in frame — the feet are often out of
/// shot and demanding them would block a legitimate variant.
const _kneePushupLandmarks = <int>{
  Lm.leftShoulder,
  Lm.rightShoulder,
  Lm.leftElbow,
  Lm.rightElbow,
  Lm.leftWrist,
  Lm.rightWrist,
  Lm.leftHip,
  Lm.rightHip,
  Lm.leftKnee,
  Lm.rightKnee,
};

final Map<ExerciseType, ExerciseProfile> _profiles = {
  ExerciseType.squat: const ExerciseProfile(
    type: ExerciseType.squat,
    downThreshold: _squatDown,
    upThreshold: _squatUp,
    minRepMs: 700,
    maxRepMs: 8000,
    confidenceFloor: 0.5,
    requiredLandmarks: _squatLandmarks,
    formJointTolerance: 35,
    primaryJoints: <JointTriple>[
      JointTriple(Lm.leftHip, Lm.leftKnee, Lm.leftAnkle),
      JointTriple(Lm.rightHip, Lm.rightKnee, Lm.rightAnkle),
    ],
  ),
  ExerciseType.jumpingJack: const ExerciseProfile(
    type: ExerciseType.jumpingJack,
    downThreshold: _jackDown,
    upThreshold: _jackUp,
    minRepMs: 400,
    maxRepMs: 5000,
    confidenceFloor: 0.5,
    requiredLandmarks: _jackLandmarks,
    formJointTolerance: 45,
    primaryJoints: <JointTriple>[
      JointTriple(Lm.leftHip, Lm.leftShoulder, Lm.leftWrist),
      JointTriple(Lm.rightHip, Lm.rightShoulder, Lm.rightWrist),
    ],
  ),
  ExerciseType.pushup: const ExerciseProfile(
    type: ExerciseType.pushup,
    downThreshold: _pushupDown,
    upThreshold: _pushupUp,
    minRepMs: 800,
    maxRepMs: 10000,
    confidenceFloor:
        0.4, // lower: prone bodies detect worse, fusion compensates
    requiredLandmarks: _pushupLandmarks,
    formJointTolerance: 25, // body line, tight — this is the sag/pike gate
    requiresSideLock: true,
    usesSignalFusion: true,
    elbowWeight: 0.5,
    displacementWeight: 0.5,
  ),
  ExerciseType.kneePushup: const ExerciseProfile(
    type: ExerciseType.kneePushup,
    downThreshold: _pushupDown,
    upThreshold: _pushupUp,
    minRepMs: 800,
    maxRepMs: 10000,
    confidenceFloor: 0.4,
    requiredLandmarks: _kneePushupLandmarks,
    formJointTolerance: 30,
    requiresSideLock: true,
    usesSignalFusion: true,
    elbowWeight: 0.5,
    displacementWeight: 0.5,
  ),
  ExerciseType.inclinePushup: const ExerciseProfile(
    type: ExerciseType.inclinePushup,
    downThreshold: 105.0,
    upThreshold: _pushupUp,
    minRepMs: 700,
    maxRepMs: 10000,
    confidenceFloor: 0.4,
    requiredLandmarks: _pushupLandmarks,
    formJointTolerance: 35, // relaxed: torso is angled by design
    requiresSideLock: true,
    usesSignalFusion: true,
    elbowWeight: 0.6,
    displacementWeight: 0.4,
  ),
};
