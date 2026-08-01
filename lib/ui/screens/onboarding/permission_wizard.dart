import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/log.dart';
import '../../../platform/permissions_channel.dart';
import 'permission_step.dart';

/// Drives the six permission screens in order.
///
/// Holds the sequence and the current index; each screen is a
/// [PermissionStepScreen]. Split from the step widget so the *order* and the
/// *skipping rules* are testable without pumping six widgets.
class PermissionWizard extends StatefulWidget {
  const PermissionWizard({
    required this.onFinished,
    super.key,
    this.channel = const PermissionsChannel(),
    this.initialStatus,
  });

  /// Called once the last step is passed. The caller moves on to the test
  /// alarm in P1-13.
  final VoidCallback onFinished;

  final PermissionsChannel channel;

  /// Injectable so a widget test does not need a live channel.
  final PermissionStatus? initialStatus;

  /// The wizard's fixed order.
  static const List<PermissionKind> steps = <PermissionKind>[
    PermissionKind.camera,
    PermissionKind.notifications,
    PermissionKind.exactAlarm,
    PermissionKind.fullScreenIntent,
    PermissionKind.batteryExemption,
    PermissionKind.oemAutostart,
  ];

  @override
  State<PermissionWizard> createState() => _PermissionWizardState();
}

class _PermissionWizardState extends State<PermissionWizard> {
  int _index = 0;
  late PermissionStatus _status =
      widget.initialStatus ?? const PermissionStatus();

  @override
  void initState() {
    super.initState();
    if (widget.initialStatus == null) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final result = await widget.channel.status();
    final value = result.valueOrNull;
    if (value != null && mounted) setState(() => _status = value);
  }

  PermissionKind get _current => PermissionWizard.steps[_index];

  void _advance() {
    if (_index >= PermissionWizard.steps.length - 1) {
      widget.onFinished();
      return;
    }
    setState(() => _index++);
  }

  Future<void> _allow() async {
    final kind = _current;

    // Already granted: the button reads "Continue", so re-requesting would be
    // a system no-op at best and, on some vendors, a second dialog the user
    // has to dismiss for a permission they already gave.
    if (_status.isGranted(kind)) {
      _advance();
      return;
    }

    // The last three are settings-screen round trips rather than system
    // dialogs — there is no in-app grant for a battery exemption or an OEM
    // autostart toggle, so the honest thing is to open the screen and let the
    // user come back.
    if (kind == PermissionKind.batteryExemption ||
        kind == PermissionKind.oemAutostart) {
      await widget.channel.openSettings(kind.settingsTarget);
      await _refresh();
      _advance();
      return;
    }

    final result = await widget.channel.request(kind);
    if (result.isErr) {
      AppLog.warn(
        'Could not request ${kind.name}; continuing anyway', // copy-ignore: log
        name: 'onboarding',
      );
    }
    await _refresh();
    _advance();
  }

  @override
  Widget build(BuildContext context) {
    final kind = _current;

    return PermissionStepScreen(
      key: ValueKey<PermissionKind>(kind),
      kind: kind,
      stepNumber: _index + 1,
      totalSteps: PermissionWizard.steps.length,
      oemProfile: _status.oemProfile,
      granted: _status.isGranted(kind),
      onAllow: () => unawaited(_allow()),
      // A required permission has no skip. Everything else does, because a
      // user who is told six things are all mandatory stops reading by the
      // third one.
      onSkip: kind.isRequired ? null : _advance,
    );
  }
}
