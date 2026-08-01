import 'exercise_profile.dart';
import 'joint_angle.dart';
import 'side_lock.dart';
import 'signal_fusion.dart';

enum RepPhase { idle, calibrating, ready, down, up, complete, aborted }

/// Stable keys, not display text. UI maps these to copy in l10n/strings.dart so
/// all user-facing wording lives in one place.
abstract final class Hint {
  static const outOfFrame = 'out_of_frame';
  static const tooFast = 'too_fast';
  static const tooSlow = 'too_slow';
  static const notDeepEnough = 'not_deep_enough';
  static const backNotStraight = 'back_not_straight';
  static const hipsSagging = 'hips_sagging';
  static const hipsPiking = 'hips_piking';
  static const signalsDisagree = 'signals_disagree';
  static const lowLight = 'low_light';
  static const noPerson = 'no_person';
  static const getIntoPosition = 'get_into_position';

  // Jumping jack form. Present in the native contract's key list but absent
  // from this class until P2-4 — nothing could emit them.
  static const armsNotUp = 'arms_not_up';
  static const feetNotApart = 'feet_not_apart';

  // Pushup placement, emitted by the calibration flow in P2-18.
  static const phoneTooLow = 'phone_too_low';
  static const phoneWrongAngle = 'phone_wrong_angle';
  static const feetNotInFrame = 'feet_not_in_frame';

  /// Every key this app can emit. Asserted against the native contract's list
  /// in `test/l10n/strings_test.dart`, so a key with no copy — or copy for a
  /// key nothing emits — fails the build rather than going silent on a device.
  static const all = <String>[
    outOfFrame,
    tooFast,
    tooSlow,
    notDeepEnough,
    backNotStraight,
    hipsSagging,
    hipsPiking,
    signalsDisagree,
    lowLight,
    noPerson,
    getIntoPosition,
    armsNotUp,
    feetNotApart,
    phoneTooLow,
    phoneWrongAngle,
    feetNotInFrame,
  ];
}

class RepEvent {
  const RepEvent({
    required this.phase,
    required this.reps,
    required this.remaining,
    required this.confidence,
    this.hint,
    this.repCounted = false,
  });

  final RepPhase phase;
  final int reps;
  final int remaining;
  final double confidence;
  final String? hint;
  final bool repCounted;
}

/// Counts repetitions from a stream of pose frames.
///
/// Single source of truth for counting behaviour. The Kotlin and Swift ports
/// must reproduce this exactly; test/fixtures/rep_parity.json is the contract
/// all three run against.
class RepStateMachine {
  RepStateMachine({required this.profile, required this.repTarget})
    : _sideLock = SideLock(),
      _fusion = null {
    if (profile.usesSignalFusion) {
      _fusionInit();
    }
  }

  final ExerciseProfile profile;
  final int repTarget;

  final SideLock _sideLock;
  SignalFusion? _fusion;

  RepPhase _phase = RepPhase.idle;
  int _reps = 0;
  int? _descentStartMs;
  int _stableFrames = 0;
  double _lastConfidence = 0;
  bool _formBrokenThisRep = false;
  String? _pendingFormHint;

  /// Deepest point reached since the athlete last stood up.
  ///
  /// Tracked so a descent that turns back before the threshold can be told
  /// apart from someone standing still. Without it a half-rep produced no
  /// feedback at all: the user goes down, comes up, nothing counts, and the
  /// screen says nothing about why. `not_deep_enough` was a defined hint key
  /// that nothing ever emitted.
  double _maxDepthSinceTop = 0;

  static const int _framesForStableCalibration = 45; // ~1.5s at 30fps

  RepPhase get phase => _phase;
  int get reps => _reps;
  BodySide? get lockedSide => _sideLock.lockedSide;

  void _fusionInit() {
    _fusion = SignalFusion(profile: profile, sideLock: _sideLock);
  }

