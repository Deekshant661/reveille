import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/log.dart';
import 'data/providers.dart';
import 'domain/models/alarm.dart';
import 'l10n/strings.dart';
import 'platform/alarm_channel.dart';
import 'ui/format.dart';
import 'ui/screens/alarm_edit/alarm_edit_route.dart';
import 'ui/screens/alarm_list/alarm_list_route.dart';
import 'ui/screens/debug/corpus_route.dart';
import 'ui/screens/mission/mission_route.dart';
import 'ui/screens/onboarding/onboarding_route.dart';
import 'ui/screens/stats/stats_route.dart';
import 'ui/screens/settings/privacy_policy_screen.dart';
import 'ui/screens/settings/settings_route.dart';
import 'ui/screens/ring/ring_screen.dart';

/// Route paths, in one place so the Kotlin side and the Dart side cannot drift.
///
/// `RingActivity.getInitialRoute()` builds `/ring/<id>` natively — see
/// `android/.../alarm/RingActivity.kt`. If [ring] changes here it must change
/// there too, and a firing alarm would otherwise land on a 404 at 6am.
abstract final class Routes {
  static const String alarmList = '/';
  static const String alarmEdit = '/alarm';
  static const String ring = '/ring';
  static const String mission = '/mission';
  static const String settings = '/settings';
  static const String privacyPolicy = '/settings/privacy';
  static const String stats = '/stats';
  static const String onboarding = '/onboarding';

  /// The P2-19 corpus recorder. Registered only in debug builds — see
  /// [buildRouter].
  static const String corpus = '/debug/corpus';

  /// The tracker with no alarm behind it. Takes a `MissionConfig` as `extra`.
  static const String practice = '/practice';

  /// The path the native ring activity boots Flutter onto.
  static String ringFor(int alarmId) => '$ring/$alarmId';
}

/// Builds the app router.
///
/// The ring route is deliberately **not** nested under the alarm list: it must
/// not have a back destination. The alarm is not dismissible by navigating
/// away, which is the entire point of the product.
GoRouter buildRouter({String initialLocation = Routes.alarmList}) => GoRouter(
  initialLocation: initialLocation,
  routes: <RouteBase>[
    GoRoute(
      path: Routes.alarmList,
      builder: (context, state) => const AlarmListRoute(),
    ),
    // `kReleaseMode` is a const, so this entry and everything it can reach are
    // removed from a release binary rather than merely unreachable. The corpus
    // recorder writes to disk; a debug tool that can write is exactly the thing
    // that must not ship. `test/ui/corpus_screen_test.dart` reads this file and
    // fails if the guard goes missing.
    if (!kReleaseMode)
      GoRoute(
        path: Routes.corpus,
        builder: (context, state) => const CorpusRoute(),
      ),
    // `/alarm` creates; `/alarm/:id` edits. Both were missing until the P4
    // integration test tried to add an alarm and found the button wired to
    // nothing — the core flow of the app was unreachable.
    GoRoute(
      path: Routes.onboarding,
      builder: (context, state) => const OnboardingRoute(),
    ),
    GoRoute(
      path: Routes.stats,
      builder: (context, state) => const StatsRoute(),
    ),
    // The mission. Reached from the ring screen's Start control, and by id so
    // a mission always knows which alarm it is silencing.
    GoRoute(
      path: '${Routes.mission}/:id',
      builder: (context, state) => MissionRoute(
        alarmId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
      ),
    ),
    // The tracker without an alarm, reached from the edit screen's "try it"
    // control. Until this existed the only way to see the camera count a rep
    // was to set an alarm and wait for it.
    GoRoute(
      path: Routes.practice,
      builder: (context, state) => MissionRoute(
        alarmId: -1,
        practice: switch (state.extra) {
          final MissionConfig mission => mission,
          _ => const MissionConfig(),
        },
      ),
    ),
    GoRoute(
      path: Routes.alarmEdit,
      builder: (context, state) => const AlarmEditRoute(),
    ),
    GoRoute(
      path: '${Routes.alarmEdit}/:id',
      builder: (context, state) => AlarmEditRoute(
        alarmId: int.tryParse(state.pathParameters['id'] ?? ''),
      ),
    ),
    GoRoute(
      path: Routes.settings,
      builder: (context, state) => const SettingsRoute(),
    ),
    GoRoute(
      path: Routes.privacyPolicy,
      builder: (context, state) =>
          PrivacyPolicyScreen(onBack: () => context.pop()),
    ),
    GoRoute(
      path: '${Routes.ring}/:id',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
        return RingRoute(
          alarmId: id,
          // Start begins the mission. This defaulted to a no-op, which meant
          // the alarm rang, the user pressed the only control on screen, and
          // nothing happened.
          onStart: () => context.push('${Routes.mission}/$id'),
        );
      },
    ),
  ],
);

/// Loads the alarm behind `/ring/:id` and renders [RingScreen].
///
/// Split from the screen so the screen itself stays a pure function of its
/// inputs and can be widget-tested without a database.
///
/// [onStart] is **required**. It used to be optional with a `() {}` default,
/// which is how the alarm shipped for a while with its only control wired to
/// nothing: the phone rang, the user pressed Start, and the mission never
/// began. A required callback makes that unrepresentable.
class RingRoute extends ConsumerWidget {
  const RingRoute({required this.alarmId, required this.onStart, super.key});

  final int alarmId;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(alarmsProvider);

    return alarms.when(
      loading: () => const _RingFallback(),
      error: (_, _) => const _RingFallback(),
      data: (list) {
        final alarm = list.where((a) => a.id == alarmId).firstOrNull;

        // An alarm that fired but is no longer in the database — deleted from
        // another process, or a stale registration reconciliation has not
        // caught yet. It is still ringing, so the user still needs a way to
        // stop it. Falling back beats a blank screen with audio behind it.
        if (alarm == null) {
          AppLog.warn(
            'Ring route opened for unknown alarm $alarmId',
            name: 'ring',
          );
          return const _RingFallback();
        }

        return RingScreen(
          time: Fmt.alarmTime(alarm),
          exercise: Fmt.exerciseName(alarm.mission.exercise),
          repTarget: alarm.mission.repTarget,
          onStart: onStart,
          onAbort: () => _dismiss(ref, alarm.id, completed: false),
        );
      },
    );
  }

  void _dismiss(WidgetRef ref, int id, {required bool completed}) {
    unawaited(
      const AlarmChannel().dismiss(id: id, completed: completed, repsDone: 0),
    );
  }
}

/// Shown when the ring route cannot find its alarm.
///
/// Deliberately still offers the abort: the audio is playing regardless of
/// whether we can identify the alarm, and a screen with no way out is the one
/// thing worse than the alarm itself.
class _RingFallback extends StatelessWidget {
  const _RingFallback();

  @override
  Widget build(BuildContext context) => RingScreen(
    time: Fmt.time(DateTime.now().hour, DateTime.now().minute),
    exercise: ExerciseStrings.squat,
    repTarget: 1,
    onStart: () {},
    onAbort: () => unawaited(
      const AlarmChannel().dismiss(id: -1, completed: false, repsDone: 0),
    ),
  );
}
