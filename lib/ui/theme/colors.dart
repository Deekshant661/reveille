// material.dart, not widgets.dart: ThemeExtension and Theme both live there.
import 'package:flutter/material.dart';

/// The palette. No hex value appears anywhere else in the codebase.
///
/// Direction: the dark before dawn, seen from a room lit only by a streetlamp.
/// Deep desaturated indigo rather than black — black is a UI default, pre-dawn
/// indigo is a place. Sodium amber is the only warm thing awake at that hour.
@immutable
class ReveilleColors extends ThemeExtension<ReveilleColors> {
  const ReveilleColors({
    this.ink = inkValue,
    this.slate = slateValue,
    this.slateHi = slateHiValue,
    this.bruise = bruiseValue,
    this.dawn = dawnValue,
    this.dawnDim = dawnDimValue,
    this.chalk = chalkValue,
    this.chalkMute = chalkMuteValue,
    this.moss = mossValue,
    this.rust = rustValue,
  });

  // The only hex literals in the codebase. Exposed as statics as well as
  // instance fields because Material's ColorScheme needs const values at a
  // point where there is no BuildContext to read the extension from.
  static const Color inkValue = Color(0xFF08182A);
  static const Color slateValue = Color(0xFF11283E);
  static const Color slateHiValue = Color(0xFF1A3650);
  static const Color bruiseValue = Color(0xFF2B3A63);
  static const Color dawnValue = Color(0xFFF6CB7E);
  static const Color dawnDimValue = Color(0xFF8A6B3A);
  static const Color chalkValue = Color(0xFFEDE9E1);
  static const Color chalkMuteValue = Color(0xFF93A2B4);
  static const Color mossValue = Color(0xFF6FBF9B);

  /// Lightened from the spec's #C4573F in P1-16.
  ///
  /// The original cleared only 4.29:1 on `ink`, 3.70 on `slate` and 3.18 on
  /// `slateHi`, all below the 4.5:1 floor, and it is used exclusively as text
  /// (the delete button, the aborted-session label, the alarm failure notice).
  /// The design system's own instruction for `chalkMute` applies here — lighten
  /// the token, do not lower the bar. Hue and saturation are preserved; only
  /// lightness moved. Now 6.14 / 5.31 / 4.56.
  static const Color rustValue = Color(0xFFE08C7A);

  /// App background.
  final Color ink;

  /// Cards, raised surfaces, list rows.
  final Color slate;

  /// Pressed state of slate surfaces.
  final Color slateHi;

  /// Gradient mid-stop. Decorative depth only, never text.
  final Color bruise;

  /// The accent. Primary actions, active states, the rep count.
  final Color dawn;

  /// Pending or disabled accent. Unearned tally marks.
  final Color dawnDim;

  /// Primary text.
  final Color chalk;

  /// Secondary text and labels.
  final Color chalkMute;

  /// Success only — mission complete. Never decorative.
  final Color moss;

  /// Destructive — delete alarm, abort mission.
  final Color rust;

  static ReveilleColors of(BuildContext context) =>
      Theme.of(context).extension<ReveilleColors>() ?? const ReveilleColors();

  @override
  ReveilleColors copyWith({
    Color? ink,
    Color? slate,
    Color? slateHi,
    Color? bruise,
    Color? dawn,
    Color? dawnDim,
    Color? chalk,
    Color? chalkMute,
    Color? moss,
    Color? rust,
  }) => ReveilleColors(
    ink: ink ?? this.ink,
    slate: slate ?? this.slate,
    slateHi: slateHi ?? this.slateHi,
    bruise: bruise ?? this.bruise,
    dawn: dawn ?? this.dawn,
    dawnDim: dawnDim ?? this.dawnDim,
    chalk: chalk ?? this.chalk,
    chalkMute: chalkMute ?? this.chalkMute,
    moss: moss ?? this.moss,
    rust: rust ?? this.rust,
  );

  @override
  ReveilleColors lerp(ThemeExtension<ReveilleColors>? other, double t) {
    if (other is! ReveilleColors) return this;
    return ReveilleColors(
      ink: Color.lerp(ink, other.ink, t)!,
      slate: Color.lerp(slate, other.slate, t)!,
      slateHi: Color.lerp(slateHi, other.slateHi, t)!,
      bruise: Color.lerp(bruise, other.bruise, t)!,
      dawn: Color.lerp(dawn, other.dawn, t)!,
      dawnDim: Color.lerp(dawnDim, other.dawnDim, t)!,
      chalk: Color.lerp(chalk, other.chalk, t)!,
      chalkMute: Color.lerp(chalkMute, other.chalkMute, t)!,
      moss: Color.lerp(moss, other.moss, t)!,
      rust: Color.lerp(rust, other.rust, t)!,
    );
  }
}