  void begin() {
    _phase = RepPhase.calibrating;
    _reps = 0;
    _descentStartMs = null;
    _stableFrames = 0;
    _formBrokenThisRep = false;
    _maxDepthSinceTop = 0;
    _sideLock.reset();
    _fusion?.reset();
  }

  void abort() => _phase = RepPhase.aborted;

  void recalibrate() {
    _phase = RepPhase.calibrating;
    _stableFrames = 0;
    _sideLock.reset();
    _fusion?.reset();
  }

  /// Feed one frame. Returns the event to emit, or null if nothing changed
  /// worth reporting.
  RepEvent? process(PoseFrame frame) {
    if (_phase == RepPhase.complete || _phase == RepPhase.aborted) return null;

    final conf = frame.minConfidence(profile.requiredLandmarks);
    _lastConfidence = conf;

    if (conf < profile.confidenceFloor) {
      _stableFrames = 0;
      // Losing tracking mid-descent invalidates the rep: we cannot know whether
      // full depth was reached, and guessing in the athlete's favour is exactly
      // the false positive we must avoid.
      if (_phase == RepPhase.down) {
        _phase = RepPhase.ready;
        _descentStartMs = null;
      }
      // Forget how deep they had got. They may well have been deep enough —
      // we simply stopped being able to see. Carrying the depth over would
      // make the next frame at the top say "go lower", which is both wrong
      // and the opposite of the actual problem.
      _maxDepthSinceTop = 0;
      return _emit(
        hint: conf <= noPersonConfidenceCeiling
            ? Hint.noPerson
            : Hint.outOfFrame,
      );
    }

    switch (_phase) {
      case RepPhase.calibrating:
        return _calibrate(frame);
      case RepPhase.ready:
      case RepPhase.up:
      case RepPhase.down:
        return _count(frame);
      case RepPhase.idle:
      case RepPhase.complete:
      case RepPhase.aborted:
        return null;
    }
  }

  RepEvent? _calibrate(PoseFrame frame) {
    if (profile.requiresSideLock) _sideLock.observe(frame);

    _stableFrames++;
    if (_stableFrames < _framesForStableCalibration) {
      return _emit(hint: Hint.getIntoPosition);
    }

    if (profile.requiresSideLock) {
      _sideLock.commit();
      _fusion?.calibrateBaseline(frame);
    }
    _phase = RepPhase.ready;
    return _emit();
  }

  /// Current descent depth on a common 0..1 scale, where 1.0 is full depth.
  /// Both the simple single-angle path and the fused pushup path normalise onto
  /// this scale so the transition logic below has no exercise-specific branches.
  double? _depth(PoseFrame frame) {
    if (profile.usesSignalFusion) {
      final reading = _fusion!.read(frame);
      if (reading.disagree) {
        _pendingFormHint = Hint.signalsDisagree;
        return null;
      }
      _pendingFormHint = _pushupFormHint(reading);
      return reading.normalisedDepth;
    }

    final angle = _primaryAngle(frame);
    if (angle == null) return null;
    final span = profile.upThreshold - profile.downThreshold;
    _pendingFormHint = _simpleFormHint(frame);
    return ((profile.upThreshold - angle) / span).clamp(0.0, 1.0);
  }

  double? _primaryAngle(PoseFrame frame) {
    switch (profile.type) {
      case ExerciseType.squat:
        final l = angleAt(
          frame[Lm.leftHip],
          frame[Lm.leftKnee],
          frame[Lm.leftAnkle],
        );
        final r = angleAt(
          frame[Lm.rightHip],
          frame[Lm.rightKnee],
          frame[Lm.rightAnkle],
        );
        if (l == null) return r;
        if (r == null) return l;
        return (l + r) / 2;
      case ExerciseType.jumpingJack:
        final l = angleAt(
          frame[Lm.leftHip],
          frame[Lm.leftShoulder],
          frame[Lm.leftWrist],
        );
        final r = angleAt(
          frame[Lm.rightHip],
          frame[Lm.rightShoulder],
          frame[Lm.rightWrist],
        );
        if (l == null) return r;
        if (r == null) return l;
        return (l + r) / 2;
      case ExerciseType.pushup:
      case ExerciseType.kneePushup:
      case ExerciseType.inclinePushup:
        return null; // handled by fusion
    }
  }

