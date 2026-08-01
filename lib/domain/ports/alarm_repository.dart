import '../models/alarm.dart';

/// Storage for alarms, as the rest of the app sees it.
///
/// Declared in `domain/` and implemented in `data/` so the dependency arrow
/// points inward: the UI and the scheduling logic depend on this interface, not
/// on Drift. Swapping the storage engine — or standing up a fake for a widget
/// test — touches nothing above this line.
abstract interface class AlarmRepository {
  /// All alarms, ordered by time of day, re-emitted on every change.
  ///
  /// A stream rather than a future because a change made anywhere has to reach
  /// the list: the ring screen disables a spent one-off alarm while the list is
  /// still alive behind it, and reconciliation can flip state on foreground.
  Stream<List<Alarm>> watchAll();

  Future<List<Alarm>> getAll();

  /// Only alarms that should currently be registered with the OS. This is the
  /// set reconciliation compares against `scheduledIds()`.
  Future<List<Alarm>> getEnabled();

  Future<Alarm?> getById(int id);

  /// Returns the alarm with its assigned id.
  Future<Alarm> add(Alarm alarm);

  Future<void> update(Alarm alarm);

  Future<void> delete(int id);

  Future<void> setEnabled(int id, {required bool enabled});
}
