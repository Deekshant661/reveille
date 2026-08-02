import 'exercise_profile.dart';

/// One person's range of motion for one exercise, as engine thresholds.
class PersonalThresholds {
  const PersonalThresholds({
    required this.downThreshold,
    required this.upThreshold,
  });

  /// Primary joint angle at the bottom of a rep, in degrees.
  final double downThreshold;

  /// Primary joint angle at the top, in degrees.
  final double upThreshold;

  Map<String, Object?> toJson() => <String, Object?>{
    'down': downThreshold,
    'up': upThreshold,
  };

  static PersonalThresholds? fromJson(Map<String, Object?> json) {
    final down = json['down'];
    final up = json['up'];
    if (down is! num || up is! num) return null;
    return PersonalThresholds(
      downThreshold: down.toDouble(),
      upThreshold: up.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PersonalThresholds &&
      other.downThreshold == downThreshold &&
      other.upThreshold == upThreshold;

  @override
  int get hashCode => Object.hash(downThreshold, upThreshold);

  @override
  String toString() => 'PersonalThresholds($downThreshold, $upThreshold)';
}

/// Why a calibration attempt produced nothing storable.
enum CalibrationRejection {
  /// Fewer samples than a real set of three reps could produce.
  tooFewSamples,

  /// The observed range of motion is too small to be a rep at all — the user
  /// stood still, or the camera never saw the joint move.
  noMovement,

  /// The derived range is implausible for a human joint, which means the
  /// samples were noise rather than motion.
  outOfBounds,
}

/// Derives a user's personal thresholds from a recorded range of motion.
///
/// `docs/06_PUSHUP_STRATEGY.md` calls this the highest-value accuracy work in
/// the project, and the reason is that the global constants are a compromise.
/// Someone with limited shoulder mobility never reaches a 100° elbow angle, so
/// every rep they do reads as "not deep enough" and the app becomes unusable
/// for them specifically. Someone very flexible blows through the threshold
/// before they have done anything, and gets a false count. Neither is fixable
/// by moving the global number — they need opposite corrections.
///
/// Pure, and separate from the storage that holds the result, because the
/// derivation is the part with the edge cases and it should be testable
/// without a database.
abstract final class PersonalCalibration {
  /// The three reps the setup flow asks for, at the channel's 10Hz, is a few
  /// hundred samples. Twenty is a floor low enough to tolerate a slow device
  /// and dropped frames, and high enough that a single accidental frame
  /// cannot become someone's permanent threshold.
  static const int minSamples = 20;

  /// Re-exported from the single tuning block in `exercise_profile.dart`.
  /// P2-2 requires every threshold to live there so Phase 5 tuning is a
  /// one-file edit, and `tuning_constants_test.dart` enforces it.
  static const double minRangeDegrees = calibrationMinRangeDegrees;
  static const double percentile = calibrationPercentile;
  static const double marginDegrees = calibrationMarginDegrees;
  static const double maxRangeMultiple = calibrationMaxRangeMultiple;
  static const double minRangeMultiple = calibrationMinRangeMultiple;

  /// Derives thresholds from a trace of primary joint angles, in degrees.
  ///
  /// Returns null with a reason rather than falling back silently: a rejected
  /// calibration must show the user that it failed so they can try again, and
  /// a silent fallback to the global constants looks identical to success.
  static ({PersonalThresholds? thresholds, CalibrationRejection? rejection})
  derive(ExerciseProfile profile, List<double> angleSamples) {
    if (angleSamples.length < minSamples) {
      return (thresholds: null, rejection: CalibrationRejection.tooFewSamples);
    }

    final sorted = List<double>.of(angleSamples)..sort();
    final low = _percentileOf(sorted, percentile);
    final high = _percentileOf(sorted, 1 - percentile);
    final range = high - low;

    if (range < minRangeDegrees) {
      return (thresholds: null, rejection: CalibrationRejection.noMovement);
    }

    final down = low + marginDegrees;
    final up = high - marginDegrees;

    final globalRange = profile.upThreshold - profile.downThreshold;
    final derivedRange = up - down;

    if (derivedRange <= 0 ||
        derivedRange > globalRange * maxRangeMultiple ||
        derivedRange < globalRange * minRangeMultiple ||
        down < 0 ||
        up > 180) {
      return (thresholds: null, rejection: CalibrationRejection.outOfBounds);
    }

    return (
      thresholds: PersonalThresholds(downThreshold: down, upThreshold: up),
      rejection: null,
    );
  }

  /// Linear-interpolated percentile of an already-sorted list.
  static double _percentileOf(List<double> sorted, double fraction) {
    if (sorted.length == 1) return sorted.first;
    final position = fraction * (sorted.length - 1);
    final lower = position.floor();
    final upper = position.ceil();
    if (lower == upper) return sorted[lower];
    return sorted[lower] + (sorted[upper] - sorted[lower]) * (position - lower);
  }
}

/// Applies personal thresholds to a profile, or returns it unchanged.
///
/// The fallback lives here, in one place, so no caller has to remember that
/// skipping calibration is legal. Everything else about the profile — the
/// confidence floor, the required landmarks, the timing gates — is untouched:
/// personal calibration is about a person's range of motion, not about how
/// well their phone can see them.
extension PersonalisedProfile on ExerciseProfile {
  ExerciseProfile personalised(PersonalThresholds? thresholds) =>
      thresholds == null
      ? this
      : copyWithThresholds(
          downThreshold: thresholds.downThreshold,
          upThreshold: thresholds.upThreshold,
        );
}
