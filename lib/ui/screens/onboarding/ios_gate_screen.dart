import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// Shown on iOS below version 26, in place of the whole app.
///
/// The honest screen, deliberately. iOS 26 is the first version that lets an
/// app other than Clock ring like a real alarm; below it the best we could
/// build is a notification the user swipes away, which is precisely the failure
/// the product exists to fix. `docs/04_BUILD_PLAN.md` P3-4 forbids shipping
/// that degraded alarm, so this screen says why instead of pretending.
///
/// It has **no action** — no "continue anyway", no email capture, no store
/// link. Every one of those would be a way to end up with the degraded alarm
/// after all, or a consolation prize for a user who came here to wake up.
class IosGateScreen extends StatelessWidget {
  const IosGateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Space.s5),
          // Scrollable, and centred only when it fits. The users who reach
          // this screen are on old hardware by definition — small displays,
          // often with the system font scaled up — and an explanation that
          // overflows is not an explanation.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    UtilityLabel(
                      IosGateStrings.title,
                      color: colors.sodium,
                      textAlign: TextAlign.center,
                    ),
                    const Gap.s5(),
                    Text(
                      IosGateStrings.body,
                      textAlign: TextAlign.center,
                      style: ReveilleType.body.copyWith(color: colors.chalk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
