import 'package:flutter/material.dart';

import '../../../domain/models/alarm.dart';
import '../../../domain/models/mission.dart';
import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/alarm_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// Create or edit one alarm.
///
/// Everything on this screen is a tap target. There is no text field for the
/// rep count and no free-typing anywhere except the optional label — the
/// product spec is explicit that nobody types at 5am, and while this screen is
/// normally used at a civilised hour, the settings it produces are the ones
/// that have to be right when the alarm fires.
class AlarmEditScreen extends StatefulWidget {
  const AlarmEditScreen({
    required this.initial,
    required this.onSave,
    super.key,
    this.onDelete,
    this.onCancel,
    this.isNew = false,
  });

  final Alarm initial;

  /// Called with the edited alarm. The caller persists it **and** schedules it
  /// — this screen deliberately knows nothing about the alarm channel.
  final ValueChanged<Alarm> onSave;

  /// Null for a new alarm, which has nothing to delete.
  final VoidCallback? onDelete;

  final VoidCallback? onCancel;
  final bool isNew;

  @override
  State<AlarmEditScreen> createState() => _AlarmEditScreenState();
}

class _AlarmEditScreenState extends State<AlarmEditScreen> {
  late Alarm _draft = widget.initial;
  bool _confirmingDelete = false;

  void _update(Alarm next) => setState(() => _draft = next);

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Space.s5),
                children: <Widget>[
                  Text(
                    widget.isNew
                        ? AlarmEditStrings.newAlarmTitle
                        : AlarmEditStrings.editAlarmTitle,
                    style: ReveilleType.display.copyWith(color: colors.chalk),
                  ),
                  const Gap.s6(),

                  const UtilityLabel(AlarmEditStrings.timeLabel),
                  const Gap.s2(),
                  _TimeField(
                    hour: _draft.hour,
                    minute: _draft.minute,
                    onChanged: (h, m) =>
                        _update(_draft.copyWith(hour: h, minute: m)),
                  ),
                  const Gap.s5(),
                  const Hairline(),
                  const Gap.s4(),

                  const UtilityLabel(AlarmEditStrings.repeatLabel),
                  const Gap.s2(),
                  _RepeatSelector(
                    repeat: _draft.repeat,
                    onChanged: (r) => _update(_draft.copyWith(repeat: r)),
                  ),
                  const Gap.s5(),
                  const Hairline(),
                  const Gap.s4(),

                  const UtilityLabel(AlarmEditStrings.exerciseLabel),
                  const Gap.s2(),
                  _ExercisePicker(
                    selected: _draft.mission.exercise,
                    onChanged: (e) => _update(
                      _draft.copyWith(
                        mission: _draft.mission.copyWith(exercise: e),
                      ),
                    ),
                  ),
                  const Gap.s5(),

                  const UtilityLabel(AlarmEditStrings.repTargetLabel),
                  const Gap.s2(),
                  _RepStepper(
                    value: _draft.mission.repTarget,
                    onChanged: (v) => _update(
                      _draft.copyWith(
                        mission: _draft.mission.copyWith(repTarget: v),
                      ),
                    ),
                  ),
                  const Gap.s5(),
                  const Hairline(),
                  const Gap.s4(),

                  _ToggleRow(
                    label: AlarmEditStrings.vibrateLabel,
                    value: _draft.vibrate,
                    onChanged: (v) => _update(_draft.copyWith(vibrate: v)),
                  ),

                  if (widget.onDelete != null) ...<Widget>[
                    const Gap.s6(),
                    if (_confirmingDelete)
                      _DeleteConfirmation(
                        onConfirm: widget.onDelete!,
                        onCancel: () =>
                            setState(() => _confirmingDelete = false),
                      )
                    else
                      GhostButton(
                        label: AlarmEditStrings.delete,
                        destructive: true,
                        onPressed: () =>
                            setState(() => _confirmingDelete = true),
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: Column(
                children: <Widget>[
                  SodiumButton(
                    label: AlarmEditStrings.save,
                    // An invalid draft cannot be saved. The stepper and picker
                    // make that nearly unreachable, but "nearly" is not a
                    // guarantee worth resting an alarm on.
                    onPressed: _draft.isValid
                        ? () => widget.onSave(_draft)
                        : null,
                  ),
                  if (widget.onCancel != null) ...<Widget>[
                    const Gap.s2(),
                    GhostButton(
                      label: AlarmEditStrings.cancel,
                      onPressed: widget.onCancel,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hour and minute steppers.
///
/// Not a Material `TimePicker`: that opens a modal with its own theming and a
/// keyboard-entry mode, and its colours come from the Material `ColorScheme`
/// rather than our tokens.
class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    // Expanded rather than intrinsic width. At 500dp — the width the widget
    // tests use — two steppers plus a colon fit either way; at the ~411dp of a
    // real phone they overflow by 77px. Found by running the integration test
    // on a device, which is the only place this width is exercised.
    return Row(
      children: <Widget>[
        Expanded(
          child: _Stepper(
            semanticLabel: AlarmEditStrings.timeLabel,
            value: hour.toString().padLeft(2, '0'),
            decrementLabel: AlarmEditStrings.hourDown,
            incrementLabel: AlarmEditStrings.hourUp,
            // Wraps rather than clamping: stepping down from 00:00 to 23:00 is
            // what a physical dial does and saves a long scroll.
            onDecrement: () => onChanged((hour + 23) % 24, minute),
            onIncrement: () => onChanged((hour + 1) % 24, minute),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s2),
          child: Text(
            ':',
            style: ReveilleType.displaySm.copyWith(color: colors.chalkMute),
          ),
        ),
        Expanded(
          child: _Stepper(
            semanticLabel: AlarmEditStrings.timeLabel,
            value: minute.toString().padLeft(2, '0'),
            decrementLabel: AlarmEditStrings.minuteDown,
            incrementLabel: AlarmEditStrings.minuteUp,
            onDecrement: () => onChanged(hour, (minute + 55) % 60),
            onIncrement: () => onChanged(hour, (minute + 5) % 60),
          ),
        ),
      ],
    );
  }
}

/// Seven day toggles.
class _RepeatSelector extends StatelessWidget {
  const _RepeatSelector({required this.repeat, required this.onChanged});

  final Repeat repeat;
  final ValueChanged<Repeat> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Each chip takes a seventh of the width rather than its intrinsic
        // size. Seven chips at their natural width fit at the 500dp the widget
        // tests use and overflow by 64px at the ~411dp of a real phone — and a
        // clipped Sunday is a day the user cannot select.
        Row(
          spacing: Space.s1,
          children: <Widget>[
            for (final day in Weekday.values)
              Expanded(
                child: _DayChip(
                  label: WeekdayStrings.short[day.isoValue - 1],
                  // Spoken in full: "Mon" read aloud is worse than "Monday",
                  // and the abbreviation collides with the summary line
                  // below.
                  semanticLabel: WeekdayStrings.long[day.isoValue - 1],
                  selected: repeat.days.contains(day),
                  onTap: () {
                    final next = Set<Weekday>.from(repeat.days);
                    if (!next.remove(day)) next.add(day);
                    onChanged(Repeat(days: next));
                  },
                ),
              ),
          ],
        ),
        const Gap.s2(),
        Text(
          Fmt.repeat(repeat),
          style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: Sizes.minTarget,
          height: Sizes.minTarget,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? colors.sodium : colors.slate,
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: Space.s7 - Space.s2,
                height: Space.s7 - Space.s2,
                child: Center(
                  // The wrapping Semantics already announces the day; without
                  // this the label is spoken twice.
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      style: ReveilleType.label.copyWith(
                        color: selected ? colors.ink : colors.chalkMute,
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

class _ExercisePicker extends StatelessWidget {
  const _ExercisePicker({required this.selected, required this.onChanged});

  final ExerciseType selected;
  final ValueChanged<ExerciseType> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Wrap(
      spacing: Space.s2,
      runSpacing: Space.s2,
      children: <Widget>[
        for (final type in ExerciseType.values)
          Semantics(
            button: true,
            selected: type == selected,
            child: GestureDetector(
              onTap: () => onChanged(type),
              behavior: HitTestBehavior.opaque,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.minTarget),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: type == selected ? colors.sodium : colors.slate,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s4,
                      vertical: Space.s3,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        Fmt.exerciseName(type),
                        style: ReveilleType.bodySm.copyWith(
                          color: type == selected
                              ? colors.ink
                              : colors.chalkMute,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A stepper, not a text field. Nobody types at 5am, and a rep target typed
/// wrong is an alarm that cannot be silenced.
class _RepStepper extends StatelessWidget {
  const _RepStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  static const int _step = 1;

  @override
  Widget build(BuildContext context) => _Stepper(
    semanticLabel: AlarmEditStrings.repTargetLabel,
    value: '$value',
    decrementLabel: AlarmEditStrings.fewerReps,
    incrementLabel: AlarmEditStrings.moreReps,
    onDecrement: value > MissionConfig.minReps
        ? () => onChanged(value - _step)
        : null,
    onIncrement: value < MissionConfig.maxReps
        ? () => onChanged(value + _step)
        : null,
  );
}

/// Shared minus/value/plus control.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.semanticLabel,
    required this.onDecrement,
    required this.onIncrement,
    this.decrementLabel,
    this.incrementLabel,
  });

  final String value;
  final String semanticLabel;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final String? decrementLabel;
  final String? incrementLabel;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _StepButton(
          icon: Icons.remove,
          semanticLabel:
              decrementLabel ?? AlarmEditStrings.stepDown(semanticLabel),
          onPressed: onDecrement,
        ),
        // Flexible so the value gives way before the buttons do. The two step
        // buttons are 48dp minimum-touch targets and must never shrink — a
        // stepper you cannot hit is worse than one whose number is tight —
        // whereas the number itself has slack. Without this the row overflows
        // at real phone widths.
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s3),
            child: Text(
              value,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: ReveilleType.displaySm.copyWith(color: colors.chalk),
            ),
          ),
        ),
        _StepButton(
          icon: Icons.add,
          semanticLabel:
              incrementLabel ?? AlarmEditStrings.stepUp(semanticLabel),
          onPressed: onIncrement,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final enabled = onPressed != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: Sizes.minTarget,
          height: Sizes.minTarget,
          child: Center(
            child: Icon(
              icon,
              color: enabled ? colors.sodium : colors.sodiumDim,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: ReveilleType.body.copyWith(color: colors.chalk)),
        AlarmToggleProxy(
          value: value,
          onChanged: onChanged,
          semanticLabel: label,
        ),
      ],
    );
  }
}

/// Re-exposes the alarm-card toggle so the edit screen uses the same control
/// rather than a second one that could drift from it visually.
class AlarmToggleProxy extends StatelessWidget {
  const AlarmToggleProxy({
    required this.value,
    required this.onChanged,
    super.key,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => AlarmToggle(
    value: value,
    onChanged: onChanged,
    semanticLabel: semanticLabel,
  );
}

class _DeleteConfirmation extends StatelessWidget {
  const _DeleteConfirmation({required this.onConfirm, required this.onCancel});

  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slate,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              AlarmEditStrings.deleteConfirmTitle,
              style: ReveilleType.bodyStrong.copyWith(color: colors.chalk),
            ),
            const Gap.s2(),
            Text(
              AlarmEditStrings.deleteConfirmBody,
              style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
            ),
            const Gap.s3(),
            Row(
              children: <Widget>[
                GhostButton(
                  label: AlarmEditStrings.deleteConfirm,
                  destructive: true,
                  onPressed: onConfirm,
                ),
                const Gap.s2(),
                GhostButton(
                  label: AlarmEditStrings.deleteCancel,
                  onPressed: onCancel,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
