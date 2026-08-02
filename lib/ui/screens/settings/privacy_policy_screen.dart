import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// The privacy policy, in the app.
///
/// Rendered rather than linked. The app has no internet permission, so a link
/// would not open anything, and hosting a page would mean the one place the
/// privacy story lives is a server we would then have to keep alive. Every
/// competitor links out; this one does not need to.
///
/// The content comes from [PrivacyStrings.sections] so the screen and the
/// exported `docs/PRIVACY_POLICY.md` cannot drift apart — a policy that says
/// one thing in the store listing and another in the app is worse than either.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      appBar: AppBar(
        backgroundColor: colors.ink,
        leading: onBack == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                color: colors.chalk,
                onPressed: onBack,
                tooltip: PrivacyStrings.back,
              ),
        title: const UtilityLabel(PrivacyStrings.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.s5),
          children: <Widget>[
            Text(
              PrivacyStrings.updated,
              style: ReveilleType.label.copyWith(color: colors.chalkMute),
            ),
            const Gap.s4(),
            Text(
              PrivacyStrings.summary,
              style: ReveilleType.body.copyWith(color: colors.chalk),
            ),
            const Gap.s5(),
            for (final (heading, body) in PrivacyStrings.sections) ...<Widget>[
              const Hairline(),
              const Gap.s4(),
              UtilityLabel(heading, color: colors.sodium),
              const Gap.s3(),
              Text(
                body,
                style: ReveilleType.bodySm.copyWith(color: colors.chalk),
              ),
              const Gap.s5(),
            ],
          ],
        ),
      ),
    );
  }
}
