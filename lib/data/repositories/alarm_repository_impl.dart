import '../../domain/models/alarm.dart';
import '../../domain/ports/alarm_repository.dart';
import '../db/alarm_dao.dart';

/// Drift-backed [AlarmRepository].
///
/// Thin on purpose. The DAO already speaks in domain types, so there is nothing
/// for this layer to translate — it exists to keep `data/db` from leaking into
/// the UI, and to be the seam a fake substitutes for in widget tests.
class AlarmRepositoryImpl implements AlarmRepository {
  const AlarmRepositoryImpl(this._dao);

  final AlarmDao _dao;

  @override
  Stream<List<Alarm>> watchAll() => _dao.watchAll();

  @override
  Future<List<Alarm>> getAll() => _dao.getAll();

  @override
  Future<List<Alarm>> getEnabled() => _dao.getEnabled();

  @override
  Future<Alarm?> getById(int id) => _dao.getById(id);

  @override
  Future<Alarm> add(Alarm alarm) => _dao.insert(alarm);

  @override
  Future<void> update(Alarm alarm) => _dao.updateAlarm(alarm);

  @override
  Future<void> delete(int id) => _dao.deleteById(id);

  @override
  Future<void> setEnabled(int id, {required bool enabled}) =>
      _dao.setEnabled(id, enabled: enabled);
}
