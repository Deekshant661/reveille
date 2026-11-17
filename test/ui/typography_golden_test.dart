import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/theme/typography.dart';

import '../support/fonts.dart';

/// Proves the expanded numerals actually render expanded.
///
/// `theme_test.dart` already asserts that each display style *carries*
/// `FontVariation('wdth', 125)`. That is necessary but not sufficient: it would
/// still pass if the shipped font file had no `wdth` axis, or if Flutter
/// silently ignored the variation. These tests measure and photograph what is
/// actually drawn.
///
/// The width assertions are the durable guard. The golden is the visual record,
/// and is deliberately secondary because goldens are sensitive to platform font
/// rasterisation and get skipped or regenerated on CI — a suite that relied on
/// the golden alone could quietly stop checking anything.
void main() {
  setUpAll(loadReveilleFonts);

  /// Lays out [text] in [style] and returns the width it occupies.
  double renderedWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  group('the wdth axis is genuinely applied', () {
    test('the loaded font responds to the axis at all', () {
      // Guards the guard. If the font were not loaded, every width below would
      // be identical and the rest of this file would pass vacuously.
      const base = TextStyle(fontFamily: FontFamilies.display, fontSize: 104);

      final narrow = renderedWidth(
        '06:30',
        base.copyWith(
          fontVariations: const <FontVariation>[FontVariation('wdth', 75)],
        ),
      );
      final wide = renderedWidth(
        '06:30',
        base.copyWith(
          fontVariations: const <FontVariation>[FontVariation('wdth', 125)],
        ),
      );

      expect(
        wide,
        greaterThan(narrow * 1.2),
        reason:
            'the Archivo asset must expose a working wdth axis; if these are '
            'equal the font did not load and no other assertion here means '
            'anything',
      );
    });

    test('clockHero renders wider than the same style at default width', () {
      final expanded = renderedWidth('06:30', ReveilleType.clockHero);
      final defaultWidth = renderedWidth(
        '06:30',
        ReveilleType.clockHero.copyWith(
          fontVariations: const <FontVariation>[FontVariation('wght', 800)],
        ),
      );

      expect(
        expanded,
        greaterThan(defaultWidth * 1.15),
        reason:
            'clockHero lost its expanded width — setting fontWeight alone '
            'leaves the variable font at wdth 100 and the signature numerals '
            'collapse to normal proportions',
      );
    });

    test('counterHero renders wider than the same style at default width', () {
      final expanded = renderedWidth('12', ReveilleType.counterHero);
      final defaultWidth = renderedWidth(
        '12',
        ReveilleType.counterHero.copyWith(
          fontVariations: const <FontVariation>[FontVariation('wght', 800)],
        ),
      );

      expect(expanded, greaterThan(defaultWidth * 1.15));
    });

    test('every display style is expanded, not merely bold', () {
      for (final name in <String>[
        'clockHero',
        'counterHero',
        'display',
        'displaySm',
      ]) {
        final style = ReveilleType.all[name]!;

        final expanded = renderedWidth('0123456789', style);
        final defaultWidth = renderedWidth(
          '0123456789',
          style.copyWith(
            fontVariations: const <FontVariation>[FontVariation('wght', 800)],
          ),
        );

        expect(
          expanded,
          greaterThan(defaultWidth),
          reason: '$name is not rendering at wdth 125',
        );
      }
    });

    test('the display face is wider than the body face at equal size', () {
      // The design system's whole bet: these numerals are ultra-wide, not
      // condensed. If the display face ever renders narrower than body text,
      // the direction has been lost.
      const size = 40.0;

      final display = renderedWidth(
        '06:30',
        ReveilleType.display.copyWith(fontSize: size),
      );
      final body = renderedWidth(
        '06:30',
        ReveilleType.body.copyWith(fontSize: size),
      );

      expect(display, greaterThan(body));
    });
  });

  group('golden', () {
    testWidgets('the clock and counter faces render as recorded', (
      tester,
    ) async {
      final previous = goldenFileComparator as LocalFileComparator;
      goldenFileComparator = _TolerantComparator(
        previous.basedir.resolve('typography_golden_test.dart'),
      );
      addTearDown(() => goldenFileComparator = previous);

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: ReveilleColors.inkValue,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '06:30',
                      style: TextStyle(
                        fontFamily: FontFamilies.display,
                        fontVariations: FontAxes.display,
                        fontSize: 104,
                        height: 0.9,
                        letterSpacing: 104 * -0.02,
                        color: ReveilleColors.chalkValue,
                      ),
                    ),
                    Text(
                      '12',
                      style: TextStyle(
                        fontFamily: FontFamilies.display,
                        fontVariations: FontAxes.display,
                        fontSize: 128,
                        height: 0.9,
                        letterSpacing: 128 * -0.02,
                        color: ReveilleColors.sodiumValue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(ColoredBox),
        matchesGoldenFile('goldens/expanded_numerals.png'),
      );
    });
  });
}

/// Lets the golden pass on every dev machine, not only the one that recorded
/// it: Windows rasterises the same glyphs ~0.2% differently from macOS. The
/// width tests above stay the real guard; this only stops antialiasing noise.
class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  /// Fraction of pixels allowed to differ (0.5%).
  static const double _tolerance = 0.005;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _tolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
