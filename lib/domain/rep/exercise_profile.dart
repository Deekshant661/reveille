import 'joint_angle.dart';

enum ExerciseType {
  squat,
  jumpingJack,
  pushup,
  kneePushup,
  inclinePushup,
  floorPushup;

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
    this.holdsDownThroughLoss = false,
    this.countsUpward = false,
    this.gatesOnBetterSide = false,
    this.usesHipDrop = false,
    this.partialRepHint = 'not_deep_enough',
    this.tiltCeilingDegrees = proneTiltCeilingDegrees,
    this.checksJointPlausibility = false,
    this.requiresPlantedHands = false,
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

  /// Keeps a descent alive when tracking drops out. Right only where losing
  /// sight of the athlete at the bottom is what a good rep looks like: a face
  /// a hand's width from the lens cannot be tracked.
  final bool holdsDownThroughLoss;

  /// The rep moves the primary angle *up*: rest is [downThreshold], the far
  /// end is [upThreshold]. Jumping jacks — arms at the sides is where the
  /// athlete stands waiting, so that has to be the rest position, or the
  /// first jack of every set is spent finding out which way is up.
  final bool countsUpward;

  /// Judge tracking on whichever side of the body the camera can see, not on
  /// both. From side-on the far arm and leg are hidden behind the near ones;
  /// requiring them is requiring something no camera position can provide.
  final bool gatesOnBetterSide;

  /// Also read depth from how far the hips have dropped towards the ankles.
  /// A knee angle is a 2D projection and all but vanishes when the camera
  /// faces the athlete; hip height survives any camera yaw.
  final bool usesHipDrop;

  /// What to tell someone whose rep turned back short of full depth.
  final String partialRepHint;

  /// Refuse raw frames whose primary joint angles no body can produce — see
  /// `JointPlausibility`. Pushups only. Not jumping jacks: their primary
  /// angle is shoulder abduction, which rests near 20 degrees with the arms
  /// down. Not squats: left and right knees legitimately differ much more
  /// than elbows do, and turning it on cost 4 points of squat detection on
  /// both recorded and public footage with no false reps to remove.
  final bool checksJointPlausibility;

  /// A rep only counts if the hands stayed planted — see `PlantedHands`.
  ///
  /// The flat-phone mode only. Its distance is measured in shoulder widths,
  /// which is a steady ruler from underneath and a useless one side-on, where
  /// the shoulders overlap in the picture: turned on for the side-on modes it
  /// took public pushup footage from 64.9% to 30.9%. Those modes do not need
  /// it — their second signal is the shoulder dropping, which hand-waving
  /// cannot fake.
  final bool requiresPlantedHands;

