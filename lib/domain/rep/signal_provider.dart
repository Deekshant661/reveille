import 'exercise_profile.dart';
import 'joint_angle.dart';
import 'rep_state_machine.dart' show Hint;
import 'side_lock.dart';
import 'signal_fusion.dart';

/// One frame's reading, on the common 0..1 depth scale.
class SignalReading {
  const SignalReading({this.depth, this.hint, this.confidence = 0});

  /// 0.0 at the top of a rep, 1.0 at full depth. Null when the frame cannot be
  /// read at all — an occluded joint, or signals that contradict each other.
  final double? depth;

  /// A hint the *signal* itself wants to raise, as distinct from a form fault.
  /// Only `signals_disagree` today.
  final String? hint;

  final double confidence;

  static const SignalReading unusable = SignalReading();
}

/// Turns a pose frame into a depth reading.
///
/// This exists so [RepStateMachine]'s transition logic has **no
/// exercise-specific branches**. It used to switch on `profile.type` to pick a
/// joint triple and on `profile.usesSignalFusion` to pick a path, which meant
/// every new exercise touched the counting logic — the one piece of code that
/// must stay simple, because squats and jumping jacks are working and a pushup
/// change must not be able to break them.
///
/// The state machine now holds one provider and asks it for a number.
abstract interface class SignalProvider {
  /// Establish any per-session baseline. Called once when calibration
  /// completes, and again on an explicit recalibrate.
  void calibrate(PoseFrame frame);

  /// Feed a frame during calibration, before [calibrate] is called.
  void observe(PoseFrame frame);

  void reset();

  /// Take [frame] as the new resting position. Called when a "rep" has been
  /// stuck at depth for longer than any rep lasts, which means the baseline
  /// is wrong (the phone settled, the athlete moved) rather than that someone
  /// is holding the bottom of a squat for ten seconds.
  void rebaseline(PoseFrame frame);

  SignalReading read(PoseFrame frame);

  /// The primary joint angle from the most recent [read], in degrees.
  ///
  /// Exposed for the tuning HUD. Reading back what the provider already
  /// computed, rather than recomputing it in the HUD, is the only way the
  /// displayed angle cannot disagree with the angle the counter used.
  double? get lastPrimaryAngle;

  /// Raw signal values and their fusion weights from the most recent [read].
  /// Empty for the single-angle exercises, which have one signal and no
  /// weighting.
  Map<String, double> get lastSignals;

  /// Builds the right provider for [profile].
  ///
  /// The single place exercise type maps to counting strategy.
  static SignalProvider forProfile(
    ExerciseProfile profile,
    SideLock sideLock,
  ) => profile.usesSignalFusion
      ? FusedSignalProvider(profile: profile, sideLock: sideLock)
      : profile.usesApparentSize
      ? ApparentSizeSignalProvider(profile)
      : SingleAngleSignalProvider(profile);
}

/// Pushups with the phone flat on the floor: how much closer the face is than
/// when the athlete held still at the top.
///
/// Apparent size is inversely proportional to distance, so `baseline / size`
/// is the fraction of the starting distance left. It is reported as a
/// percentage so the profile's thresholds, the hysteresis checks and personal
/// calibration all treat it exactly like a joint angle.
class ApparentSizeSignalProvider implements SignalProvider {
  ApparentSizeSignalProvider(this.profile);

  final ExerciseProfile profile;

  double? _baseline;
  double? _lastPercent;

  @override
  double? get lastPrimaryAngle => _lastPercent;

  @override
  Map<String, double> get lastSignals => const <String, double>{};

  @override
  void observe(PoseFrame frame) {}

  @override
  void calibrate(PoseFrame frame) => _baseline = _size(frame);

  @override
  void rebaseline(PoseFrame frame) => calibrate(frame);

  @override
  void reset() {
    _baseline = null;
    _lastPercent = null;
  }

  @override
  SignalReading read(PoseFrame frame) {
    final size = _size(frame);
    final baseline = _baseline;
    if (size == null || baseline == null) {
      _lastPercent = null;
      return SignalReading.unusable;
    }

    final percent = 100 * baseline / size;
    _lastPercent = percent;

    final span = profile.upThreshold - profile.downThreshold;
    final depth = ((profile.upThreshold - percent) / span).clamp(0.0, 1.0);

    return SignalReading(
      depth: depth,
      confidence: frame.minConfidence(profile.requiredLandmarks),
    );
  }

  double? _size(PoseFrame frame) {
    final pair = profile.primaryJoints.first;
    final size = distance(frame[pair.a], frame[pair.c]);
    return size < 1e-4 ? null : size;
  }
}

/// Squats and jumping jacks: one joint angle, mapped onto the depth scale.
///
/// The joint triple comes from the profile as data rather than from a switch
/// here, so adding an exercise is a profile entry and nothing else.
class SingleAngleSignalProvider implements SignalProvider {
  SingleAngleSignalProvider(this.profile);

  final ExerciseProfile profile;

  double? _lastAngle;

  /// Hip-to-ankle height when standing, as a fraction of the frame. Drifts
  /// up towards taller readings, so calibrating with soft knees corrects
  /// itself once the athlete stands up straight.
  double? _standingLeg;

