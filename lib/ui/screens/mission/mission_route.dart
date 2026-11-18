import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/corpus_recorder.dart';
import '../../../data/mission_controller.dart';
import '../../../data/providers.dart';
import '../../../domain/models/alarm.dart';
import '../../../domain/models/mission.dart';
import '../../../domain/rep/rep_state_machine.dart' show RepPhase;
import '../../../l10n/strings.dart';
import '../../theme/motion.dart';
import '../debug/corpus_route.dart';
import '../../../platform/alarm_channel.dart';
import '../../../platform/mission_channel.dart';
import '../../../router.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import 'mission_screen.dart';
import 'mission_summary.dart';

/// Runs a mission: starts the engine, streams rep events, tears everything
/// down, and shows the summary.
///
/// This is the piece that was missing. `MissionScreen` and `MissionController`
/// were both built and tested, and nothing connected them to a route — so the
/// alarm rang, the user tapped the only control on screen, and nothing
/// happened. The core loop of the product was unreachable.
///
/// Ownership is deliberate: the screen renders whatever event it is given and
/// knows nothing about channels; the controller owns teardown; this widget owns
/// the subscription and the one piece of state neither of them can hold — which
/// event is current.
class MissionRoute extends ConsumerStatefulWidget {
  const MissionRoute({
    required this.alarmId,
    super.key,
    this.missionChannel = const MissionChannel(),
    this.alarmChannel = const AlarmChannel(),
    this.practice,
    this.recordTo,
  });

  /// Where a debug build's landmark recording is written. Injected for the
  /// same reason `CorpusRoute` injects it: the real one needs path_provider
  /// and a filesystem, so a test could not otherwise prove a recording is
  /// written at all.
  final Future<void> Function(String filename, String contents)? recordTo;

  final int alarmId;

  /// Non-null for a practice run: the mission to run, with no alarm behind
  /// it. A practice run records no session — it is not a wake-up, and counting
  /// it would let a user build a streak without ever getting out of bed.
  final MissionConfig? practice;
  final MissionChannel missionChannel;
  final AlarmChannel alarmChannel;

  @override
  ConsumerState<MissionRoute> createState() => _MissionRouteState();
}

class _MissionRouteState extends ConsumerState<MissionRoute> {
  StreamSubscription<MissionEvent>? _sub;
  MissionEvent? _event;
  MissionEnding? _ending;
  MissionFailure? _failure;
  bool _starting = true;
  late final DateTime _startedAt = DateTime.now();

  Alarm? _alarm;

  /// Debug builds record every mission's landmarks so a set done once on a
  /// real phone can be replayed through the engine any number of times.
  ///
  /// Wired into the real mission rather than a separate screen on purpose:
  /// the calibration frames are part of what goes wrong, and a recorder you
  /// have to remember to open is a recorder that is never on when it matters.
  /// Landmarks only — [CorpusRecorder] rejects anything that is not 99 finite
  /// numbers in 0..1, so no frame can reach the file.
  CorpusRecorder? _recorder;

  MissionConfig get _mission =>
      widget.practice ?? _alarm?.mission ?? const MissionConfig();

