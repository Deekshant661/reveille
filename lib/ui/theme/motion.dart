import 'package:flutter/widgets.dart';

/// Motion is spent in two places only: the tally stroke and the ring screen's
/// sodium sweep. Everywhere else, transitions are quiet.
abstract final class Motion {
  static const Duration quick = Duration(milliseconds: 140);
  static const Duration standard = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration tallyStroke = Duration(milliseconds: 180);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeOutLong = Curves.easeOutQuint;

  /// Always route durations through this. Reduced-motion users get instant
  /// transitions rather than merely faster ones.
  static Duration respecting(BuildContext context, Duration d) =>
      MediaQuery.of(context).disableAnimations ? Duration.zero : d;
}
