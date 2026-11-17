import 'dart:math' as math;

import 'exercise_profile.dart';
import 'joint_angle.dart';

/// Smooths landmark positions before anything measures them.
///
/// Pose landmarks jitter by several degrees of joint angle from frame to
/// frame, more in poor light, and every threshold downstream used to see that
/// jitter raw. This is a One Euro filter (Casiez et al., 2012): a low-pass
/// whose cutoff rises with speed, so a still body is held steady and a moving
/// one is followed without the lag a fixed filter would add.
///
/// Uses only `+ - * /`, deliberately. The Kotlin port must produce the same
/// bits, and arithmetic is the part of IEEE 754 every platform agrees on.
class LandmarkSmoother {
  final List<_Axis> _x = List<_Axis>.generate(Lm.count, (_) => _Axis());
  final List<_Axis> _y = List<_Axis>.generate(Lm.count, (_) => _Axis());
  int? _lastMs;

  void reset() {
    _lastMs = null;
    for (var i = 0; i < Lm.count; i++) {
      _x[i].reset();
      _y[i].reset();
    }
  }

  /// The frame with x and y filtered. Confidence passes through untouched:
  /// it gates frames, and a smoothed gate would hide exactly the dropouts the
  /// grace window exists to handle.
  PoseFrame smooth(PoseFrame frame) {
    final last = _lastMs;
    final dt = last == null ? 0.0 : (frame.timestampMs - last) / 1000;
    _lastMs = frame.timestampMs;

    return PoseFrame(
      timestampMs: frame.timestampMs,
      landmarks: <Landmark>[
        for (var i = 0; i < Lm.count; i++) _landmark(i, frame[i], dt),
      ],
    );
  }

  Landmark _landmark(int i, Landmark raw, double dt) {
    // An absent landmark carries no position worth blending in; when it comes
    // back, it starts fresh rather than sliding in from wherever it was.
    if (raw.confidence < smoothingResetConfidence) {
      _x[i].reset();
      _y[i].reset();
      return raw;
    }
    return Landmark(
      x: _x[i].filter(raw.x, dt),
      y: _y[i].filter(raw.y, dt),
      confidence: raw.confidence,
    );
  }
}

class _Axis {
  double? _value;
  double _speed = 0;

  void reset() {
    _value = null;
    _speed = 0;
  }

  /// Blend factor of a first-order low-pass with the given cutoff.
  static double _alpha(double cutoffHz, double dt) {
    final r = 2 * math.pi * cutoffHz * dt;
    return r / (r + 1);
  }

  double filter(double raw, double dt) {
    final previous = _value;
    if (previous == null || dt <= 0) {
      _value = raw;
      return raw;
    }
    final rawSpeed = (raw - previous) / dt;
    _speed += _alpha(smoothingDerivativeCutoffHz, dt) * (rawSpeed - _speed);
    final magnitude = _speed < 0 ? -_speed : _speed;
    final cutoff = smoothingMinCutoffHz + smoothingBeta * magnitude;
    final value = previous + _alpha(cutoff, dt) * (raw - previous);
    _value = value;
    return value;
  }
}
