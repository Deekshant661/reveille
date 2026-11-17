import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show Hint, RepPhase;
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/screens/mission/calibration_view.dart';
import 'package:reveille/ui/screens/mission/mission_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/tally.dart';

import '../support/pump.dart';

void main() {
  setUp(() => MissionPreviewView.suppressForTesting = true);
  tearDown(() => MissionPreviewView.suppressForTesting = false);

  const tall = Size(500, 1400);

  Future<void> pumpCalibration(
    WidgetTester tester, {
    ExerciseType exercise = ExerciseType.squat,
    double progress = 0,
    String? hint,
  }) => pumpInApp(
    tester,
    CalibrationView(exercise: exercise, holdProgress: progress, hint: hint),
    surfaceSize: tall,
  );

  group('each guidance state renders its copy', () {
    const cases = <String, String>{
      Hint.noPerson: 'Step in front of the camera',
      Hint.lowLight: 'Turn on a light',
      Hint.outOfFrame: 'Step into frame',
      Hint.feetNotInFrame: "Step back — your feet aren't in frame",
      Hint.getIntoPosition: 'Get into position',
      Hint.phoneTooLow: 'Prop your phone higher',
      Hint.phoneWrongAngle: 'Move the phone to your side',
    };

    cases.forEach((key, copy) {
      testWidgets('$key shows "$copy"', (tester) async {
        await pumpCalibration(tester, hint: key);

        expect(find.text(copy), findsOneWidget);
        expect(
          find.text(key),
          findsNothing,
          reason: 'the raw key must never reach the user',
        );
      });
    });

    testWidgets('no hint falls back to get-into-position guidance', (
      tester,
    ) async {
      await pumpCalibration(tester);

      expect(find.text(MissionStrings.getInPosition), findsWidgets);
    });

    testWidgets('an unknown key does not show raw text', (tester) async {
      await pumpCalibration(tester, hint: 'invented_key');

      expect(find.textContaining('invented_key'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the silhouette', () {
    testWidgets('is upright for squats and jumping jacks', (tester) async {
      for (final e in <ExerciseType>[
        ExerciseType.squat,
        ExerciseType.jumpingJack,
      ]) {
        await pumpCalibration(tester, exercise: e);

        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((c) => c.painter)
            .whereType<SilhouettePainter>()
            .first;
        expect(painter.prone, isFalse, reason: e.name);
      }
    });

    testWidgets('is prone for every pushup variant', (tester) async {
      for (final e in ExerciseType.values.where((e) => e.isPushup)) {
        await pumpCalibration(tester, exercise: e);

        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((c) => c.painter)
            .whereType<SilhouettePainter>()
            .first;
        expect(painter.prone, isTrue, reason: e.name);
      }
    });

    testWidgets('fills proportionally rather than flipping pass/fail', (
      tester,
    ) async {
      // Continuous feedback is the only feedback available from a plank —
      // you cannot tap a screen while holding one.
      for (final progress in <double>[0, 0.5, 1]) {
        await pumpCalibration(tester, progress: progress);

        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((c) => c.painter)
            .whereType<SilhouettePainter>()
            .first;
        expect(painter.fill, progress);
      }
    });

    testWidgets('repaints when the fill changes', (tester) async {
      final a = SilhouettePainter(
        prone: false,
        fill: 0.2,
        outline: ReveilleColors.sodiumValue,
        filled: ReveilleColors.sodiumValue,
        complete: ReveilleColors.mossValue,
      );
      final b = SilhouettePainter(
        prone: false,
        fill: 0.6,
        outline: ReveilleColors.sodiumValue,
        filled: ReveilleColors.sodiumValue,
        complete: ReveilleColors.mossValue,
      );

      expect(a.shouldRepaint(b), isTrue);
      expect(a.shouldRepaint(a), isFalse);
    });
  });

  group('the pushup placement card', () {
    testWidgets('gives numbered steps, not a vague gesture', (tester) async {
      // "Prop it up" is useless at 5am. Every placement card now answers the
      // three questions someone actually has: which way up is the phone,
      // which way is it pointing, and where do I stand.
      await pumpCalibration(tester, exercise: ExerciseType.pushup);

      expect(find.text(MissionStrings.propTitle), findsOneWidget);
      expect(find.text(MissionStrings.propSuggestion), findsOneWidget);
      expect(find.textContaining('Upright on the floor'), findsOneWidget);
      expect(find.textContaining('screen facing you'), findsOneWidget);
    });

    testWidgets('every placement card is numbered steps', (tester) async {
      for (final exercise in ExerciseType.values) {
        await pumpCalibration(tester, exercise: exercise);
        expect(
          find.textContaining('1. '),
          findsOneWidget,
          reason: '${exercise.name} must say where the phone goes',
        );
      }
    });

    testWidgets('squats get their own advice, not the pushup card', (
      tester,
    ) async {
      // Upright exercises used to get no placement advice at all. A phone at
      // eye level three feet away sees a torso, the ankles never clear the
      // confidence floor, and the set never starts.
      await pumpCalibration(tester);

      expect(find.text(MissionStrings.squatBody), findsOneWidget);
      expect(find.text(MissionStrings.propBody), findsNothing);
    });

    testWidgets('jumping jacks are framed on the hands', (tester) async {
      await pumpCalibration(tester, exercise: ExerciseType.jumpingJack);

      expect(find.text(MissionStrings.jackBody), findsOneWidget);
    });

    testWidgets('the heading says when the app can see you', (tester) async {
      // The heading is a UtilityLabel, which upper-cases its copy.
      await pumpCalibration(tester, progress: 0.3);
      expect(find.text(MissionStrings.holdStill.toUpperCase()), findsOneWidget);

      await pumpCalibration(tester, progress: 0.9);
      expect(
        find.text(MissionStrings.inPosition.toUpperCase()),
        findsOneWidget,
      );
    });
  });

  group('the transition to counting', () {
    MissionEvent event({required RepPhase phase, int reps = 0}) => MissionEvent(
      type: MissionEventType.phase,
      phase: phase,
      reps: reps,
      remaining: 20 - reps,
      confidence: 0.9,
    );

    Future<void> pumpMission(WidgetTester tester, MissionEvent? e) => pumpInApp(
      tester,
      MissionScreen(event: e, repTarget: 20, onAbort: () {}),
      surfaceSize: tall,
    );

    testWidgets('calibration owns the screen before the first event', (
      tester,
    ) async {
      await pumpMission(tester, null);

      expect(find.byType(CalibrationView), findsOneWidget);
      expect(find.byType(Tally), findsNothing);
    });

    testWidgets('and while the engine is still calibrating', (tester) async {
      // Showing "20 to go" while the app cannot see the user implies the
      // mission has started, which it has not.
      await pumpMission(tester, event(phase: RepPhase.calibrating));

      expect(find.byType(CalibrationView), findsOneWidget);
      expect(find.text('20'), findsNothing);
    });

    testWidgets('the counter takes over once ready', (tester) async {
      await pumpMission(tester, event(phase: RepPhase.ready));

      expect(find.byType(CalibrationView), findsNothing);
      expect(find.text('20'), findsOneWidget);
      expect(find.byType(Tally), findsOneWidget);
    });

    testWidgets('and stays taken over through the rep phases', (tester) async {
      for (final phase in <RepPhase>[
        RepPhase.down,
        RepPhase.up,
        RepPhase.complete,
      ]) {
        await pumpMission(tester, event(phase: phase, reps: 3));

        expect(find.byType(CalibrationView), findsNothing, reason: phase.name);
        expect(find.text('17'), findsOneWidget, reason: phase.name);
      }
    });

    testWidgets('a recalibrate returns the user to the framing guide', (
      tester,
    ) async {
      await pumpMission(tester, event(phase: RepPhase.ready));
      expect(find.byType(CalibrationView), findsNothing);

      await pumpMission(tester, event(phase: RepPhase.calibrating, reps: 3));

      expect(find.byType(CalibrationView), findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('survives 200% text scale on the pushup variant', (
      tester,
    ) async {
      // The busiest state: silhouette, placement card and guidance together.
      await pumpInApp(
        tester,
        const CalibrationView(
          exercise: ExerciseType.pushup,
          holdProgress: 0.5,
          hint: Hint.phoneTooLow,
        ),
        surfaceSize: tall,
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
