import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/typography.dart';

/// Large time display in the expanded Archivo face.
///
/// The design system's deliberate bet is that these numerals are *ultra-wide,
/// not condensed*, on the grounds that a squinting user across a dark room
/// reads wide glyphs more easily. That width comes from the font's `wdth` axis
/// and is carried by [ReveilleType.clockHero].
///
/// The text is marked as a literal time for screen readers, because
/// "06:30" read as a number is not the same information as "6:30".
class ClockText extends StatelessWidget {
  const ClockText(
    this.time, {
    super.key,
    this.color,
    this.style,
    this.semanticsLabel,
  });

  /// Pre-formatted for the locale by the caller. This widget does not format —
  /// formatting needs the user's 12/24-hour preference, which lives in
  /// settings, and a display widget should not be reaching for that.
  final String time;

  final Color? color;

  /// Defaults to [ReveilleType.clockHero]. Pass [ReveilleType.displaySm] for
  /// the alarm-list rows.
  final TextStyle? style;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    // Scaled down to fit, never wrapped. `clockHero` is 104sp in an *expanded*
    // face, and "21:21" at that width is wider than a phone — so the home
    // screen's hero rendered as "21:2" with a lone "1" beneath it. The point
    // of the wide numerals is legibility across a dark room; a time broken
    // over two lines is the opposite of that. Shrinking keeps the glyphs as
    // large as the screen allows, which is what the size was reaching for.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        time,
        maxLines: 1,
        softWrap: false,
        semanticsLabel: semanticsLabel,
        style: (style ?? ReveilleType.clockHero).copyWith(
          color: color ?? colors.chalk,
        ),
      ),
    );
  }
}