  @override
  double? get lastPrimaryAngle => _lastAngle;

  @override
  Map<String, double> get lastSignals => const <String, double>{};

  @override
  void calibrate(PoseFrame frame) => _standingLeg = _legHeight(frame);

  @override
  void rebaseline(PoseFrame frame) => calibrate(frame);

  @override
  void observe(PoseFrame frame) {}

  @override
  void reset() {
    _lastAngle = null;
    _standingLeg = null;
  }

  @override
  SignalReading read(PoseFrame frame) {
    final angle = _primaryAngle(frame);
    _lastAngle = angle;
    if (angle == null) return SignalReading.unusable;

    final span = profile.upThreshold - profile.downThreshold;
    final travelled = profile.countsUpward
        ? angle - profile.downThreshold
        : profile.upThreshold - angle;
    var depth = (travelled / span).clamp(0.0, 1.0);

    // Whichever signal sees more depth wins. Side-on they agree; front-on the
    // knee angle barely moves and the hips are the only honest witness.
    final hipDrop = profile.usesHipDrop ? _hipDropDepth(frame) : null;
    if (hipDrop != null && hipDrop > depth) depth = hipDrop;

    return SignalReading(
      depth: depth,
      confidence: frame.minConfidence(profile.requiredLandmarks),
    );
  }

  /// The left and right readings, weighted by how well each side is seen.
  ///
  /// A plain average gave a half-hidden far leg the same say as the near one.
  /// A side whose joints are under the confidence floor now gets no say at
  /// all, unless neither side clears it — the tracking gate has already
  /// passed the frame, so something must be read.
  double? _weighted(
    PoseFrame frame,
    double? Function(JointTriple triple) measure,
  ) {
    var total = 0.0;
    var weight = 0.0;
    double? fallback;
    for (final triple in profile.primaryJoints) {
      final value = measure(triple);
      if (value == null) continue;
      fallback ??= value;
      final conf = frame.minConfidence(<int>[triple.a, triple.b, triple.c]);
      if (conf < profile.confidenceFloor) continue;
      total += value * conf;
      weight += conf;
    }
    return weight > 0 ? total / weight : fallback;
  }

  double? _primaryAngle(PoseFrame frame) {
    return _weighted(frame, (t) => angleAt(frame[t.a], frame[t.b], frame[t.c]));
  }

  /// Vertical hip-to-ankle distance. Each primary triple is hip-knee-ankle.
  double? _legHeight(PoseFrame frame) {
    return _weighted(frame, (t) => frame[t.c].y - frame[t.a].y);
  }

  double? _hipDropDepth(PoseFrame frame) {
    final leg = _legHeight(frame);
    var standing = _standingLeg;
    if (leg == null) return null;
    if (standing == null) {
      standing = leg;
    } else if (leg > standing) {
      standing += baselineFollow * (leg - standing);
    }
    _standingLeg = standing;
    if (standing < 1e-4) return null;
    return ((1 - leg / standing) / squatHipDropAtDepth).clamp(0.0, 1.0);
  }
}

/// Pushups: elbow flexion fused with normalised shoulder displacement, read
/// only from the locked side.
class FusedSignalProvider implements SignalProvider {
  FusedSignalProvider({required this.profile, required this.sideLock})
    : _fusion = SignalFusion(profile: profile, sideLock: sideLock);

  final ExerciseProfile profile;
  final SideLock sideLock;
  final SignalFusion _fusion;

  FusedReading? _last;

  @override
  double? get lastPrimaryAngle => _last?.elbowAngle;

  /// The three signals the strategy doc names, plus the two weights that
  /// decide how much each counting signal contributed. `bodyLine` has no
  /// weight because it is a form check and never counts.
  @override
  Map<String, double> get lastSignals {
    final r = _last;
    if (r == null) return const <String, double>{};
    return <String, double>{
      if (r.elbowAngle != null) 'elbow': r.elbowAngle!,
      if (r.displacement != null) 'displacement': r.displacement!,
      if (r.bodyLineAngle != null) 'bodyLine': r.bodyLineAngle!,
      'elbowWeight': profile.elbowWeight,
      'displacementWeight': profile.displacementWeight,
    };
  }

  @override
  void observe(PoseFrame frame) => sideLock.observe(frame);

  @override
  void calibrate(PoseFrame frame) {
    sideLock.commit();
    _fusion.calibrateBaseline(frame);
  }

  @override
  void rebaseline(PoseFrame frame) => _fusion.calibrateBaseline(frame);

  @override
  void reset() {
    sideLock.reset();
    _fusion.reset();
    _last = null;
  }

  @override
  SignalReading read(PoseFrame frame) {
    final reading = _fusion.read(frame);
    _last = reading;

    // Disagreement no longer discards the frame. The fusion already holds the
    // depth down to what the weaker signal corroborates, which is the
    // protection against a false rep; refusing the frame as well only cost
    // real ones. The hint still goes out so the athlete learns why.
    return SignalReading(
      depth: reading.normalisedDepth,
      confidence: reading.confidence,
      hint: reading.disagree ? Hint.signalsDisagree : null,
    );
  }
}
