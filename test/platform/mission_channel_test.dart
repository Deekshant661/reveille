import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show RepPhase;
import 'package:reveille/platform/mission_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodSpec = MethodChannel(MissionChannel.methodChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late Object? Function(MethodCall call) reply;

  setUp(() {
    calls = <MethodCall>[];
    reply = (_) => <String, Object?>{'started': true, 'ok': true};

    messenger.setMockMethodCallHandler(methodSpec, (call) async {
      calls.add(call);
      return reply(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(methodSpec, null));

  const channel = MissionChannel(method: methodSpec);

  group('start', () {
    test('sends the contract arguments', () async {
      final result = await channel.start(
        exercise: ExerciseType.kneePushup,
        repTarget: 8,
      );

      expect(result.isOk, isTrue);
      final args = (calls.single.arguments as Map).cast<String, Object?>();
      expect(args['exercise'], 'kneePushup');
      expect(args['repTarget'], 8);
      expect(args['cameraFacing'], 'front');
    });

    test('honours a back-camera request', () async {
      await channel.start(
        exercise: ExerciseType.squat,
        repTarget: 20,
        cameraFacing: 'back',
      );

      expect((calls.single.arguments as Map)['cameraFacing'], 'back');
    });

    test('a refused camera maps to a typed failure', () async {
      reply = (_) => <String, Object?>{
        'started': false,
        'reason': 'camera_denied',
      };

      final result = await channel.start(
        exercise: ExerciseType.squat,
        repTarget: 20,
      );

      expect(result.errorOrNull, MissionFailure.cameraDenied);
    });

    test('an unrecognised reason degrades to unknown', () async {
      reply = (_) => <String, Object?>{
        'started': false,
        'reason': 'something_new',
      };

      expect(
        (await channel.start(
          exercise: ExerciseType.squat,
          repTarget: 20,
        )).errorOrNull,
        MissionFailure.unknown,
      );
    });

    test('a PlatformException is caught', () async {
      reply = (_) => throw PlatformException(code: 'boom');

      expect(
        (await channel.start(
          exercise: ExerciseType.squat,
          repTarget: 20,
        )).isErr,
        isTrue,
      );
    });
  });

  group('stop', () {
    test('reports success', () async {
      expect((await channel.stop()).isOk, isTrue);
      expect(calls.single.method, 'stop');
    });

    test(
      'reports failure rather than pretending the camera was released',
      () async {
        // A camera left bound keeps the foreground service and the privacy
        // indicator alive, which is the impression this app cannot afford.
        reply = (_) => <String, Object?>{'ok': false};

        expect((await channel.stop()).isErr, isTrue);
      },
    );

    test('survives a PlatformException', () async {
      reply = (_) => throw PlatformException(code: 'boom');

      expect((await channel.stop()).isErr, isTrue);
    });
  });

  group('recalibrate', () {
    test('is sent as its own method', () async {
      expect((await channel.recalibrate()).isOk, isTrue);
      expect(calls.single.method, 'recalibrate');
    });
  });

  group('decoding a well-formed event', () {
    test('reads every documented field', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'rep',
        'phase': 'up',
        'reps': 5,
        'remaining': 15,
        'confidence': 0.82,
        'hint': null,
        'landmarks': <double>[0.1, 0.2, 0.9],
        'fps': 24.5,
      })!;

      expect(event.type, MissionEventType.rep);
      expect(event.phase, RepPhase.up);
      expect(event.reps, 5);
      expect(event.remaining, 15);
      expect(event.confidence, closeTo(0.82, 1e-9));
      expect(event.hint, isNull);
      expect(event.landmarks, <double>[0.1, 0.2, 0.9]);
      expect(event.fps, closeTo(24.5, 1e-9));
      expect(event.isRepCompletion, isTrue);
    });

    test('reads the debug-only pushup fields', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'phase': 'down',
        'reps': 0,
        'remaining': 10,
        'confidence': 0.7,
        'lockedSide': 'right',
        'signals': <String, Object?>{'elbow': 0.8, 'displacement': 0.75},
        'displacement': 0.31,
      })!;

      expect(event.lockedSide, 'right');
      expect(event.signals['elbow'], closeTo(0.8, 1e-9));
      expect(event.displacement, closeTo(0.31, 1e-9));
    });

    test('reads the rest of the debug block', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'phase': 'down',
        'reps': 0,
        'remaining': 10,
        'confidence': 0.7,
        'angle': 118.4,
        'depth': 0.62,
        'gates': <String, Object?>{'tracking': true, 'depth': false},
        'landmarkConfidence': <String, Object?>{'23': 0.91, '25': 0.44},
        'sideMargin': 0.21,
      })!;

      expect(event.angle, closeTo(118.4, 1e-9));
      expect(event.depth, closeTo(0.62, 1e-9));
      expect(event.gates['tracking'], isTrue);
      expect(event.gates['depth'], isFalse);
      expect(event.sideMargin, closeTo(0.21, 1e-9));
    });

    test('landmark confidence keys arrive as strings and decode to ints', () {
      // The standard message codec has no integer-keyed map, so native
      // stringifies. Failing to parse them back would leave the HUD's
      // confidence table permanently empty on a device and full in tests.
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'landmarkConfidence': <String, Object?>{'23': 0.91, '27': 0.4},
      })!;

      expect(event.landmarkConfidence[23], closeTo(0.91, 1e-9));
      expect(event.landmarkConfidence[27], closeTo(0.4, 1e-9));
    });

    test('a release payload with no debug block decodes to empty, not null', () {
      // Release builds drop the whole block. The HUD is compiled out there, but
      // the decoder still runs and must not throw or produce nulls the UI has
      // to guard.
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'phase': 'down',
        'reps': 2,
        'remaining': 8,
        'confidence': 0.9,
      })!;

      expect(event.fps, isNull);
      expect(event.angle, isNull);
      expect(event.depth, isNull);
      expect(event.sideMargin, isNull);
      expect(event.gates, isEmpty);
      expect(event.landmarkConfidence, isEmpty);
      expect(event.signals, isEmpty);
      expect(event.reps, 2, reason: 'the shipping fields still decode');
    });

    test('junk in the debug maps is dropped, not carried through', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'gates': <Object?, Object?>{'tracking': 'yes', 'depth': true},
        'landmarkConfidence': <Object?, Object?>{'left-hip': 0.9, '23': 0.5},
      })!;

      expect(event.gates.containsKey('tracking'), isFalse);
      expect(event.gates['depth'], isTrue);
      expect(event.landmarkConfidence.containsKey(23), isTrue);
      expect(event.landmarkConfidence, hasLength(1));
    });

    test('accepts every documented event type', () {
      for (final type in <String>[
        'phase',
        'rep',
        'hint',
        'complete',
        'error',
      ]) {
        expect(
          MissionChannel.decode(<String, Object?>{'type': type})?.type.name,
          type,
          reason: type,
        );
      }
    });

    test('accepts every phase the engine can report', () {
      for (final phase in RepPhase.values) {
        expect(
          MissionChannel.decode(<String, Object?>{
            'type': 'phase',
            'phase': phase.name,
          })?.phase,
          phase,
          reason: phase.name,
        );
      }
    });
  });

  group('malformed payloads are dropped, never thrown', () {
    // The alarm is ringing and the camera is up. An exception here leaves the
    // user with no way to silence it short of rebooting, so a single bad frame
    // must never take the mission down.

    test('a null payload', () {
      expect(MissionChannel.decode(null), isNull);
    });

    test('a payload that is not a map', () {
      expect(MissionChannel.decode('garbage'), isNull);
      expect(MissionChannel.decode(42), isNull);
      expect(MissionChannel.decode(<int>[1, 2, 3]), isNull);
    });

    test('a map with no type', () {
      expect(MissionChannel.decode(<String, Object?>{'reps': 3}), isNull);
    });

    test('a map with an unrecognised type', () {
      expect(
        MissionChannel.decode(<String, Object?>{'type': 'telemetry'}),
        isNull,
      );
    });

    test('missing numeric fields default rather than throwing', () {
      final event = MissionChannel.decode(<String, Object?>{'type': 'hint'})!;

      expect(event.reps, 0);
      expect(event.remaining, 0);
      expect(event.confidence, 0);
      expect(event.landmarks, isEmpty);
      expect(event.fps, isNull);
    });

    test('wrongly-typed numeric fields do not throw', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'rep',
        'reps': 'five',
        'remaining': null,
        'confidence': <String>['nope'],
      })!;

      expect(event.reps, 0);
      expect(event.remaining, 0);
      expect(event.confidence, 0);
    });

    test('an int where a double is expected is widened', () {
      // Platform channels deliver a whole number as an int, so a confidence
      // of exactly 1 arrives as 1 rather than 1.0.
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'rep',
        'confidence': 1,
        'fps': 30,
      })!;

      expect(event.confidence, 1.0);
      expect(event.fps, 30.0);
    });

    test('an unrecognised phase keeps the event rather than dropping it', () {
      // The rep count in it is still useful; discarding the whole event over
      // one unknown string would lose a completed rep.
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'rep',
        'phase': 'somersaulting',
        'reps': 7,
      })!;

      expect(event.reps, 7);
      expect(event.phase, RepPhase.idle);
    });

    test('a malformed landmark list is filtered, not fatal', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'landmarks': <Object?>[0.1, 'x', null, 0.3],
      })!;

      expect(event.landmarks, <double>[0.1, 0.3]);
    });

    test('a malformed signals map is filtered, not fatal', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'signals': <Object?, Object?>{'elbow': 0.5, 1: 2, 'bad': 'x'},
      })!;

      expect(event.signals, <String, double>{'elbow': 0.5});
    });

    test('landmarks arriving as ints are widened', () {
      final event = MissionChannel.decode(<String, Object?>{
        'type': 'phase',
        'landmarks': <Object?>[0, 1, 1],
      })!;

      expect(event.landmarks, <double>[0.0, 1.0, 1.0]);
    });
  });

  group('the event stream', () {
    const eventSpec = EventChannel(MissionChannel.eventChannelName);

    setUp(() {
      messenger.setMockStreamHandler(
        eventSpec,
        MockStreamHandler.inline(
          onListen: (arguments, sink) {
            sink
              ..success(<String, Object?>{
                'type': 'phase',
                'phase': 'ready',
                'reps': 0,
              })
              // A malformed event in the middle of a real stream: the mission
              // must survive it and keep counting.
              ..success('not a map')
              ..success(<String, Object?>{
                'type': 'rep',
                'phase': 'up',
                'reps': 1,
              })
              ..endOfStream();
          },
        ),
      );
    });

    tearDown(() => messenger.setMockStreamHandler(eventSpec, null));

    test('drops the malformed event and delivers the rest', () async {
      const streamed = MissionChannel(method: methodSpec, events: eventSpec);

      final received = await streamed.events().toList();

      expect(received, hasLength(2));
      expect(received.first.phase, RepPhase.ready);
      expect(received.last.reps, 1);
      expect(received.last.isRepCompletion, isTrue);
    });
  });
}
