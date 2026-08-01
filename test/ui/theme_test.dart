import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/theme/motion.dart';
import 'package:reveille/ui/theme/spacing.dart';
import 'package:reveille/ui/theme/theme.dart';
import 'package:reveille/ui/theme/typography.dart';

/// Pumps a widget inside the real app theme and hands back its BuildContext.
Future<BuildContext> _contextInTheme(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildReveilleTheme(),
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  group('colour tokens', () {
    testWidgets('ReveilleColors.of(context).sodium resolves', (tester) async {
      final context = await _contextInTheme(tester);

      expect(ReveilleColors.of(context).sodium, const Color(0xFFFF9130));
    });

    testWidgets('every token in the spec table exists with the spec value', (
      tester,
    ) async {
      final context = await _contextInTheme(tester);
      final c = ReveilleColors.of(context);

      // Transcribed straight from the docs/03_DESIGN_SYSTEM.md colour table.
      // If a token is renamed or a hex drifts, this fails.
      final expected = <String, (Color, Color)>{
        'ink': (c.ink, const Color(0xFF0B1120)),
        'slate': (c.slate, const Color(0xFF172033)),
        'slateHi': (c.slateHi, const Color(0xFF212C42)),
        'bruise': (c.bruise, const Color(0xFF3D3159)),
        'sodium': (c.sodium, const Color(0xFFFF9130)),
        'sodiumDim': (c.sodiumDim, const Color(0xFF8A5220)),
        'chalk': (c.chalk, const Color(0xFFEFE9DC)),
        'chalkMute': (c.chalkMute, const Color(0xFF8D93A1)),
        'moss': (c.moss, const Color(0xFF5FA987)),
        // Lightened in P1-16 to clear the 4.5:1 contrast floor; see
        // DECISIONS.md and the note in colors.dart.
        'rust': (c.rust, const Color(0xFFD17D6A)),
      };

      expect(expected, hasLength(10), reason: 'the spec table has 10 rows');
      expected.forEach((name, pair) {
        expect(pair.$1, pair.$2, reason: 'colour token "$name" drifted');
      });
    });

    test('copyWith replaces only the named token', () {
      const base = ReveilleColors();
      final tweaked = base.copyWith(sodium: const Color(0xFF000000));

      expect(tweaked.sodium, const Color(0xFF000000));
      expect(tweaked.ink, base.ink);
      expect(tweaked.chalk, base.chalk);
    });

    test('lerp interpolates and tolerates a foreign extension', () {
      const a = ReveilleColors();
      final b = a.copyWith(ink: const Color(0xFFFFFFFF));

      expect(a.lerp(b, 0).ink, a.ink);
      expect(a.lerp(b, 1).ink, b.ink);
      expect(a.lerp(null, 0.5), same(a));
    });
  });

  group('theme', () {
    testWidgets('is dark only — there is no light theme', (tester) async {
      final context = await _contextInTheme(tester);
      final theme = Theme.of(context);

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, ReveilleColors.inkValue);
    });

    testWidgets('exposes the palette as a ThemeExtension', (tester) async {
      final context = await _contextInTheme(tester);

      expect(Theme.of(context).extension<ReveilleColors>(), isNotNull);
    });

    testWidgets('falls back to the default palette outside a theme', (
      tester,
    ) async {
      // ReveilleColors.of must never return null and never throw — widgets
      // read tokens unconditionally.
      late BuildContext bare;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              bare = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(ReveilleColors.of(bare).sodium, ReveilleColors.sodiumValue);
    });
  });

  group('type scale', () {
    test('every named style in the spec table exists', () {
      const specNames = <String>[
        'clockHero',
        'counterHero',
        'display',
        'displaySm',
        'body',
        'bodySm',
        'label',
      ];

      expect(ReveilleType.all.keys, containsAll(specNames));
      expect(ReveilleType.all, hasLength(specNames.length));
    });

    test('sizes and line heights match the spec table exactly', () {
      // name -> (size, height)
      const table = <String, (double, double)>{
        'clockHero': (104, 0.9),
        'counterHero': (128, 0.9),
        'display': (40, 1.05),
        'displaySm': (28, 1.15),
        'body': (16, 1.5),
        'bodySm': (14, 1.45),
        'label': (12, 1.2),
      };

      table.forEach((name, expected) {
        final style = ReveilleType.all[name]!;
        expect(style.fontSize, expected.$1, reason: '$name font size');
        expect(style.height, expected.$2, reason: '$name line height');
      });
    });

    test('display styles are the expanded Archivo face, never below 24sp', () {
      for (final name in ['clockHero', 'counterHero', 'display', 'displaySm']) {
        final style = ReveilleType.all[name]!;

        expect(style.fontFamily, FontFamilies.display, reason: name);
        expect(
          style.fontSize,
          greaterThanOrEqualTo(24),
          reason: '$name — the display face is never used below 24sp',
        );
        expect(
          style.fontVariations,
          contains(const FontVariation('wdth', 125)),
          reason: '$name must be expanded, not condensed — the whole point',
        );
        expect(
          style.fontVariations,
          contains(const FontVariation('wght', 800)),
          reason: name,
        );
        expect(
          style.letterSpacing,
          closeTo(style.fontSize! * -0.02, 1e-9),
          reason: '$name needs -0.02em tracking at scale',
        );
      }
    });

    test('body styles use IBM Plex Sans at weight 400 and 600', () {
      expect(ReveilleType.body.fontFamily, FontFamilies.body);
      expect(ReveilleType.body.fontWeight, FontWeight.w400);
      expect(ReveilleType.bodySm.fontFamily, FontFamilies.body);
      expect(ReveilleType.bodyStrong.fontWeight, FontWeight.w600);
    });

    test('the utility label is mono, weight 500, tracked +0.12em', () {
      expect(ReveilleType.label.fontFamily, FontFamilies.utility);
      expect(ReveilleType.label.fontWeight, FontWeight.w500);
      expect(ReveilleType.label.letterSpacing, closeTo(12 * 0.12, 1e-9));
    });

    testWidgets('the Material TextTheme inherits the Reveille faces', (
      tester,
    ) async {
      final context = await _contextInTheme(tester);
      final text = Theme.of(context).textTheme;

      expect(text.bodyMedium!.fontFamily, FontFamilies.body);
      expect(text.displayLarge!.fontFamily, FontFamilies.display);
      expect(text.labelMedium!.fontFamily, FontFamilies.utility);
      expect(text.bodyMedium!.color, ReveilleColors.chalkValue);
    });
  });

  group('spacing, radius and motion tokens', () {
    test('the 4pt scale is exactly the spec sequence', () {
      expect(
        [
          Space.s1,
          Space.s2,
          Space.s3,
          Space.s4,
          Space.s5,
          Space.s6,
          Space.s7,
          Space.s8,
        ],
        [4.0, 8.0, 12.0, 16.0, 24.0, 32.0, 48.0, 64.0],
      );
    });

    test('radii match the spec', () {
      expect(Radii.sm, 8);
      expect(Radii.md, 14);
      expect(Radii.lg, 22);
      expect(Radii.pill, 999);
    });

    test('minimum tap target is 48dp', () {
      expect(Sizes.minTarget, 48);
    });

    test('motion durations and curves match the spec', () {
      expect(Motion.quick, const Duration(milliseconds: 140));
      expect(Motion.standard, const Duration(milliseconds: 260));
      expect(Motion.slow, const Duration(milliseconds: 420));
      expect(Motion.tallyStroke, const Duration(milliseconds: 180));
      expect(Motion.easeOut, Curves.easeOutCubic);
      expect(Motion.easeOutLong, Curves.easeOutQuint);
    });

    testWidgets('Motion.respecting collapses to zero when animations are off', (
      tester,
    ) async {
      late BuildContext reduced;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(Motion.respecting(reduced, Motion.standard), Duration.zero);
    });

    testWidgets('Motion.respecting passes the duration through otherwise', (
      tester,
    ) async {
      late BuildContext normal;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(),
          child: Builder(
            builder: (context) {
              normal = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(Motion.respecting(normal, Motion.standard), Motion.standard);
    });
  });
}
