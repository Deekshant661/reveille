// Drift exports its own `isNull`/`isNotNull` for SQL expressions, which
// collide with matcher's. Hidden rather than aliasing the whole import, so the
// test reads like every other test in the suite.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/db/database.dart';
import 'package:reveille/data/repositories/calibration_repository_impl.dart';
import 'package:reveille/data/repositories/settings_repository_impl.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/domain/rep/personal_calibration.dart';

/// Storage for P2-20, against the real database rather than a fake.
///
/// The interesting failures here are all about *absence*: an exercise that was
/// never calibrated, a row that will not parse, a user who skipped the setup
/// flow entirely. Every one of them has to read as "not calibrated" and fall
/// back to the global constants, because they happen while an alarm is ringing.
void main() {
  late ReveilleDatabase db;
  late CalibrationRepositoryImpl repo;

  setUp(() {
    db = ReveilleDatabase.memory();
    repo = CalibrationRepositoryImpl(db);
  });

  tearDown(() => db.close());

  const squatThresholds = PersonalThresholds(
    downThreshold: 95,
    upThreshold: 165,
  );

  group('round trip', () {
    test('what is saved comes back', () async {
      await repo.save(ExerciseType.squat, squatThresholds);

      expect(await repo.get(ExerciseType.squat), squatThresholds);
    });

    test(
      'fractional degrees survive, because the derivation produces them',
      () async {
        const precise = PersonalThresholds(
          downThreshold: 94.75,
          upThreshold: 163.125,
        );
        await repo.save(ExerciseType.pushup, precise);

        expect(await repo.get(ExerciseType.pushup), precise);
      },
    );

    test('saving twice replaces rather than duplicating', () async {
      await repo.save(ExerciseType.squat, squatThresholds);
      await repo.save(
        ExerciseType.squat,
        const PersonalThresholds(downThreshold: 100, upThreshold: 170),
      );

      expect(
        await repo.get(ExerciseType.squat),
        const PersonalThresholds(downThreshold: 100, upThreshold: 170),
      );
    });
  });

  group('per exercise', () {
    test('each exercise is calibrated independently', () async {
      // Someone's squat depth says nothing about their pushup range.
      await repo.save(ExerciseType.squat, squatThresholds);

      expect(await repo.get(ExerciseType.pushup), isNull);
      expect(await repo.get(ExerciseType.squat), squatThresholds);
    });

    test('all() returns only what has been calibrated', () async {
      await repo.save(ExerciseType.squat, squatThresholds);
      await repo.save(
        ExerciseType.pushup,
        const PersonalThresholds(downThreshold: 105, upThreshold: 158),
      );

      final all = await repo.all();

      expect(
        all.keys,
        containsAll(<ExerciseType>[ExerciseType.squat, ExerciseType.pushup]),
      );
      expect(all, hasLength(2));
    });

    test('all() is empty before anything is calibrated', () async {
      expect(await repo.all(), isEmpty);
    });

    test('clearing one exercise leaves the others alone', () async {
      await repo.save(ExerciseType.squat, squatThresholds);
      await repo.save(ExerciseType.pushup, squatThresholds);

      await repo.clear(ExerciseType.squat);

      expect(await repo.get(ExerciseType.squat), isNull);
      expect(await repo.get(ExerciseType.pushup), isNotNull);
    });

    test('clearing something never calibrated is not an error', () async {
      await repo.clear(ExerciseType.jumpingJack);

      expect(await repo.get(ExerciseType.jumpingJack), isNull);
    });
  });

  group('absence and corruption read the same way', () {
    test('an uncalibrated exercise is null, not an exception', () async {
      // The normal case: the setup flow is optional and most users skip it.
      for (final type in ExerciseType.values) {
        expect(await repo.get(type), isNull, reason: type.name);
      }
    });

    test('an unparseable row is null rather than a thrown mission', () async {
      // A corrupt settings row is not worth failing a mission over. Null means
      // "not calibrated", which every caller already handles.
      await db
          .into(db.settingsRows)
          .insert(
            SettingsRowsCompanion.insert(
              key: CalibrationRepositoryImpl.keyFor(ExerciseType.squat),
              value: 'not json at all',
            ),
            mode: InsertMode.insertOrReplace,
          );

      expect(await repo.get(ExerciseType.squat), isNull);
    });

    test('a row with the wrong shape is null too', () async {
      await db
          .into(db.settingsRows)
          .insert(
            SettingsRowsCompanion.insert(
              key: CalibrationRepositoryImpl.keyFor(ExerciseType.squat),
              value: '{"down": "ninety"}',
            ),
            mode: InsertMode.insertOrReplace,
          );

      expect(await repo.get(ExerciseType.squat), isNull);
    });

    test('a corrupt row does not poison all()', () async {
      await repo.save(ExerciseType.pushup, squatThresholds);
      await db
          .into(db.settingsRows)
          .insert(
            SettingsRowsCompanion.insert(
              key: CalibrationRepositoryImpl.keyFor(ExerciseType.squat),
              value: '[]',
            ),
            mode: InsertMode.insertOrReplace,
          );

      final all = await repo.all();

      expect(all.keys, <ExerciseType>[ExerciseType.pushup]);
    });
  });

  group('it shares the settings table without colliding', () {
    test('calibration keys are namespaced', () {
      for (final type in ExerciseType.values) {
        expect(
          CalibrationRepositoryImpl.keyFor(type),
          startsWith('calibration.'),
          reason: type.name,
        );
      }
    });

    test('every exercise gets a distinct key', () {
      final keys = ExerciseType.values
          .map(CalibrationRepositoryImpl.keyFor)
          .toSet();

      expect(keys, hasLength(ExerciseType.values.length));
    });

    test('saving a calibration does not disturb the app settings', () async {
      // They live in one table. A key collision would silently reset the user's
      // default exercise the first time they calibrated one.
      final settings = SettingsRepositoryImpl(db);
      await settings.save(
        const AppSettings(
          defaultExercise: ExerciseType.jumpingJack,
          defaultRepTarget: 12,
        ),
      );

      await repo.save(ExerciseType.squat, squatThresholds);

      final after = await settings.get();
      expect(after.defaultExercise, ExerciseType.jumpingJack);
      expect(after.defaultRepTarget, 12);
    });

    test('and saving settings does not wipe a calibration', () async {
      await repo.save(ExerciseType.squat, squatThresholds);

      await SettingsRepositoryImpl(db).save(const AppSettings());

      expect(await repo.get(ExerciseType.squat), squatThresholds);
    });
  });
}
