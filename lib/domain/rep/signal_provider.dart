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

  SignalReading read(PoseFrame frame);

  /// Builds the right provider for [profile].
  ///
  /// The single place exercise type maps to counting strategy.
  static SignalProvider forProfile(
    ExerciseProfile profile,
    SideLock sideLock,
  ) => profile.usesSignalFusion
      ? FusedSignalProvider(profile: profile, sideLock: sideLock)
      : SingleAngleSignalProvider(profile);
}

/// Squats and jumping jacks: one joint angle, mapped onto the depth scale.
///
/// The joint triple comes from the profile as data rather than from a switch
/// here, so adding an exercise is a profile entry and nothing else.
class SingleAngleSignalProvider implements SignalProvider {
  SingleAngleSignalProvider(this.profile);

  final ExerciseProfile profile;

  @override
  void calibrate(PoseFrame frame) {}

  @override
  void observe(PoseFrame frame) {}

  @override
  void reset() {}

  @override
  SignalReading read(PoseFrame frame) {
    final angle = _primaryAngle(frame);
    if (angle == null) return SignalReading.unusable;

    final span = profile.upThreshold - profile.downThreshold;
    final depth = ((profile.upThreshold - angle) / span).clamp(0.0, 1.0);

    return SignalReading(
      depth: depth,
      confidence: frame.minConfidence(profile.requiredLandmarks),
    );
  }

  /// Averages the left and right readings, falling back to whichever one is
  /// measurable. Averaging is right for upright exercises where both sides are
  /// visible; pushups deliberately do not do this, because occlusion makes the
  /// far side actively misleading — see docs/06_PUSHUP_STRATEGY.md.
  double? _primaryAngle(PoseFrame frame) {
    final readings = <double>[];
    for (final triple in profile.primaryJoints) {
      final angle = angleAt(frame[triple.a], frame[triple.b], frame[triple.c]);
      if (angle != null) readings.add(angle);
    }

    if (readings.isEmpty) return null;
    return readings.reduce((a, b) => a + b) / readings.length;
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

  @override
  void observe(PoseFrame frame) => sideLock.observe(frame);

  @override
  void calibrate(PoseFrame frame) {
    sideLock.commit();
    _fusion.calibrateBaseline(frame);
  }

  @override
  void reset() {
    sideLock.reset();
    _fusion.reset();
  }

  @override
  SignalReading read(PoseFrame frame) {
    final reading = _fusion.read(frame);

    // Refusing to count on disagreement is deliberate: a false positive sends
    // the user back to bed having done nothing, which is worse than a missed
    // rep they will simply repeat.
    if (reading.disagree) {
      return const SignalReading(hint: Hint.signalsDisagree);
    }

    return SignalReading(
      depth: reading.normalisedDepth,
      confidence: reading.confidence,
    );
  }
}
