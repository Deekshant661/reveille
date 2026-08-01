import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/db/alarm_dao.dart';
import 'package:reveille/data/db/database.dart';
import 'package:reveille/data/db/session_dao.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';

void main() {
  late ReveilleDatabase db;
  late AlarmDao alarms;
  late SessionDao sessions;

  setUp(() {
    db = ReveilleDatabase.memory();
    alarms = AlarmDao(db);
    sessions = SessionDao(db);
  });

  tearDown(() => db.close());

  const sample = Alarm(
    id: 0,
    hour: 6,
    minute: 30,
    repeat: Repeat.weekdays,
    label: 'Gym',
    mission: MissionConfig(exercise: ExerciseType.kneePushup, repTarget: 8),
    soundAsset: 'content://alarm/3',
    volumePercent: 70,
    vibrate: false,
  );

  group('schema', () {
    test('opens at version 1 with a migration strategy defined', () {
      expect(db.schemaVersion, 1);
      expect(db.migration.onUpgrade, isNotNull);
    });
  });

  group('alarm round-trips', () {
    test('every field survives a write and read', () async {
      final saved = await alarms.insert(sample);
      final read = await alarms.getById(saved.id);

      expect(read, isNotNull);
      expect(read!.hour, 6);
      expect(read.minute, 30);
      expect(read.label, 'Gym');
      expect(read.repeat.days, Repeat.weekdays.days);
      expect(read.mission.exercise, ExerciseType.kneePushup);
      expect(read.mission.repTarget, 8);
      expect(read.soundAsset, 'content://alarm/3');
      expect(read.volumePercent, 70);
      expect(read.vibrate, isFalse);
      expect(read.enabled, isTrue);
    });

    test('insert assigns an id', () async {
      final a = await alarms.insert(sample);
      final b = await alarms.insert(sample);

      expect(a.id, greaterThan(0));
      expect(b.id, isNot(a.id));
    });

    test('a one-off alarm round-trips as an empty day set', () async {
      final saved = await alarms.insert(sample.copyWith(repeat: Repeat.once));
      final read = await alarms.getById(saved.id);

      expect(read!.repeat.isOneOff, isTrue);
      expect(read.repeat.days, isEmpty);
    });

    test('all seven days round-trip', () async {
      final saved = await alarms.insert(
        sample.copyWith(repeat: Repeat.everyDay),
      );
      final read = await alarms.getById(saved.id);

      expect(read!.repeat.days, hasLength(7));
    });

    test('every exercise type round-trips by name', () async {
      for (final e in ExerciseType.values) {
        final saved = await alarms.insert(
          sample.copyWith(mission: MissionConfig(exercise: e)),
        );
        final read = await alarms.getById(saved.id);
        expect(read!.mission.exercise, e, reason: e.name);
      }
    });
  });

  group('alarm CRUD', () {
    test('update replaces the stored values', () async {
      final saved = await alarms.insert(sample);
      await alarms.updateAlarm(saved.copyWith(hour: 7, label: 'Later'));

      final read = await alarms.getById(saved.id);
      expect(read!.hour, 7);
      expect(read.label, 'Later');
    });

    test('delete removes the row', () async {
      final saved = await alarms.insert(sample);
      expect(await alarms.deleteById(saved.id), 1);
      expect(await alarms.getById(saved.id), isNull);
    });

    test('deleting a missing id affects nothing and does not throw', () async {
      expect(await alarms.deleteById(9999), 0);
    });

    test('getById returns null for a missing id', () async {
      expect(await alarms.getById(1234), isNull);
    });

    test('setEnabled flips only that flag', () async {
      final saved = await alarms.insert(sample);
      await alarms.setEnabled(saved.id, enabled: false);

      final read = await alarms.getById(saved.id);
      expect(read!.enabled, isFalse);
      expect(read.hour, sample.hour, reason: 'nothing else may change');
      expect(read.label, sample.label);
    });

    test('getEnabled returns only enabled alarms', () async {
      final on = await alarms.insert(sample);
      final off = await alarms.insert(sample.copyWith(hour: 8));
      await alarms.setEnabled(off.id, enabled: false);

      final enabled = await alarms.getEnabled();
      expect(enabled.map((a) => a.id), <int>[on.id]);
    });

    test('getAll is ordered by time of day', () async {
      await alarms.insert(sample.copyWith(hour: 9, minute: 0));
      await alarms.insert(sample.copyWith(hour: 6, minute: 45));
      await alarms.insert(sample.copyWith(hour: 6, minute: 5));

      final all = await alarms.getAll();
      expect(all.map((a) => a.minutesOfDay), <int>[
        6 * 60 + 5,
        6 * 60 + 45,
        9 * 60,
      ]);
    });
  });

  group('reactive streams', () {
    test('watchAll emits again when an alarm is added', () async {
      final emissions = <List<Alarm>>[];
      final sub = alarms.watchAll().listen(emissions.add);

      await pumpEventQueue();
      await alarms.insert(sample);
      await pumpEventQueue();

      await sub.cancel();

      expect(emissions.length, greaterThanOrEqualTo(2));
      expect(emissions.first, isEmpty);
      expect(emissions.last, hasLength(1));
    });

    test('watchAll emits when an alarm is toggled', () async {
      final saved = await alarms.insert(sample);

      final emissions = <List<Alarm>>[];
      final sub = alarms.watchAll().listen(emissions.add);
      await pumpEventQueue();

      await alarms.setEnabled(saved.id, enabled: false);
      await pumpEventQueue();
      await sub.cancel();

      expect(emissions.last.single.enabled, isFalse);
    });
  });

  group('mission sessions', () {
    MissionSession session({
      required DateTime at,
      MissionOutcome outcome = MissionOutcome.completed,
      int reps = 20,
    }) => MissionSession(
      id: 0,
      alarmId: 1,
      exercise: ExerciseType.squat,
      repTarget: 20,
      repsCompleted: reps,
      startedAt: at,
      duration: const Duration(seconds: 62),
      outcome: outcome,
    );

    test('round-trips every field including duration and outcome', () async {
      final saved = await sessions.insert(
        session(
          at: DateTime(2026, 8, 1, 6, 30),
          outcome: MissionOutcome.aborted,
        ),
      );

      final all = await sessions.getAll();
      expect(all.single.id, saved.id);
      expect(all.single.duration, const Duration(seconds: 62));
      expect(all.single.outcome, MissionOutcome.aborted);
      expect(all.single.exercise, ExerciseType.squat);
    });

    test('are listed most recent first', () async {
      await sessions.insert(session(at: DateTime(2026, 7, 30, 6, 30)));
      await sessions.insert(session(at: DateTime(2026, 8, 1, 6, 30)));
      await sessions.insert(session(at: DateTime(2026, 7, 31, 6, 30)));

      final all = await sessions.getAll();
      expect(all.map((s) => s.startedAt.day), <int>[1, 31, 30]);
    });

    test('completion rate counts only completed sessions', () async {
      await sessions.insert(session(at: DateTime(2026, 8, 1)));
      await sessions.insert(session(at: DateTime(2026, 8, 2)));
      await sessions.insert(
        session(at: DateTime(2026, 8, 3), outcome: MissionOutcome.aborted),
      );
      await sessions.insert(
        session(at: DateTime(2026, 8, 4), outcome: MissionOutcome.failed),
      );

      expect(await sessions.completionRate(), 0.5);
    });

    test('completion rate is zero, not NaN, with no sessions', () async {
      expect(await sessions.completionRate(), 0);
    });
  });

  group('streak', () {
    MissionSession on(DateTime day, {bool completed = true}) => MissionSession(
      id: 0,
      alarmId: 1,
      exercise: ExerciseType.squat,
      repTarget: 20,
      repsCompleted: completed ? 20 : 4,
      startedAt: day,
      duration: const Duration(seconds: 60),
      outcome: completed ? MissionOutcome.completed : MissionOutcome.aborted,
    );

    final now = DateTime(2026, 8, 5, 9, 0);

    test('no sessions means no streak', () {
      expect(currentStreak(<MissionSession>[], now), 0);
    });

    test('counts consecutive completed days ending today', () {
      final s = <MissionSession>[
        on(DateTime(2026, 8, 5, 6, 30)),
        on(DateTime(2026, 8, 4, 6, 30)),
        on(DateTime(2026, 8, 3, 6, 30)),
      ];
      expect(currentStreak(s, now), 3);
    });

    test('survives until the end of today if yesterday was completed', () {
      // Ending the streak at midnight would punish someone for opening the app
      // before their alarm has gone off.
      final s = <MissionSession>[
        on(DateTime(2026, 8, 4, 6, 30)),
        on(DateTime(2026, 8, 3, 6, 30)),
      ];
      expect(currentStreak(s, now), 2);
    });

    test('lapses once a whole day is missed', () {
      final s = <MissionSession>[
        on(DateTime(2026, 8, 3, 6, 30)),
        on(DateTime(2026, 8, 2, 6, 30)),
      ];
      expect(currentStreak(s, now), 0);
    });

    test('a gap breaks the run at the gap', () {
      final s = <MissionSession>[
        on(DateTime(2026, 8, 5, 6, 30)),
        on(DateTime(2026, 8, 4, 6, 30)),
        // 3 August missing
        on(DateTime(2026, 8, 2, 6, 30)),
        on(DateTime(2026, 8, 1, 6, 30)),
      ];
      expect(currentStreak(s, now), 2);
    });

    test('an aborted session does not count', () {
      // The abort is meant to be unpleasant. Letting it keep the streak would
      // remove the only consequence it has.
      final s = <MissionSession>[
        on(DateTime(2026, 8, 5, 6, 30), completed: false),
        on(DateTime(2026, 8, 4, 6, 30)),
      ];
      expect(currentStreak(s, now), 1, reason: 'yesterday only');
    });

    test('two sessions on the same day count once', () {
      final s = <MissionSession>[
        on(DateTime(2026, 8, 5, 6, 30)),
        on(DateTime(2026, 8, 5, 7, 30)),
        on(DateTime(2026, 8, 4, 6, 30)),
      ];
      expect(currentStreak(s, now), 2);
    });

    test('a session later today still anchors the streak', () {
      final s = <MissionSession>[on(DateTime(2026, 8, 5, 23, 30))];
      expect(currentStreak(s, now), 1);
    });
  });
}
