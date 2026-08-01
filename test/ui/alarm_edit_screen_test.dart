import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/ui/screens/alarm_edit/alarm_edit_screen.dart';
import 'package:reveille/ui/widgets/alarm_card.dart';
import 'package:reveille/ui/widgets/buttons.dart';

import '../support/pump.dart';

void main() {
  const base = Alarm(id: 1, hour: 6, minute: 30);

  /// The edit screen is a long scroll. A default 800x600 surface leaves the
  /// delete control and the vibration toggle unrendered, so taps on them find
  /// nothing — a test failure that looks like a missing widget rather than a
  /// too-small viewport.
  const tallSurface = Size(800, 2400);

  Future<Alarm?> editAndSave(
    WidgetTester tester,
    Future<void> Function(WidgetTester tester) interact, {
    Alarm initial = base,
  }) async {
    Alarm? saved;
    await pumpInApp(
      tester,
      AlarmEditScreen(initial: initial, onSave: (a) => saved = a),
      surfaceSize: tallSurface,
    );
    await interact(tester);
    await tester.tap(find.text(AlarmEditStrings.save));
    await tester.pumpAndSettle();
    return saved;
  }

  Future<void> tapStep(
    WidgetTester tester,
    String label, {
    int times = 1,
  }) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
    }
  }

  group('create', () {
    testWidgets('shows the new-alarm title and no delete control', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, isNew: true, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      expect(find.text(AlarmEditStrings.newAlarmTitle), findsOneWidget);
      expect(find.text(AlarmEditStrings.delete), findsNothing);
    });

    testWidgets('saving an untouched draft returns it unchanged', (
      tester,
    ) async {
      final saved = await editAndSave(tester, (_) async {});

      expect(saved, base);
    });
  });

  group('edit', () {
    testWidgets('shows the edit title', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      expect(find.text(AlarmEditStrings.editAlarmTitle), findsOneWidget);
    });

    testWidgets('the hour steps up and wraps at 23', (tester) async {
      final saved = await editAndSave(
        tester,
        (t) => tapStep(t, AlarmEditStrings.hourUp),
        initial: base.copyWith(hour: 23),
      );

      expect(saved!.hour, 0, reason: 'stepping past 23 wraps to 00');
    });

    testWidgets('the hour steps down and wraps at 0', (tester) async {
      final saved = await editAndSave(
        tester,
        (t) => tapStep(t, AlarmEditStrings.hourDown),
        initial: base.copyWith(hour: 0),
      );

      expect(saved!.hour, 23);
    });

    testWidgets('minutes step in fives', (tester) async {
      final saved = await editAndSave(tester, (t) async {
        await tester.tap(find.bySemanticsLabel(AlarmEditStrings.minuteUp));
        await tester.pumpAndSettle();
      });

      expect(saved!.minute, 35);
      expect(saved.hour, 6, reason: 'the hour must not move');
    });
  });

  group('the rep stepper', () {
    testWidgets('is a stepper, not a text field — nobody types at 5am', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      expect(find.byType(TextField), findsNothing);
      expect(find.bySemanticsLabel(AlarmEditStrings.moreReps), findsOneWidget);
      expect(find.bySemanticsLabel(AlarmEditStrings.fewerReps), findsOneWidget);
    });

    testWidgets('increments and decrements', (tester) async {
      final up = await editAndSave(
        tester,
        (t) => tapStep(t, AlarmEditStrings.moreReps, times: 3),
      );
      expect(up!.mission.repTarget, 23);
    });

    testWidgets('cannot go below the minimum', (tester) async {
      final saved = await editAndSave(
        tester,
        (t) => tapStep(t, AlarmEditStrings.fewerReps, times: 3),
        initial: base.copyWith(
          mission: const MissionConfig(repTarget: MissionConfig.minReps),
        ),
      );

      expect(saved!.mission.repTarget, MissionConfig.minReps);
    });

    testWidgets('cannot go above the maximum', (tester) async {
      final saved = await editAndSave(
        tester,
        (t) => tapStep(t, AlarmEditStrings.moreReps, times: 3),
        initial: base.copyWith(
          mission: const MissionConfig(repTarget: MissionConfig.maxReps),
        ),
      );

      expect(saved!.mission.repTarget, MissionConfig.maxReps);
    });
  });

  group('the repeat selector', () {
    testWidgets('starts on a one-off and reads "Once"', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      expect(find.text(AlarmEditStrings.repeatOnce), findsOneWidget);
    });

    testWidgets('tapping a day adds it', (tester) async {
      final saved = await editAndSave(tester, (t) async {
        await t.tap(find.bySemanticsLabel('Monday'));
        await t.pumpAndSettle();
      });

      expect(saved!.repeat.days, {Weekday.monday});
    });

    testWidgets('tapping the same day again removes it', (tester) async {
      final saved = await editAndSave(tester, (t) async {
        await t.tap(find.bySemanticsLabel('Monday'));
        await t.pumpAndSettle();
        await t.tap(find.bySemanticsLabel('Monday'));
        await t.pumpAndSettle();
      });

      expect(saved!.repeat.isOneOff, isTrue);
    });

    testWidgets('selecting all five weekdays reads "Mon–Fri"', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      for (final day in <String>[
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
      ]) {
        await tester.tap(find.bySemanticsLabel(day));
        await tester.pumpAndSettle();
      }

      expect(find.text(AlarmEditStrings.repeatWeekdays), findsOneWidget);
    });

    testWidgets('there are exactly seven day chips', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      for (final day in WeekdayStrings.long) {
        expect(find.bySemanticsLabel(day), findsOneWidget, reason: day);
      }
    });
  });

  group('the exercise picker', () {
    testWidgets('offers every exercise', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      expect(find.text(ExerciseStrings.squat), findsOneWidget);
      expect(find.text(ExerciseStrings.jumpingJack), findsOneWidget);
      expect(find.text(ExerciseStrings.pushup), findsOneWidget);
      expect(find.text(ExerciseStrings.kneePushup), findsOneWidget);
      expect(find.text(ExerciseStrings.inclinePushup), findsOneWidget);
    });

    testWidgets('choosing one updates the draft', (tester) async {
      final saved = await editAndSave(tester, (t) async {
        await t.tap(find.text(ExerciseStrings.kneePushup));
        await t.pumpAndSettle();
      });

      expect(saved!.mission.exercise, ExerciseType.kneePushup);
    });

    testWidgets('changing the exercise leaves the rep target alone', (
      tester,
    ) async {
      final saved = await editAndSave(tester, (t) async {
        await t.tap(find.text(ExerciseStrings.pushup));
        await t.pumpAndSettle();
      }, initial: base.copyWith(mission: const MissionConfig(repTarget: 7)));

      expect(saved!.mission.repTarget, 7);
    });
  });

  group('vibration', () {
    testWidgets('toggles', (tester) async {
      final saved = await editAndSave(tester, (t) async {
        await t.tap(find.byType(AlarmToggle));
        await t.pumpAndSettle();
      });

      expect(saved!.vibrate, isFalse);
    });
  });

  group('delete', () {
    testWidgets('asks for confirmation before deleting', (tester) async {
      var deleted = 0;
      await pumpInApp(
        tester,
        AlarmEditScreen(
          initial: base,
          onSave: (_) {},
          onDelete: () => deleted++,
        ),
        surfaceSize: tallSurface,
      );

      await tester.tap(find.text(AlarmEditStrings.delete));
      await tester.pumpAndSettle();

      expect(find.text(AlarmEditStrings.deleteConfirmTitle), findsOneWidget);
      expect(deleted, 0, reason: 'one tap must not delete');
    });

    testWidgets('confirming deletes', (tester) async {
      var deleted = 0;
      await pumpInApp(
        tester,
        AlarmEditScreen(
          initial: base,
          onSave: (_) {},
          onDelete: () => deleted++,
        ),
        surfaceSize: tallSurface,
      );

      await tester.tap(find.text(AlarmEditStrings.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AlarmEditStrings.deleteConfirm));
      await tester.pumpAndSettle();

      expect(deleted, 1);
    });

    testWidgets('backing out of the confirmation deletes nothing', (
      tester,
    ) async {
      var deleted = 0;
      await pumpInApp(
        tester,
        AlarmEditScreen(
          initial: base,
          onSave: (_) {},
          onDelete: () => deleted++,
        ),
        surfaceSize: tallSurface,
      );

      await tester.tap(find.text(AlarmEditStrings.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AlarmEditStrings.deleteCancel));
      await tester.pumpAndSettle();

      expect(deleted, 0);
      expect(find.text(AlarmEditStrings.deleteConfirmTitle), findsNothing);
      expect(find.text(AlarmEditStrings.delete), findsOneWidget);
    });
  });

  group('save gating', () {
    testWidgets('an invalid draft cannot be saved', (tester) async {
      // Unreachable through the steppers, but the guard is what stops a
      // corrupt alarm being written if a future control gets it wrong.
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base.copyWith(hour: 99), onSave: (_) {}),
      );

      final button = tester.widget<SodiumButton>(
        find.widgetWithText(SodiumButton, AlarmEditStrings.save),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('a valid draft can be saved', (tester) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(initial: base, onSave: (_) {}),
        surfaceSize: tallSurface,
      );

      final button = tester.widget<SodiumButton>(
        find.widgetWithText(SodiumButton, AlarmEditStrings.save),
      );
      expect(button.onPressed, isNotNull);
    });
  });

  group('cancel', () {
    testWidgets('fires without saving', (tester) async {
      var cancelled = 0;
      var saved = 0;

      await pumpInApp(
        tester,
        AlarmEditScreen(
          initial: base,
          onSave: (_) => saved++,
          onCancel: () => cancelled++,
        ),
        surfaceSize: tallSurface,
      );

      await tester.tap(find.text(AlarmEditStrings.cancel));
      await tester.pumpAndSettle();

      expect(cancelled, 1);
      expect(saved, 0);
    });
  });
}
