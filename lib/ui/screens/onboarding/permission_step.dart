import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../../platform/permissions_channel.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// One screen of the permission wizard.
///
/// Deliberately one permission per screen. A single list of six toggles is
/// faster to build and much worse to use: it gives the user no room to explain
/// *why* each one is needed, and the reason is the whole point. This app is
/// asking for the camera, and the answer to "why should I let you?" has to
/// arrive before the system dialog does, not after.
class PermissionStepScreen extends StatelessWidget {
  const PermissionStepScreen({
    required this.kind,
    required this.stepNumber,
    required this.totalSteps,
    required this.onAllow,
    super.key,
    this.oemProfile = OemProfile.generic,
    this.granted = false,
    this.onSkip,
    this.onWhy,
  });

  final PermissionKind kind;
  final int stepNumber;
  final int totalSteps;
  final VoidCallback onAllow;

  /// Only meaningful for [PermissionKind.oemAutostart].
  final OemProfile oemProfile;

  final bool granted;

  /// Null on a required step. The camera has no skip, because skipping it
  /// produces an alarm that cannot be silenced.
  final VoidCallback? onSkip;

  final VoidCallback? onWhy;

  /// The copy for this step, with the OEM screen swapping in vendor-specific
  /// instructions.
  ({String title, String body, String action}) get copy {
    final base = OnboardingStrings.permissionCopy[kind.name]!;
    if (kind != PermissionKind.oemAutostart) return base;

    return (
      title: base.title,
      body: OnboardingStrings.oemCopy(oemProfile.name),
      action: base.action,
    );
  }

  /// What the user loses by declining. Stated plainly rather than implied.
  String get consequence => switch (kind) {
    PermissionKind.camera => OnboardingStrings.consequenceCamera,
    PermissionKind.notifications => OnboardingStrings.consequenceNotifications,
    PermissionKind.exactAlarm => OnboardingStrings.consequenceExactAlarm,
    PermissionKind.fullScreenIntent => OnboardingStrings.consequenceFsi,
    PermissionKind.batteryExemption => OnboardingStrings.consequenceBattery,
    PermissionKind.oemAutostart => OnboardingStrings.consequenceOem,
  };

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final text = copy;

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Space.s5),
                children: <Widget>[
                  UtilityLabel(
                    OnboardingStrings.stepLabel(stepNumber, totalSteps),
                  ),
                  const Gap.s5(),
                  Text(
                    text.title,
                    style: ReveilleType.display.copyWith(color: colors.chalk),
                  ),
                  const Gap.s4(),
                  Text(
                    text.body,
                    style: ReveilleType.body.copyWith(color: colors.chalk),
                  ),
                  const Gap.s4(),
                  Text(
                    consequence,
                    style: ReveilleType.bodySm.copyWith(
                      color: colors.chalkMute,
                    ),
                  ),

                  // The privacy promise sits on the camera screen specifically,
                  // because that is the one permission a user is right to be
                  // suspicious of, and the moment they are deciding is the only
                  // moment the promise is worth anything.
                  if (kind == PermissionKind.camera) ...<Widget>[
                    const Gap.s5(),
                    const Hairline(),
                    const Gap.s4(),
                    Text(
                      OnboardingStrings.cameraPrivacy,
                      style: ReveilleType.body.copyWith(color: colors.sodium),
                    ),
                  ],

                  if (granted) ...<Widget>[
                    const Gap.s5(),
                    UtilityLabel(OnboardingStrings.granted, color: colors.moss),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: Column(
                children: <Widget>[
                  SodiumButton(
                    label: granted ? OnboardingStrings.next : text.action,
                    onPressed: onAllow,
                  ),
                  if (onWhy != null) ...<Widget>[
                    const Gap.s2(),
                    GhostButton(
                      label: OnboardingStrings.whyRequired,
                      onPressed: onWhy,
                    ),
                  ],
                  if (onSkip != null) ...<Widget>[
                    const Gap.s2(),
                    GhostButton(
                      label: OnboardingStrings.skip,
                      onPressed: onSkip,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
