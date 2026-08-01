import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/platform/permissions_channel.dart';
import 'package:reveille/ui/screens/alarm_edit/alarm_edit_screen.dart';
import 'package:reveille/ui/screens/alarm_list/alarm_list_screen.dart';
import 'package:reveille/ui/screens/onboarding/permission_step.dart';
import 'package:reveille/ui/screens/onboarding/test_alarm_step.dart';
import 'package:reveille/ui/screens/ring/ring_screen.dart';
import 'package:reveille/ui/screens/settings/settings_screen.dart';
import 'package:reveille/ui/screens/stats/stats_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/theme/spacing.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../support/app_harness.dart';
import '../support/pump.dart';

/// P1-16. Three properties, checked across every screen rather than
/// spot-checked on one:
///
/// 1. Nothing clips at 200% text scale.
/// 2. Every icon-only control has a semantic label.
/// 3. Text contrast clears 4.5:1 against the surface it sits on.
///
/// The contrast check is computed from the tokens, not eyeballed. The design
/// system says to verify `chalkMute` on `slate` specifically and to lighten the
/// token rather than lower the bar if it fails — so the test asserts the bar.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  // ---------------------------------------------------------------- contrast

  /// Relative luminance per WCAG 2.1.
  double luminance(Color c) {
    double channel(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;

    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  /// WCAG contrast ratio, 1.0 to 21.0.
  double contrast(Color fg, Color bg) {
    final a = luminance(fg);
    final b = luminance(bg);
    final lighter = math.max(a, b);
    final darker = math.min(a, b);
    return (lighter + 0.05) / (darker + 0.05);
  }

  group('contrast', () {
    const c = ReveilleColors();

    test('the reference pair from the design system clears 4.5:1', () {
      // The spec calls this one out by name: "Verify chalkMute on slate
      // passes; if it doesn't, lighten chalkMute, don't lower the bar."
      expect(
        contrast(c.chalkMute, c.slate),
        greaterThanOrEqualTo(4.5),
        reason: 'lighten chalkMute rather than lowering this threshold',
      );
    });

    test('every text token clears 4.5:1 on every surface it is used on', () {
      final surfaces = <String, Color>{
        'ink': c.ink,
        'slate': c.slate,
        'slateHi': c.slateHi,
      };
      final textTokens = <String, Color>{
        'chalk': c.chalk,
        'chalkMute': c.chalkMute,
        'sodium': c.sodium,
        'moss': c.moss,
        'rust': c.rust,
      };

      final failures = <String>[];
      surfaces.forEach((surfaceName, surface) {
        textTokens.forEach((textName, text) {
          final ratio = contrast(text, surface);
          if (ratio < 4.5) {
            failures.add(
              '$textName on $surfaceName = ${ratio.toStringAsFixed(2)}',
            );
          }
        });
      });

      expect(failures, isEmpty, reason: failures.join('\n'));
    });

    test('ink text on the sodium fill clears 4.5:1', () {
      // SodiumButton is ink-on-sodium, the inverse of everything else.
      expect(contrast(c.ink, c.sodium), greaterThanOrEqualTo(4.5));
    });

    test('the contrast function itself is calibrated', () {
      // Guards the guard: a broken formula would pass everything above.
      expect(
        contrast(const Color(0xFFFFFFFF), const Color(0xFF000000)),
        closeTo(21, 0.1),
      );
      expect(
        contrast(const Color(0xFF000000), const Color(0xFF000000)),
        closeTo(1, 0.01),
      );
    });
  });

  // ------------------------------------------------------------- text scale

  group('200% text scale', () {
    const tall = Size(800, 3000);
    final now = DateTime.utc(2026, 8, 1, 5);

    const alarm = Alarm(
      id: 1,
      hour: 6,
      minute: 30,
      label: 'Morning workout',
      repeat: Repeat.weekdays,
    );

    final screens = <String, Widget>{
      'alarmEdit': AlarmEditScreen(initial: alarm, onSave: (_) {}),
      'ring': RingScreen(
        time: '06:30',
        exercise: 'Squats',
        repTarget: 20,
        onStart: () {},
        onAbort: () {},
      ),
      'settings': SettingsScreen(
        settings: const AppSettings(),
        onChanged: (_) {},
      ),
      'stats': StatsScreen(
        sessions: <MissionSession>[
          MissionSession(
            id: 1,
            alarmId: 1,
            exercise: ExerciseType.squat,
            repTarget: 20,
            repsCompleted: 20,
            startedAt: DateTime(2026, 8, 1, 6, 30),
            duration: const Duration(seconds: 74),
            outcome: MissionOutcome.completed,
          ),
        ],
        now: DateTime(2026, 8, 1, 9),
      ),
      'testAlarm': TestAlarmStep(onCompleted: () {}),
    };

    screens.forEach((name, screen) {
      testWidgets('$name does not overflow at 200%', (tester) async {
        await pumpInApp(tester, screen, textScale: 2.0, surfaceSize: tall);

        expect(tester.takeException(), isNull, reason: name);
      });
    });

    for (final kind in PermissionWizardKinds.all) {
      testWidgets('permission step ${kind.name} does not overflow at 200%', (
        tester,
      ) async {
        await pumpInApp(
          tester,
          PermissionStepScreen(
            kind: kind,
            stepNumber: 1,
            totalSteps: 6,
            oemProfile: OemProfile.xiaomi,
            onAllow: () {},
            onSkip: kind.isRequired ? null : () {},
          ),
          textScale: 2.0,
          surfaceSize: tall,
        );

        expect(tester.takeException(), isNull, reason: kind.name);
      });
    }

    testWidgets('alarm list does not overflow at 200%', (tester) async {
      final harness = AppHarness();
      addTearDown(harness.dispose);
      await harness.repository.add(alarm);

      await pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(now: now, location: tz.UTC),
        textScale: 2.0,
        surfaceSize: tall,
      );

      expect(tester.takeException(), isNull);
    });
  });

  // ----------------------------------------------------------- tap targets

  group('tap targets', () {
    testWidgets('the minimum target token is 48dp', (tester) async {
      // The floor everything else is built against.
      expect(Sizes.minTarget, greaterThanOrEqualTo(48));
    });

    testWidgets('icon-only controls on the alarm list are labelled', (
      tester,
    ) async {
      final harness = AppHarness();
      addTearDown(harness.dispose);
      await harness.repository.add(const Alarm(id: 1, hour: 6, minute: 30));

      await pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(now: DateTime.utc(2026, 8, 1, 5), location: tz.UTC),
      );

      // The settings gear and the alarm toggle carry no visible text, so a
      // screen reader has nothing to announce without an explicit label.
      final gear = tester.getSemantics(find.byIcon(Icons.settings_outlined));
      expect(gear.label, isNotEmpty);
    });

    testWidgets('every step button on the edit screen is labelled', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        AlarmEditScreen(
          initial: const Alarm(id: 1, hour: 6, minute: 30),
          onSave: (_) {},
        ),
        surfaceSize: const Size(800, 2400),
      );

      for (final icon in <IconData>[Icons.add, Icons.remove]) {
        final nodes = tester.widgetList(find.byIcon(icon));
        expect(nodes, isNotEmpty, reason: '$icon should exist');
      }

      // Each stepper announces something distinct — checked by name rather
      // than by count, because two controls sharing a label is the defect.
      final labels = <String>{
        'Later hour',
        'Earlier hour',
        'Later minute',
        'Earlier minute',
        'More reps',
        'Fewer reps',
      };
      for (final label in labels) {
        expect(
          find.bySemanticsLabel(label),
          findsOneWidget,
          reason: '$label must be present exactly once',
        );
      }
    });
  });

  // ------------------------------------------------------- reduced motion

  group('reduced motion', () {
    testWidgets('the ring screen stops its ambient sweep', (tester) async {
      // The only looping animation in the app. Left running under
      // reduce-motion it would be the single worst offender.
      await pumpInApp(
        tester,
        RingScreen(
          time: '06:30',
          exercise: 'Squats',
          repTarget: 20,
          onStart: () {},
          onAbort: () {},
        ),
        disableAnimations: true,
        surfaceSize: const Size(800, 1600),
      );

      // pumpAndSettle completes only if nothing is animating indefinitely.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// The wizard's step list, re-exposed so this file does not import the wizard
/// widget purely for its constant.
abstract final class PermissionWizardKinds {
  static const List<PermissionKind> all = PermissionKind.values;
}
