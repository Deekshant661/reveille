import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/platform/alarm_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AlarmChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;

  /// Installs a fake native side that answers with [reply], recording every
  /// call so the argument map can be asserted against the contract.
  void mockNative(Object? Function(MethodCall call) reply) {
    calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return reply(call);
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  const alarm = Alarm(
    id: 7,
    hour: 6,
    minute: 30,
    label: 'Gym',
    mission: MissionConfig(exercise: ExerciseType.kneePushup, repTarget: 8),
    soundAsset: 'content://alarm/3',
    volumePercent: 70,
    vibrate: false,
  );

  final triggerAt = DateTime.utc(2026, 8, 2, 6, 30);

  group('schedule — success', () {
    test('returns Ok and sends every field the contract names', () async {
      mockNative((_) => <String, Object?>{'scheduled': true, 'reason': null});

      final result = await const AlarmChannel(
        channel,
      ).schedule(alarm, triggerAt);

      expect(result.isOk, isTrue);
      expect(calls.single.method, 'schedule');

      final args = (calls.single.arguments as Map).cast<String, Object?>();
      expect(args['id'], 7);
      expect(args['triggerAtMs'], triggerAt.millisecondsSinceEpoch);
      expect(args['label'], 'Gym');
      expect(args['soundAsset'], 'content://alarm/3');
      expect(args['volumePercent'], 70);
      expect(args['vibrate'], false);
      expect(args['exercise'], 'kneePushup');
      expect(args['repTarget'], 8);
      expect(args['repeatDays'], <int>[]);
    });

    test(
      'the repeat rule crosses so the mirror can roll the alarm forward',
      () async {
        // Without this the native side cannot distinguish a repeating alarm from
        // a one-off, and an aborted mission loses the alarm for good.
        mockNative((_) => <String, Object?>{'scheduled': true});

        await const AlarmChannel(
          channel,
        ).schedule(alarm.copyWith(repeat: Repeat.weekdays), triggerAt);

        final args = (calls.single.arguments as Map).cast<String, Object?>();
        expect(args['repeatDays'], <int>[1, 2, 3, 4, 5]);
      },
    );

    test('sends the trigger time as UTC epoch millis', () async {
      // The contract says "absolute epoch millis, UTC". A local DateTime must
      // be converted, not passed through — an eight-hour error here is an
      // alarm that fires in the afternoon.
      mockNative((_) => <String, Object?>{'scheduled': true});

      final local = DateTime.utc(2026, 8, 2, 6, 30).toLocal();
      await const AlarmChannel(channel).schedule(alarm, local);

      final args = (calls.single.arguments as Map).cast<String, Object?>();
      expect(args['triggerAtMs'], triggerAt.millisecondsSinceEpoch);
    });

    test('the exercise crosses as its wire name for every variant', () async {
      for (final e in ExerciseType.values) {
        mockNative((_) => <String, Object?>{'scheduled': true});
        await const AlarmChannel(channel).schedule(
          alarm.copyWith(mission: MissionConfig(exercise: e)),
          triggerAt,
        );

        final args = (calls.single.arguments as Map).cast<String, Object?>();
        expect(args['exercise'], e.wireName, reason: e.name);
      }
    });
  });

  group('schedule — each failure reason', () {
    test('exact_alarm_denied maps to the typed failure', () async {
      mockNative(
        (_) => <String, Object?>{
          'scheduled': false,
          'reason': 'exact_alarm_denied',
        },
      );

      final result = await const AlarmChannel(
        channel,
      ).schedule(alarm, triggerAt);

      expect(result.errorOrNull, AlarmFailure.exactAlarmDenied);
    });

    test('fsi_denied maps to the typed failure', () async {
      mockNative(
        (_) => <String, Object?>{'scheduled': false, 'reason': 'fsi_denied'},
      );

      final result = await const AlarmChannel(
        channel,
      ).schedule(alarm, triggerAt);

      expect(result.errorOrNull, AlarmFailure.fsiDenied);
      expect(
        result.errorOrNull!.isDegradationNotFailure,
        isTrue,
        reason: 'the alarm still rings as a heads-up, so this is not fatal',
      );
    });

    test('unknown maps to the typed failure', () async {
      mockNative(
        (_) => <String, Object?>{'scheduled': false, 'reason': 'unknown'},
      );

      expect(
        (await const AlarmChannel(
          channel,
        ).schedule(alarm, triggerAt)).errorOrNull,
        AlarmFailure.unknown,
      );
    });

    test('an unrecognised reason degrades to unknown, not a crash', () async {
      mockNative(
        (_) => <String, Object?>{
          'scheduled': false,
          'reason': 'something_new_from_a_future_native_build',
        },
      );

      expect(
        (await const AlarmChannel(
          channel,
        ).schedule(alarm, triggerAt)).errorOrNull,
        AlarmFailure.unknown,
      );
    });

    test('a missing reason degrades to unknown', () async {
      mockNative((_) => <String, Object?>{'scheduled': false});

      expect(
        (await const AlarmChannel(
          channel,
        ).schedule(alarm, triggerAt)).errorOrNull,
        AlarmFailure.unknown,
      );
    });

    test('a null reply is a failure, not a success', () async {
      mockNative((_) => null);

      expect(
        (await const AlarmChannel(channel).schedule(alarm, triggerAt)).isErr,
        isTrue,
      );
    });

    test('a PlatformException is caught rather than thrown', () async {
      mockNative((_) => throw PlatformException(code: 'boom'));

      final result = await const AlarmChannel(
        channel,
      ).schedule(alarm, triggerAt);

      expect(result.errorOrNull, AlarmFailure.unknown);
    });

    test('a missing native implementation is caught', () async {
      // What a widget test with no native side looks like. Must not crash.
      messenger.setMockMethodCallHandler(channel, null);

      final result = await const AlarmChannel(
        channel,
      ).schedule(alarm, triggerAt);

      expect(result.errorOrNull, AlarmFailure.unknown);
    });
  });

  group('cancel', () {
    test('sends the id and reports success', () async {
      mockNative((_) => <String, Object?>{'cancelled': true});

      expect((await const AlarmChannel(channel).cancel(7)).isOk, isTrue);
      expect(calls.single.method, 'cancel');
      expect((calls.single.arguments as Map)['id'], 7);
    });

    test('reports failure when the native side says so', () async {
      mockNative((_) => <String, Object?>{'cancelled': false});

      expect((await const AlarmChannel(channel).cancel(7)).isErr, isTrue);
    });

    test('survives a PlatformException', () async {
      mockNative((_) => throw PlatformException(code: 'boom'));

      expect((await const AlarmChannel(channel).cancel(7)).isErr, isTrue);
    });
  });

  group('scheduledIds', () {
    test('returns the ids the OS holds', () async {
      mockNative(
        (_) => <String, Object?>{
          'ids': <Object?>[1, 2, 3],
        },
      );

      final result = await const AlarmChannel(channel).scheduledIds();

      expect(result.valueOrNull, <int>[1, 2, 3]);
    });

    test('an empty list is a legitimate answer', () async {
      mockNative((_) => <String, Object?>{'ids': <Object?>[]});

      expect(
        (await const AlarmChannel(channel).scheduledIds()).valueOrNull,
        isEmpty,
      );
    });

    test('a failure is an Err, NOT an empty list', () async {
      // This distinction is load-bearing. Reconciliation treats an empty list
      // as "the OS has dropped everything" and re-registers the lot; doing
      // that on a transient channel error would produce a re-register storm,
      // which Huawei's PowerGenie flags as frequent waking and then restricts.
      mockNative((_) => throw PlatformException(code: 'boom'));

      final result = await const AlarmChannel(channel).scheduledIds();

      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
    });

    test('a malformed reply is an Err, not a silent empty list', () async {
      mockNative((_) => <String, Object?>{'ids': 'not a list'});

      expect((await const AlarmChannel(channel).scheduledIds()).isErr, isTrue);
    });

    test('non-integer entries are dropped rather than crashing', () async {
      mockNative(
        (_) => <String, Object?>{
          'ids': <Object?>[1, 'two', null, 3],
        },
      );

      expect(
        (await const AlarmChannel(channel).scheduledIds()).valueOrNull,
        <int>[1, 3],
      );
    });
  });

  group('dismiss', () {
    test('sends id, completion and rep count', () async {
      mockNative((_) => <String, Object?>{'ok': true});

      final result = await const AlarmChannel(
        channel,
      ).dismiss(id: 7, completed: true, repsDone: 20);

      expect(result.isOk, isTrue);
      expect(calls.single.method, 'dismiss');

      final args = (calls.single.arguments as Map).cast<String, Object?>();
      expect(args['id'], 7);
      expect(args['completed'], true);
      expect(args['repsDone'], 20);
    });

    test('an aborted mission dismisses with completed false', () async {
      mockNative((_) => <String, Object?>{'ok': true});

      await const AlarmChannel(
        channel,
      ).dismiss(id: 7, completed: false, repsDone: 4);

      final args = (calls.single.arguments as Map).cast<String, Object?>();
      expect(args['completed'], false);
      expect(args['repsDone'], 4);
    });

    test('reports failure rather than pretending the alarm stopped', () async {
      // If dismiss silently "succeeds" while the alarm keeps ringing, the user
      // has no way out. The caller has to be able to see this.
      mockNative((_) => <String, Object?>{'ok': false});

      expect(
        (await const AlarmChannel(
          channel,
        ).dismiss(id: 7, completed: true, repsDone: 20)).isErr,
        isTrue,
      );
    });
  });

  group('AlarmFailure', () {
    test('maps every reason string in the native contract', () {
      expect(
        AlarmFailure.fromReason('exact_alarm_denied'),
        AlarmFailure.exactAlarmDenied,
      );
      expect(AlarmFailure.fromReason('fsi_denied'), AlarmFailure.fsiDenied);
      expect(AlarmFailure.fromReason('unknown'), AlarmFailure.unknown);
      expect(AlarmFailure.fromReason(null), AlarmFailure.unknown);
    });

    test('only fsi_denied still rings', () {
      expect(AlarmFailure.fsiDenied.isDegradationNotFailure, isTrue);
      expect(AlarmFailure.exactAlarmDenied.isDegradationNotFailure, isFalse);
      expect(AlarmFailure.unknown.isDegradationNotFailure, isFalse);
    });
  });
}
