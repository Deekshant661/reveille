import 'package:freezed_annotation/freezed_annotation.dart';

import '../rep/exercise_profile.dart';

/// Re-exported so callers can depend on `domain/models/mission.dart` as
/// docs/02_ARCHITECTURE.md describes, without a second competing definition of
/// the exercise enum. The canonical declaration stays next to the thresholds it
/// keys, in `domain/rep/exercise_profile.dart`.
export '../rep/exercise_profile.dart' show ExerciseType, BodySide;

part 'mission.freezed.dart';
part 'mission.g.dart';

/// How a mission ended.
enum MissionOutcome {
  /// Rep target reached. The only outcome that keeps a streak alive.
  completed,

  /// User held the abort control for the full duration.
  aborted,

  /// The engine failed — camera unavailable, permission revoked mid-session.
  /// Recorded separately from an abort because it is not the user's doing and
  /// should not read as a failure of will in the stats screen.
  failed;

  bool get keepsStreak => this == MissionOutcome.completed;
}

/// A completed or abandoned mission, persisted for the stats screen.
///
/// **Never contains image data.** Rep count, duration, outcome and timestamp is
/// the whole of it. This type is the schema for the `mission_sessions` table,
/// so anything added here ends up on disk — which is the reason to be explicit.
@freezed
abstract class MissionSession with _$MissionSession {
  const factory MissionSession({
    required int id,
    required int alarmId,
    required ExerciseType exercise,
    required int repTarget,
    required int repsCompleted,
    required DateTime startedAt,
    required Duration duration,
    required MissionOutcome outcome,
  }) = _MissionSession;

  const MissionSession._();

  factory MissionSession.fromJson(Map<String, dynamic> json) =>
      _$MissionSessionFromJson(json);

  bool get completed => outcome == MissionOutcome.completed;

  /// 0..1. Capped at 1 — a user who overshoots the target has not done 120%.
  double get completionRatio =>
      repTarget <= 0 ? 0 : (repsCompleted / repTarget).clamp(0.0, 1.0);
}

/// A single pose landmark as it crosses the platform channel.
///
/// Distinct from `domain/rep/joint_angle.dart`'s `Landmark`, which is the
/// engine's internal type. Kept separate so the wire format can change without
/// reaching into the rep counter.
@freezed
abstract class WireLandmark with _$WireLandmark {
  const factory WireLandmark({
    required double x,
    required double y,
    required double confidence,
  }) = _WireLandmark;

  factory WireLandmark.fromJson(Map<String, dynamic> json) =>
      _$WireLandmarkFromJson(json);
}
