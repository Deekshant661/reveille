import 'dart:math' as math;

import 'joint_angle.dart';

/// How far the hands moved during one rep, in shoulder widths.
///
/// In a pushup the hands are planted on the floor, and with the phone flat on
/// the floor too, they barely move in the picture. Moving only the hands bends
/// the elbow just as much as a pushup does — and the elbow is all the
/// flat-phone mode reads, so waving the arms was being counted.
///
/// Recorded sets separate the two by about ten times: real reps move the
/// wrists 0.02 to 0.08 shoulder widths, hand-only "reps" 0.60 to 2.04.
///
/// Measured over the 10th to 90th percentile of positions, and only from
/// landmarks the model actually returned, so one glitched or absent frame
/// cannot make planted hands look like they travelled.
class PlantedHands {
  final List<double> _lx = <double>[];
  final List<double> _ly = <double>[];
  final List<double> _rx = <double>[];
  final List<double> _ry = <double>[];
  final List<double> _widths = <double>[];

  void reset() {
    _lx.clear();
    _ly.clear();
    _rx.clear();
    _ry.clear();
    _widths.clear();
  }

  static bool _seen(Landmark l) => l.isReliable && !(l.x == 0 && l.y == 0);

  void observe(PoseFrame frame) {
    final ls = frame[Lm.leftShoulder];
    final rs = frame[Lm.rightShoulder];
    if (_seen(ls) && _seen(rs)) {
      final dx = ls.x - rs.x;
      final dy = ls.y - rs.y;
      _widths.add(math.sqrt(dx * dx + dy * dy));
    }
    final lw = frame[Lm.leftWrist];
    if (_seen(lw)) {
      _lx.add(lw.x);
      _ly.add(lw.y);
    }
    final rw = frame[Lm.rightWrist];
    if (_seen(rw)) {
      _rx.add(rw.x);
      _ry.add(rw.y);
    }
  }

  static double _span(List<double> v) {
    final s = List<double>.of(v)..sort();
    final n = s.length;
    return s[(9 * n) ~/ 10 >= n ? n - 1 : (9 * n) ~/ 10] - s[n ~/ 10];
  }

  static double? _hand(List<double> xs, List<double> ys, double width) {
    if (xs.length < 3) return null;
    final dx = _span(xs);
    final dy = _span(ys);
    return math.sqrt(dx * dx + dy * dy) / width;
  }

  /// The further-travelled hand, in shoulder widths. Null when too little was
  /// seen to say — the rep is then judged on the elbow alone, as before.
  double? get travel {
    if (_widths.isEmpty) return null;
    final w = (List<double>.of(_widths)..sort())[_widths.length ~/ 2];
    if (w < 1e-6) return null;
    final l = _hand(_lx, _ly, w);
    final r = _hand(_rx, _ry, w);
    if (l == null) return r;
    if (r == null) return l;
    return l > r ? l : r;
  }
}
