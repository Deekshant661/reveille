import 'package:flutter/material.dart';

import '../../../data/db/session_dao.dart';
import '../../../domain/models/mission.dart';
import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// Streak, completion rate, and the session history.
///
/// Aborted sessions are shown, not hidden. The abort is a deliberate,
/// deliberately-unpleasant escape hatch, and a streak view that quietly omitted
/// the times it was used would be flattering rather than honest — which is the
/// opposite of what a streak is for.
class StatsScreen extends StatelessWidget {
  const StatsScreen({required this.sessions, required this.now, super.key});

  final List<MissionSession> sessions;
  final DateTime now;

  int get streak => currentStreak(sessions, now);

  /// 0..100. Zero when there is nothing to average, rather than NaN.
  int get completionPercent {
    if (sessions.isEmpty) return 0;
    final done = sessions.where((s) => s.completed).length;
    return (done * 100 / sessions.length).round();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.s5),
          children: <Widget>[
            Text(
              StatsStrings.title,
              style: ReveilleType.display.copyWith(color: colors.chalk),
            ),
            const Gap.s6(),

            const UtilityLabel(StatsStrings.currentStreak),
            const Gap.s2(),
            Text(
              StatsStrings.days(streak),
              style: ReveilleType.display.copyWith(color: colors.sodium),
            ),
            const Gap.s5(),

            const UtilityLabel(StatsStrings.completionRate),
            const Gap.s2(),
            Text(
              StatsStrings.percent(completionPercent),
              style: ReveilleType.displaySm.copyWith(color: colors.chalk),
            ),

            const Gap.s5(),
            const Hairline(),
            const Gap.s4(),

            const UtilityLabel(StatsStrings.sessionsSection),
            const Gap.s3(),
            if (sessions.isEmpty)
              Text(
                StatsStrings.emptyState,
                style: ReveilleType.body.copyWith(color: colors.chalkMute),
              )
            else
              for (final session in sessions) ...<Widget>[
                _SessionRow(session: session),
                const Gap.s2(),
              ],
          ],
        ),
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});

  final MissionSession session;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final completed = session.completed;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slate,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    Fmt.time(session.startedAt.hour, session.startedAt.minute),
                    style: ReveilleType.displaySm.copyWith(
                      color: completed ? colors.chalk : colors.chalkMute,
                    ),
                  ),
                  const Gap.s1(),
                  Text(
                    StatsStrings.sessionSummary(
                      MissionStrings.repsCompleted(session.repsCompleted),
                      Fmt.elapsed(session.duration),
                    ),
                    style: ReveilleType.bodySm.copyWith(
                      color: colors.chalkMute,
                    ),
                  ),
                ],
              ),
            ),
            UtilityLabel(
              completed ? StatsStrings.completed : StatsStrings.aborted,
              // rust, not a neutral grey: an abort broke the streak, and the
              // row should say so at a glance.
              color: completed ? colors.moss : colors.rust,
            ),
          ],
        ),
      ),
    );
  }
}