  /// How far from horizontal the shoulder-hip line may be at calibration.
  final double tiltCeilingDegrees;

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
    holdsDownThroughLoss: holdsDownThroughLoss,
    countsUpward: countsUpward,
    gatesOnBetterSide: gatesOnBetterSide,
    usesHipDrop: usesHipDrop,
    partialRepHint: partialRepHint,
    tiltCeilingDegrees: tiltCeilingDegrees,
    checksJointPlausibility: checksJointPlausibility,
    requiresPlantedHands: requiresPlantedHands,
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

/// Elbow angle at the bottom of a pushup counted with the phone flat on the
/// floor. Shallower than the side-on figure because the camera is underneath
/// the athlete and the forearm is foreshortened: two recorded sets of 22 and
/// 23 reps bottom out around 129 and 99 degrees respectively, and 125 is the
/// tightest value that counts every real rep in both.
const _floorPushupDown = 125.0;
const _jackDown = 30.0; // shoulder abduction, arms at sides
const _jackUp = 140.0; // shoulder abduction, arms overhead

// --- Cycle detection (rep_cycle.dart). Depth is 0 at rest, 1 at the profile's
// full-depth angle. A rep is an excursion away from the athlete's own resting
// level and most of the way back; the absolute figures are sanity floors.

/// How far past their own resting level counts as having started a rep.
const cycleEnterProminence = 0.45;

/// The shallowest peak that still counts. 0.8 is a 112 degree knee or a 111
/// degree elbow: within a dozen degrees of textbook, and well clear of a
/// half rep.
const cycleMinPeakDepth = 0.85;

/// A rep is complete once this fraction of its own excursion remains.
const cycleReturnFraction = 0.35;

/// ...and never while still deeper than this, however deep the peak was.
const cycleReturnCeiling = 0.5;

/// Within this of the resting level is "at the top".
const cycleNearTop = 0.1;

/// Tracking may drop out this long without cancelling a rep or a calibration
/// hold. Two or three frames at 15 fps.
const trackingLossGraceMs = 400;

/// A form fault must persist this long before it voids a rep or is shown.
const formFaultHoldMs = 300;

// --- Landmark smoothing (landmark_smoother.dart): a One Euro filter.
const smoothingMinCutoffHz = 1.0;
const smoothingBeta = 3.0;
const smoothingDerivativeCutoffHz = 1.0;

/// Below this a landmark is absent, not noisy: its filter restarts.
const smoothingResetConfidence = 0.1;

/// Hips this fraction closer to the ankles than when standing is a full squat.
const squatHipDropAtDepth = 0.25;

/// Shoulders narrower than this fraction of the torso means the camera is
/// side-on. The squat torso check only runs then: from the front the thigh
/// points at the lens and the hip angle it measures is noise.
const squatSideOnShoulderRatio = 0.35;

/// An incline pushup on a bed or chair is steep; a standing body is 90.
const inclineTiltCeilingDegrees = 60.0;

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

// Was 0.45, which is chest-to-floor and contradicted the elbow threshold: an
// arm bent to 100 degrees has lowered the shoulder about a quarter of a torso
// length (upper arm 0.186 and forearm 0.146 of height, torso 0.29), so the two
// signals disagreed by design at the bottom of every honest rep.
const pushupFullDisplacementTorsoFraction = 0.28;

/// The fused pushup depth may run at most this far ahead of the weaker of
/// its two signals. A real rep bends the elbow *and* lowers the shoulder;
/// jitter moves one of them at a time, and averaging let that through.
const pushupCorroborationSlack = 0.30;

/// The hints that mean "that was not a rep", as opposed to "that was a rep,
/// done poorly".
///
/// A half jack is not a jack: the arms or the legs did not do the movement,
/// so nothing may count. Sagging hips in a pushup are a different matter —
/// the athlete went down and came back up, and refusing to count it leaves
/// someone at 5am doing pushups at an alarm that will not stop. Form faults
/// outside this set are shown and not punished.
const repVoidingHints = <String>{'arms_not_up', 'feet_not_apart'};

/// Below this, a joint angle is a landmark glitch, not a body. A human elbow
/// or knee cannot close past roughly this far — the forearm meets the upper
/// arm. ML Kit reports such angles with full confidence when it loses track
/// of a limb: one recorded set has an elbow at 168, 7, 8, 142 degrees across
/// four frames, 0.4 seconds, which no arm does.
const jointAnatomicalFloorDegrees = 35.0;

/// How far the left and right readings may disagree before neither is
/// trusted. Both arms bend together in a pushup and both knees in a squat; in
/// sets the athlete confirmed as correct they agree within 7 degrees
/// typically and 27 in nine frames out of ten. The frames where the pose
/// model scrambled one limb disagree by 70 to 126 — and averaging a 7 degree
/// glitch with a 133 degree real arm gives about 70, which looks exactly like
/// the bottom of a rep. That is how "I just looked back" got counted.
const bilateralDisagreementDegrees = 60.0;

/// How far the hands may move during a pushup, in shoulder widths. Recorded
/// real reps move them 0.02 to 0.08 — they are planted on the floor, and so is
/// the phone. Reps faked by moving only the hands move them 0.60 to 2.04. 0.3
/// sits well clear of both.
const pushupMaxHandTravel = 0.3;

/// How quickly the standing baseline follows a *shorter* reading.
///
/// It used to rise and never fall, which assumes the athlete's apparent size
/// never changes. Step back from the camera, or let the phone settle, and the
/// legs measure shorter for the rest of the set — so `1 - leg/standing` stays
/// large and the depth signal sticks at 1.0. A recorded session shows exactly
/// that: standing bolt upright at a 174 degree knee still read depth 1.00, so
/// the engine never saw a return to the top and counted 1 rep out of 20.
///
/// Ten times slower than the rise, which is the asymmetry that matters: the
/// top of a squat is brief and the bottom is briefer, so a baseline that
/// falls this slowly cannot be dragged down by the squat itself — 26 frames
/// at the bottom move it under 2%.
const baselineDecay = 0.005;

/// How quickly a resting baseline follows the athlete when they stand taller
/// or press higher than it, per frame. Slow on purpose: jumping straight to
/// each new extreme lets noise ratchet the baseline away from the truth.
const baselineFollow = 0.05;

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
  // Not the ankles: a phone on the floor crops feet constantly, and the arms
  // are what the count is read from. The form check still uses them when it
  // can see them.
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

/// Phone flat on the floor. The arms are what the camera can actually
/// measure: from under the body it sees them side-on, and recorded sets show
/// the elbow opening and closing cleanly once per rep.
const _floorPushupLandmarks = <int>{
  Lm.leftShoulder,
  Lm.rightShoulder,
  Lm.leftElbow,
  Lm.rightElbow,
  Lm.leftWrist,
  Lm.rightWrist,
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
    // 35 degrees of hip angle is the floor. A deep squat seen side-on closes
    // the hip to 45-60, and the old floor of 55 voided exactly those reps.
    formJointTolerance: 55,
    primaryJoints: <JointTriple>[
      JointTriple(Lm.leftHip, Lm.leftKnee, Lm.leftAnkle),
      JointTriple(Lm.rightHip, Lm.rightKnee, Lm.rightAnkle),
    ],
    gatesOnBetterSide: true,
    usesHipDrop: true,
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
    countsUpward: true,
    partialRepHint: 'arms_not_up',
  ),
  ExerciseType.pushup: const ExerciseProfile(
    type: ExerciseType.pushup,
    checksJointPlausibility: true,
    downThreshold: _pushupDown,
    upThreshold: _pushupUp,
    minRepMs: 550,
    maxRepMs: 10000,
    confidenceFloor:
        0.4, // lower: prone bodies detect worse, fusion compensates
    requiredLandmarks: _pushupLandmarks,
    formJointTolerance: 25, // body line, tight — this is the sag/pike gate
    requiresSideLock: true,
    usesSignalFusion: true,
    gatesOnBetterSide: true,
    elbowWeight: 0.5,
    displacementWeight: 0.5,
  ),
  ExerciseType.kneePushup: const ExerciseProfile(
    type: ExerciseType.kneePushup,
    checksJointPlausibility: true,
    downThreshold: _pushupDown,
    upThreshold: _pushupUp,
    minRepMs: 550,
    maxRepMs: 10000,
    confidenceFloor: 0.4,
    requiredLandmarks: _kneePushupLandmarks,
    formJointTolerance: 30,
    requiresSideLock: true,
    usesSignalFusion: true,
    gatesOnBetterSide: true,
    elbowWeight: 0.5,
    displacementWeight: 0.5,
  ),
  ExerciseType.inclinePushup: const ExerciseProfile(
    type: ExerciseType.inclinePushup,
    checksJointPlausibility: true,
    downThreshold: 105.0,
    upThreshold: _pushupUp,
    minRepMs: 550,
    maxRepMs: 10000,
    confidenceFloor: 0.4,
    requiredLandmarks: _pushupLandmarks,
    formJointTolerance: 35, // relaxed: torso is angled by design
    tiltCeilingDegrees: inclineTiltCeilingDegrees,
    requiresSideLock: true,
    usesSignalFusion: true,
    gatesOnBetterSide: true,
    elbowWeight: 0.6,
    displacementWeight: 0.4,
  ),
  // The phone lies flat under the face and the rep is read from how much
  // closer the face gets. No body-line check is possible from there — the
  // user chose easy placement over strict form, and the picker says so.
  ExerciseType.floorPushup: const ExerciseProfile(
    type: ExerciseType.floorPushup,
    checksJointPlausibility: true,
    requiresPlantedHands: true,
    downThreshold: _floorPushupDown,
    upThreshold: _pushupUp,
    minRepMs: 550,
    maxRepMs: 10000,
    confidenceFloor: 0.4,
    requiredLandmarks: _floorPushupLandmarks,
    formJointTolerance: 0,
    primaryJoints: <JointTriple>[
      JointTriple(Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist),
      JointTriple(Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist),
    ],
    gatesOnBetterSide: true,
  ),
};
