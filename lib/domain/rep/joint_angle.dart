import 'dart:math' as math;

/// A single pose landmark in normalised image coordinates.
///
/// [x] and [y] are 0..1 relative to frame width and height. [confidence] is the
/// detector's own certainty and is the gate we use before trusting any angle
/// derived from this point — an occluded landmark is often reported with
/// plausible coordinates and low confidence, so ignoring confidence is the
/// single easiest way to count reps that never happened.
class Landmark {
  const Landmark({required this.x, required this.y, required this.confidence});

  final double x;
  final double y;
  final double confidence;

  bool get isReliable => confidence >= 0.5;
}

/// Named landmark indices, matching the 33-point BlazePose / ML Kit topology.
/// Both platforms emit this ordering, which is why the ports stay in sync.
abstract final class Lm {
  static const int nose = 0;
  static const int leftEye = 2;
  static const int rightEye = 5;
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftElbow = 13;
  static const int rightElbow = 14;
  static const int leftWrist = 15;
  static const int rightWrist = 16;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
  static const int count = 33;

  /// Short labels for the tuning HUD's confidence table.
  ///
  /// Abbreviated on purpose: the HUD has to be read at a glance from a metre
  /// away, mid-pushup, and "L.SHLD" is legible at a size "left shoulder" is
  /// not. Debug-only, which is why it is not in `l10n/strings.dart` with the
  /// copy a user actually sees.
  static const Map<int, String> shortNames = <int, String>{
    nose: 'NOSE',
    leftEye: 'L.EYE',
    rightEye: 'R.EYE',
    leftShoulder: 'L.SHLD',
    rightShoulder: 'R.SHLD',
    leftElbow: 'L.ELB',
    rightElbow: 'R.ELB',
    leftWrist: 'L.WRST',
    rightWrist: 'R.WRST',
    leftHip: 'L.HIP',
    rightHip: 'R.HIP',
    leftKnee: 'L.KNEE',
    rightKnee: 'R.KNEE',
    leftAnkle: 'L.ANK',
    rightAnkle: 'R.ANK',
  };

  static String label(int index) => shortNames[index] ?? '#$index';
}

/// One frame of pose output with the timestamp it was captured at.
///
/// Timestamps come from the native capture pipeline, not from Dart, because
/// rep duration gating needs capture time rather than delivery time — event
/// delivery is throttled to 10Hz and would otherwise distort every measurement.
class PoseFrame {
  const PoseFrame({required this.landmarks, required this.timestampMs});

  final List<Landmark> landmarks;
  final int timestampMs;

  Landmark operator [](int index) => landmarks[index];

  /// Lowest confidence across the given indices. Used as the frame-level gate.
  double minConfidence(Iterable<int> indices) {
    var lowest = 1.0;
    for (final i in indices) {
      final c = landmarks[i].confidence;
      if (c < lowest) lowest = c;
    }
    return lowest;
  }
}

/// Interior angle at [b], in degrees, formed by points [a]-[b]-[c].
///
/// Returns null when the points are degenerate (coincident), which happens with
/// occluded landmarks that the detector collapses onto each other. Returning
/// null rather than NaN forces callers to handle the case explicitly.
double? angleAt(Landmark a, Landmark b, Landmark c) {
  final v1x = a.x - b.x;
  final v1y = a.y - b.y;
  final v2x = c.x - b.x;
  final v2y = c.y - b.y;

  final mag1 = math.sqrt(v1x * v1x + v1y * v1y);
  final mag2 = math.sqrt(v2x * v2x + v2y * v2y);

  const epsilon = 1e-6;
  if (mag1 < epsilon || mag2 < epsilon) return null;

  final dot = v1x * v2x + v1y * v2y;
  var cosine = dot / (mag1 * mag2);

  // Guard against floating point drift pushing us outside acos' domain.
  if (cosine > 1.0) cosine = 1.0;
  if (cosine < -1.0) cosine = -1.0;

  return math.acos(cosine) * 180.0 / math.pi;
}

/// Euclidean distance between two landmarks in normalised coordinates.
double distance(Landmark a, Landmark b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

/// Midpoint of two landmarks, confidence taken as the lower of the two.
Landmark midpoint(Landmark a, Landmark b) => Landmark(
  x: (a.x + b.x) / 2,
  y: (a.y + b.y) / 2,
  confidence: math.min(a.confidence, b.confidence),
);
