import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/ios_version.dart';
import 'package:reveille/ui/screens/onboarding/ios_gate_screen.dart';
import 'package:reveille/ui/widgets/buttons.dart';

import '../support/pump.dart';

/// P3-4: below iOS 26, an honest screen instead of a degraded alarm.
///
/// The build plan is specific that we do **not** ship a notification-based
/// alarm on older iOS, because a notification the user swipes away is exactly
/// the failure the product exists to fix. So the gate has to actually gate, and
/// it has to explain rather than apologise.
void main() {
  tearDown(() => IosVersion.overrideForTesting = null);

  group('the version check', () {
    test('iOS 26 and above is supported', () {
      for (final version in <String>[
        'Version 26.0 (Build 23A340)',
        'Version 26.1 (Build 23B74)',
        'Version 27.0 (Build 24A100)',
        'Version 31.2 (Build 29C1)',
      ]) {
        IosVersion.overrideForTesting = version;
        expect(IosVersion.isUnsupported, isFalse, reason: version);
      }
    });

    test('below 26 is not', () {
      for (final version in <String>[
        'Version 25.4 (Build 22F76)',
        'Version 18.2 (Build 22C152)',
        'Version 9.3.5 (Build 13G36)',
      ]) {
        IosVersion.overrideForTesting = version;
        expect(IosVersion.isUnsupported, isTrue, reason: version);
      }
    });

    test('26.0 exactly is supported, not off by one', () {
      // AlarmKit arrived in 26.0. An off-by-one here locks out every user on
      // the first version that actually works.
      IosVersion.overrideForTesting = 'Version 26.0 (Build 23A340)';

      expect(IosVersion.isUnsupported, isFalse);
    });

    test('a version string of an unexpected shape is treated as supported', () {
      // The safer of the two errors. A wrongly-gated user cannot use the app at
      // all; a wrongly-admitted one gets a catchable PlatformException from
      // AlarmKit and can be told then.
      for (final version in <String>['', 'iOS', 'unknown']) {
        IosVersion.overrideForTesting = version;
        expect(IosVersion.isUnsupported, isFalse, reason: '"$version"');
      }
    });

    test('the minimum is 26, and stated once', () {
      expect(IosVersion.minimumMajor, 26);
    });
  });

  group('the gate screen', () {
    testWidgets('names the version and explains why', (tester) async {
      await pumpInApp(tester, const IosGateScreen());

      expect(find.text(IosGateStrings.title.toUpperCase()), findsOneWidget);
      expect(find.text(IosGateStrings.body), findsOneWidget);
    });

    testWidgets('says what the alternative would have been', (tester) async {
      // The reason this reads as honest rather than as an excuse: it names the
      // degraded thing we are refusing to ship.
      await pumpInApp(tester, const IosGateScreen());

      expect(IosGateStrings.body, contains('notification'));
      expect(IosGateStrings.body, contains('swipe away'));
    });

    testWidgets('offers no way through', (tester) async {
      // No "continue anyway", no email capture, no store link. Each would be
      // either a route to the degraded alarm or a consolation prize for
      // somebody who came here to wake up.
      await pumpInApp(tester, const IosGateScreen());

      expect(find.byType(SodiumButton), findsNothing);
      expect(find.byType(GhostButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
    });

    testWidgets('no copy is hardcoded past the strings file', (tester) async {
      await pumpInApp(tester, const IosGateScreen());

      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .whereType<String>();

      for (final text in texts) {
        expect(<String>[
          IosGateStrings.title,
          IosGateStrings.title.toUpperCase(),
          IosGateStrings.body,
        ], contains(text));
      }
    });

    testWidgets('survives 200% text scale on a small screen', (tester) async {
      // The users who see this screen are on old hardware by definition.
      await pumpInApp(
        tester,
        const IosGateScreen(),
        surfaceSize: const Size(320, 568),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
