import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show RepPhase;
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/screens/mission/mission_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/skeleton_overlay.dart';
import 'package:reveille/ui/widgets/tally.dart';

import '../support/pump.dart';

void main() {
  setUp(() => MissionPreviewView.suppressForTesting = true);
  tearDown(() => MissionPreviewView.suppressForTesting = false);

  const tall = Size(500, 1200);

  MissionEvent event({
    int reps = 0,
    int remaining = 20,
    String? hint,
    List<double> landmarks = const <double>[],
    String? lockedSide,
    RepPhase phase = RepPhase.ready,
  }) => MissionEvent(
    type: MissionEventType.phase,
    phase: phase,
    reps: reps,
    remaining: remaining,
    confidence: 0.9,
    hint: hint,
    landmarks: landmarks,
    lockedSide: lockedSide,
  );

  Future<void> pumpMission(
    WidgetTester tester, {
    MissionEvent? e,
    int repTarget = 20,
    VoidCallback? onAbort,
  }) => pumpInApp(
    tester,
    MissionScreen(event: e, repTarget: repTarget, onAbort: onAbort ?? () {}),
    surfaceSize: tall,
  );

  group('the count', () {
    testWidgets('counts down remaining, not up completed', (tester) async {
      // "12 to go" is the number a tired person wants, not "8 done".
      await pumpMission(tester, e: event(reps: 8));

      expect(find.text('12'), findsOneWidget);
      expect(find.text('8'), findsNothing);
      expect(find.text('TO GO'), findsOneWidget);
    });

    testWidgets('shows the full target before the first rep', (tester) async {
      await pumpMission(tester, e: event());

      expect(find.text('20'), findsOneWidget);
    });

    testWidgets('shows zero at completion rather than a negative', (
      tester,
    ) async {
      await pumpMission(tester, e: event(reps: 25));

      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('is announced as a count, not a bare numeral', (tester) async {
      await pumpMission(tester, e: event(reps: 19));

      final text = tester.widget<Text>(find.text('1'));
      expect(text.semanticsLabel, '1 rep to go');
    });

    testWidgets('is drawn in sodium at the counter size', (tester) async {
      await pumpMission(tester, e: event(reps: 5));

      final text = tester.widget<Text>(find.text('15'));
      expect(text.style!.color, ReveilleColors.sodiumValue);
      expect(text.style!.fontSize, 128);
    });
  });

  group('form hints', () {
    testWidgets('a hint key renders as its copy, never as the key', (
      tester,
    ) async {
      await pumpMission(tester, e: event(hint: 'not_deep_enough'));

      expect(find.text('Go lower'), findsOneWidget);
      expect(find.text('not_deep_enough'), findsNothing);
    });

    testWidgets('an unknown key shows nothing rather than raw text', (
      tester,
    ) async {
      // Showing `hips_piking` to a half-asleep user is worse than silence.
      await pumpMission(tester, e: event(hint: 'invented_key'));

      expect(find.textContaining('invented_key'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the layout does not shift when a hint appears', (
      tester,
    ) async {
      // The abort control must not move under a finger mid-rep.
      await pumpMission(tester, e: event());
      final without = tester.getTopLeft(find.byType(Tally));

      await pumpMission(tester, e: event(hint: 'too_fast'));
      final with_ = tester.getTopLeft(find.byType(Tally));

      expect(with_, without);
    });
  });

  group('the tally', () {
    testWidgets('reflects the completed count', (tester) async {
      await pumpMission(tester, e: event(reps: 7));

      final tally = tester.widget<Tally>(find.byType(Tally));
      expect(tally.completed, 7);
      expect(tally.target, 20);
    });
  });

  group('the skeleton overlay', () {
    testWidgets('is absent before any landmarks arrive', (tester) async {
      await pumpMission(tester, e: event());

      expect(find.byType(SkeletonOverlay), findsNothing);
    });

    testWidgets('appears once landmarks are streaming', (tester) async {
      await pumpMission(
        tester,
        e: event(landmarks: List<double>.filled(Lm.count * 3, 0.5)),
      );

      expect(find.byType(SkeletonOverlay), findsOneWidget);
    });

    testWidgets('passes the locked side through for pushups', (tester) async {
      await pumpMission(
        tester,
        e: event(
          landmarks: List<double>.filled(Lm.count * 3, 0.5),
          lockedSide: 'right',
        ),
      );

      final overlay = tester.widget<SkeletonOverlay>(
        find.byType(SkeletonOverlay),
      );
      expect(overlay.lockedSide, 'right');
    });
  });

  group('abort', () {
    testWidgets('fires only after the full hold', (tester) async {
      var aborted = 0;
      await pumpMission(tester, e: event(), onAbort: () => aborted++);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text(MissionStrings.holdToAbort)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 9));

      expect(aborted, 0, reason: 'nine seconds is not ten');

      await tester.pump(const Duration(seconds: 2));
      expect(aborted, 1);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('releasing early aborts nothing', (tester) async {
      var aborted = 0;
      await pumpMission(tester, e: event(), onAbort: () => aborted++);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text(MissionStrings.holdToAbort)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 5));
      await gesture.up();
      await tester.pump(const Duration(seconds: 10));

      expect(aborted, 0);
    });
  });

  group('robustness', () {
    testWidgets('shows the framing guide before the first event arrives', (
      tester,
    ) async {
      // Not the counter: "20 to go" before the app can see the user implies
      // the mission has started. Covered fully in calibration_view_test.
      await pumpMission(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('20'), findsNothing);
    });

    testWidgets('survives a truncated landmark list', (tester) async {
      // The channel filters malformed payloads, but the screen must not be
      // the thing that crashes if a short list ever reaches it.
      await pumpMission(
        tester,
        e: event(landmarks: const <double>[0.1, 0.2, 0.9]),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('survives 200% text scale', (tester) async {
      await pumpInApp(
        tester,
        MissionScreen(
          event: event(reps: 5, hint: 'too_fast'),
          repTarget: 20,
          onAbort: () {},
        ),
        surfaceSize: tall,
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
