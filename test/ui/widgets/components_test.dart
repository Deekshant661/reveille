import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/theme/spacing.dart';
import 'package:reveille/ui/theme/typography.dart';
import 'package:reveille/ui/widgets/alarm_card.dart';
import 'package:reveille/ui/widgets/buttons.dart';
import 'package:reveille/ui/widgets/clock_text.dart';
import 'package:reveille/ui/widgets/hairline.dart';
import 'package:reveille/ui/widgets/scrim_overlay.dart';
import 'package:reveille/ui/widgets/utility_label.dart';

import '../../support/pump.dart';

void main() {
  group('SodiumButton', () {
    testWidgets('renders its label and fires on tap', (tester) async {
      var taps = 0;
      await pumpInApp(
        tester,
        SodiumButton(label: 'Start squats', onPressed: () => taps++),
      );

      expect(find.text('Start squats'), findsOneWidget);

      await tester.tap(find.byType(SodiumButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('a null callback disables it and swallows taps', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        const SodiumButton(label: 'Start squats', onPressed: null),
      );

      await tester.tap(find.byType(SodiumButton));
      await tester.pumpAndSettle();

      final semantics = tester.getSemantics(find.byType(SodiumButton));
      expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('is at least the primary button height', (tester) async {
      await pumpInApp(
        tester,
        SodiumButton(label: 'Start squats', onPressed: () {}),
      );

      expect(
        tester.getSize(find.byType(SodiumButton)).height,
        greaterThanOrEqualTo(Sizes.primaryButtonHeight),
      );
    });

    testWidgets('is exposed to screen readers as an enabled button', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        SodiumButton(label: 'Start squats', onPressed: () {}),
      );

      final semantics = tester.getSemantics(find.byType(SodiumButton));
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(semantics.flagsCollection.isEnabled, Tristate.isTrue);
      expect(semantics.label, contains('Start squats'));
    });

    testWidgets('honours an overriding semantic label', (tester) async {
      await pumpInApp(
        tester,
        SodiumButton(
          label: '+ Add alarm',
          semanticLabel: 'Add a new alarm',
          onPressed: () {},
        ),
      );

      expect(
        tester.getSemantics(find.byType(SodiumButton)).label,
        contains('Add a new alarm'),
      );
    });
  });

  group('GhostButton', () {
    testWidgets('renders and fires', (tester) async {
      var taps = 0;
      await pumpInApp(
        tester,
        GhostButton(label: 'Why this is required', onPressed: () => taps++),
      );

      await tester.tap(find.byType(GhostButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(find.text('Why this is required'), findsOneWidget);
    });

    testWidgets('meets the 48dp minimum target even with a short label', (
      tester,
    ) async {
      await pumpInApp(tester, GhostButton(label: 'Ok', onPressed: () {}));

      final size = tester.getSize(find.byType(GhostButton));
      expect(size.height, greaterThanOrEqualTo(Sizes.minTarget));
      expect(size.width, greaterThanOrEqualTo(Sizes.minTarget));
    });

    testWidgets('destructive variant renders in rust', (tester) async {
      await pumpInApp(
        tester,
        GhostButton(label: 'Delete alarm', destructive: true, onPressed: () {}),
      );

      final text = tester.widget<Text>(find.text('Delete alarm'));
      expect(text.style!.color, ReveilleColors.rustValue);
    });

    testWidgets('non-destructive variant does not use rust', (tester) async {
      await pumpInApp(tester, GhostButton(label: 'Skip', onPressed: () {}));

      final text = tester.widget<Text>(find.text('Skip'));
      expect(text.style!.color, isNot(ReveilleColors.rustValue));
    });
  });

  group('UtilityLabel', () {
    testWidgets('uppercases its text so callers do not have to', (
      tester,
    ) async {
      await pumpInApp(tester, const UtilityLabel('next alarm'));

      expect(find.text('NEXT ALARM'), findsOneWidget);
    });

    testWidgets('uses the tracked mono label style', (tester) async {
      await pumpInApp(tester, const UtilityLabel('to go'));

      final text = tester.widget<Text>(find.text('TO GO'));
      expect(text.style!.fontFamily, FontFamilies.utility);
      expect(text.style!.letterSpacing, ReveilleType.label.letterSpacing);
      expect(text.style!.color, ReveilleColors.chalkMuteValue);
    });

    testWidgets('accepts an accent colour for active labels', (tester) async {
      await pumpInApp(
        tester,
        const UtilityLabel('time to move', color: ReveilleColors.sodiumValue),
      );

      final text = tester.widget<Text>(find.text('TIME TO MOVE'));
      expect(text.style!.color, ReveilleColors.sodiumValue);
    });
  });

  group('Hairline', () {
    testWidgets('is one pixel of slateHi', (tester) async {
      await pumpInApp(tester, const Hairline());

      final box = tester.widget<ColoredBox>(
        find.descendant(
          of: find.byType(Hairline),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(box.color, ReveilleColors.slateHiValue);
      expect(Hairline.thickness, 1);
    });
  });

  group('Gap', () {
    testWidgets('sizes from the spacing scale', (tester) async {
      await pumpInApp(tester, const Gap.s5());

      expect(tester.getSize(find.byType(Gap)), const Size(Space.s5, Space.s5));
    });
  });

  group('ClockText', () {
    testWidgets('renders the time in the expanded display face', (
      tester,
    ) async {
      await pumpInApp(tester, const ClockText('06:30'));

      final text = tester.widget<Text>(find.text('06:30'));
      expect(text.style!.fontFamily, FontFamilies.display);
      expect(
        text.style!.fontVariations,
        contains(const FontVariation('wdth', 125)),
      );
      expect(text.style!.color, ReveilleColors.chalkValue);
    });

    testWidgets('accepts a smaller style for list rows', (tester) async {
      await pumpInApp(
        tester,
        const ClockText('08:00', style: ReveilleType.displaySm),
      );

      final text = tester.widget<Text>(find.text('08:00'));
      expect(text.style!.fontSize, ReveilleType.displaySm.fontSize);
    });
  });

  group('ScrimOverlay', () {
    testWidgets('paints an ink gradient and hides itself from semantics', (
      tester,
    ) async {
      await pumpInApp(tester, const ScrimOverlay(child: Text('12')));

      final decorated = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(ScrimOverlay),
          matching: find.byType(DecoratedBox),
        ),
      );
      final gradient =
          (decorated.decoration as BoxDecoration).gradient! as LinearGradient;

      expect(gradient.colors, isNotEmpty);
      for (final c in gradient.colors) {
        expect(
          c.withValues(alpha: 1),
          ReveilleColors.inkValue,
          reason: 'the scrim must be ink at varying opacity, nothing else',
        );
      }
      expect(
        find.descendant(
          of: find.byType(ScrimOverlay),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });
  });

  group('AlarmCard', () {
    Widget card({
      bool enabled = true,
      ValueChanged<bool>? onToggle,
      VoidCallback? onTap,
    }) => AlarmCard(
      time: '06:30',
      repeatSummary: 'Mon–Fri',
      missionSummary: '20 squats',
      enabled: enabled,
      onToggle: onToggle ?? (_) {},
      onTap: onTap,
      toggleSemanticLabel: 'Enable alarm',
    );

    testWidgets('shows time, repeat and mission summary', (tester) async {
      await pumpInApp(tester, card());

      expect(find.text('06:30'), findsOneWidget);
      expect(find.text('Mon–Fri'), findsOneWidget);
      expect(find.textContaining('20 squats'), findsOneWidget);
    });

    testWidgets('an enabled alarm shows its time in chalk', (tester) async {
      await pumpInApp(tester, card());

      expect(
        tester.widget<Text>(find.text('06:30')).style!.color,
        ReveilleColors.chalkValue,
      );
    });

    testWidgets('a disabled alarm dims its time to chalkMute', (tester) async {
      // This is how a user scanning the list at 11pm sees that tomorrow's
      // alarm is off, so it is worth asserting rather than eyeballing.
      await pumpInApp(tester, card(enabled: false));

      expect(
        tester.widget<Text>(find.text('06:30')).style!.color,
        ReveilleColors.chalkMuteValue,
      );
    });

    testWidgets('toggling reports the inverted value', (tester) async {
      bool? reported;
      await pumpInApp(tester, card(onToggle: (v) => reported = v));

      await tester.tap(find.byType(AlarmToggle));
      await tester.pumpAndSettle();

      expect(reported, isFalse, reason: 'was enabled, so a tap disables it');
    });

    testWidgets('toggling a disabled alarm enables it', (tester) async {
      bool? reported;
      await pumpInApp(
        tester,
        card(enabled: false, onToggle: (v) => reported = v),
      );

      await tester.tap(find.byType(AlarmToggle));
      await tester.pumpAndSettle();

      expect(reported, isTrue);
    });

    testWidgets('the toggle meets the minimum tap target', (tester) async {
      await pumpInApp(tester, card());

      final size = tester.getSize(find.byType(AlarmToggle));
      expect(size.height, greaterThanOrEqualTo(Sizes.minTarget));
      expect(size.width, greaterThanOrEqualTo(Sizes.minTarget));

      // And it is announced, since the visible control carries no text.
      expect(
        tester.getSemantics(find.byType(AlarmToggle)).label,
        contains('Enable alarm'),
      );
    });

    testWidgets('tapping the body opens the editor', (tester) async {
      var opened = 0;
      await pumpInApp(tester, card(onTap: () => opened++));

      await tester.tap(find.text('06:30'));
      await tester.pumpAndSettle();

      expect(opened, 1);
    });
  });

  group('reduced motion', () {
    testWidgets('animated components settle instantly', (tester) async {
      // With disableAnimations set, Motion.respecting returns Duration.zero,
      // so a single pump must be enough to reach the final state.
      await pumpInApp(
        tester,
        SodiumButton(label: 'Start squats', onPressed: () {}),
        disableAnimations: true,
      );

      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(SodiumButton),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(container.duration, Duration.zero);
    });

    testWidgets('animations run at full duration otherwise', (tester) async {
      await pumpInApp(
        tester,
        SodiumButton(label: 'Start squats', onPressed: () {}),
      );

      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(SodiumButton),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(container.duration, isNot(Duration.zero));
    });
  });
}
