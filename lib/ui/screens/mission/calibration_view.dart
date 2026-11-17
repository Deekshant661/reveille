import 'package:flutter/material.dart';

import '../../../domain/models/mission.dart';
import '../../../l10n/strings.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// Shown while the engine is calibrating, over the camera preview.
///
/// The silhouette **fills** with sodium as alignment holds, rather than
/// flipping between pass and fail. Continuous feedback is what tells a user
/// whether the small adjustment they just made helped, and for pushups it is
/// the only feedback available — you cannot tap a screen from a plank, so
/// holding the position *is* the confirmation.
///
/// Lays out inside whatever the caller gives it — `MissionScreen` owns the
/// `SafeArea` and padding, because the abort control lives below this view and
/// the two have to share one column.
/// How far through the stable hold "in position" starts being shown. Not 1.0:
/// the engine starts counting the instant the hold completes, so a message
/// that waited for 1.0 would never be on screen long enough to read.
const double _almostHeld = 0.6;

class CalibrationView extends StatelessWidget {
  const CalibrationView({
    required this.exercise,
    required this.holdProgress,
    super.key,
    this.hint,
  });

  final ExerciseType exercise;

  /// 0..1 towards the stable hold.
  final double holdProgress;

  /// Current guidance key, mapped to copy here.
  final String? hint;

  /// Not `exercise.isPushup`: that getter deliberately excludes floorPushup,
  /// because the pushup calibration checks read shoulders and hips and the
  /// flat-phone mode only ever sees a face. The drawing is a different
  /// question — the athlete is in a pushup either way, and showing them an
  /// upright standing figure told them to do the wrong thing.
  bool get _isProne =>
      exercise.isPushup || exercise == ExerciseType.floorPushup;

  /// Where to put the phone, for this exercise. Every exercise has an answer;
  /// "stand in front of the camera" is not one a half-asleep person can act
  /// on, and bad placement is the single biggest cause of a set that will not
  /// start.
  (String, String, String) get _placement => switch (exercise) {
    ExerciseType.floorPushup => (
      MissionStrings.flatTitle,
      MissionStrings.flatBody,
      MissionStrings.flatSuggestion,
    ),
    ExerciseType.pushup ||
    ExerciseType.kneePushup ||
    ExerciseType.inclinePushup => (
      MissionStrings.propTitle,
      MissionStrings.propBody,
      MissionStrings.propSuggestion,
    ),
    ExerciseType.jumpingJack => (
      MissionStrings.jackTitle,
      MissionStrings.jackBody,
      MissionStrings.jackSuggestion,
    ),
    ExerciseType.squat => (
      MissionStrings.squatTitle,
      MissionStrings.squatBody,
      MissionStrings.squatSuggestion,
    ),
  };

  /// The hold is the only moment the app knows something the user does not:
  /// that it can see them. Saying so is what turns a camera staring back at
  /// someone into an instruction they can follow.
  String get _heading {
    if (holdProgress <= 0) return MissionStrings.getInPosition;
    if (holdProgress >= _almostHeld) return MissionStrings.inPosition;
    return MissionStrings.holdStill;
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final guidance = HintStrings.of(hint) ?? MissionStrings.getInPosition;
    final (title, body, suggestion) = _placement;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UtilityLabel(
          _heading,
          color: colors.sodium,
          textAlign: TextAlign.center,
        ),
        const Gap.s5(),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _isProne ? 1.8 : 0.5,
              child: CustomPaint(
                painter: SilhouettePainter(
                  prone: _isProne,
                  fill: holdProgress,
                  outline: colors.sodium,
                  filled: colors.sodium,
                  complete: colors.moss,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        const Gap.s4(),
        _PlacementCard(title: title, body: body, suggestion: suggestion),
        const Gap.s4(),
        Text(
          guidance,
          textAlign: TextAlign.center,
          style: ReveilleType.body.copyWith(color: colors.sodium),
        ),
      ],
    );
  }
}

/// The concrete placement advice from docs/06_PUSHUP_STRATEGY.md.
///
/// Named props, deliberately: "prop your phone up" is useless advice at 5am,
/// and placement is the single biggest lever on pushup accuracy.
class _PlacementCard extends StatelessWidget {
  const _PlacementCard({
    required this.title,
    required this.body,
    required this.suggestion,
  });

  final String title;
  final String body;
  final String suggestion;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slate,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: ReveilleType.bodyStrong.copyWith(color: colors.chalk),
            ),
            const Gap.s2(),
            Text(
              body,
              style: ReveilleType.bodySm.copyWith(color: colors.chalk),
            ),
            const Gap.s2(),
            Text(
              suggestion,
              style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the framing guide, filling from the bottom as the hold progresses.
class SilhouettePainter extends CustomPainter {
  SilhouettePainter({
    required this.prone,
    required this.fill,
    required this.outline,
    required this.filled,
    required this.complete,
  });

  final bool prone;

  /// 0..1.
  final double fill;

  final Color outline;
  final Color filled;
  final Color complete;

  static const double outlineOpacity = 0.3;
  static const double fillOpacity = 0.35;

  @override
  void paint(Canvas canvas, Size size) {
    final path = prone ? _pronePath(size) : _uprightPath(size);
    final done = fill >= 1;

    canvas.drawPath(
      path,
      Paint()
        ..color = (done ? complete : outline).withValues(alpha: outlineOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );

    if (fill <= 0) return;

    // Fills bottom-up, so the motion reads as something completing rather than
    // draining.
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, size.height * (1 - fill), size.width, size.height),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = (done ? complete : filled).withValues(alpha: fillOpacity)
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  /// A standing figure, for squats and jumping jacks.
  Path _uprightPath(Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    return Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, h * 0.09), radius: w * 0.13))
      ..moveTo(cx - w * 0.20, h * 0.22)
      ..lineTo(cx + w * 0.20, h * 0.22)
      ..lineTo(cx + w * 0.16, h * 0.52)
      ..lineTo(cx + w * 0.20, h * 0.98)
      ..lineTo(cx + w * 0.04, h * 0.98)
      ..lineTo(cx, h * 0.60)
      ..lineTo(cx - w * 0.04, h * 0.98)
      ..lineTo(cx - w * 0.20, h * 0.98)
      ..lineTo(cx - w * 0.16, h * 0.52)
      ..close();
  }

  /// A prone figure at the diagonal placement the strategy doc asks for.
  Path _pronePath(Size size) {
    final w = size.width;
    final h = size.height;

    return Path()
      ..addOval(
        Rect.fromCircle(center: Offset(w * 0.13, h * 0.42), radius: h * 0.11),
      )
      ..moveTo(w * 0.22, h * 0.34)
      ..lineTo(w * 0.78, h * 0.46)
      ..lineTo(w * 0.95, h * 0.72)
      ..lineTo(w * 0.86, h * 0.76)
      ..lineTo(w * 0.72, h * 0.56)
      ..lineTo(w * 0.24, h * 0.50)
      // The supporting arm, straight down to the floor.
      ..moveTo(w * 0.26, h * 0.40)
      ..lineTo(w * 0.30, h * 0.82)
      ..moveTo(w * 0.30, h * 0.82)
      ..lineTo(w * 0.20, h * 0.82);
  }

  @override
  bool shouldRepaint(SilhouettePainter old) =>
      old.fill != fill || old.prone != prone;
}
