import 'dart:async';

import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../../platform/permissions_channel.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';

/// Re-raises an alarm-critical permission that is missing *now*.
///
/// The wizard only asks once, at onboarding. A skipped step, or a permission
/// the OS or a vendor revoked later, then failed silently: on the CPH2613 full
/// screen intent was denied and alarms never took over the lock screen, with
/// nothing in the app saying so. Re-checked on every resume, so returning
/// from Settings clears it.
class PermissionBanner extends StatefulWidget {
  const PermissionBanner({
    super.key,
    this.channel = const PermissionsChannel(),
  });

  final PermissionsChannel channel;

  /// In priority order: the first missing one is shown.
  static const List<PermissionKind> checked = <PermissionKind>[
    PermissionKind.notifications,
    PermissionKind.exactAlarm,
    PermissionKind.fullScreenIntent,
    PermissionKind.camera,
  ];

  @override
  State<PermissionBanner> createState() => _PermissionBannerState();
}

class _PermissionBannerState extends State<PermissionBanner>
    with WidgetsBindingObserver {
  PermissionKind? _missing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final status = (await widget.channel.status()).valueOrNull;
    if (status == null || !mounted) return;
    setState(() {
      _missing = PermissionBanner.checked
          .where((k) => !status.isGranted(k))
          .firstOrNull;
    });
  }

  Future<void> _fix(PermissionKind kind) async {
    await widget.channel.request(kind);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final kind = _missing;
    if (kind == null) return const SizedBox.shrink();
    final colors = ReveilleColors.of(context);
    final copy = OnboardingStrings.permissionCopy[kind.name];

    return Container(
      margin: const EdgeInsets.only(bottom: Space.s5),
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: colors.slate,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: colors.rust),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            copy?.title ?? '',
            style: ReveilleType.body.copyWith(color: colors.chalk),
          ),
          const Gap.s2(),
          Text(switch (kind) {
            PermissionKind.notifications =>
              OnboardingStrings.consequenceNotifications,
            PermissionKind.exactAlarm =>
              OnboardingStrings.consequenceExactAlarm,
            PermissionKind.fullScreenIntent => OnboardingStrings.consequenceFsi,
            _ => OnboardingStrings.consequenceCamera,
          }, style: ReveilleType.body.copyWith(color: colors.chalkMute)),
          const Gap.s3(),
          GhostButton(
            label: copy?.action ?? OnboardingStrings.openSettings,
            onPressed: () => unawaited(_fix(kind)),
          ),
        ],
      ),
    );
  }
}
