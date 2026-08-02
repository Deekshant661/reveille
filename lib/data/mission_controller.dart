import 'dart:async';

import '../core/log.dart';
import '../domain/models/mission.dart';
import '../platform/alarm_channel.dart';
import '../platform/mission_channel.dart';

/// How a mission finished, and what was recorded.
class MissionEnding {
  const MissionEnding({
    required this.outcome,
    required this.repsCompleted,
    required this.duration,
    this.alarmDismissed = false,
    this.engineStopped = false,
    this.sessionSaved = false,
  });

  final MissionOutcome outcome;
  final int repsCompleted;
  final Duration duration;

  /// Each recorded separately rather than as one "cleaned up" flag, because
  /// they fail independently and the tuning HUD and the Phase 5 run need to
  /// know *which* one did not happen.
  final bool alarmDismissed;
  final bool engineStopped;
  final bool sessionSaved;
}

/// Owns the end of a mission.
///
/// Every exit — completed, aborted, engine failure — runs the same teardown,
/// and it runs in an order chosen for what happens if a step fails:
///
/// 1. **Stop the engine.** A camera left bound holds the foreground service
///    open and keeps the OS privacy indicator lit. On an app whose entire
///    pitch is that nothing leaves the device, that is the worst possible
///    impression to leave behind.
/// 2. **Dismiss the alarm.** If this is skipped the alarm keeps ringing with
///    no UI left to stop it, which is unrecoverable short of a reboot.
/// 3. **Persist the session.** Last because it is the only step whose failure
///    costs nothing but a missing row in the stats screen.
///
/// Every step is attempted even if an earlier one throws. Teardown that gives
/// up halfway is how a camera stays on.
class MissionController {
  MissionController({
    required this.alarmChannel,
    required this.missionChannel,
    required this.saveSession,
  });

  final AlarmChannel alarmChannel;
  final MissionChannel missionChannel;

  /// Persists a finished session. Injected rather than taking a repository so
  /// this stays testable without a database.
  final Future<void> Function(MissionSession session) saveSession;

  /// Ends the mission and tears everything down.
  Future<MissionEnding> finish({
    required int alarmId,
    required ExerciseType exercise,
    required int repTarget,
    required int repsCompleted,
    required DateTime startedAt,
    required DateTime now,
    required MissionOutcome outcome,
  }) async {
    final duration = now.difference(startedAt);

    final engineStopped = await _stopEngine();
    final alarmDismissed = await _dismissAlarm(
      alarmId: alarmId,
      completed: outcome == MissionOutcome.completed,
      repsDone: repsCompleted,
    );
    final sessionSaved = await _persist(
      MissionSession(
        id: 0,
        alarmId: alarmId,
        exercise: exercise,
        repTarget: repTarget,
        repsCompleted: repsCompleted,
        startedAt: startedAt,
        duration: duration,
        outcome: outcome,
      ),
    );

    final ending = MissionEnding(
      outcome: outcome,
      repsCompleted: repsCompleted,
      duration: duration,
      alarmDismissed: alarmDismissed,
      engineStopped: engineStopped,
      sessionSaved: sessionSaved,
    );

    if (!engineStopped || !alarmDismissed) {
      AppLog.warn(
        'Mission teardown incomplete: engine=$engineStopped '
        'alarm=$alarmDismissed session=$sessionSaved', // copy-ignore: log
        name: 'mission',
      );
    }

    return ending;
  }

  Future<bool> _stopEngine() async {
    try {
      return (await missionChannel.stop()).isOk;
    } catch (e, s) {
      AppLog.error('stop threw', name: 'mission', err: e, stackTrace: s);
      return false;
    }
  }

  Future<bool> _dismissAlarm({
    required int alarmId,
    required bool completed,
    required int repsDone,
  }) async {
    try {
      final result = await alarmChannel.dismiss(
        id: alarmId,
        completed: completed,
        repsDone: repsDone,
      );
      return result.isOk;
    } catch (e, s) {
      AppLog.error('dismiss threw', name: 'mission', err: e, stackTrace: s);
      return false;
    }
  }

  Future<bool> _persist(MissionSession session) async {
    try {
      await saveSession(session);
      return true;
    } catch (e, s) {
      // A lost stats row is not worth failing the teardown over — the alarm is
      // already silent and the camera released by this point.
      AppLog.error(
        'session save failed',
        name: 'mission',
        err: e,
        stackTrace: s,
      );
      return false;
    }
  }
}
