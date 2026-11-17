import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/diagnostics.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show RepPhase;
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/screens/mission/mission_screen.dart';
import 'package:reveille/ui/screens/mission/tuning_hud.dart';
import 'package:reveille/ui/theme/colors.dart';

import '../support/pump.dart';

/// P2-13's verification: present in debug, absent in release.
///
/// The build-mode half cannot be exercised directly — a test binary is always
/// a debug binary — so it is pinned two ways instead: the flag that controls
/// rendering is proven to control it, and the guard in the source is proven to
/// be the compile-time `kReleaseMode` const rather than a runtime check.
void main() {
  setUp(() => MissionPreviewView.suppressForTesting = true);
  tearDown(() => MissionPreviewView.suppressForTesting = false);

  const tall = Size(500, 1400);

  MissionEvent event({
    double? fps = 24,
    double? angle = 118.4,
    double? depth = 0.62,
    Map<String, bool> gates = const <String, bool>{
      Gate.tracking: true,
      Gate.depth: false,
      Gate.form: true,
    },
    Map<int, double> confidence = const <int, double>{
      Lm.leftHip: 0.91,
      Lm.leftKnee: 0.44,
    },
    String? lockedSide,
    double? sideMargin,
    Map<String, double> signals = const <String, double>{},
    double? displacement,
    RepPhase phase = RepPhase.down,
  }) => MissionEvent(
    type: MissionEventType.phase,
    phase: phase,
    reps: 3,
    remaining: 17,
    confidence: 0.8,
    fps: fps,
    angle: angle,
    depth: depth,
    gates: gates,
    landmarkConfidence: confidence,
    lockedSide: lockedSide,
    sideMargin: sideMargin,
    signals: signals,
    displacement: displacement,
  );

  MissionEvent pushupEvent({double? sideMargin = 0.21, double? displacement}) =>
      event(
        lockedSide: 'left',
        sideMargin: sideMargin,
        displacement: displacement,
        signals: const <String, double>{
          'elbow': 96.5,
          'displacement': 0.34,
          'bodyLine': 176.2,
          'elbowWeight': 0.6,
          'displacementWeight': 0.5,
        },
      );

  Future<void> pumpHud(WidgetTester tester, MissionEvent? e) => pumpInApp(
    tester,
    Stack(children: <Widget>[TuningHud(event: e)]),
    surfaceSize: tall,
  );

  group('build mode', () {
    testWidgets('the HUD is drawn on the mission screen in debug', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        MissionScreen(event: event(), repTarget: 20, onAbort: () {}),
        surfaceSize: tall,
      );

      expect(find.byType(TuningHud), findsOneWidget);
    });

    testWidgets('and is gone when the guard says no', (tester) async {
      await pumpInApp(
        tester,
        MissionScreen(
          event: event(),
          repTarget: 20,
          onAbort: () {},
          showTuningHud: false,
        ),
        surfaceSize: tall,
      );

      expect(find.byType(TuningHud), findsNothing);
    });

    test('the guard is the compile-time const, not a runtime check', () {
      // A test binary is always a debug binary, so "absent in release" cannot
      // be exercised. What can be checked is that the condition is
      // `!kReleaseMode`, which the compiler folds — the subtree is removed
      // from a release build rather than merely skipped at runtime. Swapping
      // it for any runtime flag would ship a developer overlay to users.
      final source = File(
        'lib/ui/screens/mission/mission_screen.dart',
      ).readAsStringSync();

      expect(
        source,
        // The compile-time const must still LEAD the condition, so the
        // whole subtree is tree-shaken out of a release build rather than
        // merely skipped at runtime. What follows it may change.
        contains('if (!kReleaseMode && showTuningHud'),
        reason: 'the release guard on the tuning HUD was changed or removed',
      );
      expect(source, contains("import 'package:flutter/foundation.dart';"));
    });
  });

  group('the top line', () {
    testWidgets('shows fps, angle, depth and phase', (tester) async {
      await pumpHud(tester, event());

      expect(find.text('24'), findsOneWidget);
      expect(find.text('118'), findsOneWidget);
      expect(find.text('0.62'), findsOneWidget);
      expect(find.text('down'), findsOneWidget);
    });

    testWidgets('fps below the floor reads rust, above it moss', (
      tester,
    ) async {
      // The 15 FPS line is the one from P2-14: below it, analysis resolution
      // comes down before model accuracy does. It has to be visible at a
      // glance, not worked out from a number.
      await pumpHud(tester, event(fps: 11));
      var text = tester.widget<Text>(find.text('11'));
      expect(text.style!.color, ReveilleColors.rustValue);

      await pumpHud(tester, event(fps: 22));
      text = tester.widget<Text>(find.text('22'));
      expect(text.style!.color, ReveilleColors.mossValue);
    });

    testWidgets('missing values read as dashes rather than zeroes', (
      tester,
    ) async {
      // A zero angle is a real reading. Showing one when there is no reading
      // at all is the kind of thing that costs an hour of Phase 5.
      await pumpHud(tester, event(fps: null, angle: null, depth: null));

      expect(find.text('--'), findsNWidgets(3));
      expect(find.text('0'), findsNothing);
    });

    testWidgets('survives no event at all', (tester) async {
      await pumpHud(tester, null);

      expect(tester.takeException(), isNull);
      expect(find.byType(TuningHud), findsOneWidget);
    });
  });

  group('the gates', () {
    testWidgets('every gate is listed, every frame', (tester) async {
      // Fixed set, fixed order. A gate that appears and disappears as it
      // becomes relevant is a row that moves under the reader's eye mid-rep.
      await pumpHud(tester, event());

      for (final name in Gate.all) {
        expect(find.text(name.toUpperCase()), findsOneWidget);
      }
    });

    testWidgets('pass is moss, fail is rust, not-applicable is neither', (
      tester,
    ) async {
      await pumpHud(tester, event());

      final chips = <String, Color>{
        for (final name in Gate.all)
          name: tester
              .widget<DecoratedBox>(
                find
                    .ancestor(
                      of: find.text(name.toUpperCase()),
                      matching: find.byType(DecoratedBox),
                    )
                    .first,
              )
              .decoration
              .let(),
      };

      expect(chips[Gate.tracking], ReveilleColors.mossValue);
      expect(chips[Gate.depth], ReveilleColors.rustValue);
      expect(chips[Gate.form], ReveilleColors.mossValue);
      // Absent from the map: does not apply in this phase. Rendering it red
      // would teach the reader to ignore red.
      expect(chips[Gate.timing], ReveilleColors.slateHiValue);
      expect(chips[Gate.agreement], ReveilleColors.slateHiValue);
    });
  });

  group('landmark confidence', () {
    testWidgets('names each required landmark and its value', (tester) async {
      await pumpHud(tester, event());

      expect(find.text('L.HIP'), findsOneWidget);
      expect(find.text('0.91'), findsOneWidget);
      expect(find.text('L.KNEE'), findsOneWidget);
      expect(find.text('0.44'), findsOneWidget);
    });

    testWidgets('sorts by landmark index so rows do not reorder', (
      tester,
    ) async {
      // Iteration order of an incoming map is not something to rely on. A
      // table whose rows swap places between frames is unreadable while moving.
      await pumpHud(
        tester,
        event(
          confidence: const <int, double>{
            Lm.rightAnkle: 0.5,
            Lm.leftShoulder: 0.5,
            Lm.leftHip: 0.5,
          },
        ),
      );

      final shoulder = tester.getTopLeft(find.text('L.SHLD')).dy;
      final hip = tester.getTopLeft(find.text('L.HIP')).dy;
      final ankle = tester.getTopLeft(find.text('R.ANK')).dy;

      expect(shoulder, lessThan(hip));
      expect(hip, lessThan(ankle));
    });
  });

  group('the pushup block', () {
    testWidgets('is absent for exercises with no fusion', (tester) async {
      await pumpHud(tester, event());

      expect(find.textContaining('lock'), findsNothing);
      expect(find.text('elbow'), findsNothing);
    });

    testWidgets('names the locked side and its margin', (tester) async {
      await pumpHud(tester, pushupEvent());

      expect(find.text('lock left'), findsOneWidget);
      expect(find.text('margin 0.210'), findsOneWidget);
    });

    testWidgets('a thin margin is called out in rust', (tester) async {
      // Close confidences mean a near head-on view, where the lock is nearly a
      // coin toss. That is a placement fault worth seeing, not a number to
      // compare against a threshold in your head mid-pushup.
      await pumpHud(tester, pushupEvent(sideMargin: 0.01));

      final text = tester.widget<Text>(find.text('margin 0.010'));
      expect(text.style!.color, ReveilleColors.rustValue);
    });

    testWidgets('shows all three signals with their weights', (tester) async {
      await pumpHud(tester, pushupEvent());

      expect(find.text('elbow'), findsOneWidget);
      expect(find.text('96.50'), findsOneWidget);
      expect(find.text('w 0.60'), findsOneWidget);

      expect(find.text('displacement'), findsWidgets);
      expect(find.text('0.34'), findsOneWidget);
      expect(find.text('w 0.50'), findsOneWidget);

      expect(find.text('bodyLine'), findsOneWidget);
      expect(find.text('176.20'), findsOneWidget);
    });

    testWidgets('bodyLine carries no weight, because it never counts', (
      tester,
    ) async {
      // Showing "w 0.00" would read as a counting signal switched off rather
      // than a form check that was never a counting signal.
      await pumpHud(tester, pushupEvent());

      expect(find.text('w 0.00'), findsNothing);
    });
  });

  group('the displacement trace', () {
    testWidgets('accumulates samples across frames', (tester) async {
      await pumpInApp(
        tester,
        Stack(children: <Widget>[TuningHud(event: pushupEvent())]),
        surfaceSize: tall,
      );

      for (final d in <double>[0.1, 0.3, 0.6, 0.4]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Stack(
              children: <Widget>[
                TuningHud(event: pushupEvent(displacement: d)),
              ],
            ),
          ),
        );
      }

      expect(tester.takeException(), isNull);
    });

    test('a flat trace sits on the midline instead of dividing by zero', () {
      final painter = TracePainter(
        samples: const <double>[0.3, 0.3, 0.3],
        line: const Color(0xFFFFFFFF),
        baseline: const Color(0xFF000000),
      );

      expect(
        () => painter.paint(_recordingCanvas(), const Size(100, 40)),
        returnsNormally,
      );
    });

    test('fewer than two samples draws only the baseline', () {
      final painter = TracePainter(
        samples: const <double>[0.3],
        line: const Color(0xFFFFFFFF),
        baseline: const Color(0xFF000000),
      );

      expect(
        () => painter.paint(_recordingCanvas(), const Size(100, 40)),
        returnsNormally,
      );
    });

    test('repaints when the samples change, not when they do not', () {
      const line = Color(0xFFFFFFFF);
      const base = Color(0xFF000000);
      final a = TracePainter(
        samples: const <double>[0.1, 0.2],
        line: line,
        baseline: base,
      );

      expect(
        TracePainter(
          samples: const <double>[0.1, 0.2],
          line: line,
          baseline: base,
        ).shouldRepaint(a),
        isFalse,
      );
      // A full buffer keeps the same length forever, so length alone is not
      // enough to notice a change.
      expect(
        TracePainter(
          samples: const <double>[0.1, 0.9],
          line: line,
          baseline: base,
        ).shouldRepaint(a),
        isTrue,
      );
    });
  });

  group('it does not get in the way', () {
    testWidgets('the HUD never swallows a touch', (tester) async {
      // It sits over the preview, and the abort control sits under it. An
      // overlay that eats the abort at 5am is unacceptable.
      var aborted = 0;
      await pumpInApp(
        tester,
        MissionScreen(
          event: event(phase: RepPhase.ready),
          repTarget: 20,
          onAbort: () => aborted++,
          exercise: ExerciseType.squat,
        ),
        surfaceSize: tall,
      );

      final hud = find.byType(TuningHud);
      expect(hud, findsOneWidget);
      expect(
        tester
            .widget<IgnorePointer>(
              find.descendant(of: hud, matching: find.byType(IgnorePointer)),
            )
            .ignoring,
        isTrue,
      );
      expect(aborted, 0);
    });
  });
}

Canvas _recordingCanvas() => Canvas(ui.PictureRecorder());

extension on Decoration {
  Color let() => (this as BoxDecoration).color!;
}
