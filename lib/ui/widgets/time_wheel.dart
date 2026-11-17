import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../theme/colors.dart';
import '../theme/spacing.dart';
import '../theme/typography.dart';

/// Hour, minute and am/pm scroll wheels.
///
/// Wheels rather than steppers because a stepper costs one tap per step: going
/// from 6am to 6pm was twelve taps, and minutes had to move in fives to stay
/// bearable, which made most times unreachable. Still not Material's
/// `TimePicker` — that is a modal with a keyboard mode and its own colours.
///
/// Follows the phone's 12/24-hour setting; the am/pm wheel only exists in
/// 12-hour mode.
class TimeWheel extends StatelessWidget {
  const TimeWheel({
    required this.hour,
    required this.minute,
    required this.onChanged,
    super.key,
  });

  /// 0–23, whatever the display mode.
  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  static const int _visibleRows = 3;
  static const int _hoursPerHalfDay = 12;
  static const int _hoursPerDay = 24;
  static const int _minutesPerHour = 60;

  static String _padded(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final isPm = hour >= _hoursPerHalfDay;

    return SizedBox(
      height: Sizes.minTarget * _visibleRows,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // The band marking the selected row.
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.slate,
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: const SizedBox(
              width: double.infinity,
              height: Sizes.minTarget,
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: _Wheel(
                  label: AlarmEditStrings.hourLabel,
                  count: use24Hour ? _hoursPerDay : _hoursPerHalfDay,
                  selected: use24Hour ? hour : hour % _hoursPerHalfDay,
                  // Index 0 of the 12-hour wheel is "12", as on a clock face.
                  labelOf: (i) => use24Hour
                      ? _padded(i)
                      : (i == 0 ? _hoursPerHalfDay : i).toString(),
                  onChanged: (i) => onChanged(
                    use24Hour || !isPm ? i : i + _hoursPerHalfDay,
                    minute,
                  ),
                ),
              ),
              Expanded(
                child: _Wheel(
                  label: AlarmEditStrings.minuteLabel,
                  count: _minutesPerHour,
                  selected: minute,
                  labelOf: _padded,
                  onChanged: (i) => onChanged(hour, i),
                ),
              ),
              if (!use24Hour)
                Expanded(
                  child: _Wheel(
                    label: AlarmEditStrings.periodLabel,
                    count: 2,
                    // Two items do not make a loop worth spinning.
                    loop: false,
                    selected: isPm ? 1 : 0,
                    labelOf: (i) =>
                        i == 0 ? AlarmEditStrings.am : AlarmEditStrings.pm,
                    onChanged: (i) => onChanged(
                      hour % _hoursPerHalfDay + i * _hoursPerHalfDay,
                      minute,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One column. The wheel owns its scroll position; [selected] seeds it and
/// colours the current row.
class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.count,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.loop = true,
  });

  final String label;
  final int count;
  final int selected;
  final String Function(int index) labelOf;
  final ValueChanged<int> onChanged;
  final bool loop;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.selected);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Screen-reader path: a wheel cannot be swiped with TalkBack on, so it is
  /// exposed as an adjustable control instead.
  void _step(int delta) {
    final next = _controller.selectedItem + delta;
    _controller.jumpToItem(
      widget.loop ? next : next.clamp(0, widget.count - 1),
    );
  }

  /// The label [delta] rows from the selection, as TalkBack will announce it.
  String _neighbour(int delta) {
    final next = widget.selected + delta;
    return widget.labelOf(
      widget.loop ? next % widget.count : next.clamp(0, widget.count - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    final rows = <Widget>[
      for (var i = 0; i < widget.count; i++)
        Center(
          child: Text(
            widget.labelOf(i),
            maxLines: 1,
            style: ReveilleType.displaySm.copyWith(
              color: i == widget.selected ? colors.chalk : colors.chalkMute,
            ),
          ),
        ),
    ];

    return Semantics(
      label: widget.label,
      value: widget.labelOf(widget.selected),
      increasedValue: _neighbour(1),
      decreasedValue: _neighbour(-1),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      excludeSemantics: true,
      child: ListWheelScrollView.useDelegate(
        controller: _controller,
        itemExtent: Sizes.minTarget,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) => widget.onChanged(i % widget.count),
        childDelegate: widget.loop
            ? ListWheelChildLoopingListDelegate(children: rows)
            : ListWheelChildListDelegate(children: rows),
      ),
    );
  }
}
