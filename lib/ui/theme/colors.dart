import 'package:flutter/widgets.dart';

/// The palette. No hex value appears anywhere else in the codebase.
///
/// Direction: the dark before dawn, seen from a room lit only by a streetlamp.
/// Deep desaturated indigo rather than black — black is a UI default, pre-dawn
/// indigo is a place. Sodium amber is the only warm thing awake at that hour.
@immutable
class ReveilleColors extends ThemeExtension<ReveilleColors> {
  const ReveilleColors({
    this.ink = const Color(0xFF0B1120),
    this.slate = const Color(0xFF172033),
    this.slateHi = const Color(0xFF212C42),
    this.bruise = const Color(0xFF3D3159),
    this.sodium = const Color(0xFFFF9130),
    this.sodiumDim = const Color(0xFF8A5220),
    this.chalk = const Color(0xFFEFE9DC),
    this.chalkMute = const Color(0xFF8D93A1),
    this.moss = const Color(0xFF5FA987),
    this.rust = const Color(0xFFC4573F),
  });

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
  }) =>
      ReveilleColors(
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
