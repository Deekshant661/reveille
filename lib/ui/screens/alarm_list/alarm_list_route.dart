import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../router.dart';
import '../../theme/colors.dart';
import 'alarm_list_screen.dart';

/// The home route, and the first-run gate.
///
/// `onboardingComplete` has been persisted in settings since P1-2 and nothing
/// ever read it, so the permission wizard — fully built and widget-tested —
/// was unreachable. A first run landed straight here with no camera
/// permission, no exact-alarm permission and no OEM autostart guidance, which
/// is an app that quietly fails to wake you.
///
/// The redirect lives in a widget rather than GoRouter's `redirect` callback
/// on purpose: the decision depends on an async settings read, and a router
/// redirect that fires before the first emission would bounce every cold start
/// through onboarding.
class AlarmListRoute extends ConsumerWidget {
  const AlarmListRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    // Hold on ink until settings resolve. Rendering the list first and
    // redirecting a frame later would flash the wrong screen on every cold
    // start; this is one frame of the colour the app is anyway.
    if (!settings.hasValue) {
      return Scaffold(backgroundColor: ReveilleColors.of(context).ink);
    }

    if (!settings.requireValue.onboardingComplete) {
      // Post-frame: navigating during build throws.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(Routes.onboarding);
      });
      return Scaffold(backgroundColor: ReveilleColors.of(context).ink);
    }

    return AlarmListScreen(
      onOpenSettings: () => context.push(Routes.settings),
      onOpenStats: () => context.push(Routes.stats),
      // Debug only. The practice route has existed since P2 but nothing ever
      // linked to it, so the only way to reach the mission screen was to set
      // an alarm and wait for it — which is exactly as slow as it sounds.
      onPractice: kReleaseMode
          ? null
          : () => context.push(
              Routes.practice,
              extra: ref.read(alarmsProvider).value?.firstOrNull?.mission,
            ),
      onAddAlarm: () => context.push(Routes.alarmEdit),
      onEditAlarm: (alarm) => context.push('${Routes.alarmEdit}/${alarm.id}'),
    );
  }
}
