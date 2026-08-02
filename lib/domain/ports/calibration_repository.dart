import '../models/mission.dart';
import '../rep/personal_calibration.dart';

/// Stores one person's derived range of motion, per exercise.
///
/// A port rather than a concrete class so `lib/domain/` keeps no knowledge that
/// a database exists, and so the rep engine can be exercised against personal
/// thresholds in a unit test.
///
/// **Reads are total.** A missing entry means "this exercise was never
/// calibrated" and the caller falls back to the global constants — that is the
/// normal case, not an error, because the setup flow is optional. An
/// unparseable entry is treated the same way rather than throwing: the alarm is
/// ringing, and a corrupt settings row is not worth failing a mission over.
abstract interface class CalibrationRepository {
  /// Null when this exercise has not been calibrated.
  Future<PersonalThresholds?> get(ExerciseType exercise);

  Future<void> save(ExerciseType exercise, PersonalThresholds thresholds);

  /// Forgets one exercise's calibration, returning it to the global defaults.
  Future<void> clear(ExerciseType exercise);

  /// Everything stored, for the settings screen.
  Future<Map<ExerciseType, PersonalThresholds>> all();
}
