import 'package:drift/drift.dart';

import '../../domain/models/alarm.dart';
import 'database.dart';

part 'alarm_dao.g.dart';

/// Reads and writes alarms.
///
/// Everything is exposed as a `Stream` as well as a `Future`, because the alarm
/// list has to react to a change made anywhere — including one made by the ring
/// screen disabling a spent one-off alarm while the list is still on screen
/// behind it.
@DriftAccessor(tables: [Alarms])
class AlarmDao extends DatabaseAccessor<ReveilleDatabase> with _$AlarmDaoMixin {
  AlarmDao(super.db);

  /// Ordered by time of day, which is the order the list screen shows.
  Stream<List<Alarm>> watchAll() =>
      (select(alarms)..orderBy([
            (a) => OrderingTerm(expression: a.hour),
            (a) => OrderingTerm(expression: a.minute),
          ]))
          .watch()
          .map((rows) => rows.map((r) => r.toDomain()).toList());

  Future<List<Alarm>> getAll() async {
    final rows =
        await (select(alarms)..orderBy([
              (a) => OrderingTerm(expression: a.hour),
              (a) => OrderingTerm(expression: a.minute),
            ]))
            .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  /// Only the alarms that should currently be registered with the OS. This is
  /// the set that alarm reconciliation compares against.
  Future<List<Alarm>> getEnabled() async {
    final rows = await (select(
      alarms,
    )..where((a) => a.enabled.equals(true))).get();
    return rows.map((r) => r.toDomain()).toList();
  }

  Future<Alarm?> getById(int id) async {
    final row = await (select(
      alarms,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
    return row?.toDomain();
  }

  /// Inserts and returns the alarm with its assigned id.
  Future<Alarm> insert(Alarm alarm) async {
    final id = await into(
      alarms,
    ).insert(alarmToCompanion(alarm, withId: false));
    return alarm.copyWith(id: id);
  }

  Future<bool> updateAlarm(Alarm alarm) =>
      update(alarms).replace(alarmToCompanion(alarm));

  Future<int> deleteById(int id) =>
      (delete(alarms)..where((a) => a.id.equals(id))).go();

  /// Enable or disable without touching anything else.
  Future<int> setEnabled(int id, {required bool enabled}) =>
      (update(alarms)..where((a) => a.id.equals(id))).write(
        AlarmsCompanion(enabled: Value(enabled)),
      );
}
