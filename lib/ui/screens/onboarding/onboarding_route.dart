import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../router.dart';
import 'permission_wizard.dart';

/// The first-run permission wizard.
///
/// `onboardingComplete` has been stored in settings since P1-2 and **nothing
/// ever read it** — the wizard was built, tested, and unreachable, so a first
/// run landed straight on the alarm list with no permissions granted and an
/// alarm that would silently fail to fire. See `AlarmListRoute` for the gate
/// that now sends people here.
///
/// Finishing marks onboarding done and replaces the route rather than pushing:
/// there is nothing behind the wizard worth going back to.
class OnboardingRoute extends ConsumerWidget {
  const OnboardingRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PermissionWizard(
    onFinished: () async {
      final repository = ref.read(settingsRepositoryProvider);
      final current = await repository.get();
      await repository.save(current.copyWith(onboardingComplete: true));
      if (context.mounted) context.go(Routes.alarmList);
    },
  );
}
