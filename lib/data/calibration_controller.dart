import '../core/log.dart';
import '../domain/ports/calibration_repository.dart';
import '../domain/rep/exercise_profile.dart';
import '../domain/rep/personal_calibration.dart';
import '../platform/mission_channel.dart';

/// How a calibration attempt ended.
class CalibrationOutcome {
  const CalibrationOutcome({this.thresholds, this.rejection});

  final PersonalThresholds? thresholds;
  final CalibrationRejection? rejection;

  bool get succeeded => thresholds != null;
}

/// Collects a range-of-motion recording and turns it into stored thresholds.
///
/// Sits between the setup screen and the two pure pieces it drives —
/// [PersonalCalibration] for the derivation and a [CalibrationRepository] for
/// the storage — so the screen holds no policy and the policy needs no widget
/// tree to test.
class CalibrationController {
  CalibrationController({required this.repository, required this.exercise});

  final CalibrationRepository repository;
  final ExerciseType exercise;

  final List<double> _angles = <double>[];

  int get sampleCount => _angles.length;

  /// The reps the engine counted during the recording, for the screen's
  /// progress display. The derivation itself does not use it — a range of
  /// motion is a range whether or not the current thresholds recognised it as
  /// three reps, and requiring the engine to agree would make calibration
  /// impossible for exactly the users who need it most.
  int repsSeen = 0;

  /// Feeds one event. Frames with no readable angle are skipped rather than
  /// recorded as zero, which would drag the derived range down.
  void observe(MissionEvent event) {
    final angle = event.angle;
    if (angle == null) return;
    _angles.add(angle);
    if (event.reps > repsSeen) repsSeen = event.reps;
  }

  void reset() {
    _angles.clear();
    repsSeen = 0;
  }

  /// Derives and stores. Nothing is written when the recording is rejected —
  /// a bad calibration is worse than none, because the user cannot tell which
  /// one they have.
  Future<CalibrationOutcome> finish() async {
    final result = PersonalCalibration.derive(
      ExerciseProfile.of(exercise),
      _angles,
    );

    if (result.thresholds case final t?) {
      await repository.save(exercise, t);
      AppLog.info(
        'Calibrated ${exercise.wireName}: ${t.downThreshold}..${t.upThreshold}', // copy-ignore: log
        name: 'calibration',
      );
      return CalibrationOutcome(thresholds: t);
    }

    AppLog.warn(
      'Calibration rejected: ${result.rejection?.name}', // copy-ignore: log
      name: 'calibration',
    );
    return CalibrationOutcome(rejection: result.rejection);
  }

  /// The profile a mission should run with — personal if calibrated, global
  /// otherwise. The single place the fallback happens, so no caller has to
  /// remember that skipping the setup flow is legal.
  static Future<ExerciseProfile> profileFor(
    CalibrationRepository repository,
    ExerciseType exercise,
  ) async {
    final profile = ExerciseProfile.of(exercise);
    final personal = await repository.get(exercise);
    return profile.personalised(personal);
  }
}
