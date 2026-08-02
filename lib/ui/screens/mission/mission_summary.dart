import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/mission_controller.dart';
import '../../../domain/models/mission.dart';
import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/motion.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/tally.dart';
import '../../widgets/utility_label.dart';

/// The brief summary after a mission ends.
///
/// Auto-dismisses after four seconds, or on tap. Deliberately short: the user
/// is awake, the alarm is off, and the app has no further business with them.
/// An app that lingers after doing its job at 6am is an app that gets
/// uninstalled.
class MissionSummary extends StatefulWidget {
  const MissionSummary({
    required this.ending,
    required this.repTarget,
    required this.streakDays,
    required this.onDismiss,
    super.key,
    this.autoDismissAfter = autoDismissDuration,
  });

  final MissionEnding ending;
  final int repTarget;
  final int streakDays;
  final VoidCallback onDismiss;
  final Duration autoDismissAfter;

  static const Duration autoDismissDuration = Motion.missionSummaryDwell;

  @override
  State<MissionSummary> createState() => _MissionSummaryState();
}

class _MissionSummaryState extends State<MissionSummary> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.autoDismissAfter, _dismissOnce);
  }

  bool _dismissed = false;

  /// Guards against the timer and a tap both firing — the caller pops a route,
  /// and popping twice takes the screen underneath with it.
  void _dismissOnce() {
    if (_dismissed) return;
    _dismissed = true;
    widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final completed = widget.ending.outcome == MissionOutcome.completed;

    return Scaffold(
      backgroundColor: colors.ink,
      body: GestureDetector(
        onTap: _dismissOnce,
        behavior: HitTestBehavior.opaque,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Space.s5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                UtilityLabel(
                  completed
                      ? MissionStrings.completeTitle
                      : MissionStrings.abortedTitle,
                  color: completed ? colors.moss : colors.rust,
                  textAlign: TextAlign.center,
                ),
                const Gap.s5(),
                Text(
                  MissionStrings.repsCompleted(widget.ending.repsCompleted),
                  textAlign: TextAlign.center,
                  style: ReveilleType.display.copyWith(color: colors.chalk),
                ),
                const Gap.s2(),
                Text(
                  MissionStrings.duration(Fmt.elapsed(widget.ending.duration)),
                  textAlign: TextAlign.center,
                  style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
                ),
                const Gap.s6(),
                SizedBox(
                  height: Space.s8,
                  child: Tally(
                    completed: widget.ending.repsCompleted,
                    target: widget.repTarget,
                  ),
                ),
                const Gap.s6(),
                Text(
                  completed
                      ? MissionStrings.streak(widget.streakDays)
                      : MissionStrings.abortedBody,
                  textAlign: TextAlign.center,
                  style: ReveilleType.body.copyWith(
                    color: completed ? colors.moss : colors.chalkMute,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
