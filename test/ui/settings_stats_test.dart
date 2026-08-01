import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/ui/screens/settings/settings_screen.dart';
import 'package:reveille/ui/screens/stats/stats_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/alarm_card.dart';

import '../support/pump.dart';

void main() {
  const tall = Size(800, 2600);

  group('settings', () {
    Future<AppSettings> change(
      WidgetTester tester,
      Future<void> Function(WidgetTester t) interact, {
      AppSettings initial = const AppSettings(),
    }) async {
      var current = initial;
      await pumpInApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => SettingsScreen(
            settings: current,
            onChanged: (s) => setState(() => current = s),
          ),
        ),
        surfaceSize: tall,
      );
      await interact(tester);
      return current;
    }

    testWidgets('there is no theme toggle', (tester) async {
      // Dark only, deliberately. Asserted so nobody adds one by reflex.
      await change(tester, (_) async {});

      expect(find.textContaining('Theme'), findsNothing);
      expect(find.textContaining('theme'), findsNothing);
      expect(find.textContaining('Dark'), findsNothing);
      expect(find.textContaining('Light'), findsNothing);
    });

    testWidgets('shows the default exercise and rep target', (tester) async {
      await change(tester, (_) async {});

      expect(find.text(SettingsStrings.defaultExercise), findsOneWidget);
      expect(find.text(SettingsStrings.defaultRepTarget), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
    });

    testWidgets('changing the default exercise reports it', (tester) async {
      final result = await change(tester, (t) async {
        await t.tap(find.text(ExerciseStrings.kneePushup));
        await t.pumpAndSettle();
      });

      expect(result.defaultExercise, ExerciseType.kneePushup);
    });

    testWidgets('the rep target steps within bounds', (tester) async {
      final up = await change(tester, (t) async {
        await t.tap(
          find.bySemanticsLabel(
            AlarmEditStrings.stepUp(SettingsStrings.defaultRepTarget),
          ),
        );
        await t.pumpAndSettle();
      });

      expect(up.defaultRepTarget, 21);
    });

    testWidgets('the rep target cannot exceed the maximum', (tester) async {
      final capped = await change(tester, (t) async {
        await t.tap(
          find.bySemanticsLabel(
            AlarmEditStrings.stepUp(SettingsStrings.defaultRepTarget),
          ),
        );
        await t.pumpAndSettle();
      }, initial: const AppSettings(defaultRepTarget: MissionConfig.maxReps));

      expect(capped.defaultRepTarget, MissionConfig.maxReps);
    });

    testWidgets('vibration toggles', (tester) async {
      final result = await change(tester, (t) async {
        await t.tap(find.byType(AlarmToggle));
        await t.pumpAndSettle();
      });

      expect(result.defaultVibrate, isFalse);
    });

    testWidgets('the abort hold is adjustable but never below the floor', (
      tester,
    ) async {
      // The abort is a safety requirement. A user may lengthen it; they must
      // not be able to reduce it to something reachable by accident.
      final atFloor = await change(
        tester,
        (t) async {
          await t.tap(
            find.bySemanticsLabel(
              AlarmEditStrings.stepDown(SettingsStrings.abortHoldDuration),
            ),
          );
          await t.pumpAndSettle();
        },
        initial: const AppSettings(
          abortHoldSeconds: AppSettings.minAbortHoldSeconds,
        ),
      );

      expect(atFloor.abortHoldSeconds, AppSettings.minAbortHoldSeconds);
    });

    testWidgets('the abort hold can be lengthened', (tester) async {
      final longer = await change(tester, (t) async {
        await t.tap(
          find.bySemanticsLabel(
            AlarmEditStrings.stepUp(SettingsStrings.abortHoldDuration),
          ),
        );
        await t.pumpAndSettle();
      });

      expect(longer.abortHoldSeconds, 11);
    });

    testWidgets('carries the plain-language privacy statement', (tester) async {
      await change(tester, (_) async {});

      expect(find.text(SettingsStrings.privacyStatement), findsOneWidget);
      expect(find.textContaining('no internet permission'), findsOneWidget);
      expect(find.textContaining('no analytics'), findsOneWidget);
    });

    testWidgets('the privacy policy is reachable when wired', (tester) async {
      var opened = 0;
      await pumpInApp(
        tester,
        SettingsScreen(
          settings: const AppSettings(),
          onChanged: (_) {},
          onOpenPrivacyPolicy: () => opened++,
        ),
        surfaceSize: tall,
      );

      await tester.tap(find.text(SettingsStrings.privacyPolicy));
      await tester.pumpAndSettle();

      expect(opened, 1);
    });
  });

  group('stats', () {
    final now = DateTime(2026, 8, 5, 9);

    MissionSession session(
      DateTime at, {
      bool completed = true,
      int reps = 20,
    }) => MissionSession(
      id: 0,
      alarmId: 1,
      exercise: ExerciseType.squat,
      repTarget: 20,
      repsCompleted: reps,
      startedAt: at,
      duration: const Duration(seconds: 74),
      outcome: completed ? MissionOutcome.completed : MissionOutcome.aborted,
    );

    Future<void> pumpStats(
      WidgetTester tester,
      List<MissionSession> sessions,
    ) => pumpInApp(
      tester,
      StatsScreen(sessions: sessions, now: now),
      surfaceSize: tall,
    );

    testWidgets('empty state explains itself', (tester) async {
      await pumpStats(tester, <MissionSession>[]);

      expect(find.text(StatsStrings.emptyState), findsOneWidget);
      expect(find.text('0 days'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('shows the current streak from seeded sessions', (
      tester,
    ) async {
      await pumpStats(tester, <MissionSession>[
        session(DateTime(2026, 8, 5, 6, 30)),
        session(DateTime(2026, 8, 4, 6, 30)),
        session(DateTime(2026, 8, 3, 6, 30)),
      ]);

      expect(find.text('3 days'), findsOneWidget);
    });

    testWidgets('an abort breaks the streak and is shown as such', (
      tester,
    ) async {
      // Hiding aborts would make the streak flattering rather than honest,
      // which is the opposite of what a streak is for.
      await pumpStats(tester, <MissionSession>[
        session(DateTime(2026, 8, 5, 6, 30), completed: false, reps: 4),
        session(DateTime(2026, 8, 4, 6, 30)),
      ]);

      expect(find.text('1 day'), findsOneWidget, reason: 'yesterday only');
      expect(find.text(StatsStrings.aborted.toUpperCase()), findsOneWidget);
    });

    testWidgets('the completion rate counts only completed sessions', (
      tester,
    ) async {
      await pumpStats(tester, <MissionSession>[
        session(DateTime(2026, 8, 5, 6, 30)),
        session(DateTime(2026, 8, 4, 6, 30)),
        session(DateTime(2026, 8, 3, 6, 30), completed: false),
        session(DateTime(2026, 8, 2, 6, 30), completed: false),
      ]);

      expect(find.text('50%'), findsOneWidget);
    });

    testWidgets('a session row shows time, reps and duration', (tester) async {
      await pumpStats(tester, <MissionSession>[
        session(DateTime(2026, 8, 5, 6, 30), reps: 12),
      ]);

      expect(find.text('06:30'), findsOneWidget);
      expect(find.textContaining('12 reps'), findsOneWidget);
      expect(find.textContaining('1:14'), findsOneWidget);
    });

    testWidgets('an aborted row is marked in rust, a completed one in moss', (
      tester,
    ) async {
      await pumpStats(tester, <MissionSession>[
        session(DateTime(2026, 8, 5, 6, 30)),
        session(DateTime(2026, 8, 4, 6, 30), completed: false),
      ]);

      final completed = tester.widget<Text>(
        find.text(StatsStrings.completed.toUpperCase()),
      );
      final aborted = tester.widget<Text>(
        find.text(StatsStrings.aborted.toUpperCase()),
      );

      expect(completed.style!.color, ReveilleColors.mossValue);
      expect(aborted.style!.color, ReveilleColors.rustValue);
    });

    testWidgets('survives 200% text scale', (tester) async {
      await pumpInApp(
        tester,
        StatsScreen(
          sessions: <MissionSession>[session(DateTime(2026, 8, 5, 6, 30))],
          now: now,
        ),
        surfaceSize: tall,
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
