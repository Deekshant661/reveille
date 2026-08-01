import 'package:flutter/material.dart';

/// The three type roles, and nothing else.
///
/// Fonts are bundled assets, not `google_fonts` lookups — the app has no
/// network permission, so a runtime font fetch would fail and silently
/// substitute a system face. See the `fonts:` block in `pubspec.yaml`.
abstract final class FontFamilies {
  /// Display. Clock faces, the rep counter, screen titles. Never below 24sp.
  static const String display = 'Archivo';

  /// Body. All prose, list content, buttons, form fields.
  static const String body = 'IBMPlexSans';

  /// Utility. Labels, eyebrows, timestamps, section headers. The
  /// instrument-panel voice of the interface. Used sparingly.
  static const String utility = 'IBMPlexMono';
}

/// Variable-font axis settings.
///
/// The deliberate aesthetic risk in docs/03_DESIGN_SYSTEM.md is that the
/// numerals are **ultra-wide, not condensed** — every other clock app reaches
/// for condensed athletic type. Wide numerals at very large sizes are more
/// legible to a squinting, half-blind user across a dark room. That width comes
/// from the `wdth` axis of the Archivo variable font, which is why the display
/// face is a variable font rather than a static weight.
abstract final class FontAxes {
  /// Display weight: 800 (extra bold).
  static const double displayWeight = 800;

  /// Display width: 125%, i.e. expanded. This is the signature.
  static const double displayWidth = 125;

  static const List<FontVariation> display = <FontVariation>[
    FontVariation('wght', displayWeight),
    FontVariation('wdth', displayWidth),
  ];

  static const List<FontVariation> bodyRegular = <FontVariation>[
    FontVariation('wght', 400),
  ];

  static const List<FontVariation> bodySemiBold = <FontVariation>[
    FontVariation('wght', 600),
  ];
}

/// The type scale. Sizes and line heights are exactly the design system table.
///
/// `height` is expressed as a multiple of font size, which is Flutter's
/// convention, and matches the `size / line height` column directly.
abstract final class ReveilleType {
  /// Ring screen time. 104 / 0.9.
  static const TextStyle clockHero = TextStyle(
    fontFamily: FontFamilies.display,
    fontVariations: FontAxes.display,
    fontSize: 104,
    height: 0.9,
    // Expanded faces at scale need tightening or they read as gappy.
    letterSpacing: 104 * -0.02,
    fontWeight: FontWeight.w800,
  );

  /// Mission rep count. 128 / 0.9. The largest thing in the app, because it
  /// must be readable from three metres away, mid-squat, without glasses.
  static const TextStyle counterHero = TextStyle(
    fontFamily: FontFamilies.display,
    fontVariations: FontAxes.display,
    fontSize: 128,
    height: 0.9,
    letterSpacing: 128 * -0.02,
    fontWeight: FontWeight.w800,
  );

  /// Screen titles. 40 / 1.05.
  static const TextStyle display = TextStyle(
    fontFamily: FontFamilies.display,
    fontVariations: FontAxes.display,
    fontSize: 40,
    height: 1.05,
    letterSpacing: 40 * -0.02,
    fontWeight: FontWeight.w800,
  );

  /// Card titles, alarm times in the list. 28 / 1.15.
  static const TextStyle displaySm = TextStyle(
    fontFamily: FontFamilies.display,
    fontVariations: FontAxes.display,
    fontSize: 28,
    height: 1.15,
    letterSpacing: 28 * -0.02,
    fontWeight: FontWeight.w800,
  );

  /// Prose. 16 / 1.5.
  static const TextStyle body = TextStyle(
    fontFamily: FontFamilies.body,
    fontVariations: FontAxes.bodyRegular,
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w400,
  );

  /// Emphasised prose and button labels.
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: FontFamilies.body,
    fontVariations: FontAxes.bodySemiBold,
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w600,
  );

  /// Secondary prose. 14 / 1.45.
  static const TextStyle bodySm = TextStyle(
    fontFamily: FontFamilies.body,
    fontVariations: FontAxes.bodyRegular,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  /// Utility label. 12 / 1.2, uppercase, tracked +0.12em.
  ///
  /// The uppercasing is applied by the `UtilityLabel` widget rather than here,
  /// because a `TextStyle` cannot transform its own text and doing it at the
  /// call site would scatter `.toUpperCase()` through the UI.
  static const TextStyle label = TextStyle(
    fontFamily: FontFamilies.utility,
    fontSize: 12,
    height: 1.2,
    letterSpacing: 12 * 0.12,
    fontWeight: FontWeight.w500,
  );

  /// Every named style in the design system table, keyed by its spec name.
  /// P0-8's test walks this to assert nothing in the table went missing.
  static const Map<String, TextStyle> all = <String, TextStyle>{
    'clockHero': clockHero,
    'counterHero': counterHero,
    'display': display,
    'displaySm': displaySm,
    'body': body,
    'bodySm': bodySm,
    'label': label,
  };
}

/// Material's [TextTheme], populated from the scale above so framework widgets
/// inherit the right faces instead of falling back to Roboto.
TextTheme buildTextTheme(Color onSurface) => const TextTheme(
  displayLarge: ReveilleType.counterHero,
  displayMedium: ReveilleType.clockHero,
  displaySmall: ReveilleType.display,
  headlineMedium: ReveilleType.display,
  headlineSmall: ReveilleType.displaySm,
  titleLarge: ReveilleType.displaySm,
  bodyLarge: ReveilleType.body,
  bodyMedium: ReveilleType.body,
  bodySmall: ReveilleType.bodySm,
  labelLarge: ReveilleType.bodyStrong,
  labelMedium: ReveilleType.label,
  labelSmall: ReveilleType.label,
).apply(bodyColor: onSurface, displayColor: onSurface);