  @override
  void initState() {
    super.initState();
    unawaited(_begin());
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Alarm? _lookup() {
    final alarms = ref.read(alarmsProvider).value ?? const <Alarm>[];
    return alarms.where((a) => a.id == widget.alarmId).firstOrNull;
  }

  Future<void> _begin() async {
    // The stream is subscribed *before* start, so no event emitted during
    // startup is lost — the engine can report a failure faster than a
    // subscription set up afterwards would be listening.
    _sub = widget.missionChannel.events().listen(_onEvent);

    final alarm = _lookup();
    _alarm = alarm;

    final mission = _mission;

    // After the alarm lookup, not before: `_mission` falls back to a default
    // MissionConfig until `_alarm` is set, so creating the recorder any
    // earlier filed four sessions of pushups under `squat`.
    if (!kReleaseMode) {
      _recorder = CorpusRecorder(
        write: widget.recordTo ?? CorpusRoute.writeToDocuments,
        exercise: mission.exercise,
      );
    }
    final result = await widget.missionChannel.start(
      exercise: mission.exercise,
      repTarget: mission.repTarget,
    );

    if (!mounted) return;
    setState(() {
      _starting = false;
      _failure = result.errorOrNull;
    });

    // The camera never came up. Do not strand the user with a ringing alarm
    // and no way to silence it — end the mission as `failed`, which dismisses
    // the alarm and records the session honestly.
    if (result.isErr) await _finish(MissionOutcome.failed);
  }

  void _onEvent(MissionEvent event) {
    if (!mounted) return;
    setState(() => _event = event);

    _recorder?.eventsSeen++;

    if (event.landmarks.isNotEmpty) {
      // groundTruthReps stays 0: nobody can tap a counter mid-pushup. The
      // true count comes from the person afterwards and is written into the
      // file when it is analysed.
      _recorder?.add(
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        landmarks: event.landmarks,
        groundTruthReps: 0,
        engineReps: event.reps,
      );
    }

    if (event.phase == RepPhase.complete) {
      unawaited(_finish(MissionOutcome.completed));
    }
  }

  Future<void> _finish(MissionOutcome outcome) async {
    if (_ending != null) return; // idempotent: complete and abort can race

    // Not awaited, deliberately. Cancelling an EventChannel subscription is a
    // round trip to native, and if that side is wedged the await never
    // returns — which would block the whole teardown and leave the alarm
    // ringing with no way to stop it. Dropping the reference first means no
    // further events are handled either way, so nothing is gained by waiting.
    unawaited(_sub?.cancel());
    _sub = null;

    // Before the controller runs, so a recording survives a mission that ends
    // in a failure or an abort — those are the ones worth looking at.
    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      unawaited(recorder.save(startedAt: _startedAt));
    }

    final controller = MissionController(
      alarmChannel: widget.alarmChannel,
      missionChannel: widget.missionChannel,
      saveSession: (session) async {
        if (widget.practice != null) return;
        await ref.read(sessionDaoProvider).insert(session);
      },
    );

    final mission = _mission;
    final ending = await controller.finish(
      alarmId: widget.alarmId,
      exercise: mission.exercise,
      repTarget: mission.repTarget,
      repsCompleted: _event?.reps ?? 0,
      startedAt: _startedAt,
      now: DateTime.now(),
      outcome: outcome,
    );

    if (!mounted) return;
    setState(() => _ending = ending);
  }

  void _leave() {
    if (!mounted) return;
    // A practice run was pushed from the edit screen; go back to it.
    if (widget.practice != null && context.canPop()) {
      context.pop();
      return;
    }
    // Back to the list, not `pop()`: the mission is reached from the ring
    // screen, which is reached from a native intent with no history behind it.
    // Popping from there lands on a blank route.
    context.go(Routes.alarmList);
  }

  @override
  Widget build(BuildContext context) {
    final ending = _ending;
    if (ending != null) {
      return MissionSummary(
        ending: ending,
        repTarget: widget.practice?.repTarget ?? _alarm?.mission.repTarget ?? 0,
        streakDays: 0,
        onDismiss: _leave,
      );
    }

    if (_failure != null) return _MissionFailed(onDismiss: _leave);
    if (_starting) return const _MissionStarting();

    final mission = _mission;
    return MissionScreen(
      event: _event,
      repTarget: mission.repTarget,
      exercise: mission.exercise,
      // Ten seconds in release, as the spec requires. Holding ten seconds on
      // every run makes the mission impossible to test by hand, and a debug
      // build is not where that guarantee has to hold.
      abortHold: kReleaseMode ? Motion.abortHold : Motion.abortHoldDebug,
      onAbort: () => unawaited(_finish(MissionOutcome.aborted)),
    );
  }
}

/// Between tapping Start and the first camera frame.
///
/// Ink and empty rather than a spinner: this is on screen for a fraction of a
/// second at 6am, and a spinner is a thing that draws the eye to a wait.
class _MissionStarting extends StatelessWidget {
  const _MissionStarting();

  @override
  Widget build(BuildContext context) =>
      Scaffold(backgroundColor: ReveilleColors.of(context).ink);
}

/// The camera could not start.
///
/// The alarm has already been dismissed by the time this shows — see
/// `_begin` — because an alarm that cannot be silenced is the one outcome
/// this app must never produce.
class _MissionFailed extends StatelessWidget {
  const _MissionFailed({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: GestureDetector(
        onTap: onDismiss,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(Space.s5),
            child: Text(
              ErrorStrings.missionStartFailed,
              textAlign: TextAlign.center,
              style: ReveilleType.body.copyWith(color: colors.chalk),
            ),
          ),
        ),
      ),
    );
  }
}
