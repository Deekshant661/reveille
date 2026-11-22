import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings.dart';
import '../theme/colors.dart';
import '../theme/spacing.dart';
import '../theme/typography.dart';
import 'hairline.dart';
import 'time_wheel.dart';

/// Picking a time, by scrolling or by typing.
///
/// The wheel alone is fine for nudging an alarm ten minutes earlier and
/// miserable for setting 06:45 from scratch — that is forty-five flicks of a
/// thumb. Both ways are offered because they suit different intents, and the
/// choice is one tap away rather than buried.
///
/// Not Flutter's `showTimePicker`: it arrives with Material's own palette and
/// type, and `CLAUDE.md` is explicit that the design system is the theme.
class TimeInput extends StatefulWidget {
  const TimeInput({
    required this.hour,
    required this.minute,
    required this.onChanged,
    super.key,
    this.startTyping = false,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  /// Opens straight into the keypad. For tests, and for a future setting.
  final bool startTyping;

  @override
  State<TimeInput> createState() => _TimeInputState();
}

class _TimeInputState extends State<TimeInput> {
  late bool _typing = widget.startTyping;

  void _toggle() => setState(() => _typing = !_typing);

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_typing)
          _Keypad(
            hour: widget.hour,
            minute: widget.minute,
            onChanged: widget.onChanged,
          )
        else
          TimeWheel(
            hour: widget.hour,
            minute: widget.minute,
            onChanged: widget.onChanged,
          ),
        const Gap.s2(),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Semantics(
            button: true,
            child: GestureDetector(
              onTap: _toggle,
              behavior: HitTestBehavior.opaque,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.minTarget),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s2),
                  child: Align(
                    widthFactor: 1,
                    child: Text(
                      _typing
                          ? AlarmEditStrings.pickByScrolling
                          : AlarmEditStrings.pickByTyping,
                      style: ReveilleType.bodySm.copyWith(color: colors.dawn),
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

/// Two fields and a colon, at the same scale as the wheel's selected row so
/// switching between them does not move the layout.
class _Keypad extends StatefulWidget {
  const _Keypad({
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  late final TextEditingController _hour = TextEditingController(
    text: _two(widget.hour),
  );
  late final TextEditingController _minute = TextEditingController(
    text: _two(widget.minute),
  );

  static String _two(int v) => v.toString().padLeft(2, '0');

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    super.dispose();
  }

  /// Anything that is not a time is ignored rather than corrected mid-keystroke
  /// — rewriting "7" to "07" while someone is still typing "19" is the kind of
  /// help nobody asked for. The value is only pushed out when it is valid.
  void _emit() {
    final h = int.tryParse(_hour.text);
    final m = int.tryParse(_minute.text);
    if (h == null || m == null) return;
    if (h < 0 || h > 23 || m < 0 || m > 59) return;
    widget.onChanged(h, m);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _Field(
          controller: _hour,
          max: 23,
          onChanged: _emit,
          semanticLabel: AlarmEditStrings.hourField,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s2),
          child: Text(
            AlarmEditStrings.timeSeparator,
            style: ReveilleType.display.copyWith(color: colors.chalkMute),
          ),
        ),
        _Field(
          controller: _minute,
          max: 59,
          onChanged: _emit,
          semanticLabel: AlarmEditStrings.minuteField,
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.max,
    required this.onChanged,
    required this.semanticLabel,
  });

  final TextEditingController controller;
  final int max;
  final VoidCallback onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return SizedBox(
      width: Sizes.timeFieldWidth,
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 2,
        style: ReveilleType.display.copyWith(color: colors.chalk),
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
          _MaxValue(max),
        ],
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          labelText: semanticLabel,
          labelStyle: ReveilleType.label.copyWith(color: colors.chalkMute),
          filled: true,
          fillColor: colors.slate,
          contentPadding: const EdgeInsets.symmetric(vertical: Space.s3),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            borderSide: BorderSide(
              color: colors.dawn,
              width: Sizes.focusRingWidth,
            ),
          ),
        ),
      ),
    );
  }
}

/// Refuses a keystroke that would take the field past [max], so 7 then 9
/// leaves 7 rather than briefly becoming an hour that does not exist.
class _MaxValue extends TextInputFormatter {
  const _MaxValue(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final v = int.tryParse(newValue.text);
    if (v == null || v > max) return oldValue;
    return newValue;
  }
}
