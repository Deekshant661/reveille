import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../data/providers.dart';
import '../../../domain/models/alarm.dart';
import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/alarm_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/clock_text.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';
import 'next_alarm.dart';
import 'permission_banner.dart';

/// The home screen.
///
/// The next alarm is not a list row — it is the hero, and it is stated as a
/// duration, because at 11pm what a user wants to know is how much sleep they
/// have left, not a clock time they then have to subtract in their head.
class AlarmListScreen extends ConsumerWidget {
  const AlarmListScreen({
    super.key,
    this.onAddAlarm,
    this.onEditAlarm,
    this.onOpenSettings,
    this.onOpenStats,
    this.onPractice,
    this.now,
    this.location,
  });

  final VoidCallback? onAddAlarm;
  final void Function(Alarm alarm)? onEditAlarm;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenStats;

  /// Debug only: opens the mission screen without waiting for an alarm.
  final VoidCallback? onPractice;

  /// Injectable so the hero's duration is testable without a fake clock.
  final DateTime? now;
  final tz.Location? location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ReveilleColors.of(context);
    final alarms = ref.watch(alarmsProvider);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: alarms.when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => const _Message(text: ErrorStrings.unknown),
          data: (list) => _Loaded(
            alarms: list,
            now: now ?? DateTime.now(),
            location: location ?? tz.local,
            onAddAlarm: onAddAlarm,
            onEditAlarm: onEditAlarm,
            onOpenSettings: onOpenSettings,
            onOpenStats: onOpenStats,
            onPractice: onPractice,
            onToggle: (alarm, enabled) => ref
                .read(alarmRepositoryProvider)
                .setEnabled(alarm.id, enabled: enabled),
          ),
        ),
      ),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({
    required this.alarms,
    required this.now,
    required this.location,
    required this.onToggle,
    this.onAddAlarm,
    this.onEditAlarm,
    this.onOpenSettings,
    this.onOpenStats,
    this.onPractice,
  });

  final List<Alarm> alarms;
  final DateTime now;
  final tz.Location location;
  final void Function(Alarm alarm, bool enabled) onToggle;
  final VoidCallback? onAddAlarm;
  final void Function(Alarm alarm)? onEditAlarm;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenStats;

  /// Debug only: opens the mission screen without waiting for an alarm.
  final VoidCallback? onPractice;

  @override
  Widget build(BuildContext context) {
    final next = findNextAlarm(alarms, now, location);

    return Stack(
      children: <Widget>[
        ListView(
          padding: const EdgeInsets.fromLTRB(
            Space.s5,
            Space.s4,
            Space.s5,
            // Room for the floating add button, so the last row is never
            // trapped underneath it.
            Space.s8 + Sizes.primaryButtonHeight,
          ),
          children: <Widget>[
            _Header(
              onOpenSettings: onOpenSettings,
              onOpenStats: onOpenStats,
              onPractice: onPractice,
            ),
            const Gap.s6(),
            const PermissionBanner(),
            _NextAlarmHero(next: next, now: now),
            const Gap.s5(),
            const Hairline(),
            const Gap.s4(),
            if (alarms.isEmpty)
              const _Message(text: AlarmListStrings.emptyState)
            else ...<Widget>[
              const UtilityLabel(AlarmListStrings.allAlarmsLabel),
              const Gap.s3(),
              for (final alarm in alarms) ...<Widget>[
                AlarmCard(
                  key: ValueKey<int>(alarm.id),
                  time: Fmt.alarmTime(alarm),
                  repeatSummary: Fmt.repeat(alarm.repeat),
                  missionSummary: Fmt.mission(alarm.mission),
                  label: alarm.label.isEmpty ? null : alarm.label,
                  enabled: alarm.enabled,
                  onToggle: (v) => onToggle(alarm, v),
                  onTap: onEditAlarm == null ? null : () => onEditAlarm!(alarm),
                  toggleSemanticLabel: alarm.enabled
                      ? AlarmListStrings.disableAlarmSemantics(
                          Fmt.alarmTime(alarm),
                        )
                      : AlarmListStrings.enableAlarmSemantics(
                          Fmt.alarmTime(alarm),
                        ),
                ),
                const Gap.s3(),
              ],
            ],
          ],
        ),
        Positioned(
          right: Space.s5,
          bottom: Space.s5,
          child: SodiumButton(
            label: AlarmListStrings.addAlarm,
            semanticLabel: AlarmListStrings.addAlarmSemantics,
            icon: Icons.add,
            pill: true,
            expand: false,
            onPressed: onAddAlarm,
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.onOpenSettings, this.onOpenStats, this.onPractice});

  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenStats;

  /// Debug only: opens the mission screen without waiting for an alarm.
  final VoidCallback? onPractice;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        const UtilityLabel(AlarmListStrings.appName),
        Row(
          children: <Widget>[
            // Stats sits beside settings rather than behind it: the streak is
            // the only thing an abort costs you, so it has to be visible
            // without hunting for it.
            // Debug only, and deliberately first: this is the test harness,
            // not a feature. `onPractice` is null in release, so the whole
            // row collapses to stats and settings.
            if (onPractice != null)
              Semantics(
                button: true,
                label: AlarmListStrings.practiceSemantics,
                child: GestureDetector(
                  onTap: onPractice,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: Sizes.minTarget,
                    height: Sizes.minTarget,
                    child: Icon(Icons.play_circle_outline, color: colors.dawn),
                  ),
                ),
              ),
            Semantics(
              button: true,
              label: AlarmListStrings.statsSemantics,
              child: GestureDetector(
                onTap: onOpenStats,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: Sizes.minTarget,
                  height: Sizes.minTarget,
                  child: Icon(
                    Icons.local_fire_department_outlined,
                    color: colors.chalkMute,
                  ),
                ),
              ),
            ),
            Semantics(
              button: true,
              label: AlarmListStrings.settingsSemantics,
              child: GestureDetector(
                onTap: onOpenSettings,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: Sizes.minTarget,
                  height: Sizes.minTarget,
                  child: Icon(Icons.settings_outlined, color: colors.chalkMute),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// `NEXT ALARM / 06:30 / in 7h 12m · 20 squats`.
class _NextAlarmHero extends StatelessWidget {
  const _NextAlarmHero({required this.next, required this.now});

  final NextAlarm? next;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final upcoming = next;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const UtilityLabel(AlarmListStrings.nextAlarmLabel),
        const Gap.s2(),
        if (upcoming == null)
          Text(
            AlarmListStrings.noUpcomingAlarm,
            style: ReveilleType.displaySm.copyWith(color: colors.chalkMute),
          )
        else ...<Widget>[
          // Chalk, not the accent. At 104sp the clock is the largest block
          // of colour in the app, and filling it with the accent made the
          // accent mean "big" rather than "act on this" — while throwing a
          // lot of bright pixels at someone checking the time at 11pm. The
          // accent is now spent only on controls and live state.
          ClockText(Fmt.alarmTime(upcoming.alarm), color: colors.chalk),
          const Gap.s2(),
          Text(
            AlarmListStrings.nextAlarmSubtitle(
              gap: Fmt.gap(upcoming.gapFrom(now)),
              missionSummary: Fmt.mission(upcoming.alarm.mission),
            ),
            style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
          ),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.s6),
    child: Text(
      text,
      style: ReveilleType.body.copyWith(
        color: ReveilleColors.of(context).chalkMute,
      ),
    ),
  );
}
