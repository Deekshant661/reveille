import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/typography.dart';

/// A small uppercase mono label: `NEXT ALARM`, `STEP 2 OF 6`, `TO GO`.
///
/// This is the instrument-panel voice of the interface. The design system is
/// firm that it labels and nothing more — it is not for prose, and reaching for
/// it to add emphasis is how the type system loses its meaning.
///
/// Uppercasing happens here rather than at every call site, so the strings in
/// `l10n/strings.dart` stay written in normal sentence case and remain readable
/// to a translator.
class UtilityLabel extends StatelessWidget {
  const UtilityLabel(this.text, {super.key, this.color, this.textAlign});

  final String text;

  /// Defaults to `chalkMute`. Pass `sodium` for an active or alerting label.
  final Color? color;

  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    return Text(
      text.toUpperCase(),
      textAlign: textAlign,
      style: ReveilleType.label.copyWith(color: color ?? colors.chalkMute),
    );
  }
}