  String? _simpleFormHint(PoseFrame frame) {
    if (profile.type != ExerciseType.squat) return null;
    // Torso angle catches the classic squat fault of folding forward at the hip
    // rather than sitting down.
    final torso = angleAt(
      frame[Lm.leftShoulder],
      frame[Lm.leftHip],
      frame[Lm.leftKnee],
    );
    if (torso == null) return null;
    return torso < (90 - profile.formJointTolerance)
        ? Hint.backNotStraight
        : null;
  }

  String? _pushupFormHint(FusedReading r) {
    final line = r.bodyLineAngle;
    if (line == null) return null;
    // A straight body line reads near 180 degrees at shoulder-hip-knee.
    final deviation = 180 - line;
    if (deviation > profile.formJointTolerance) return Hint.hipsSagging;
    if (deviation < -profile.formJointTolerance) return Hint.hipsPiking;
    return null;
  }

  RepEvent? _count(PoseFrame frame) {
    final depth = _depth(frame);
    if (depth == null) {
      return _emit(hint: _pendingFormHint ?? Hint.outOfFrame);
    }

    // Depth is normalised so that 1.0 means the primary angle reached
    // downThreshold. The up gate is depth returning to ~0.
    const downGate = 1.0;
    const upGate = 0.0;

    if (_phase == RepPhase.ready || _phase == RepPhase.up) {
      if (depth >= downGate) {
        _phase = RepPhase.down;
        _descentStartMs = frame.timestampMs;
        _formBrokenThisRep = _pendingFormHint != null;
        _maxDepthSinceTop = depth;
        return _emit();
      }

      // Back at the top after a descent that never reached depth. Say so —
      // this is the single most common reason a rep does not count, and
      // silence here is what makes a counter feel broken.
      if (depth <= upGate && _maxDepthSinceTop >= partialDescentHintFloor) {
        _maxDepthSinceTop = 0;
        return _emit(hint: Hint.notDeepEnough);
      }

      if (depth > _maxDepthSinceTop) _maxDepthSinceTop = depth;
      return _emit(hint: _pendingFormHint);
    }

    // _phase == down
    if (_pendingFormHint != null) _formBrokenThisRep = true;

    final start = _descentStartMs;
    if (start != null && frame.timestampMs - start > profile.maxRepMs) {
      // Stalled at the bottom. Not a rep; reset without penalty.
      _phase = RepPhase.ready;
      _descentStartMs = null;
      return _emit(hint: Hint.tooSlow);
    }

    if (depth <= upGate) {
      final elapsed = start == null ? 0 : frame.timestampMs - start;
      _phase = RepPhase.up;
      _descentStartMs = null;

      _maxDepthSinceTop = 0;

      if (elapsed < profile.minRepMs) {
        return _emit(hint: Hint.tooFast);
      }
      if (_formBrokenThisRep) {
        final hint = _pendingFormHint ?? Hint.backNotStraight;
        _formBrokenThisRep = false;
        return _emit(hint: hint);
      }

      _reps++;
      _formBrokenThisRep = false;
      _maxDepthSinceTop = 0;
      if (_reps >= repTarget) {
        _phase = RepPhase.complete;
        return _emit(repCounted: true);
      }
      return _emit(repCounted: true);
    }

    return _emit(hint: _pendingFormHint);
  }

  RepEvent _emit({String? hint, bool repCounted = false}) => RepEvent(
    phase: _phase,
    reps: _reps,
    remaining: (repTarget - _reps).clamp(0, repTarget),
    confidence: _lastConfidence,
    hint: hint,
    repCounted: repCounted,
  );
}
