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
    this.sodium = sodiumValue,
    this.sodiumDim = sodiumDimValue,
    this.chalk = chalkValue,
    this.chalkMute = chalkMuteValue,
    this.moss = mossValue,
    this.rust = rustValue,
  });

  // The only hex literals in the codebase. Exposed as statics as well as
  // instance fields because Material's ColorScheme needs const values at a
  // point where there is no BuildContext to read the extension from.
  static const Color inkValue = Color(0xFF0B1120);
  static const Color slateValue = Color(0xFF172033);
  static const Color slateHiValue = Color(0xFF212C42);
  static const Color bruiseValue = Color(0xFF3D3159);
  static const Color sodiumValue = Color(0xFFFF9130);
  static const Color sodiumDimValue = Color(0xFF8A5220);
  static const Color chalkValue = Color(0xFFEFE9DC);
  static const Color chalkMuteValue = Color(0xFF8D93A1);
  static const Color mossValue = Color(0xFF5FA987);

  /// Lightened from the spec's #C4573F in P1-16.
  ///
  /// The original cleared only 4.29:1 on `ink`, 3.70 on `slate` and 3.18 on
  /// `slateHi`, all below the 4.5:1 floor, and it is used exclusively as text
  /// (the delete button, the aborted-session label, the alarm failure notice).
  /// The design system's own instruction for `chalkMute` applies here — lighten
  /// the token, do not lower the bar. Hue and saturation are preserved; only
  /// lightness moved. Now 6.14 / 5.31 / 4.56.
  static const Color rustValue = Color(0xFFD17D6A);

  /// App background.
  final Color ink;

  /// Cards, raised surfaces, list rows.
  final Color slate;

  /// Pressed state of slate surfaces.
  final Color slateHi;

  /// Gradient mid-stop. Decorative depth only, never text.
  final Color bruise;

  /// The accent. Primary actions, active states, the rep count.
  final Color sodium;

  /// Pending or disabled accent. Unearned tally marks.
  final Color sodiumDim;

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
    Color? sodium,
    Color? sodiumDim,
    Color? chalk,
    Color? chalkMute,
    Color? moss,
    Color? rust,
  }) => ReveilleColors(
    ink: ink ?? this.ink,
    slate: slate ?? this.slate,
    slateHi: slateHi ?? this.slateHi,
    bruise: bruise ?? this.bruise,
    sodium: sodium ?? this.sodium,
    sodiumDim: sodiumDim ?? this.sodiumDim,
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
      sodium: Color.lerp(sodium, other.sodium, t)!,
      sodiumDim: Color.lerp(sodiumDim, other.sodiumDim, t)!,
      chalk: Color.lerp(chalk, other.chalk, t)!,
      chalkMute: Color.lerp(chalkMute, other.chalkMute, t)!,
      moss: Color.lerp(moss, other.moss, t)!,
      rust: Color.lerp(rust, other.rust, t)!,
    );
  }
}
