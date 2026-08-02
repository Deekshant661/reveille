import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/db/session_dao.dart';
import 'package:reveille/data/mission_controller.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show Hint, RepPhase;
import 'package:reveille/platform/alarm_channel.dart';
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/screens/mission/mission_screen.dart';
import 'package:reveille/ui/theme/motion.dart';
import 'package:reveille/ui/widgets/hold_to_confirm.dart';

import '../support/pump.dart';

/// P2-12's verification, end to end: the hold duration, early release
/// cancelling, and the session being recorded as aborted.
///
/// The abort is the one control in this app with a safety requirement attached.
/// Someone will eventually have a genuine emergency at 5am and must be able to
/// stop the alarm without doing twenty squats. It is deliberately unpleasant,
/// but it is never hidden and never disabled.
void main() {
  setUp(() => MissionPreviewView.suppressForTesting = true);
  tearDown(() => MissionPreviewView.suppressForTesting = false);

  const tall = Size(500, 1200);

  group('the hold', () {
    MissionEvent counting() => const MissionEvent(
      type: MissionEventType.phase,
      phase: RepPhase.ready,
      reps: 4,
      remaining: 16,
      confidence: 0.9,
    );

    Future<int Function()> pumpMission(
      WidgetTester tester, {
      MissionEvent? e,
    }) async {
      var aborted = 0;
      await pumpInApp(
        tester,
        MissionScreen(
          event: e ?? counting(),
          repTarget: 20,
          onAbort: () => aborted++,
        ),
        surfaceSize: tall,
      );
      return () => aborted;
    }

    Future<TestGesture> armAndHold(WidgetTester tester) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(HoldToConfirm)),
      );
      // The tap recogniser's deadline has to clear before the hold begins.
      await tester.pump(const Duration(milliseconds: 250));
      return gesture;
    }

    testWidgets('takes the full ten seconds', (tester) async {
      final aborted = await pumpMission(tester);
      await armAndHold(tester);

      await tester.pump(const Duration(milliseconds: 9900));
      expect(aborted(), 0, reason: 'the safety delay is not real');

      await tester.pump(const Duration(milliseconds: 300));
      expect(aborted(), 1);
    });

    testWidgets('defaults to the ten seconds the spec names', (tester) async {
      await pumpMission(tester);

      final hold = tester.widget<HoldToConfirm>(find.byType(HoldToConfirm));
      expect(hold.duration, Motion.abortHold);
      expect(Motion.abortHold, const Duration(seconds: 10));
    });

    testWidgets('an early release cancels', (tester) async {
      final aborted = await pumpMission(tester);
      final gesture = await armAndHold(tester);

      await tester.pump(const Duration(seconds: 9));
      await gesture.up();
      await tester.pump(const Duration(seconds: 5));

      expect(aborted(), 0);
    });

    testWidgets('a release forfeits all progress — no partial credit', (
      tester,
    ) async {
      // Otherwise three short presses would silence an alarm, which is exactly
      // what making the abort unpleasant is meant to prevent.
      final aborted = await pumpMission(tester);

      for (var i = 0; i < 3; i++) {
        final gesture = await armAndHold(tester);
        await tester.pump(const Duration(seconds: 9));
        await gesture.up();
        await tester.pump();
      }
      expect(aborted(), 0);

      final gesture = await armAndHold(tester);
      await tester.pump(const Duration(milliseconds: 9900));
      expect(aborted(), 0, reason: 'earlier holds leaked into this one');

      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      expect(aborted(), 1);
    });

    testWidgets('is reachable while still calibrating', (tester) async {
      // Calibration is when the abort matters most: if the camera cannot see
      // the user the mission never starts, so this is the only way out of a
      // ringing alarm. Hiding it here would leave the one unrecoverable state
      // as the one with no escape.
      final aborted = await pumpMission(
        tester,
        e: const MissionEvent(
          type: MissionEventType.phase,
          phase: RepPhase.calibrating,
          reps: 0,
          remaining: 20,
          confidence: 0.1,
          hint: Hint.noPerson,
        ),
      );

      expect(find.byType(HoldToConfirm), findsOneWidget);

      await armAndHold(tester);
      await tester.pump(const Duration(seconds: 11));
      expect(aborted(), 1);
    });

    testWidgets('is reachable before the first event arrives', (tester) async {
      await pumpInApp(
        tester,
        MissionScreen(event: null, repTarget: 20, onAbort: () {}),
        surfaceSize: tall,
      );

      expect(find.byType(HoldToConfirm), findsOneWidget);
    });

    testWidgets('reduce-motion does not shorten it', (tester) async {
      // Reduce-motion exists to prevent vestibular discomfort, not to shorten
      // a deliberate safety delay.
      var aborted = 0;
      await pumpInApp(
        tester,
        MissionScreen(
          event: counting(),
          repTarget: 20,
          onAbort: () => aborted++,
        ),
        surfaceSize: tall,
        disableAnimations: true,
      );

      await armAndHold(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(aborted, 0);

      await tester.pump(const Duration(seconds: 6));
      expect(aborted, 1);
    });
  });

  group('what an abort does', () {
    const alarmSpec = MethodChannel(AlarmChannel.channelName);
    const missionSpec = MethodChannel(MissionChannel.methodChannelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    late List<MethodCall> alarmCalls;
    late List<MissionSession> saved;

    setUp(() {
      alarmCalls = <MethodCall>[];
      saved = <MissionSession>[];
      messenger.setMockMethodCallHandler(alarmSpec, (call) async {
        alarmCalls.add(call);
        return <String, Object?>{'ok': true};
      });
      messenger.setMockMethodCallHandler(
        missionSpec,
        (call) async => <String, Object?>{'ok': true},
      );
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(alarmSpec, null);
      messenger.setMockMethodCallHandler(missionSpec, null);
    });

    final started = DateTime(2026, 8, 2, 6, 30);

    Future<MissionEnding> abort({int reps = 4}) =>
        MissionController(
          alarmChannel: const AlarmChannel(alarmSpec),
          missionChannel: const MissionChannel(method: missionSpec),
          saveSession: (s) async => saved.add(s),
        ).finish(
          alarmId: 3,
          exercise: ExerciseType.squat,
          repTarget: 20,
          repsCompleted: reps,
          startedAt: started,
          now: started.add(const Duration(seconds: 40)),
          outcome: MissionOutcome.aborted,
        );

    test('silences the alarm', () async {
      final ending = await abort();

      expect(alarmCalls.single.method, 'dismiss');
      expect(ending.alarmDismissed, isTrue);
    });

    test('records the session as aborted, with the partial count', () async {
      final ending = await abort(reps: 4);

      expect(saved.single.outcome, MissionOutcome.aborted);
      expect(saved.single.completed, isFalse);
      expect(saved.single.repsCompleted, 4);
      expect(ending.sessionSaved, isTrue);
    });

    test('breaks the streak — the run does not survive the gap', () async {
      // The abort is meant to cost something. If the run carried on across an
      // aborted day it would be the cheapest way out of every mission.
      await abort();

      MissionSession completedDaysAgo(int d) => MissionSession(
        id: d,
        alarmId: 3,
        exercise: ExerciseType.squat,
        repTarget: 20,
        repsCompleted: 20,
        startedAt: started.subtract(Duration(days: d)),
        duration: const Duration(minutes: 1),
        outcome: MissionOutcome.completed,
      );

      final history = <MissionSession>[
        ...saved,
        for (var d = 1; d <= 3; d++) completedDaysAgo(d),
      ];

      // Today's abort does not extend the run to four.
      expect(currentStreak(history, started), 3);

      // And it is a real break, not a pause: completing tomorrow starts over
      // at one rather than resuming at four. The aborted day is a hole in the
      // sequence and nothing bridges it.
      final tomorrow = started.add(const Duration(days: 1));
      final withTomorrow = <MissionSession>[
        ...history,
        MissionSession(
          id: 99,
          alarmId: 3,
          exercise: ExerciseType.squat,
          repTarget: 20,
          repsCompleted: 20,
          startedAt: tomorrow,
          duration: const Duration(minutes: 1),
          outcome: MissionOutcome.completed,
        ),
      ];
      expect(currentStreak(withTomorrow, tomorrow), 1);
    });

    test('the streak lapses at the end of the aborted day', () async {
      // The same-day grace exists so checking the app at 09:00 does not read as
      // a failure. It expires; it does not forgive the abort.
      await abort();

      final history = <MissionSession>[
        ...saved,
        MissionSession(
          id: 1,
          alarmId: 3,
          exercise: ExerciseType.squat,
          repTarget: 20,
          repsCompleted: 20,
          startedAt: started.subtract(const Duration(days: 1)),
          duration: const Duration(minutes: 1),
          outcome: MissionOutcome.completed,
        ),
      ];

      expect(currentStreak(history, started), 1);
      expect(currentStreak(history, started.add(const Duration(days: 1))), 0);
    });

    test('an abort does not fake a completion to the native side', () async {
      await abort();

      final args = (alarmCalls.single.arguments as Map).cast<String, Object?>();
      expect(args['completed'], false);
      expect(args['repsDone'], 4);
    });
  });
}
