/// P4-4: the icon and splash are generated from the design tokens.
///
/// The launcher icon and the launch splash are drawn by Android **before any
/// Dart runs**, so they cannot read `ReveilleColors`. That makes
/// `res/values/reveille_colors.xml` the one legitimate duplicate of a token hex
/// in the project — and a duplicate nobody checks is a duplicate that drifts.
/// These tests are the check.
library;

import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/colors.dart';

/// The Android resource hex for [color], as `#AARRGGBB` uppercase.
String _androidHex(Color color) {
  final argb =
      (_channel(color.a) << 24) |
      (_channel(color.r) << 16) |
      (_channel(color.g) << 8) |
      _channel(color.b);
  return '#${argb.toRadixString(16).toUpperCase().padLeft(8, '0')}';
}

int _channel(double v) => (v * 255).round().clamp(0, 255);

void main() {
  const res = 'android/app/src/main/res';

  final colours = File('$res/values/reveille_colors.xml').readAsStringSync();
  final foreground = File(
    '$res/drawable/ic_launcher_foreground.xml',
  ).readAsStringSync();
  final adaptive = File(
    '$res/mipmap-anydpi-v26/ic_launcher.xml',
  ).readAsStringSync();

  group('the Android colour mirrors match the Dart tokens', () {
    test('ink, sodium and chalk are the same hex on both sides', () {
      // The whole reason this file is allowed to exist.
      final expected = <String, Color>{
        'reveille_ink': ReveilleColors.inkValue,
        'reveille_sodium': ReveilleColors.sodiumValue,
        'reveille_chalk': ReveilleColors.chalkValue,
      };

      expected.forEach((name, color) {
        expect(
          colours,
          contains('<color name="$name">${_androidHex(color)}</color>'),
          reason: '$name has drifted from the Dart token',
        );
      });
    });

    test('the file says why it is allowed to duplicate a token', () {
      // Without the note, the next person to find it deletes it or, worse,
      // adds to it.
      expect(colours.toLowerCase(), contains('before any dart runs'));
    });
  });

  group('the launcher icon', () {
    test('is an adaptive icon with ink behind it', () {
      expect(adaptive, contains('<adaptive-icon'));
      expect(adaptive, contains('@color/reveille_ink'));
      expect(adaptive, contains('@drawable/ic_launcher_foreground'));
    });

    test('declares a monochrome layer for Android 13+ themed icons', () {
      // Cheap, and its absence shows up as an icon that ignores the user's
      // wallpaper theming while every other app respects it.
      expect(adaptive, contains('<monochrome'));
    });

    test('the round variant exists, for launchers that ask for one', () {
      expect(
        File('$res/mipmap-anydpi-v26/ic_launcher_round.xml').existsSync(),
        isTrue,
      );
    });

    test('the foreground uses only design-system colours', () {
      final used = RegExp(
        r'android:fillColor="(#[0-9A-Fa-f]{8})"',
      ).allMatches(foreground).map((m) => m.group(1)!.toUpperCase()).toSet();

      final allowed = <String>{
        _androidHex(ReveilleColors.sodiumValue),
        _androidHex(ReveilleColors.chalkValue),
        _androidHex(ReveilleColors.inkValue),
      };

      expect(used, isNotEmpty);
      expect(
        used.difference(allowed),
        isEmpty,
        reason: 'the icon uses a colour outside the palette',
      );
    });

    test('the art stays inside the adaptive-icon safe zone', () {
      // 108dp canvas, only the centre 66dp guaranteed visible — launchers mask
      // the rest to a circle, squircle or teardrop. Art outside the safe zone
      // is art that some users simply never see.
      final canvas = RegExp(
        r'android:viewportWidth="(\d+)"',
      ).firstMatch(foreground)!.group(1)!;
      expect(canvas, '108');

      final coords = RegExp(r'[ML](\d+(?:\.\d+)?),(\d+(?:\.\d+)?)')
          .allMatches(foreground)
          .expand(
            (m) => <double>[
              double.parse(m.group(1)!),
              double.parse(m.group(2)!),
            ],
          );

      expect(coords, isNotEmpty);
      for (final c in coords) {
        expect(
          c,
          inInclusiveRange(24, 84),
          reason: 'a point at $c falls outside the 66dp safe zone',
        );
      }
    });
  });

  group('the launch splash', () {
    test('is ink, not the template white', () {
      // The bug this replaced: the Flutter template ships
      // `@android:color/white`, which on the alarm path is a full-brightness
      // white flash at 6am immediately before a dark UI paints. The design
      // system rules that out — it is why the app has no light theme at all.
      for (final path in <String>[
        '$res/drawable/launch_background.xml',
        '$res/drawable-night/launch_background.xml',
      ]) {
        final splash = File(path).readAsStringSync();
        expect(splash, contains('@color/reveille_ink'), reason: path);
        expect(
          splash,
          isNot(contains('@android:color/white')),
          reason: '$path is still the template white',
        );
      }
    });

    test('both themes are dark, including the light-mode resource folder', () {
      // A user with the system in light mode must still get a dark launch
      // window, or the alarm opens with a light status bar over an ink UI.
      for (final path in <String>[
        '$res/values/styles.xml',
        '$res/values-night/styles.xml',
      ]) {
        // Read the parent attributes rather than the file text: the styles
        // file explains in a comment why it is Theme.Black and not
        // Theme.Light, and a check that trips on its own rationale is a check
        // people delete.
        final parents = RegExp(r'parent="([^"]+)"')
            .allMatches(File(path).readAsStringSync())
            .map((m) => m.group(1)!)
            .toList();

        expect(parents, isNotEmpty, reason: path);
        for (final parent in parents) {
          expect(
            parent,
            isNot(contains('Theme.Light')),
            reason: '$path still inherits $parent',
          );
        }
      }
    });
  });

  group('the brief', () {
    final brief = File('docs/ASSETS_BRIEF.md').readAsStringSync();

    test('specifies all three deliverables P4-4 names', () {
      expect(brief, contains('512'));
      expect(brief, contains('1024 × 500'));
      expect(brief, contains('Screenshots — five'));
    });

    test('gives exact caption copy for each of the five screenshots', () {
      for (var i = 1; i <= 5; i++) {
        expect(
          brief,
          contains('### $i — '),
          reason: 'screenshot $i has no section',
        );
      }
      expect(
        RegExp(r'\*\*Caption:\*\*').allMatches(brief).length,
        5,
        reason: 'every screenshot needs exactly one caption',
      );
    });

    test('every colour it names is a design-system token', () {
      final used = RegExp(
        r'#[0-9A-Fa-f]{6}\b',
      ).allMatches(brief).map((m) => m.group(0)!.toUpperCase()).toSet();

      final palette = <String>{
        for (final c in <Color>[
          ReveilleColors.inkValue,
          ReveilleColors.slateValue,
          ReveilleColors.slateHiValue,
          ReveilleColors.bruiseValue,
          ReveilleColors.sodiumValue,
          ReveilleColors.sodiumDimValue,
          ReveilleColors.chalkValue,
          ReveilleColors.chalkMuteValue,
          ReveilleColors.mossValue,
          ReveilleColors.rustValue,
        ])
          '#${_androidHex(c).substring(3)}',
      };

      expect(used, isNotEmpty);
      expect(
        used.difference(palette),
        isEmpty,
        reason: 'the brief names a colour outside the design system',
      );
    });

    test('it is scoped to Play', () {
      expect(brief, contains('Google Play only'));
    });
  });
}
