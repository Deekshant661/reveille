import 'calibration.dart';
import 'diagnostics.dart';
import 'exercise_profile.dart';
import 'form_validator.dart';
import 'joint_plausibility.dart';
import 'planted_hands.dart';
import 'joint_angle.dart';
import 'landmark_smoother.dart';
import 'rep_cycle.dart';
import 'side_lock.dart';
import 'signal_provider.dart';
import 'tracking_gate.dart';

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
  late final CalibrationEvaluator _calibration = CalibrationEvaluator(profile);
  final LandmarkSmoother _smoother = LandmarkSmoother();
  final RepCycle _cycle = RepCycle();
  final PlantedHands _hands = PlantedHands();
  double _lastConfidence = 0;
  bool _formBrokenThisRep = false;
  String? _brokenFormHint;
  String? _pendingFormHint;

  /// When the fault currently on screen first appeared. A fault only counts
  /// once it has lasted [formFaultHoldMs]: one bad frame used to void a rep.
  int? _formFaultSinceMs;

  /// The last frame that passed the tracking gate, for the grace window.
  int? _lastTrackedMs;

  /// Set when tracking was lost for real, or calibration just finished. The
  /// cycle restarts from the first depth read afterwards — the athlete may
  /// come back in any position, and carrying the old resting level over
  /// would misread it.
  bool _needsCycleReset = true;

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
    _calibration.reset();
    _smoother.reset();
    _formBrokenThisRep = false;
    _formFaultSinceMs = null;
    _lastTrackedMs = null;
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
  RepEvent? process(PoseFrame raw) {
    if (_phase == RepPhase.complete || _phase == RepPhase.aborted) return null;

    final conf = TrackingGate.confidence(
      profile,
      raw,
      lockedSide: _sideLock.lockedSide,
    );
    _lastConfidence = conf;

    if (conf < profile.confidenceFloor) return _untracked(raw, conf);
    // A scrambled limb at full confidence is the pose model losing sight of
    // the athlete just as surely as a low score is; treat it the same way,
    // and before smoothing, so the glitch never reaches the filter.
    if (!JointPlausibility.ok(profile, raw)) return _untracked(raw, conf);

    _lastTrackedMs = raw.timestampMs;
    _hands.observe(raw);
    final frame = _smoother.smooth(raw);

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

  /// A frame the tracking gate refused.
  RepEvent? _untracked(PoseFrame frame, double conf) {
    // A dropout of a frame or two is the pose model blinking, not the athlete
    // leaving. Ride through it: nothing is cancelled and nothing is counted.
    final last = _lastTrackedMs;
    if (last != null && frame.timestampMs - last <= trackingLossGraceMs) {
      _record(frame, tracking: false);
      return _emit();
    }

    _calibration.reset();
    _smoother.reset();
    _formFaultSinceMs = null;
    // Losing tracking for longer invalidates the rep: we cannot know whether
    // full depth was reached, and guessing in the athlete's favour is exactly
    // the false positive we must avoid.
    if (!profile.holdsDownThroughLoss) {
      if (_phase == RepPhase.down) _phase = RepPhase.ready;
      _needsCycleReset = true;
    }
    _record(frame, tracking: false);
    return _emit(
      hint: conf <= noPersonConfidenceCeiling ? Hint.noPerson : Hint.outOfFrame,
    );
  }

  RepEvent? _calibrate(PoseFrame frame) {
    _signal.observe(frame);

    final status = _calibration.evaluate(frame);
    calibrationProgress = status.holdProgress;

    if (!status.ready) return _emit(hint: status.hint);

    _signal.calibrate(frame);
    _phase = RepPhase.ready;
    // Rest is the pose they just held still in, not whatever the next frame
    // reads. A frame arriving mid-descent would otherwise anchor "rest" at
    // the bottom of a rep, and nothing would ever count.
    _cycle.reset(_signal.read(frame).depth ?? 0, frame.timestampMs);
    _needsCycleReset = false;
    return _emit();
  }

  /// Current depth on a common 0..1 scale: 0 at rest, 1 at full depth.
  ///
  /// Every exercise reaches this scale through its own [SignalProvider], so
  /// the transition logic below has no exercise-specific branches at all.
  double? _depth(PoseFrame frame) {
    final reading = _signal.read(frame);

    // A signal-level complaint (the fused signals contradicting each other)
    // outranks a form note: if we cannot trust the reading, commenting on
    // someone's hips is guesswork.
    final fault =
        reading.hint ??
        FormValidator.check(
          profile,
          frame,
          lockedSide: _sideLock.lockedSide,
        ).hint;

    if (fault == null) {
      _formFaultSinceMs = null;
      _pendingFormHint = null;
    } else {
      final since = _formFaultSinceMs ??= frame.timestampMs;
      _pendingFormHint = frame.timestampMs - since >= formFaultHoldMs
          ? fault
          : null;
    }
    return reading.depth;
  }

  RepEvent? _count(PoseFrame frame) {
    final depth = _depth(frame);
    final now = frame.timestampMs;
    final fault = _pendingFormHint;

    _record(
      frame,
      tracking: true,
      depth: depth,
      depthGate: depth != null && depth >= cycleMinPeakDepth,
      formGate: fault == null,
      agreementGate: fault != Hint.signalsDisagree,
    );

    if (depth == null) return _emit(hint: fault);

    if (_needsCycleReset) {
      _needsCycleReset = false;
      _cycle.reset(depth, now);
    }

    final event = _cycle.update(depth, now);
    final voids = fault != null && repVoidingHints.contains(fault);
    if (_cycle.descending && voids) {
      _formBrokenThisRep = true;
      _brokenFormHint = fault;
    }

    switch (event) {
      case CycleEvent.descended:
        // From the start of the descent, so the shuffling of getting into
        // position never counts against the first rep.
        _hands.reset();
        _phase = RepPhase.down;
        _formBrokenThisRep = voids;
        _brokenFormHint = fault;
        return _emit();

      case CycleEvent.shallow:
        // Back at the top after a descent that never reached depth. Say so —
        // this is the single most common reason a rep does not count, and
        // silence here is what makes a counter feel broken.
        _phase = RepPhase.ready;
        return _emit(hint: profile.partialRepHint);

      case CycleEvent.completed:
        return _finishRep(now);

      case CycleEvent.none:
        if (_cycle.descending && now - _cycle.startMs > profile.maxRepMs) {
          // Stuck at depth for longer than any rep lasts. Either they stalled
          // or the baseline is wrong; either way this pose is the new rest.
          _phase = RepPhase.ready;
          _signal.rebaseline(frame);
          _needsCycleReset = true;
          _setTiming(false);
          return _emit(hint: Hint.tooSlow);
        }
        return _emit(hint: fault);
    }
  }

  RepEvent _finishRep(int now) {
    final elapsed = now - _cycle.startMs;
    _phase = RepPhase.up;
    final formBroken = _formBrokenThisRep;
    _formBrokenThisRep = false;

    if (elapsed < profile.minRepMs) {
      _setTiming(false);
      return _emit(hint: Hint.tooFast);
    }
    _setTiming(true);
    if (formBroken) return _emit(hint: _brokenFormHint);

    // The elbow bent, but did the body go anywhere? Moving only the hands
    // bends the elbow as much as a pushup does, and the elbow is what is read.
    // The elbow bent, but were the hands planted? Moving only the hands
    // bends the elbow as much as a pushup, and the elbow is what is read.
    final travel = _hands.travel;
    if (profile.requiresPlantedHands &&
        travel != null &&
        travel > pushupMaxHandTravel) {
      return _emit(hint: Hint.notDeepEnough);
    }

    _reps++;
    if (_reps >= repTarget) _phase = RepPhase.complete;
    return _emit(repCounted: true);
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
