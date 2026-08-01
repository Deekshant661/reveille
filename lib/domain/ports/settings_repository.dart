import '../models/alarm.dart';
import '../rep/exercise_profile.dart';

/// User preferences.
///
/// Deliberately a small typed surface rather than a generic `get(String)`.
/// A stringly-typed settings bag is where defaults quietly diverge between the
/// screen that writes them and the screen that reads them.
abstract interface class SettingsRepository {
  Stream<AppSettings> watch();

  Future<AppSettings> get();

  Future<void> save(AppSettings settings);
}

/// Every user-adjustable preference, with its default.
///
/// There is no theme setting. The app is dark only — a light mode is a
/// flashbang at 5am — and docs/03_DESIGN_SYSTEM.md asks for that to be
/// recorded as intentional rather than looking like an omission.
class AppSettings {
  const AppSettings({
    this.defaultExercise = ExerciseType.squat,
    this.defaultRepTarget = 20,
    this.defaultSoundAsset = '',
    this.defaultVibrate = true,
    this.abortHoldSeconds = defaultAbortHoldSeconds,
    this.onboardingComplete = false,
  });

  final ExerciseType defaultExercise;
  final int defaultRepTarget;
  final String defaultSoundAsset;
  final bool defaultVibrate;

  /// How long the abort control must be held.
  ///
  /// The user may lengthen this but never shorten it below
  /// [minAbortHoldSeconds]. The abort is a safety requirement — someone will
  /// have a genuine emergency — but it is meant to be unpleasant, and letting
  /// it drop to a tap would remove the friction the whole product is for.
  final int abortHoldSeconds;

  final bool onboardingComplete;

  static const int defaultAbortHoldSeconds = 10;
  static const int minAbortHoldSeconds = 5;
  static const int maxAbortHoldSeconds = 30;

  Duration get abortHold => Duration(seconds: abortHoldSeconds);

  /// Clamps [abortHoldSeconds] into the permitted band rather than rejecting,
  /// so a corrupted stored value cannot make the abort unreachable.
  AppSettings normalised() => copyWith(
    abortHoldSeconds: abortHoldSeconds.clamp(
      minAbortHoldSeconds,
      maxAbortHoldSeconds,
    ),
    defaultRepTarget: defaultRepTarget.clamp(
      MissionConfig.minReps,
      MissionConfig.maxReps,
    ),
  );

  AppSettings copyWith({
    ExerciseType? defaultExercise,
    int? defaultRepTarget,
    String? defaultSoundAsset,
    bool? defaultVibrate,
    int? abortHoldSeconds,
    bool? onboardingComplete,
  }) => AppSettings(
    defaultExercise: defaultExercise ?? this.defaultExercise,
    defaultRepTarget: defaultRepTarget ?? this.defaultRepTarget,
    defaultSoundAsset: defaultSoundAsset ?? this.defaultSoundAsset,
    defaultVibrate: defaultVibrate ?? this.defaultVibrate,
    abortHoldSeconds: abortHoldSeconds ?? this.abortHoldSeconds,
    onboardingComplete: onboardingComplete ?? this.onboardingComplete,
  );

  /// A new alarm, pre-filled from these defaults.
  MissionConfig get defaultMission =>
      MissionConfig(exercise: defaultExercise, repTarget: defaultRepTarget);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          other.defaultExercise == defaultExercise &&
          other.defaultRepTarget == defaultRepTarget &&
          other.defaultSoundAsset == defaultSoundAsset &&
          other.defaultVibrate == defaultVibrate &&
          other.abortHoldSeconds == abortHoldSeconds &&
          other.onboardingComplete == onboardingComplete;

  @override
  int get hashCode => Object.hash(
    defaultExercise,
    defaultRepTarget,
    defaultSoundAsset,
    defaultVibrate,
    abortHoldSeconds,
    onboardingComplete,
  );
}
