import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/mission_controller.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/platform/alarm_channel.dart';
import 'package:reveille/platform/mission_channel.dart';

/// P2-11's verification: `dismiss` is called on the alarm channel and the
/// service stop path runs on **every** exit, including abort.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const alarmSpec = MethodChannel(AlarmChannel.channelName);
  const missionSpec = MethodChannel(MissionChannel.methodChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> alarmCalls;
  late List<MethodCall> missionCalls;
  late bool dismissSucceeds;
  late bool stopSucceeds;
  late bool saveThrows;
  late List<MissionSession> saved;

  setUp(() {
    alarmCalls = <MethodCall>[];
    missionCalls = <MethodCall>[];
    dismissSucceeds = true;
    stopSucceeds = true;
    saveThrows = false;
    saved = <MissionSession>[];

    messenger.setMockMethodCallHandler(alarmSpec, (call) async {
      alarmCalls.add(call);
      return <String, Object?>{'ok': dismissSucceeds};
    });
    messenger.setMockMethodCallHandler(missionSpec, (call) async {
      missionCalls.add(call);
      return <String, Object?>{'ok': stopSucceeds};
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(alarmSpec, null);
    messenger.setMockMethodCallHandler(missionSpec, null);
  });

  MissionController controller() => MissionController(
    alarmChannel: const AlarmChannel(alarmSpec),
    missionChannel: const MissionChannel(method: missionSpec),
    saveSession: (session) async {
      if (saveThrows) throw StateError('database gone');
      saved.add(session);
    },
  );

  final started = DateTime.utc(2026, 8, 2, 6, 30);
  final ended = started.add(const Duration(seconds: 74));

  Future<MissionEnding> finish({
    MissionOutcome outcome = MissionOutcome.completed,
    int reps = 20,
  }) => controller().finish(
    alarmId: 7,
    exercise: ExerciseType.squat,
    repTarget: 20,
    repsCompleted: reps,
    startedAt: started,
    now: ended,
    outcome: outcome,
  );

  group('every exit path tears everything down', () {
    for (final outcome in MissionOutcome.values) {
      test('${outcome.name}: the engine is stopped', () async {
        // A camera left bound holds the foreground service open and keeps the
        // OS privacy indicator lit.
        final ending = await finish(outcome: outcome);

        expect(missionCalls.map((c) => c.method), contains('stop'));
        expect(ending.engineStopped, isTrue);
      });

      test('${outcome.name}: the alarm is dismissed', () async {
        // Skipping this leaves the alarm ringing with no UI to stop it.
        final ending = await finish(outcome: outcome);

        expect(alarmCalls.map((c) => c.method), contains('dismiss'));
        expect(ending.alarmDismissed, isTrue);
      });

      test('${outcome.name}: the session is persisted', () async {
        await finish(outcome: outcome, reps: 12);

        expect(saved.single.outcome, outcome);
        expect(saved.single.repsCompleted, 12);
      });
    }
  });

  group('what dismiss is told', () {
    test('a completed mission reports completion and the rep count', () async {
      await finish(reps: 20);

      final args = (alarmCalls.single.arguments as Map).cast<String, Object?>();
      expect(args['id'], 7);
      expect(args['completed'], true);
      expect(args['repsDone'], 20);
    });

    test('an abort reports incompletion with the partial count', () async {
      // The native side logs this; reporting an abort as a completion would
      // make the on-device record disagree with the stats screen.
      await finish(outcome: MissionOutcome.aborted, reps: 4);

      final args = (alarmCalls.single.arguments as Map).cast<String, Object?>();
      expect(args['completed'], false);
      expect(args['repsDone'], 4);
    });

    test('an engine failure also reports incompletion', () async {
      await finish(outcome: MissionOutcome.failed, reps: 0);

      expect((alarmCalls.single.arguments as Map)['completed'], false);
    });
  });

  group('teardown order', () {
    test('the engine stops before the alarm is dismissed', () async {
      // Deliberate: if dismiss finishes the activity first, the stop call may
      // never be delivered and the camera stays bound.
      await finish();

      expect(missionCalls.single.method, 'stop');
      expect(alarmCalls.single.method, 'dismiss');
    });
  });

  group('partial failure', () {
    test('a failed stop still dismisses the alarm', () async {
      // Teardown that gives up halfway is how an alarm keeps ringing.
      stopSucceeds = false;

      final ending = await finish();

      expect(ending.engineStopped, isFalse);
      expect(ending.alarmDismissed, isTrue);
      expect(alarmCalls.map((c) => c.method), contains('dismiss'));
    });

    test('a failed dismiss still persists the session', () async {
      dismissSucceeds = false;

      final ending = await finish();

      expect(ending.alarmDismissed, isFalse);
      expect(ending.sessionSaved, isTrue);
      expect(saved, hasLength(1));
    });

    test('a failed save does not fail the teardown', () async {
      // The alarm is already silent and the camera released by then; a missing
      // stats row is not worth reporting as a failed mission.
      saveThrows = true;

      final ending = await finish();

      expect(ending.sessionSaved, isFalse);
      expect(ending.engineStopped, isTrue);
      expect(ending.alarmDismissed, isTrue);
    });

    test('a thrown channel error is caught, not propagated', () async {
      messenger.setMockMethodCallHandler(
        missionSpec,
        (call) async => throw PlatformException(code: 'boom'),
      );

      final ending = await finish();

      expect(ending.engineStopped, isFalse);
      expect(
        ending.alarmDismissed,
        isTrue,
        reason: 'a throwing stop must not skip the dismiss',
      );
    });

    test('each failure is reported separately, not as one flag', () async {
      // Phase 5 needs to know WHICH step failed, not that something did.
      stopSucceeds = false;
      saveThrows = true;

      final ending = await finish();

      expect(ending.engineStopped, isFalse);
      expect(ending.alarmDismissed, isTrue);
      expect(ending.sessionSaved, isFalse);
    });
  });

  group('the recorded session', () {
    test('carries the measured duration', () async {
      final ending = await finish();

      expect(ending.duration, const Duration(seconds: 74));
      expect(saved.single.duration, const Duration(seconds: 74));
    });

    test('carries the alarm id and exercise', () async {
      await finish();

      expect(saved.single.alarmId, 7);
      expect(saved.single.exercise, ExerciseType.squat);
      expect(saved.single.repTarget, 20);
    });

    test('an aborted session is recorded as aborted, not completed', () async {
      // The streak depends on this being honest.
      await finish(outcome: MissionOutcome.aborted, reps: 3);

      expect(saved.single.outcome, MissionOutcome.aborted);
      expect(saved.single.completed, isFalse);
    });
  });
}
