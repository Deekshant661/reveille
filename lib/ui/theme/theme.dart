import 'package:flutter/material.dart';

import 'colors.dart';
import 'typography.dart';

/// The app theme. Dark only, deliberately — see docs/03_DESIGN_SYSTEM.md.
///
/// A light mode is a flashbang at 5am, so there is no light variant and
/// Settings has no theme toggle. Widgets read tokens from the
/// [ReveilleColors] theme extension rather than from Material's colour scheme,
/// which exists here only to keep framework widgets from rendering in their
/// purple defaults.
ThemeData buildReveilleTheme() {
  const palette = ReveilleColors();

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: palette.ink,
    canvasColor: palette.ink,
    colorScheme: const ColorScheme.dark(
      primary: ReveilleColors.sodiumValue,
      onPrimary: ReveilleColors.inkValue,
      secondary: ReveilleColors.sodiumValue,
      onSecondary: ReveilleColors.inkValue,
      surface: ReveilleColors.slateValue,
      onSurface: ReveilleColors.chalkValue,
      error: ReveilleColors.rustValue,
      onError: ReveilleColors.chalkValue,
    ),
    fontFamily: FontFamilies.body,
    textTheme: buildTextTheme(palette.chalk),
    extensions: const <ThemeExtension<dynamic>>[palette],
  );
}
