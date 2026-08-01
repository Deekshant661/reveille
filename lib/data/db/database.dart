import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../core/log.dart';
import '../../domain/models/alarm.dart';
import '../../domain/models/mission.dart';

part 'database.g.dart';

/// Alarms, as stored.
///
/// The nested [Repeat] and [MissionConfig] value objects are flattened into
/// columns rather than stored as a JSON blob, so the DAO can filter on
/// `enabled` and sort on time in SQL instead of reading every row into Dart
/// first. Alarm reconciliation runs on every app foreground and wants to be
/// cheap.
@DataClassName('AlarmRow')
class Alarms extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get hour => integer()();
  IntColumn get minute => integer()();

  /// ISO weekday numbers as a comma-separated string, e.g. `1,2,3,4,5`.
  /// Empty means a one-off alarm.
  TextColumn get repeatDays => text().withDefault(const Constant(''))();

  TextColumn get label => text().withDefault(const Constant(''))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// Stored by *name*, never by index. An index would silently remap every
  /// saved alarm the moment a value were inserted into the middle of the enum.
  TextColumn get exercise => text().withDefault(const Constant('squat'))();
  IntColumn get repTarget => integer().withDefault(const Constant(20))();

  TextColumn get soundAsset => text().withDefault(const Constant(''))();
  IntColumn get volumePercent => integer().withDefault(const Constant(100))();
  BoolColumn get vibrate => boolean().withDefault(const Constant(true))();
}

/// Completed and abandoned missions.
///
/// **No image data, ever.** Rep count, duration, outcome and timestamp is the
/// whole schema, and it stays that way.
@DataClassName('MissionSessionRow')
class MissionSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get alarmId => integer()();
  TextColumn get exercise => text()();
  IntColumn get repTarget => integer()();
  IntColumn get repsCompleted => integer()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get durationMs => integer()();
  TextColumn get outcome => text()();
}

/// Simple key/value settings.
@DataClassName('SettingRow')
class SettingsRows extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Alarms, MissionSessions, SettingsRows])
class ReveilleDatabase extends _$ReveilleDatabase {
  ReveilleDatabase(super.e);

