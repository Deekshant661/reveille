import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/motion.dart';
import '../theme/spacing.dart';
import '../theme/typography.dart';
import 'clock_text.dart';
import 'focus_ring.dart';

/// One row in the alarm list: time, repeat summary, mission summary, toggle.
///
/// A disabled alarm renders its time in `chalkMute` rather than `chalk`. That
/// difference is doing real work — it is how a user scanning the list at 11pm
/// sees at a glance that tomorrow's alarm is off, which is the single most
/// expensive mistake this app can let someone make.
class AlarmCard extends StatefulWidget {
  const AlarmCard({
    required this.time,
    required this.repeatSummary,
    required this.missionSummary,
    required this.enabled,
    required this.onToggle,
    super.key,
    this.label,
    this.onTap,
    this.toggleSemanticLabel,
  });

  /// Pre-formatted time, e.g. `06:30`.
  final String time;

  /// e.g. `Mon–Fri`, `Once`, `Sat Sun`.
  final String repeatSummary;

  /// e.g. `20 squats`.
  final String missionSummary;

  /// Optional user label for the alarm.
  final String? label;

  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onTap;

  /// Screen-reader description for the switch. The visible control is unlabelled,
  /// so this is not optional in practice.
  final String? toggleSemanticLabel;

  @override
  State<AlarmCard> createState() => _AlarmCardState();
}

class _AlarmCardState extends State<AlarmCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final radius = BorderRadius.circular(Radii.lg);

    final timeColor = widget.enabled ? colors.chalk : colors.chalkMute;
    final subtitle = <String>[
      widget.repeatSummary,
      widget.missionSummary,
    ].join(' · ');

    return Semantics(
      container: true,
      label: widget.label,
      child: FocusRing(
        focused: _focused,
        borderRadius: radius,
        child: Focus(
          onFocusChange: (v) => setState(() => _focused = v),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: Motion.respecting(context, Motion.quick),
              curve: Motion.easeOut,
              decoration: BoxDecoration(
                color: colors.slate,
                borderRadius: radius,
              ),
              padding: const EdgeInsets.all(Space.s4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Flexible(
                              child: ClockText(
                                widget.time,
                                color: timeColor,
                                style: ReveilleType.displaySm,
                              ),
                            ),
                            const SizedBox(width: Space.s3),
                            Flexible(
                              child: Text(
                                widget.repeatSummary,
                                overflow: TextOverflow.ellipsis,
                                style: ReveilleType.bodySm.copyWith(
                                  color: colors.chalkMute,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s1),
                        Text(
                          widget.label?.isNotEmpty ?? false
                              ? '${widget.label} · ${widget.missionSummary}'
                              : subtitle,
                          overflow: TextOverflow.ellipsis,
                          style: ReveilleType.bodySm.copyWith(
                            color: colors.chalkMute,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.s3),
                  AlarmToggle(
                    value: widget.enabled,
                    onChanged: widget.onToggle,
                    semanticLabel: widget.toggleSemanticLabel,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The enable/disable switch.
///
/// Hand-drawn rather than a Material `Switch` so it takes its colours from the
/// token set — a Material switch would pull its active track colour from the
/// Material `ColorScheme` and drift away from `sodium` the moment that theme
/// changes.
///
/// Public so tests can target it directly. Finding it by semantics label would
/// require an active semantics handle in every test that touches an alarm row.
class AlarmToggle extends StatelessWidget {
  const AlarmToggle({
    required this.value,
    required this.onChanged,
    super.key,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  static const double _width = 52;
  static const double _thumb = 24;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          // The visible track is shorter than 48dp, so the tap target is
          // padded out to the minimum rather than the track being enlarged.
          width: Sizes.minTarget + Space.s1,
          height: Sizes.minTarget,
          child: Center(
            child: AnimatedContainer(
              duration: Motion.respecting(context, Motion.quick),
              curve: Motion.easeOut,
              width: _width,
              height: Space.s6,
              decoration: BoxDecoration(
                color: value ? colors.sodium : colors.slateHi,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
              child: AnimatedAlign(
                duration: Motion.respecting(context, Motion.quick),
                curve: Motion.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(Space.s1),
                  child: SizedBox.square(
                    dimension: _thumb,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: value ? colors.ink : colors.chalkMute,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
