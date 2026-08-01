import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';

void main() {
  group('Weekday', () {
    test('uses ISO numbering so it lines up with DateTime.weekday', () {
      // An off-by-one here is the classic source of next-occurrence bugs.
      expect(Weekday.monday.isoValue, DateTime.monday);
      expect(Weekday.monday.isoValue, 1);
      expect(Weekday.sunday.isoValue, DateTime.sunday);
      expect(Weekday.sunday.isoValue, 7);
    });

    test('round-trips through its ISO value', () {
      for (final day in Weekday.values) {
        expect(Weekday.fromIso(day.isoValue), day);
      }
    });
  });

  group('Repeat', () {
    test('an empty day set means a one-off alarm', () {
      expect(Repeat.once.isOneOff, isTrue);
      expect(Repeat.once.isRepeating, isFalse);
      expect(const Repeat().days, isEmpty);
    });

    test('the named sets contain the right days', () {
      expect(Repeat.everyDay.days, hasLength(7));
      expect(Repeat.weekdays.days, hasLength(5));
      expect(Repeat.weekends.days, {Weekday.saturday, Weekday.sunday});
      expect(Repeat.weekdays.days, isNot(contains(Weekday.saturday)));
    });

    test('firesOn answers by ISO weekday', () {
      expect(Repeat.weekdays.firesOn(DateTime.monday), isTrue);
      expect(Repeat.weekdays.firesOn(DateTime.saturday), isFalse);
      expect(Repeat.once.firesOn(DateTime.monday), isFalse);
    });

    test('isoDays is sorted ascending', () {
      expect(Repeat.everyDay.isoDays, <int>[1, 2, 3, 4, 5, 6, 7]);
      expect(Repeat.weekends.isoDays, <int>[6, 7]);
    });

    test('round-trips through JSON', () {
      final restored = Repeat.fromJson(Repeat.weekdays.toJson());
      expect(restored, Repeat.weekdays);
    });

    test('value equality ignores set ordering', () {
      const a = Repeat(days: {Weekday.monday, Weekday.friday});
      const b = Repeat(days: {Weekday.friday, Weekday.monday});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('MissionConfig', () {
    test('defaults to 20 squats', () {
      const config = MissionConfig();
      expect(config.exercise, ExerciseType.squat);
      expect(config.repTarget, 20);
      expect(config.isValid, isTrue);
    });

    test('rejects rep targets outside the sane range', () {
      expect(const MissionConfig(repTarget: 0).isValid, isFalse);
      expect(const MissionConfig(repTarget: -5).isValid, isFalse);
      expect(const MissionConfig(repTarget: 101).isValid, isFalse);
      expect(const MissionConfig(repTarget: 1).isValid, isTrue);
      expect(const MissionConfig(repTarget: 100).isValid, isTrue);
    });

    test('round-trips through JSON for every exercise', () {
      for (final exercise in ExerciseType.values) {
        final config = MissionConfig(exercise: exercise, repTarget: 12);
        expect(MissionConfig.fromJson(config.toJson()), config);
      }
    });

    test('copyWith replaces only the named field', () {
      const base = MissionConfig();
      final changed = base.copyWith(repTarget: 5);
      expect(changed.repTarget, 5);
      expect(changed.exercise, base.exercise);
    });
  });

  group('Alarm', () {
    const alarm = Alarm(id: 1, hour: 6, minute: 30);

    test('has sensible defaults', () {
      expect(alarm.enabled, isTrue);
      expect(alarm.repeat, Repeat.once);
      expect(alarm.mission.repTarget, 20);
      expect(alarm.volumePercent, 100);
      expect(alarm.vibrate, isTrue);
      expect(alarm.label, isEmpty);
    });

    test('validates hour, minute and volume', () {
      expect(alarm.isValid, isTrue);
      expect(const Alarm(id: 1, hour: 24, minute: 0).isValid, isFalse);
      expect(const Alarm(id: 1, hour: -1, minute: 0).isValid, isFalse);
      expect(const Alarm(id: 1, hour: 0, minute: 60).isValid, isFalse);
      expect(const Alarm(id: 1, hour: 0, minute: -1).isValid, isFalse);
      expect(
        const Alarm(id: 1, hour: 6, minute: 0, volumePercent: 101).isValid,
        isFalse,
      );
      expect(const Alarm(id: 1, hour: 0, minute: 0).isValid, isTrue);
      expect(const Alarm(id: 1, hour: 23, minute: 59).isValid, isTrue);
    });

    test('an invalid mission makes the alarm invalid', () {
      const bad = Alarm(
        id: 1,
        hour: 6,
        minute: 30,
        mission: MissionConfig(repTarget: 0),
      );
      expect(bad.isValid, isFalse);
    });

    test('minutesOfDay orders the list correctly', () {
      expect(const Alarm(id: 1, hour: 6, minute: 30).minutesOfDay, 390);
      expect(const Alarm(id: 2, hour: 0, minute: 0).minutesOfDay, 0);
      expect(const Alarm(id: 3, hour: 23, minute: 59).minutesOfDay, 1439);
    });

    test('round-trips through JSON with every field populated', () {
      const full = Alarm(
        id: 42,
        hour: 5,
        minute: 45,
        repeat: Repeat.weekdays,
        label: 'Gym',
        enabled: false,
        mission: MissionConfig(exercise: ExerciseType.kneePushup, repTarget: 8),
        soundAsset: 'content://media/alarm/7',
        volumePercent: 70,
        vibrate: false,
      );

      final restored = Alarm.fromJson(full.toJson());

      expect(restored, full);
      expect(restored.repeat.days, Repeat.weekdays.days);
      expect(restored.mission.exercise, ExerciseType.kneePushup);
    });

    test('copyWith leaves untouched fields alone', () {
      final off = alarm.copyWith(enabled: false);
      expect(off.enabled, isFalse);
      expect(off.id, alarm.id);
      expect(off.hour, alarm.hour);
      expect(off.mission, alarm.mission);
    });

    test('value equality, not identity', () {
      expect(const Alarm(id: 1, hour: 6, minute: 30), alarm);
      expect(const Alarm(id: 1, hour: 6, minute: 30).hashCode, alarm.hashCode);
      expect(const Alarm(id: 2, hour: 6, minute: 30), isNot(alarm));
    });
  });

  group('MissionOutcome', () {
    test('only completion keeps a streak', () {
      expect(MissionOutcome.completed.keepsStreak, isTrue);
      expect(MissionOutcome.aborted.keepsStreak, isFalse);
      expect(MissionOutcome.failed.keepsStreak, isFalse);
    });

    test('an engine failure is distinct from a user abort', () {
      // The stats screen must not read a camera crash as a failure of will.
      expect(MissionOutcome.failed, isNot(MissionOutcome.aborted));
    });
  });

  group('MissionSession', () {
    MissionSession session({
      int repsCompleted = 20,
      int repTarget = 20,
      MissionOutcome outcome = MissionOutcome.completed,
    }) => MissionSession(
      id: 1,
      alarmId: 7,
      exercise: ExerciseType.squat,
      repTarget: repTarget,
      repsCompleted: repsCompleted,
      startedAt: DateTime.utc(2026, 8, 1, 6, 30),
      duration: const Duration(seconds: 74),
      outcome: outcome,
    );

    test('round-trips through JSON including DateTime and Duration', () {
      final s = session();
      expect(MissionSession.fromJson(s.toJson()), s);
    });

    test('completion ratio is clamped to one on an overshoot', () {
      expect(session(repsCompleted: 10).completionRatio, 0.5);
      expect(session(repsCompleted: 25).completionRatio, 1.0);
      expect(session(repsCompleted: 0).completionRatio, 0.0);
    });

    test('a zero target does not divide by zero', () {
      expect(session(repTarget: 0, repsCompleted: 3).completionRatio, 0);
    });

    test('completed mirrors the outcome', () {
      expect(session().completed, isTrue);
      expect(session(outcome: MissionOutcome.aborted).completed, isFalse);
    });
  });

  group('WireLandmark', () {
    test('round-trips through JSON', () {
      const lm = WireLandmark(x: 0.5, y: 0.25, confidence: 0.9);
      expect(WireLandmark.fromJson(lm.toJson()), lm);
    });
  });

  group('ExerciseType wire names', () {
    test('match the strings in the native contract exactly', () {
      // docs/05_NATIVE_CONTRACTS.md: squat | jumpingJack | pushup |
      // kneePushup | inclinePushup. A mismatch here is a mission that silently
      // never starts.
      expect(ExerciseType.squat.wireName, 'squat');
      expect(ExerciseType.jumpingJack.wireName, 'jumpingJack');
      expect(ExerciseType.pushup.wireName, 'pushup');
      expect(ExerciseType.kneePushup.wireName, 'kneePushup');
      expect(ExerciseType.inclinePushup.wireName, 'inclinePushup');
    });

    test('round-trip through the wire name', () {
      for (final e in ExerciseType.values) {
        expect(ExerciseType.fromWire(e.wireName), e);
      }
    });

    test('isPushup covers exactly the three variants', () {
      expect(ExerciseType.values.where((e) => e.isPushup).toSet(), {
        ExerciseType.pushup,
        ExerciseType.kneePushup,
        ExerciseType.inclinePushup,
      });
    });
  });
}
