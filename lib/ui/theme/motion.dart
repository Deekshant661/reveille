import 'package:flutter/widgets.dart';

/// Motion is spent in two places only: the tally stroke and the ring screen's
/// sodium sweep. Everywhere else, transitions are quiet.
abstract final class Motion {
  static const Duration quick = Duration(milliseconds: 140);
  static const Duration standard = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration tallyStroke = Duration(milliseconds: 180);

  /// How long the abort control must be held. Not a motion token in the
  /// decorative sense — it is a product constant, and the design system calls
  /// it out as "hold 10s to skip". It lives here because it is a duration and
  /// because Settings lets the user lengthen it, so exactly one place should
  /// define the default.
  static const Duration abortHold = Duration(seconds: 10);

  /// The abort hold in debug builds.
  ///
  /// The real one is ten seconds on purpose — an abort must not happen by
  /// accident at 5am. But holding a button for ten seconds on every run makes
  /// the mission screen impractical to test by hand, and a debug build is not
  /// where that guarantee has to hold.
  static const Duration abortHoldDebug = Duration(milliseconds: 800);

  /// How far out the onboarding test alarm is scheduled. A product constant
  /// like [abortHold] rather than a motion token, and it lives here for the
  /// same reason: it is a duration, and exactly one place should define it.
  static const Duration testAlarmLead = Duration(seconds: 60);

  /// How long the post-mission summary stays before dismissing itself. A
  /// product constant: the user is awake and the alarm is off, and an app that
  /// lingers after doing its job at 6am is one that gets uninstalled.
  static const Duration missionSummaryDwell = Duration(seconds: 4);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeOutLong = Curves.easeOutQuint;

  /// Always route durations through this. Reduced-motion users get instant
  /// transitions rather than merely faster ones.
  static Duration respecting(BuildContext context, Duration d) =>
      MediaQuery.of(context).disableAnimations ? Duration.zero : d;
}
