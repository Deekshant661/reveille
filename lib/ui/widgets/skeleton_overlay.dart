import 'package:flutter/material.dart';

import '../../domain/rep/joint_angle.dart';
import '../theme/colors.dart';

/// Draws the tracked skeleton over the camera preview.
///
/// The point is not decoration. When a limb's landmarks fall below the
/// confidence floor it greys out, so the user can **see** that they are out of
/// frame rather than being told in words they have to read mid-squat. That is
/// far faster to act on at 5am than any hint string.
///
/// For pushups the non-locked side draws at 20% opacity — an honest signal
/// that those landmarks exist but are not being trusted.
class SkeletonOverlay extends StatelessWidget {
  const SkeletonOverlay({
    required this.landmarks,
    required this.confidenceFloor,
    super.key,
    this.lockedSide,
  });

  /// Flattened `[x, y, confidence] * 33`, normalised 0..1.
  final List<double> landmarks;

  final double confidenceFloor;

  /// When set, the other side draws faint.
  final String? lockedSide;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return IgnorePointer(
      child: CustomPaint(
        painter: SkeletonPainter(
          landmarks: landmarks,
          confidenceFloor: confidenceFloor,
          lockedSide: lockedSide,
          tracked: colors.sodium,
          untracked: colors.chalkMute,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class SkeletonPainter extends CustomPainter {
  SkeletonPainter({
    required this.landmarks,
    required this.confidenceFloor,
    required this.tracked,
    required this.untracked,
    this.lockedSide,
  });

  final List<double> landmarks;
  final double confidenceFloor;
  final String? lockedSide;
  final Color tracked;
  final Color untracked;

  static const double boneWidth = 2;
  static const double jointRadius = 3;

  /// Per the design system: tracked limbs at 60% sodium.
  static const double trackedOpacity = 0.6;

  /// The non-locked side of a pushup.
  static const double untrustedOpacity = 0.2;

  /// The bones worth drawing. Face landmarks are omitted deliberately — they
  /// add clutter and none of them are used for counting.
  static const List<(int, int)> bones = <(int, int)>[
    (Lm.leftShoulder, Lm.rightShoulder),
    (Lm.leftShoulder, Lm.leftElbow),
    (Lm.leftElbow, Lm.leftWrist),
    (Lm.rightShoulder, Lm.rightElbow),
    (Lm.rightElbow, Lm.rightWrist),
    (Lm.leftShoulder, Lm.leftHip),
    (Lm.rightShoulder, Lm.rightHip),
    (Lm.leftHip, Lm.rightHip),
    (Lm.leftHip, Lm.leftKnee),
    (Lm.leftKnee, Lm.leftAnkle),
    (Lm.rightHip, Lm.rightKnee),
    (Lm.rightKnee, Lm.rightAnkle),
  ];

  static const Set<int> _leftIndices = <int>{
    Lm.leftShoulder,
    Lm.leftElbow,
    Lm.leftWrist,
    Lm.leftHip,
    Lm.leftKnee,
    Lm.leftAnkle,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (landmarks.length < Lm.count * 3) return;

    for (final (a, b) in bones) {
      final pa = _point(a, size);
      final pb = _point(b, size);
      if (pa == null || pb == null) continue;

      canvas.drawLine(
        pa,
        pb,
        Paint()
          ..color = _colourFor(<int>[a, b])
          ..strokeWidth = boneWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 0; i < Lm.count; i++) {
      if (!_isDrawn(i)) continue;
      final p = _point(i, size);
      if (p == null) continue;

      canvas.drawCircle(p, jointRadius, Paint()..color = _colourFor(<int>[i]));
    }
  }

  bool _isDrawn(int index) =>
      bones.any((bone) => bone.$1 == index || bone.$2 == index);

  Offset? _point(int index, Size size) {
    final x = landmarks[index * 3];
    final y = landmarks[index * 3 + 1];
    final confidence = landmarks[index * 3 + 2];

    // A landmark the detector did not find at all sits at the origin with zero
    // confidence; drawing it would put a joint in the corner of the screen.
    if (confidence <= 0) return null;

    return Offset(x * size.width, y * size.height);
  }

  /// Sodium when tracked, grey when below the floor, faint when on the side
  /// we have chosen not to trust.
  Color _colourFor(List<int> indices) {
    var lowest = 1.0;
    for (final i in indices) {
      final c = landmarks[i * 3 + 2];
      if (c < lowest) lowest = c;
    }

    if (lockedSide != null) {
      final isLeft = indices.every(_leftIndices.contains);
      final isRight = indices.every((i) => !_leftIndices.contains(i));
      final onLockedSide =
          (lockedSide == 'left' && isLeft) ||
          (lockedSide == 'right' && isRight);

      if (!onLockedSide && (isLeft || isRight)) {
        return untracked.withValues(alpha: untrustedOpacity);
      }
    }

    return lowest >= confidenceFloor
        ? tracked.withValues(alpha: trackedOpacity)
        : untracked.withValues(alpha: trackedOpacity);
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.landmarks != landmarks || old.lockedSide != lockedSide;
}
