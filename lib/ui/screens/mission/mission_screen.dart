import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../../domain/models/mission.dart';
import '../../../domain/rep/rep_state_machine.dart' show RepPhase;
import '../../../platform/mission_channel.dart';
import '../../../platform/mission_preview_view.dart';
import '../../theme/colors.dart';
import '../../theme/motion.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/hold_to_confirm.dart';
import '../../widgets/scrim_overlay.dart';
import '../../widgets/skeleton_overlay.dart';
import '../../widgets/tally.dart';
import '../../widgets/utility_label.dart';
import 'calibration_view.dart';
import 'tuning_hud.dart';

/// The mission: camera, count, tally, form hint, abort.
///
/// The count is the largest thing on screen because it has to be readable from
/// three metres away, mid-squat, without glasses. It counts **down** remaining
/// rather than up completed — `12 to go` is the number a tired person actually
/// wants.
///
/// Everything floats over the preview behind a scrim, because the camera might
/// be pointing at a bright window and the text has to stay legible against
/// whatever is there.
class MissionScreen extends StatelessWidget {
  const MissionScreen({
    required this.event,
    required this.repTarget,
    required this.onAbort,
    super.key,
    this.exercise = ExerciseType.squat,
    this.calibrationProgress = 0,
    this.confidenceFloor = 0.5,
    this.sessionSeed = 0,
    this.abortHold = Motion.abortHold,
    this.showTuningHud = true,
  });

  /// The latest event from the engine. Null before the first frame arrives.
  final MissionEvent? event;

  final int repTarget;
  final VoidCallback onAbort;
  final ExerciseType exercise;

  /// 0..1 towards the stable hold, while calibrating.
  final double calibrationProgress;
  final double confidenceFloor;
  final int sessionSeed;
  final Duration abortHold;

  /// Whether to draw the P2-13 tuning HUD **in debug builds**. Release builds
  /// never draw it whatever this says — the `!kReleaseMode` guard below is a
  /// compile-time constant and the subtree is tree-shaken out. This flag only
  /// exists so tests can prove the guard is what controls the rendering.
  final bool showTuningHud;

  /// Calibration owns the screen until the engine says counting has begun.
  /// Showing a rep counter reading "20 to go" while the app cannot yet see the
  /// user would be actively misleading — it implies the mission has started.
  bool get _calibrating =>
      event == null || event!.phase == RepPhase.calibrating;

  int get _completed => event?.reps ?? 0;
  int get _remaining => (repTarget - _completed).clamp(0, repTarget);

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final hint = HintStrings.of(event?.hint);

    return Scaffold(
      backgroundColor: colors.ink,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const MissionPreviewView(),

          if (event != null && event!.landmarks.isNotEmpty)
            SkeletonOverlay(
              landmarks: event!.landmarks,
              confidenceFloor: confidenceFloor,
              lockedSide: event!.lockedSide,
            ),

          const ScrimOverlay(),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_calibrating)
                    Expanded(
                      child: CalibrationView(
                        exercise: exercise,
                        holdProgress: calibrationProgress,
                        hint: event?.hint,
                      ),
                    )
                  else ...<Widget>[
                    const Spacer(),
                    _Counter(remaining: _remaining),
                    const Spacer(),
                    SizedBox(
                      height: Space.s8,
                      child: Tally(
                        completed: _completed,
                        target: repTarget,
                        seed: sessionSeed,
                      ),
                    ),
                    const Gap.s4(),
                    // Reserved height: a hint appearing and vanishing must not
                    // shift the tally and the abort control under the user's
                    // finger mid-rep.
                    SizedBox(
                      height: Space.s6,
                      child: hint == null
                          ? null
                          : Text(
                              hint,
                              textAlign: TextAlign.center,
                              style: ReveilleType.body.copyWith(
                                color: colors.sodium,
                              ),
                            ),
                    ),
                  ],
                  const Gap.s2(),
                  // Outside the calibrating/counting branch on purpose. The
                  // abort is a safety control, and calibration is exactly when
                  // it is most needed: if the camera cannot see the user, the
                  // mission never starts and this is the only way out of a
                  // ringing alarm. Hiding it here would have made the one
                  // unrecoverable state the one with no escape.
                  HoldToConfirm(
                    label: MissionStrings.holdToAbort,
                    duration: abortHold,
                    onConfirmed: onAbort,
                  ),
                ],
              ),
            ),
          ),

          // `kReleaseMode` is a const, so this whole branch — and with it the
          // HUD's entire subtree — is removed from a release binary rather
          // than merely hidden at runtime. Do not replace it with a runtime
          // flag; `test/ui/tuning_hud_test.dart` reads this file and fails if
          // the guard goes missing.
          // Not while calibrating: the HUD covers the top half of the
          // screen, and the top half of the screen during calibration is
          // where the heading that says whether the app can see you lives.
          // Tuning needs the numbers; getting into position needs the words.
          if (!kReleaseMode && showTuningHud && !_calibrating)
            TuningHud(event: event),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.remaining});

  final int remaining;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      children: <Widget>[
        Text(
          '$remaining',
          textAlign: TextAlign.center,
          // Announced as a count rather than read as a bare numeral, so a
          // screen-reader user gets the same information as a sighted one.
          semanticsLabel: MissionStrings.remainingSemantics(remaining),
          style: ReveilleType.counterHero.copyWith(color: colors.sodium),
        ),
        const UtilityLabel(MissionStrings.toGo, textAlign: TextAlign.center),
      ],
    );
  }
}
