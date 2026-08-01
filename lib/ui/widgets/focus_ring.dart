import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/spacing.dart';

/// Draws the design system's focus indicator around [child] when it is
/// focused: a 2px `sodium` ring at 2px offset.
///
/// Every interactive component in the library routes its focus decoration
/// through this, so the indicator is identical everywhere and cannot be
/// forgotten on a new control. The quality floor in docs/03_DESIGN_SYSTEM.md
/// lists visible focus indicators as non-negotiable.
class FocusRing extends StatelessWidget {
  const FocusRing({
    required this.focused,
    required this.borderRadius,
    required this.child,
    super.key,
  });

  final bool focused;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!focused) return child;

    final colors = ReveilleColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(
          Radius.circular(borderRadius.topLeft.x + Sizes.focusRingOffset),
        ),
        border: Border.all(color: colors.sodium, width: Sizes.focusRingWidth),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Sizes.focusRingOffset),
        child: child,
      ),
    );
  }
}
