import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/spacing.dart';

/// A one-pixel rule in `slateHi`.
///
/// Used to separate the next-alarm hero from the list below it. Deliberately
/// not a Material `Divider`: that comes with its own indent, thickness and
/// colour defaults drawn from the Material theme rather than from our tokens.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.indent = 0, this.endIndent = 0});

  final double indent;
  final double endIndent;

  /// Hairlines are one logical pixel. Not a spacing token, because it is not
  /// spacing — it is the thinnest line the platform can draw.
  static const double thickness = 1;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
    child: SizedBox(
      height: thickness,
      child: ColoredBox(color: ReveilleColors.of(context).slateHi),
    ),
  );
}

/// Vertical breathing room on the 4pt scale, so widgets never write raw
/// numbers into a `SizedBox`.
class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});

  const Gap.s1({super.key}) : size = Space.s1;
  const Gap.s2({super.key}) : size = Space.s2;
  const Gap.s3({super.key}) : size = Space.s3;
  const Gap.s4({super.key}) : size = Space.s4;
  const Gap.s5({super.key}) : size = Space.s5;
  const Gap.s6({super.key}) : size = Space.s6;
  const Gap.s7({super.key}) : size = Space.s7;
  const Gap.s8({super.key}) : size = Space.s8;

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}
