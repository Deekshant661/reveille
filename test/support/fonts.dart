import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the bundled variable fonts into the test font collection.
///
/// **Any test that asserts something about rendered type must call this.**
/// `flutter test` does not load fonts declared in `pubspec.yaml`; it falls back
/// to a built-in test face whose glyphs are all identical fixed-width boxes.
/// That fallback silently ignores `fontVariations`, so a golden or a width
/// measurement taken without this helper is worthless — it produces exactly the
/// same output whether or not the `wdth` axis is applied, and would keep
/// passing after someone deleted the variation.
///
/// Measured on this machine with `06:30` at 104px in Archivo:
///
/// | axis        | rendered width |
/// |-------------|----------------|
/// | (no font)   | 520.0 — the fixed-box fallback, identical at every axis |
/// | `wdth` 75   | 232.6 |
/// | `wdth` 100  | 294.9 |
/// | `wdth` 125  | 363.7 |
///
/// The 125 figure is the design system's expanded numerals, and it is 23%
/// wider than the default. That gap is what the tests in
/// `test/ui/typography_golden_test.dart` assert on.
Future<void> loadReveilleFonts() async {
  await _load('Archivo', 'assets/fonts/Archivo.ttf');
  await _load('IBMPlexSans', 'assets/fonts/IBMPlexSans.ttf');
  await _load('IBMPlexMono', 'assets/fonts/IBMPlexMono-Medium.ttf');
}

Future<void> _load(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}
