import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/alarm_reconciler.dart';
import 'package:reveille/data/db/alarm_dao.dart';
import 'package:reveille/data/db/database.dart';
import 'package:reveille/data/repositories/alarm_repository_impl.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/platform/alarm_channel.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  const channelSpec = MethodChannel(AlarmChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late ReveilleDatabase db;
  late AlarmRepositoryImpl repository;
  late List<MethodCall> calls;

  /// Ids the fake OS currently holds.
  late Set<int> nativeIds;

  /// Makes `schedule` fail, to exercise the failure counters.
  late bool scheduleFails;

  /// Makes `scheduledIds` fail, to exercise the do-nothing path.
  late bool queryFails;

  setUp(() {
    db = ReveilleDatabase.memory();
    repository = AlarmRepositoryImpl(AlarmDao(db));
    calls = <MethodCall>[];
    nativeIds = <int>{};
    scheduleFails = false;
    queryFails = false;

    messenger.setMockMethodCallHandler(channelSpec, (call) async {
      calls.add(call);
      final args = (call.arguments as Map?)?.cast<String, Object?>();

      switch (call.method) {
        case 'scheduledIds':
          if (queryFails) throw PlatformException(code: 'boom');
          return <String, Object?>{'ids': nativeIds.toList()};
        case 'schedule':
          if (scheduleFails) {
            return <String, Object?>{
              'scheduled': false,
              'reason': 'exact_alarm_denied',
            };
          }
          nativeIds.add(args!['id']! as int);
          return <String, Object?>{'scheduled': true};
        case 'cancel':
          nativeIds.remove(args!['id']! as int);
          return <String, Object?>{'cancelled': true};
        default:
          return null;
      }
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channelSpec, null);
    await db.close();
  });

  final now = DateTime.utc(2026, 8, 1, 5, 0);
  final utc = tz.UTC;

  Future<ReconcileReport> run() => AlarmReconciler(
    repository: repository,
    channel: const AlarmChannel(channelSpec),
    location: utc,
  ).reconcile(now);

  const alarm = Alarm(id: 0, hour: 6, minute: 30, repeat: Repeat.everyDay);

  group('the missing-alarm case — the reason this exists', () {
    test('re-registers an enabled alarm the OS has lost', () async {
      // The exact scenario an OEM battery manager produces: our database still
      // believes the alarm exists, the OS has quietly dropped it.
      final saved = await repository.add(alarm);
      expect(nativeIds, isEmpty, reason: 'the OS has lost it');

      final report = await run();

      expect(report.reregistered, 1);
      expect(nativeIds, contains(saved.id));
      expect(calls.where((c) => c.method == 'schedule'), hasLength(1));
    });

    test('re-registers only what is missing, not everything', () async {
      // A re-register storm is what gets an app flagged by PowerGenie.
      final a = await repository.add(alarm);
      final b = await repository.add(alarm.copyWith(hour: 7));
      nativeIds.add(a.id);

      final report = await run();

      expect(report.alreadyScheduled, 1);
      expect(report.reregistered, 1);
      expect(calls.where((c) => c.method == 'schedule'), hasLength(1));
      expect(nativeIds, containsAll(<int>[a.id, b.id]));
    });

    test('reports a discrepancy so Phase 5 can spot a hostile OEM', () async {
      await repository.add(alarm);

      expect((await run()).foundDiscrepancy, isTrue);
    });

    test('a clean pass changes nothing and reports no discrepancy', () async {
      final saved = await repository.add(alarm);
      nativeIds.add(saved.id);

      final report = await run();

      expect(report.alreadyScheduled, 1);
      expect(report.reregistered, 0);
      expect(report.foundDiscrepancy, isFalse);
      expect(calls.where((c) => c.method == 'schedule'), isEmpty);
    });
  });

  group('stale registrations', () {
    test(
      'cancels an id the OS holds that the database no longer wants',
      () async {
        // Worse than a missed alarm: one the user deleted but which still fires,
        // and which they cannot turn off from the app.
        nativeIds.add(999);

        final report = await run();

        expect(report.cancelledStale, 1);
        expect(nativeIds, isEmpty);
      },
    );

    test('cancels the registration of an alarm that was disabled', () async {
      final saved = await repository.add(alarm);
      nativeIds.add(saved.id);
      await repository.setEnabled(saved.id, enabled: false);

      final report = await run();

      expect(report.cancelledStale, 1);
      expect(nativeIds, isEmpty);
    });

    test('a disabled alarm is never re-registered', () async {
      final saved = await repository.add(alarm.copyWith(enabled: false));

      final report = await run();

      expect(report.reregistered, 0);
      expect(nativeIds, isNot(contains(saved.id)));
    });
  });

  group('failure handling', () {
    test('a failed id query does nothing at all', () async {
      // Critically: it must NOT treat the failure as "nothing is scheduled"
      // and re-register everything.
      await repository.add(alarm);
      queryFails = true;

      final report = await run();

      expect(report.channelUnavailable, isTrue);
      expect(report.reregistered, 0);
      expect(calls.where((c) => c.method == 'schedule'), isEmpty);
      expect(calls.where((c) => c.method == 'cancel'), isEmpty);
    });

    test('a failed schedule is counted, not thrown', () async {
      await repository.add(alarm);
      scheduleFails = true;

      final report = await run();

      expect(report.failed, 1);
      expect(report.reregistered, 0);
    });

    test('one failure does not stop the other alarms being repaired', () async {
      await repository.add(alarm);
      await repository.add(alarm.copyWith(hour: 7));
      await repository.add(alarm.copyWith(hour: 8));

      final report = await run();

      expect(report.expected, 3);
      expect(report.reregistered, 3);
    });

    test(
      'an enabled alarm with no next occurrence is skipped, not fatal',
      () async {
        // A corrupted row must not stop the healthy alarms being repaired.
        await repository.add(alarm.copyWith(hour: 99));
        final good = await repository.add(alarm);

        final report = await run();

        expect(report.failed, 1);
        expect(report.reregistered, 1);
        expect(nativeIds, contains(good.id));
      },
    );
  });

  group('what gets scheduled', () {
    test('re-registration uses the computed next occurrence', () async {
      await repository.add(alarm);

      await run();

      final scheduleCall = calls.firstWhere((c) => c.method == 'schedule');
      final args = (scheduleCall.arguments as Map).cast<String, Object?>();

      // now is 05:00 on 2026-08-01 and the alarm is daily at 06:30, so the
      // next fire is 06:30 the same day.
      expect(
        args['triggerAtMs'],
        DateTime.utc(2026, 8, 1, 6, 30).millisecondsSinceEpoch,
      );
    });

    test(
      'the repeat rule is carried so the native mirror can roll forward',
      () async {
        await repository.add(alarm.copyWith(repeat: Repeat.weekdays));

        await run();

        final scheduleCall = calls.firstWhere((c) => c.method == 'schedule');
        final args = (scheduleCall.arguments as Map).cast<String, Object?>();
        expect(args['repeatDays'], <int>[1, 2, 3, 4, 5]);
      },
    );
  });

  group('no alarms', () {
    test('an empty database and an empty OS is a clean no-op', () async {
      final report = await run();

      expect(report.expected, 0);
      expect(report.foundDiscrepancy, isFalse);
      expect(calls.where((c) => c.method == 'schedule'), isEmpty);
    });
  });
}
