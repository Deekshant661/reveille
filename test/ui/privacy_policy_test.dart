import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/screens/settings/privacy_policy_screen.dart';
import 'package:reveille/ui/screens/settings/settings_screen.dart';

import '../support/app_harness.dart';
import '../support/pump.dart';

/// P4-2's verification: **reachable from Settings in a widget test.**
///
/// The reachability half matters more than it sounds. The app has no internet
/// permission, so the usual "link to our privacy policy" affordance would open
/// nothing — this screen is the only place a user can read it, and a button
/// wired to nothing would be invisible in review and obvious in the store.
void main() {
  group('reaching it from Settings', () {
    testWidgets('the Settings button opens the policy', (tester) async {
      var opened = 0;

      await pumpInApp(
        tester,
        SettingsScreen(
          settings: const AppSettings(),
          onChanged: (_) {},
          onOpenPrivacyPolicy: () => opened++,
        ),
        surfaceSize: const Size(500, 2000),
      );

      await tester.tap(find.text(SettingsStrings.privacyPolicy));
      await tester.pump();

      expect(opened, 1);
    });

    testWidgets('the whole path works through the real router', (tester) async {
      // The widget-level test above proves the callback fires. This proves the
      // callback is actually wired to a route that exists — the failure mode
      // being a button that fires into nothing.
      await pumpRouted(
        tester,
        initialLocation: Routes.settings,
        surfaceSize: const Size(500, 2000),
      );

      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.text(SettingsStrings.privacyPolicy));
      await tester.pumpAndSettle();

      expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    });

    test('the route sits under settings, so back lands somewhere sensible', () {
      expect(Routes.privacyPolicy, startsWith(Routes.settings));
    });
  });

  group('the screen', () {
    testWidgets('renders every section of the policy', (tester) async {
      // A policy with a section quietly missing is the kind of thing nobody
      // notices until it is the one section that mattered.
      await pumpInApp(
        tester,
        const PrivacyPolicyScreen(),
        surfaceSize: const Size(500, 3000),
      );

      for (final (heading, _) in PrivacyStrings.sections) {
        expect(
          find.text(heading.toUpperCase()),
          findsOneWidget,
          reason: 'missing section "$heading"',
        );
      }
    });

    testWidgets('scrolls, because the policy is longer than a screen', (
      tester,
    ) async {
      await pumpInApp(tester, const PrivacyPolicyScreen());

      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsWidgets);
    });

    testWidgets('survives 200% text scale', (tester) async {
      await pumpInApp(tester, const PrivacyPolicyScreen(), textScale: 2.0);

      expect(tester.takeException(), isNull);
    });

    testWidgets('the back control is labelled for a screen reader', (
      tester,
    ) async {
      await pumpInApp(tester, PrivacyPolicyScreen(onBack: () {}));

      expect(find.byTooltip(PrivacyStrings.back), findsOneWidget);
    });
  });

  group('the policy is truthful about this app', () {
    test('it claims no network, and the manifest agrees', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(PrivacyStrings.noNetworkBody, contains('internet permission'));
      expect(
        manifest,
        contains('tools:node="remove"'),
        reason: 'the policy tells users the permission is absent',
      );
    });

    test('it claims nothing is written from the camera', () {
      // The claim the corpus recorder's whitelist enforces.
      expect(PrivacyStrings.cameraBody, contains('Nothing is written'));
    });

    test('it does not promise anything the app cannot keep', () {
      // No contact address, no data-request process, no retention period — the
      // app has no server, so every one of those would be a fiction.
      final all = PrivacyStrings.sections
          .map((s) => '${s.$1} ${s.$2}')
          .join(' ')
          .toLowerCase();

      for (final overreach in <String>[
        'contact us at',
        'email us',
        'we will respond',
        'data protection officer',
        'submit a request',
      ]) {
        expect(all, isNot(contains(overreach)), reason: overreach);
      }
    });
  });

  group('the exported document', () {
    test('matches what the app shows', () {
      // Two copies of a policy drift, usually because the store one gets
      // edited under submission pressure. `docs/PRIVACY_POLICY.md` is
      // generated from `PrivacyStrings`; this fails if it was hand-edited or
      // if the copy changed without re-running the generator.
      final doc = File('docs/PRIVACY_POLICY.md').readAsStringSync();

      expect(doc, contains(PrivacyStrings.summary));
      for (final (heading, body) in PrivacyStrings.sections) {
        expect(doc, contains('## $heading'), reason: heading);
        expect(doc, contains(body), reason: 'body of "$heading"');
      }
    });

    test('it says where it came from, so nobody hand-edits it', () {
      final doc = File('docs/PRIVACY_POLICY.md').readAsStringSync();

      expect(doc, contains('tool/generate_privacy_policy.dart'));
    });
  });
}
