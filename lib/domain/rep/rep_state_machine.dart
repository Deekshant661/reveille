import 'calibration.dart';
import 'diagnostics.dart';
import 'exercise_profile.dart';
import 'form_validator.dart';
import 'joint_angle.dart';
import 'side_lock.dart';
import 'signal_provider.dart';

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
    : _sideLock = SideLock() {
    _signal = SignalProvider.forProfile(profile, _sideLock);
  }

  final ExerciseProfile profile;
  final int repTarget;

  final SideLock _sideLock;

  /// How a frame becomes a depth number. Chosen once from the profile, so the
  /// transition logic below never asks what exercise this is.
  late final SignalProvider _signal;

  RepPhase _phase = RepPhase.idle;
  int _reps = 0;
  int? _descentStartMs;
  late final CalibrationEvaluator _calibration = CalibrationEvaluator(profile);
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

  RepPhase get phase => _phase;
  int get reps => _reps;
  BodySide? get lockedSide => _sideLock.lockedSide;

  /// 0..1 towards the stable hold, for the framing silhouette. Meaningful only
  /// while calibrating.
  double calibrationProgress = 0;

  RepDiagnostics _diagnostics = RepDiagnostics.idle;

  /// The last frame's internals, for the Phase 5 tuning HUD.
  ///
  /// Recorded on every frame rather than behind a debug flag: an engine that
  /// behaves differently when it is being observed is an engine whose tuning
  /// does not transfer to the build that ships.
  RepDiagnostics get diagnostics => _diagnostics;

  Map<int, double> _landmarkConfidence(PoseFrame frame) => <int, double>{
    for (final i in profile.requiredLandmarks) i: frame[i].confidence,
  };

  void begin() {
    _phase = RepPhase.calibrating;
    _reps = 0;
    _descentStartMs = null;
    _calibration.reset();
    _formBrokenThisRep = false;
    _maxDepthSinceTop = 0;
    _signal.reset();
  }

  void abort() => _phase = RepPhase.aborted;

  void recalibrate() {
    _phase = RepPhase.calibrating;
    _calibration.reset();
    _signal.reset();
  }

  /// Feed one frame. Returns the event to emit, or null if nothing changed
  /// worth reporting.
  RepEvent? process(PoseFrame frame) {
    if (_phase == RepPhase.complete || _phase == RepPhase.aborted) return null;

    final conf = frame.minConfidence(profile.requiredLandmarks);
    _lastConfidence = conf;

    if (conf < profile.confidenceFloor) {
      _calibration.reset();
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
      _record(frame, tracking: false);
      return _emit(
        hint: conf <= noPersonConfidenceCeiling
            ? Hint.noPerson
            : Hint.outOfFrame,
      );
    }

    switch (_phase) {
      case RepPhase.calibrating:
        _record(frame, tracking: true);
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
    _signal.observe(frame);

    final status = _calibration.evaluate(frame);
    calibrationProgress = status.holdProgress;

    if (!status.ready) return _emit(hint: status.hint);

    _signal.calibrate(frame);
    _phase = RepPhase.ready;
    return _emit();
  }

  /// Current descent depth on a common 0..1 scale, where 1.0 is full depth.
  ///
  /// Every exercise reaches this scale through its own [SignalProvider], so
  /// the transition logic below has no exercise-specific branches at all. That
  /// is the point: squats and jumping jacks work, and a change to the pushup
  /// path must not be able to break them.
  double? _depth(PoseFrame frame) {
    final reading = _signal.read(frame);

    // A signal-level complaint (the fused signals contradicting each other)
    // outranks a form note: if we cannot trust the reading, commenting on
    // someone's hips is guesswork.
    _pendingFormHint = reading.hint ?? _formHint(frame);
    return reading.depth;
  }

  /// The secondary-joint check for this exercise.
  ///
  /// Delegates to [FormValidator], which is the single implementation of every
  /// form rule. This used to be two inline methods here — one for squats, one
  /// for pushups — duplicating what the validator already did. Two copies of a
  /// rule that Phase 5 will tune is two copies that can drift, and the Kotlin
  /// and Swift ports would have had to reproduce whichever one happened to be
  /// live.
  String? _formHint(PoseFrame frame) => FormValidator.check(
    profile,
    frame,
    lockedSide: _sideLock.lockedSide,
  ).hint;

  RepEvent? _count(PoseFrame frame) {
    final depth = _depth(frame);

    // Depth is normalised so that 1.0 means the primary angle reached
    // downThreshold. The up gate is depth returning to ~0.
    const downGate = 1.0;
    const upGate = 0.0;

    _record(
      frame,
      tracking: true,
      depth: depth,
      depthGate: depth != null && depth >= downGate,
      formGate: _pendingFormHint == null,
      agreementGate: _pendingFormHint != Hint.signalsDisagree,
    );

    if (depth == null) {
      return _emit(hint: _pendingFormHint ?? Hint.outOfFrame);
    }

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
      _setTiming(false);
      return _emit(hint: Hint.tooSlow);
    }

    if (depth <= upGate) {
      final elapsed = start == null ? 0 : frame.timestampMs - start;
      _phase = RepPhase.up;
      _descentStartMs = null;

      _maxDepthSinceTop = 0;

      if (elapsed < profile.minRepMs) {
        _setTiming(false);
        return _emit(hint: Hint.tooFast);
      }
      _setTiming(true);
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

  /// Snapshots this frame's internals for the tuning HUD.
  ///
  /// Gates left null are omitted from the map rather than recorded as false:
  /// "does not apply in this phase" and "failed" are different things, and a
  /// HUD that shows a red depth gate during calibration teaches the reader to
  /// ignore red.
  void _record(
    PoseFrame frame, {
    required bool tracking,
    double? depth,
    bool? depthGate,
    bool? formGate,
    bool? agreementGate,
  }) {
    _diagnostics = RepDiagnostics(
      phase: _phase,
      depth: depth,
      primaryAngle: _signal.lastPrimaryAngle,
      gates: <String, bool>{
        Gate.tracking: tracking,
        Gate.depth: ?depthGate,
        Gate.form: ?formGate,
        Gate.agreement: ?agreementGate,
      },
      signals: _signal.lastSignals,
      displacement: _signal.lastSignals['displacement'],
      lockedSide: _sideLock.lockedSide?.name,
      sideMargin: _sideLock.isLocked ? _sideLock.margin : null,
      landmarkConfidence: _landmarkConfidence(frame),
    );
  }

  /// Records the timing gate on the frame just snapshotted. Separate from
  /// [_record] because timing is only knowable at the end of a rep, after the
  /// snapshot has already been taken.
  void _setTiming(bool passed) {
    _diagnostics = RepDiagnostics(
      phase: _phase,
      depth: _diagnostics.depth,
      primaryAngle: _diagnostics.primaryAngle,
      gates: <String, bool>{..._diagnostics.gates, Gate.timing: passed},
      signals: _diagnostics.signals,
      displacement: _diagnostics.displacement,
      lockedSide: _diagnostics.lockedSide,
      sideMargin: _diagnostics.sideMargin,
      landmarkConfidence: _diagnostics.landmarkConfidence,
    );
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
