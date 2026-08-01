import 'exercise_profile.dart';
import 'joint_angle.dart';

/// Chooses which body side to trust for the whole session.
///
/// Rationale: in a pushup viewed from the side, the far limbs are occluded by
/// the near ones. The detector still reports them, often with plausible
/// coordinates, so averaging left and right actively poisons the signal. We
/// pick the side the camera can genuinely see and ignore the other.
///
/// The choice is locked once counting begins. Switching mid-set would reset the
/// angle baseline and corrupt an in-progress rep.
class SideLock {
  SideLock();

  double _leftAccum = 0;
  double _rightAccum = 0;
  int _samples = 0;
  BodySide? _locked;

  BodySide? get lockedSide => _locked;
  bool get isLocked => _locked != null;

  /// Confidence margin between the chosen and rejected side. A small margin
  /// means the view is close to head-on, which is a placement problem worth
  /// surfacing to the user rather than silently tolerating.
  double get margin {
    if (_samples == 0) return 0;
    final l = _leftAccum / _samples;
    final r = _rightAccum / _samples;
    return (l - r).abs();
  }

  static const _leftChain = [
    Lm.leftShoulder,
    Lm.leftElbow,
    Lm.leftWrist,
    Lm.leftHip,
    Lm.leftKnee,
  ];
  static const _rightChain = [
    Lm.rightShoulder,
    Lm.rightElbow,
    Lm.rightWrist,
    Lm.rightHip,
    Lm.rightKnee,
  ];

  /// Feed a calibration frame. Call repeatedly during CALIBRATING.
  void observe(PoseFrame frame) {
    if (_locked != null) return;
    var l = 0.0;
    var r = 0.0;
    for (final i in _leftChain) {
      l += frame[i].confidence;
    }
    for (final i in _rightChain) {
      r += frame[i].confidence;
    }
    _leftAccum += l / _leftChain.length;
    _rightAccum += r / _rightChain.length;
    _samples++;
  }

  /// Commit the choice. Returns null if no frames were observed.
  BodySide? commit() {
    if (_samples == 0) return null;
    _locked = _leftAccum >= _rightAccum ? BodySide.left : BodySide.right;
    return _locked;
  }

  void reset() {
    _leftAccum = 0;
    _rightAccum = 0;
    _samples = 0;
    _locked = null;
  }

  int shoulder(BodySide s) =>
      s == BodySide.left ? Lm.leftShoulder : Lm.rightShoulder;
  int elbow(BodySide s) => s == BodySide.left ? Lm.leftElbow : Lm.rightElbow;
  int wrist(BodySide s) => s == BodySide.left ? Lm.leftWrist : Lm.rightWrist;
  int hip(BodySide s) => s == BodySide.left ? Lm.leftHip : Lm.rightHip;
  int knee(BodySide s) => s == BodySide.left ? Lm.leftKnee : Lm.rightKnee;
  int ankle(BodySide s) => s == BodySide.left ? Lm.leftAnkle : Lm.rightAnkle;
}
