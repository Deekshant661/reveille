import 'package:drift/drift.dart';

import '../../core/log.dart';
import '../../domain/ports/settings_repository.dart';
import '../../domain/rep/exercise_profile.dart';
import '../db/database.dart';

/// Drift-backed [SettingsRepository] over the key/value `settings` table.
///
/// Reads are total: a missing or unparseable row falls back to the default
/// rather than throwing. Settings are not worth crashing over, and the alarm
/// list must open even if the table is empty on first launch or corrupted by a
/// half-finished migration.
class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._db);

  final ReveilleDatabase _db;

  static const String _kExercise = 'default_exercise';
  static const String _kRepTarget = 'default_rep_target';
  static const String _kSound = 'default_sound';
  static const String _kVibrate = 'default_vibrate';
  static const String _kAbortHold = 'abort_hold_seconds';
  static const String _kOnboarding = 'onboarding_complete';

  @override
  Stream<AppSettings> watch() =>
      _db.select(_db.settingsRows).watch().map(_fromRows);

  @override
  Future<AppSettings> get() async =>
      _fromRows(await _db.select(_db.settingsRows).get());

  @override
  Future<void> save(AppSettings settings) async {
    final safe = settings.normalised();
    final entries = <String, String>{
      _kExercise: safe.defaultExercise.wireName,
      _kRepTarget: '${safe.defaultRepTarget}',
      _kSound: safe.defaultSoundAsset,
      _kVibrate: '${safe.defaultVibrate}',
      _kAbortHold: '${safe.abortHoldSeconds}',
      _kOnboarding: '${safe.onboardingComplete}',
    };

    await _db.batch((b) {
      for (final e in entries.entries) {
        b.insert(
          _db.settingsRows,
          SettingsRowsCompanion.insert(key: e.key, value: e.value),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  AppSettings _fromRows(List<SettingRow> rows) {
    final map = <String, String>{for (final r in rows) r.key: r.value};
    const defaults = AppSettings();

    return AppSettings(
      defaultExercise: _exercise(map[_kExercise]) ?? defaults.defaultExercise,
      defaultRepTarget:
          int.tryParse(map[_kRepTarget] ?? '') ?? defaults.defaultRepTarget,
      defaultSoundAsset: map[_kSound] ?? defaults.defaultSoundAsset,
      defaultVibrate: _bool(map[_kVibrate]) ?? defaults.defaultVibrate,
      abortHoldSeconds:
          int.tryParse(map[_kAbortHold] ?? '') ?? defaults.abortHoldSeconds,
      onboardingComplete:
          _bool(map[_kOnboarding]) ?? defaults.onboardingComplete,
    ).normalised();
  }

  static ExerciseType? _exercise(String? name) {
    if (name == null) return null;
    for (final e in ExerciseType.values) {
      if (e.wireName == name) return e;
    }
    AppLog.warn('Unknown default exercise "$name"', name: 'settings');
    return null;
  }

  static bool? _bool(String? raw) => switch (raw) {
    'true' => true,
    'false' => false,
    _ => null,
  };
}
