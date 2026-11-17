// Synthetic landmark sequences for the replay harness (tool/replay.dart).
//
// A small 3D stick figure is posed, projected through a camera at a chosen
// yaw, and then degraded with the things a 5am bedroom does to a pose model:
// jitter, confidence loss, short dropouts, an occluded far side. Deterministic
// (fixed seeds), built in memory, never written to disk.
//
// This is weak evidence. The figure moves the way this file says a person
// moves, so it can only catch the failures someone thought to model. It is
// here because there is no recorded corpus yet, not instead of one.
import 'dart:math';

typedef V = ({double lat, double fwd, double up});
typedef Pose = Map<int, V>;

V _v(double lat, double fwd, double up) => (lat: lat, fwd: fwd, up: up);
double _rad(double deg) => deg * pi / 180;

/// Left landmarks are odd indices, right are even, in the 33-point topology.
const _sh = 11, _el = 13, _wr = 15, _hip = 23, _kn = 25, _an = 27;

void _both(Pose p, int leftIndex, V Function(double side) at) {
  p[leftIndex] = at(1);
  p[leftIndex + 1] = at(-1);
}

void _head(Pose p, V nose) {
  p[0] = nose;
  p[2] = _v(nose.lat + 0.02, nose.fwd, nose.up + 0.02);
  p[5] = _v(nose.lat - 0.02, nose.fwd, nose.up + 0.02);
}

/// [q] 0 standing, 1 at the bottom. Angles are the true 3D knee angle.
Pose squat(double q, {double top = 172, double bottom = 85}) {
  final phi = _rad(180 - (top - q * (top - bottom)));
  final sl = 0.35 * phi, tl = 0.65 * phi, tor = 0.45 * phi;
  final kneeFwd = 0.25 * sin(sl), kneeUp = 0.25 * cos(sl);
  final hipFwd = kneeFwd - 0.25 * sin(tl), hipUp = kneeUp + 0.25 * cos(tl);
  final shFwd = hipFwd + 0.30 * sin(tor), shUp = hipUp + 0.30 * cos(tor);
  final p = <int, V>{};
  _both(p, _an, (s) => _v(s * 0.09, 0, 0));
  // Knees track outward as they bend, which is all a front-on camera sees.
  _both(p, _kn, (s) => _v(s * (0.09 + 0.06 * sin(phi)), kneeFwd, kneeUp));
  _both(p, _hip, (s) => _v(s * 0.08, hipFwd, hipUp));
  _both(p, _sh, (s) => _v(s * 0.10, shFwd, shUp));
  _both(p, _el, (s) => _v(s * 0.11, shFwd + 0.10, shUp - 0.12));
  _both(p, _wr, (s) => _v(s * 0.10, shFwd + 0.25, shUp - 0.10));
  _head(p, _v(0, shFwd + 0.03, shUp + 0.12));
  return p;
}

/// [q] 0 arms at sides and feet together, 1 arms overhead and feet apart.
Pose jack(double q, {double armQ = 1, double legQ = 1}) {
  final a = _rad(12 + q * armQ * 153);
  final spread = q * legQ;
  final p = <int, V>{};
  _both(p, _an, (s) => _v(s * (0.07 + 0.20 * spread), 0, 0));
  _both(p, _kn, (s) => _v(s * (0.075 + 0.10 * spread), 0, 0.25));
  _both(p, _hip, (s) => _v(s * 0.08, 0, 0.50));
  _both(p, _sh, (s) => _v(s * 0.10, 0, 0.80));
  _both(p, _el, (s) => _v(s * (0.10 + 0.16 * sin(a)), 0, 0.80 - 0.16 * cos(a)));
  _both(p, _wr, (s) => _v(s * (0.10 + 0.31 * sin(a)), 0, 0.80 - 0.31 * cos(a)));
  _head(p, _v(0, 0, 0.92));
  return p;
}

/// [q] 0 arms extended, 1 chest at the floor. `fwd` runs feet to head.
/// [handUp] raises the hands (incline); [onKnees] pivots at the knee.
Pose pushup(double q, {double handUp = 0, bool onKnees = false}) {
  const upper = 0.16, fore = 0.15;
  final reach = 0.308 - q * 0.128;
  final body = onKnees ? 0.55 : 0.80;
  final shUp = handUp + reach;
  final shFwd = sqrt(body * body - (shUp - 0.03) * (shUp - 0.03));
  V along(double d) => _v(0, shFwd * d / body, 0.03 + (shUp - 0.03) * d / body);
  // Two-link elbow, bending back towards the feet.
  final x = (upper * upper - fore * fore + reach * reach) / (2 * reach);
  final y = sqrt(max(0, upper * upper - x * x));
  final p = <int, V>{};
  V side(V v, double s, double half) => _v(s * half, v.fwd, v.up);
  _both(p, _sh, (s) => _v(s * 0.10, shFwd, shUp));
  _both(p, _wr, (s) => _v(s * 0.10, shFwd, handUp));
  _both(p, _el, (s) => _v(s * 0.12, shFwd - y, shUp - x));
  if (onKnees) {
    _both(p, _kn, (s) => side(along(0), s, 0.08));
    _both(p, _hip, (s) => side(along(0.25), s, 0.08));
    _both(p, _an, (s) => _v(s * 0.08, -0.20, 0.15));
  } else {
    _both(p, _an, (s) => side(along(0), s, 0.08));
    _both(p, _kn, (s) => side(along(0.25), s, 0.08));
    _both(p, _hip, (s) => side(along(0.50), s, 0.08));
  }
  _head(p, _v(0, shFwd + 0.10, shUp + 0.05));
  // Centre the body in shot; it is far wider than it is tall.
  return p.map((i, v) => MapEntry(i, _v(v.lat, v.fwd - body / 2, v.up)));
}