  /// In-memory instance for tests. Unencrypted by definition — there is no
  /// file to protect.
  ReveilleDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async => m.createAll(),
    // Defined from v1 so there is never a version where the upgrade path is
    // "we did not think about it". Each future version appends a step here.
    onUpgrade: (m, from, to) async {
      AppLog.info('Migrating database from v$from to v$to', name: 'db');
      // No migrations yet: v1 is the first shipped schema.
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

/// Converts between the domain [Alarm] and its stored row.
///
/// Kept as free functions rather than methods on the model so `lib/domain/`
/// stays free of any knowledge that a database exists.
extension AlarmRowMapping on AlarmRow {
  Alarm toDomain() => Alarm(
    id: id,
    hour: hour,
    minute: minute,
    repeat: Repeat(days: _daysFromCsv(repeatDays)),
    label: label,
    enabled: enabled,
    mission: MissionConfig(
      exercise: _exerciseFromName(exercise),
      repTarget: repTarget,
    ),
    soundAsset: soundAsset,
    volumePercent: volumePercent,
    vibrate: vibrate,
  );
}

AlarmsCompanion alarmToCompanion(Alarm alarm, {bool withId = true}) =>
    AlarmsCompanion(
      id: withId ? Value(alarm.id) : const Value.absent(),
      hour: Value(alarm.hour),
      minute: Value(alarm.minute),
      repeatDays: Value(alarm.repeat.isoDays.join(',')),
      label: Value(alarm.label),
      enabled: Value(alarm.enabled),
      exercise: Value(alarm.mission.exercise.wireName),
      repTarget: Value(alarm.mission.repTarget),
      soundAsset: Value(alarm.soundAsset),
      volumePercent: Value(alarm.volumePercent),
      vibrate: Value(alarm.vibrate),
    );

extension SessionRowMapping on MissionSessionRow {
  MissionSession toDomain() => MissionSession(
    id: id,
    alarmId: alarmId,
    exercise: _exerciseFromName(exercise),
    repTarget: repTarget,
    repsCompleted: repsCompleted,
    startedAt: startedAt,
    duration: Duration(milliseconds: durationMs),
    outcome: _outcomeFromName(outcome),
  );
}

MissionSessionsCompanion sessionToCompanion(
  MissionSession s, {
  bool withId = false,
}) => MissionSessionsCompanion(
  id: withId ? Value(s.id) : const Value.absent(),
  alarmId: Value(s.alarmId),
  exercise: Value(s.exercise.wireName),
  repTarget: Value(s.repTarget),
  repsCompleted: Value(s.repsCompleted),
  startedAt: Value(s.startedAt),
  durationMs: Value(s.duration.inMilliseconds),
  outcome: Value(s.outcome.name),
);

Set<Weekday> _daysFromCsv(String csv) {
  if (csv.trim().isEmpty) return <Weekday>{};
  return csv
      .split(',')
      .map((s) => int.tryParse(s.trim()))
      .whereType<int>()
      .where((i) => i >= 1 && i <= 7)
      .map(Weekday.fromIso)
      .toSet();
}

/// Falls back to squat rather than throwing.
///
/// A row written by a future version of the app, then opened by an older one,
/// must not crash the alarm list. Waking up to a squat you did not choose is a
/// far better failure than an app that will not open.
ExerciseType _exerciseFromName(String name) {
  for (final e in ExerciseType.values) {
    if (e.wireName == name) return e;
  }
  AppLog.warn('Unknown exercise "$name" in the database', name: 'db');
  return ExerciseType.squat;
}

MissionOutcome _outcomeFromName(String name) {
  for (final o in MissionOutcome.values) {
    if (o.name == name) return o;
  }
  AppLog.warn('Unknown outcome "$name" in the database', name: 'db');
  return MissionOutcome.failed;
}

/// Opens the encrypted on-disk database.
///
/// The key is generated once, at first launch, and held in the platform
/// keystore via `flutter_secure_storage` — Keychain on iOS, the Android
/// Keystore-backed `EncryptedSharedPreferences` on Android. It is never written
/// beside the database, which would defeat the point entirely.
///
/// Encryption is provided by the SQLCipher build of SQLite, selected through
/// the `hooks.user_defines` block in `pubspec.yaml`.
class EncryptedDatabaseFactory {
  const EncryptedDatabaseFactory({
    this._storage = const FlutterSecureStorage(),
  });

  final FlutterSecureStorage _storage;

  static const String _keyName = 'reveille_db_key';
  static const String _dbFileName = 'reveille.db';

  Future<ReveilleDatabase> open() async {
    final key = await _obtainKey();
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, _dbFileName));

    return ReveilleDatabase(
      NativeDatabase(
        file,
        setup: (Database raw) {
          // Must be the first statement executed on the connection. A PRAGMA
          // key issued after any other statement silently leaves the database
          // unencrypted.
          raw.execute("PRAGMA key = '$key'");

          // Proves the key actually worked. Without this the failure surfaces
          // later as an inscrutable "file is not a database" from whichever
          // query happens to run first.
          raw.execute('SELECT count(*) FROM sqlite_master');
        },
      ),
    );
  }

  Future<String> _obtainKey() async {
    final existing = await _storage.read(key: _keyName);
    if (existing != null && existing.isNotEmpty) return existing;

    final fresh = _generateKey();
    await _storage.write(key: _keyName, value: fresh);
    AppLog.info('Generated a new database key', name: 'db');
    return fresh;
  }

  /// 256 bits of cryptographic randomness, hex encoded.
  static String _generateKey() {
    final random = _secureRandom();
    return List<String>.generate(
      32,
      (_) => random().toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static int Function() _secureRandom() {
    // Random.secure() is backed by the platform CSPRNG. A plain Random() here
    // would make the key predictable from the launch time.
    final r = Random.secure();
    return () => r.nextInt(256);
  }
}
