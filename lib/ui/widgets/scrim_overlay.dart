import 'package:flutter/material.dart';

import '../theme/colors.dart';

/// A vertical ink gradient that keeps text legible over the camera preview.
///
/// The mission screen floats a rep count, a form hint and a tally over whatever
/// the camera happens to be seeing — which at 5am might be a bright window or a
/// white wall. Without a scrim the contrast floor of 4.5:1 cannot be guaranteed
/// against *any* background, and the count has to be readable from three metres
/// away mid-squat. This is the cheapest way to make that true regardless of
/// what is behind it.
///
/// Purely decorative, so it is hidden from the semantics tree.
class ScrimOverlay extends StatelessWidget {
  const ScrimOverlay({
    super.key,
    this.child,
    this.topOpacity = 0.75,
    this.midOpacity = 0.25,
    this.bottomOpacity = 0.85,
  });

  final Widget? child;

  /// Strong at the top, where the count and label sit.
  final double topOpacity;

  /// Weak through the middle, so the user can still see themselves.
  final double midOpacity;

  /// Strong at the bottom, behind the tally and the abort control.
  final double bottomOpacity;

  @override
  Widget build(BuildContext context) {
    final ink = ReveilleColors.of(context).ink;

    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              ink.withValues(alpha: topOpacity),
              ink.withValues(alpha: midOpacity),
              ink.withValues(alpha: midOpacity),
              ink.withValues(alpha: bottomOpacity),
            ],
            stops: const <double>[0, 0.3, 0.6, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}
