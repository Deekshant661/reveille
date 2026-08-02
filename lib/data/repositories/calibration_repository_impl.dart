import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/log.dart';
import '../../domain/models/mission.dart';
import '../../domain/ports/calibration_repository.dart';
import '../../domain/rep/personal_calibration.dart';
import '../db/database.dart';

/// Drift-backed [CalibrationRepository] over the existing key/value table.
///
/// One row per exercise rather than a new table: this is a handful of numbers
/// that are read once at the start of a mission, and a schema migration to
/// store them would be cost with no return.
class CalibrationRepositoryImpl implements CalibrationRepository {
  CalibrationRepositoryImpl(this._db);

  final ReveilleDatabase _db;

  /// Namespaced so a future settings key cannot collide with an exercise name.
  static String keyFor(ExerciseType exercise) =>
      'calibration.${exercise.wireName}';

  @override
  Future<PersonalThresholds?> get(ExerciseType exercise) async {
    final row = await (_db.select(
      _db.settingsRows,
    )..where((r) => r.key.equals(keyFor(exercise)))).getSingleOrNull();
    if (row == null) return null;
    return _decode(row.value, exercise);
  }

  @override
  Future<void> save(
    ExerciseType exercise,
    PersonalThresholds thresholds,
  ) async {
    await _db
        .into(_db.settingsRows)
        .insert(
          SettingsRowsCompanion.insert(
            key: keyFor(exercise),
            value: jsonEncode(thresholds.toJson()),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  @override
  Future<void> clear(ExerciseType exercise) async {
    await (_db.delete(
      _db.settingsRows,
    )..where((r) => r.key.equals(keyFor(exercise)))).go();
  }

  @override
  Future<Map<ExerciseType, PersonalThresholds>> all() async {
    final rows = await _db.select(_db.settingsRows).get();
    final out = <ExerciseType, PersonalThresholds>{};

    for (final exercise in ExerciseType.values) {
      final key = keyFor(exercise);
      final row = rows.where((r) => r.key == key).firstOrNull;
      if (row == null) continue;
      final decoded = _decode(row.value, exercise);
      if (decoded != null) out[exercise] = decoded;
    }
    return out;
  }

  /// Returns null on anything unreadable, so the caller falls back to the
  /// global constants. Throwing here would fail a mission over a settings row.
  PersonalThresholds? _decode(String raw, ExerciseType exercise) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      return PersonalThresholds.fromJson(json.cast<String, Object?>());
    } on FormatException catch (e) {
      AppLog.warn(
        'Unreadable calibration for ${exercise.wireName}: $e', // copy-ignore: log
        name: 'calibration',
      );
      return null;
    }
  }
}
