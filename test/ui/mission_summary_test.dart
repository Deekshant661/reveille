import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/mission_controller.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/ui/screens/mission/mission_summary.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/tally.dart';

import '../support/pump.dart';

void main() {
  const tall = Size(500, 1200);

  MissionEnding ending({
    MissionOutcome outcome = MissionOutcome.completed,
    int reps = 20,
    Duration duration = const Duration(seconds: 74),
  }) => MissionEnding(
    outcome: outcome,
    repsCompleted: reps,
    duration: duration,
    alarmDismissed: true,
    engineStopped: true,
    sessionSaved: true,
  );

  Future<int Function()> pumpSummary(
    WidgetTester tester, {
    MissionEnding? e,
    int streak = 3,
  }) async {
    var dismissed = 0;
    await pumpInApp(
      tester,
      MissionSummary(
        ending: e ?? ending(),
        repTarget: 20,
        streakDays: streak,
        onDismiss: () => dismissed++,
      ),
      surfaceSize: tall,
    );
    return () => dismissed;
  }

  group('a completed mission', () {
    testWidgets('shows reps, duration and the streak', (tester) async {
      await pumpSummary(tester);

      expect(find.text('20 reps'), findsOneWidget);
      expect(find.textContaining('1:14'), findsOneWidget);
      expect(find.text('3 day streak'), findsOneWidget);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('reads as success, in moss', (tester) async {
      await pumpSummary(tester);

      final title = tester.widget<Text>(
        find.text(MissionStrings.completeTitle.toUpperCase()),
      );
      expect(title.style!.color, ReveilleColors.mossValue);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('shows the finished tally', (tester) async {
      await pumpSummary(tester);

      final tally = tester.widget<Tally>(find.byType(Tally));
      expect(tally.completed, 20);
      expect(tally.target, 20);

      await tester.pump(MissionSummary.autoDismissDuration);
    });
  });

  group('an aborted mission', () {
    testWidgets('says the streak broke rather than congratulating', (
      tester,
    ) async {
      // The abort is meant to have a consequence. Showing a streak count here
      // would remove the only teeth it has.
      await pumpSummary(
        tester,
        e: ending(outcome: MissionOutcome.aborted, reps: 4),
      );

      expect(find.text(MissionStrings.abortedBody), findsOneWidget);
      expect(find.textContaining('day streak'), findsNothing);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('reads as a break, in rust', (tester) async {
      await pumpSummary(
        tester,
        e: ending(outcome: MissionOutcome.aborted, reps: 4),
      );

      final title = tester.widget<Text>(
        find.text(MissionStrings.abortedTitle.toUpperCase()),
      );
      expect(title.style!.color, ReveilleColors.rustValue);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('still reports the partial count honestly', (tester) async {
      await pumpSummary(
        tester,
        e: ending(outcome: MissionOutcome.aborted, reps: 4),
      );

      expect(find.text('4 reps'), findsOneWidget);

      await tester.pump(MissionSummary.autoDismissDuration);
    });
  });

  group('dismissal', () {
    testWidgets('auto-dismisses after four seconds, not before', (
      tester,
    ) async {
      final dismissed = await pumpSummary(tester);

      await tester.pump(const Duration(seconds: 3));
      expect(dismissed(), 0);

      await tester.pump(const Duration(seconds: 2));
      expect(dismissed(), 1);
    });

    testWidgets('dismisses immediately on tap', (tester) async {
      final dismissed = await pumpSummary(tester);

      await tester.tap(find.byType(MissionSummary));
      await tester.pump();

      expect(dismissed(), 1);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('a tap then the timer dismisses only once', (tester) async {
      // The caller pops a route; popping twice would take the screen
      // underneath with it.
      final dismissed = await pumpSummary(tester);

      await tester.tap(find.byType(MissionSummary));
      await tester.pump();
      await tester.pump(MissionSummary.autoDismissDuration);

      expect(dismissed(), 1);
    });

    testWidgets('two taps dismiss only once', (tester) async {
      final dismissed = await pumpSummary(tester);

      await tester.tap(find.byType(MissionSummary));
      await tester.pump();
      await tester.tap(find.byType(MissionSummary));
      await tester.pump();

      expect(dismissed(), 1);

      await tester.pump(MissionSummary.autoDismissDuration);
    });

    testWidgets('the timer does not fire after disposal', (tester) async {
      // A pending timer firing into a disposed widget is the classic
      // "setState called after dispose" crash.
      await pumpSummary(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(MissionSummary.autoDismissDuration * 2);

      expect(tester.takeException(), isNull);
    });
  });

  group('layout', () {
    testWidgets('survives 200% text scale', (tester) async {
      await pumpInApp(
        tester,
        MissionSummary(
          ending: ending(),
          repTarget: 20,
          streakDays: 12,
          onDismiss: () {},
        ),
        surfaceSize: tall,
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);

      await tester.pump(MissionSummary.autoDismissDuration);
    });
  });
}
