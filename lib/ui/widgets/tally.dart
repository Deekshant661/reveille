import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/motion.dart';
import '../theme/spacing.dart';

/// Chalk tally marks in five-bar gates — the one thing the app is remembered
/// by.
///
/// Earned marks are drawn in `chalk`; the remaining target is pre-drawn in
/// `sodiumDim` at 20% so the user can see how far they have to go rather than
/// counting in their head at 5am.
///
/// Each stroke carries a small random jitter in its endpoints and width, so
/// the marks look drawn rather than printed. The jitter is **seeded per
/// session**: a `Random()` reseeded on every build would make the whole wall
/// crawl on every frame, which at 128px counter size beside it would be
/// nauseating. The same seed always produces the same wall.
class Tally extends StatefulWidget {
  const Tally({
    required this.completed,
    required this.target,
    super.key,
    this.seed = 0,
    this.strokeHeight = _defaultStrokeHeight,
  });

  final int completed;
  final int target;

  /// Per-session seed. The mission screen passes something stable for the
  /// duration of one mission.
  final int seed;

  final double strokeHeight;

  static const double _defaultStrokeHeight = 44;

  /// Marks per gate: four verticals and a diagonal strike.
  static const int marksPerGate = 5;

  @override
  State<Tally> createState() => _TallyState();
}

class _TallyState extends State<Tally> with SingleTickerProviderStateMixin {
  late final AnimationController _stroke = AnimationController(
    vsync: this,
    duration: Motion.tallyStroke,
  );

  /// Drives the single moss flash on completion.
  late final CurvedAnimation _flash = CurvedAnimation(
    parent: _stroke,
    curve: Curves.easeOut,
  );

  int _drawnCount = 0;

  @override
  void initState() {
    super.initState();
    _drawnCount = widget.completed;
  }

  @override
  void didUpdateWidget(Tally old) {
    super.didUpdateWidget(old);

    if (widget.completed != old.completed) {
      _drawnCount = old.completed;
      final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

      if (reduced) {
        // Instant, not merely faster. Someone who has asked for reduced motion
        // still needs to see the count.
        setState(() => _drawnCount = widget.completed);
      } else {
        _stroke.forward(from: 0).then((_) {
          if (mounted) setState(() => _drawnCount = widget.completed);
        });
      }
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    _stroke.dispose();
    super.dispose();
  }

  bool get _isComplete =>
      widget.target > 0 && widget.completed >= widget.target;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return AnimatedBuilder(
      animation: _stroke,
      builder: (context, _) => CustomPaint(
        painter: TallyPainter(
          completed: widget.completed,
          target: widget.target,
          seed: widget.seed,
          strokeProgress: _stroke.value,
          previousCompleted: _drawnCount,
          earned: colors.chalk,
          pending: colors.sodiumDim,
          celebrate: colors.moss,
          flash: _isComplete ? _flash.value : 0,
        ),
        size: Size.infinite,
      ),
    );
  }
}

/// Draws the wall.
///
/// Split out and public so the layout maths can be tested and golden-compared
/// without pumping an animation.
class TallyPainter extends CustomPainter {
  TallyPainter({
    required this.completed,
    required this.target,
    required this.seed,
    required this.earned,
    required this.pending,
    required this.celebrate,
    this.strokeProgress = 1,
    this.previousCompleted = 0,
    this.flash = 0,
  });

  final int completed;
  final int target;
  final int seed;

  /// 0..1 as the newest mark draws on. The stroke draws from one end to the
  /// other rather than fading — a fade reads as a rendering artefact, a
  /// stroke reads as a hand.
  final double strokeProgress;

  final int previousCompleted;

  /// 0..1 single flash to `moss` when the last mark lands.
  final double flash;

  final Color earned;
  final Color pending;
  final Color celebrate;

  static const double _gateWidth = 52;
  static const double _markSpacing = 9;
  static const double _gateGap = Space.s4;

  @override
  void paint(Canvas canvas, Size size) {
    if (target <= 0) return;

    final random = math.Random(seed);
    final gates = (target / Tally.marksPerGate).ceil();
    final strokeHeight = math.min(size.height, 44.0);

    var x = 0.0;
    var y = 0.0;
    var index = 0;

    for (var gate = 0; gate < gates; gate++) {
      // Wrap to a new row when the next gate would overflow.
      if (x + _gateWidth > size.width && x > 0) {
        x = 0;
        y += strokeHeight + Space.s3;
      }

      final inThisGate = math.min(
        Tally.marksPerGate,
        target - gate * Tally.marksPerGate,
      );

      for (var mark = 0; mark < inThisGate; mark++) {
        final isEarned = index < completed;
        final isNewest =
            index == completed - 1 && completed > previousCompleted;
        final isDiagonal = mark == Tally.marksPerGate - 1;

        // Every mark consumes jitter whether drawn or not, so a mark's
        // wobble does not change as the count rises.
        final jx = (random.nextDouble() - 0.5) * 2.2;
        final jy = (random.nextDouble() - 0.5) * 2.2;
        final width = 2.2 + random.nextDouble() * 1.1;

        final paint = Paint()
          ..color = isEarned
              ? Color.lerp(earned, celebrate, flash)!
              : pending.withValues(alpha: 0.2)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

        // The newest mark animates on; everything else is already there.
        final progress = isEarned ? (isNewest ? strokeProgress : 1.0) : 1.0;

        if (isDiagonal) {
          _drawDiagonal(canvas, paint, x, y, strokeHeight, jx, jy, progress);
        } else {
          _drawVertical(
            canvas,
            paint,
            x + mark * _markSpacing,
            y,
            strokeHeight,
            jx,
            jy,
            progress,
          );
        }

        index++;
      }

      x += _gateWidth + _gateGap;
    }
  }

  void _drawVertical(
    Canvas canvas,
    Paint paint,
    double x,
    double y,
    double height,
    double jx,
    double jy,
    double progress,
  ) {
    if (progress <= 0) return;
    final start = Offset(x + jx, y + jy);
    final end = Offset(x + jx * 0.5, y + height * progress + jy);
    canvas.drawLine(start, end, paint);
  }

  /// The strike through the gate, drawn across all four verticals.
  void _drawDiagonal(
    Canvas canvas,
    Paint paint,
    double x,
    double y,
    double height,
    double jx,
    double jy,
    double progress,
  ) {
    if (progress <= 0) return;
    final start = Offset(x - 4 + jx, y + height * 0.85 + jy);
    final fullEnd = Offset(
      x + _markSpacing * 3 + 8 + jx,
      y + height * 0.15 + jy,
    );
    final end = Offset.lerp(start, fullEnd, progress)!;
    canvas.drawLine(start, end, paint);
  }

  @override
  bool shouldRepaint(TallyPainter old) =>
      old.completed != completed ||
      old.target != target ||
      old.seed != seed ||
      old.strokeProgress != strokeProgress ||
      old.flash != flash;
}