/// What the room and the camera do to the figure.
class Conditions {
  const Conditions({
    this.yaw = 0,
    this.sigma = 0.002,
    this.confidence = 0.92,
    this.farConfidence = 0.85,
    this.dropout = 0,
    this.fps = 24,
    this.scale = 0.75,
  });

  /// Degrees. 0 is the athlete facing the camera, 90 is side-on.
  final double yaw;

  /// Landmark jitter, as a fraction of the frame.
  final double sigma;
  final double confidence;

  /// Confidence of the side away from the camera once the view is side-on.
  final double farConfidence;

  /// Chance per frame of a 1-3 frame burst where two joints lose confidence.
  final double dropout;
  final double fps;
  final double scale;
}

class Clip {
  Clip(this.name, this.exercise, this.truthReps, this.samples);

  final String name;
  final String exercise;
  final int truthReps;
  final List<Map<String, Object?>> samples;
}

/// Renders a motion to samples in the corpus recorder's format.
///
/// [depthAt] gives the pose parameter at a time in ms; [truthAt] the reps
/// completed by then.
Clip render(
  String name,
  String exercise,
  int seed,
  Conditions c, {
  required int durationMs,
  required Pose Function(int ms) poseAt,
  required int Function(int ms) truthAt,
  double Function(int ms)? confidenceAt,
}) {
  final rng = Random(seed);
  double gauss() =>
      sqrt(-2 * log(1 - rng.nextDouble())) * cos(2 * pi * rng.nextDouble());
  final yaw = _rad(c.yaw);
  final sideOn = sin(yaw).abs() > 0.6;
  final samples = <Map<String, Object?>>[];
  var burst = 0;
  var burstJoints = <int>{};
  var t = 0.0;
  while (t < durationMs) {
    final ms = t.round();
    final pose = poseAt(ms);
    if (burst == 0 && rng.nextDouble() < c.dropout) {
      burst = 1 + rng.nextInt(3);
      final joints = pose.keys.toList();
      burstJoints = <int>{
        joints[rng.nextInt(joints.length)],
        joints[rng.nextInt(joints.length)],
      };
    }
    final seen = confidenceAt?.call(ms) ?? 1.0;
    final lm = List<double>.filled(99, 0);
    for (final entry in pose.entries) {
      final i = entry.key;
      final v = entry.value;
      // Odd indices are the athlete's left. The far side is the one turned
      // away from the lens.
      final isLeft = i.isOdd;
      final far = sideOn && i >= 11 && (isLeft == (sin(yaw) > 0));
      final noise = c.sigma * (far ? 2.5 : 1);
      final x =
          0.5 +
          c.scale * (v.lat * cos(yaw) + v.fwd * sin(yaw)) +
          noise * gauss();
      final y = 0.85 - c.scale * v.up + noise * gauss();
      var conf = (far ? c.farConfidence : c.confidence) * seen + 0.04 * gauss();
      if (burst > 0 && burstJoints.contains(i)) conf = 0.2;
      lm[i * 3] = double.parse(x.clamp(0.0, 1.0).toStringAsFixed(4));
      lm[i * 3 + 1] = double.parse(y.clamp(0.0, 1.0).toStringAsFixed(4));
      lm[i * 3 + 2] = double.parse(conf.clamp(0.0, 1.0).toStringAsFixed(3));
    }
    if (burst > 0) burst--;
    samples.add(<String, Object?>{'t': ms, 'lm': lm, 'truth': truthAt(ms)});
    // Real frame intervals wobble with inference time.
    t += 1000 / c.fps * (0.75 + 0.5 * rng.nextDouble());
  }
  return Clip(name, exercise, truthAt(durationMs), samples);
}

/// A set of reps: a still hold, then [reps] cycles of [periodMs] each with a
/// short rest at the top. Returns depth 0..1 at a time, and reps done by then.
class RepPlan {
  const RepPlan(this.reps, this.periodMs, {this.leadMs = 2600});

  final int reps;
  final int periodMs;
  final int leadMs;

  static const _active = 0.82;

  int get durationMs => leadMs + reps * periodMs + 1200;

  double depth(int ms) {
    final since = ms - leadMs;
    if (since < 0 || since >= reps * periodMs) return 0;
    final u = (since % periodMs) / periodMs / _active;
    return u >= 1 ? 0 : 0.5 * (1 - cos(2 * pi * u));
  }

  int truth(int ms) {
    final since = ms - leadMs;
    if (since < 0) return 0;
    final whole = since ~/ periodMs;
    final done = (since % periodMs) / periodMs >= _active ? whole + 1 : whole;
    return done > reps ? reps : done;
  }
}
