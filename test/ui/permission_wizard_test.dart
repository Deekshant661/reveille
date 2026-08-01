import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/ui/widgets/buttons.dart';
import 'package:reveille/platform/permissions_channel.dart';
import 'package:reveille/ui/screens/onboarding/permission_step.dart';
import 'package:reveille/ui/screens/onboarding/permission_wizard.dart';

import '../support/pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelSpec = MethodChannel(PermissionsChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The wizard is a long scroll on some steps; the default 800x600 leaves the
  /// buttons unrendered and taps then find nothing.
  const tall = Size(800, 2000);

  late List<MethodCall> calls;
  late bool grantRequests;

  setUp(() {
    calls = <MethodCall>[];
    grantRequests = true;

    messenger.setMockMethodCallHandler(channelSpec, (call) async {
      calls.add(call);
      return switch (call.method) {
        'status' => <String, Object?>{
          'camera': false,
          'notifications': false,
          'exactAlarm': false,
          'fullScreenIntent': false,
          'batteryExempt': false,
          'manufacturer': 'Xiaomi',
          'oemProfile': 'xiaomi',
        },
        'request' => <String, Object?>{'granted': grantRequests},
        'openSettings' => <String, Object?>{'opened': true},
        _ => null,
      };
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channelSpec, null));

  Future<void> pumpStep(
    WidgetTester tester,
    PermissionKind kind, {
    OemProfile oem = OemProfile.generic,
    bool granted = false,
    VoidCallback? onSkip,
  }) => pumpInApp(
    tester,
    PermissionStepScreen(
      kind: kind,
      stepNumber: PermissionWizard.steps.indexOf(kind) + 1,
      totalSteps: PermissionWizard.steps.length,
      oemProfile: oem,
      granted: granted,
      onAllow: () {},
      onSkip: onSkip ?? (kind.isRequired ? null : () {}),
    ),
    surfaceSize: tall,
  );

  group('one screen per permission', () {
    testWidgets('there are exactly six steps, in the documented order', (
      tester,
    ) async {
      expect(PermissionWizard.steps, <PermissionKind>[
        PermissionKind.camera,
        PermissionKind.notifications,
        PermissionKind.exactAlarm,
        PermissionKind.fullScreenIntent,
        PermissionKind.batteryExemption,
        PermissionKind.oemAutostart,
      ]);
    });

    for (final kind in PermissionWizard.steps) {
      testWidgets('${kind.name} renders its title, purpose and consequence', (
        tester,
      ) async {
        await pumpStep(tester, kind);

        final copy = OnboardingStrings.permissionCopy[kind.name]!;
        expect(find.text(copy.title), findsOneWidget, reason: kind.name);

        // Every screen says what it is for and what declining costs. A
        // permission screen with no stated reason is the thing this wizard
        // exists to avoid.
        expect(find.byType(PermissionStepScreen), findsOneWidget);
        expect(
          find.textContaining('Without this'),
          kind == PermissionKind.camera ? findsNothing : findsOneWidget,
          reason: kind.name,
        );
      });

      testWidgets('${kind.name} shows its step number out of six', (
        tester,
      ) async {
        await pumpStep(tester, kind);

        final n = PermissionWizard.steps.indexOf(kind) + 1;
        expect(find.text('STEP $n OF 6'), findsOneWidget);
      });
    }
  });

  group('the camera screen', () {
    testWidgets('carries the privacy promise', (tester) async {
      // The one permission a user is right to be suspicious of, and the moment
      // they decide is the only moment the promise is worth anything.
      await pumpStep(tester, PermissionKind.camera);

      expect(find.text(OnboardingStrings.cameraPrivacy), findsOneWidget);
      expect(find.textContaining('no internet permission'), findsOneWidget);
    });

    testWidgets('cannot be skipped', (tester) async {
      // Skipping it produces an alarm that cannot be silenced.
      await pumpStep(tester, PermissionKind.camera);

      expect(find.text(OnboardingStrings.skip), findsNothing);
      expect(PermissionKind.camera.isRequired, isTrue);
    });

    testWidgets('says plainly that it is required', (tester) async {
      await pumpStep(tester, PermissionKind.camera);

      expect(find.textContaining('required'), findsWidgets);
    });
  });

  group('the optional screens can be skipped', () {
    for (final kind in PermissionWizard.steps.where((k) => !k.isRequired)) {
      testWidgets('${kind.name} offers a skip', (tester) async {
        await pumpStep(tester, kind);

        expect(find.text(OnboardingStrings.skip), findsOneWidget);
      });
    }
  });

  group('OEM autostart copy', () {
    for (final profile in OemProfile.values.where(
      (p) => p != OemProfile.generic,
    )) {
      testWidgets('${profile.name} gets bespoke instructions', (tester) async {
        await pumpStep(tester, PermissionKind.oemAutostart, oem: profile);

        final expected = OnboardingStrings.oemCopy(profile.name);
        expect(find.text(expected), findsOneWidget);
        expect(
          expected,
          isNot(OnboardingStrings.oemGeneric),
          reason: '${profile.name} must not fall back to generic copy',
        );
      });
    }

    testWidgets('an unknown manufacturer gets the generic path', (
      tester,
    ) async {
      await pumpStep(tester, PermissionKind.oemAutostart);

      expect(find.text(OnboardingStrings.oemGeneric), findsOneWidget);
    });

    testWidgets('every non-generic profile names its actual setting', (
      tester,
    ) async {
      // "Enable autostart" is useless advice when the menu calls it something
      // else, which is the whole reason for per-vendor copy.
      const namedSetting = <OemProfile, String>{
        OemProfile.xiaomi: 'Autostart',
        OemProfile.samsung: 'Sleeping apps',
        OemProfile.huawei: 'App launch',
        OemProfile.oppo: 'auto launch',
        OemProfile.vivo: 'background',
        OemProfile.oneplus: 'optimis',
        OemProfile.realme: 'auto launch',
      };

      namedSetting.forEach((profile, needle) {
        expect(
          OnboardingStrings.oemCopy(profile.name),
          contains(needle),
          reason: profile.name,
        );
      });
    });
  });

  group('OemProfile mapping', () {
    test('maps every wire name the contract defines', () {
      for (final p in OemProfile.values) {
        expect(OemProfile.fromWire(p.name), p);
      }
    });

    test('an unrecognised vendor falls back to generic, not a crash', () {
      expect(OemProfile.fromWire('fairphone'), OemProfile.generic);
      expect(OemProfile.fromWire(null), OemProfile.generic);
    });

    test('only generic skips the bespoke step', () {
      expect(OemProfile.xiaomi.needsAutostartStep, isTrue);
      expect(OemProfile.generic.needsAutostartStep, isFalse);
    });
  });

  group('granted state', () {
    testWidgets('an already-granted permission says so and offers Continue', (
      tester,
    ) async {
      await pumpStep(tester, PermissionKind.notifications, granted: true);

      expect(find.text('GRANTED'), findsOneWidget);
      expect(find.text(OnboardingStrings.next), findsOneWidget);
    });

    testWidgets('an ungranted permission shows its action label', (
      tester,
    ) async {
      await pumpStep(tester, PermissionKind.notifications);

      expect(find.text(OnboardingStrings.notificationsAllow), findsOneWidget);
    });
  });

  group('the wizard sequence', () {
    testWidgets('starts on camera and advances through all six', (
      tester,
    ) async {
      var finished = 0;

      await pumpInApp(
        tester,
        PermissionWizard(
          onFinished: () => finished++,
          initialStatus: const PermissionStatus(oemProfile: OemProfile.xiaomi),
        ),
        surfaceSize: tall,
      );

      expect(find.text('STEP 1 OF 6'), findsOneWidget);
      expect(find.text(OnboardingStrings.cameraTitle), findsOneWidget);

      for (var step = 1; step <= 6; step++) {
        expect(find.text('STEP $step OF 6'), findsOneWidget, reason: '$step');
        await tester.tap(find.byType(SodiumButton).first);
        await tester.pumpAndSettle();
      }

      expect(finished, 1);
    });

    testWidgets('skipping an optional step advances without requesting it', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        PermissionWizard(
          onFinished: () {},
          initialStatus: const PermissionStatus(camera: true),
        ),
        surfaceSize: tall,
      );

      // Move off camera, which has no skip.
      await tester.tap(find.text(OnboardingStrings.next));
      await tester.pumpAndSettle();

      expect(find.text('STEP 2 OF 6'), findsOneWidget);

      await tester.tap(find.text(OnboardingStrings.skip));
      await tester.pumpAndSettle();

      expect(find.text('STEP 3 OF 6'), findsOneWidget);
      expect(
        calls.where((c) => c.method == 'request'),
        isEmpty,
        reason: 'skipping must not silently request the permission anyway',
      );
    });

    testWidgets('the settings-only steps open settings rather than request', (
      tester,
    ) async {
      // There is no in-app grant for a battery exemption or an OEM autostart
      // toggle, so requesting one would be a no-op that looks like success.
      await pumpInApp(
        tester,
        PermissionWizard(
          onFinished: () {},
          initialStatus: const PermissionStatus(),
        ),
        surfaceSize: tall,
      );

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byType(SodiumButton).first);
        await tester.pumpAndSettle();
      }

      expect(find.text('STEP 5 OF 6'), findsOneWidget);
      await tester.tap(find.byType(SodiumButton).first);
      await tester.pumpAndSettle();

      final opened = calls.where((c) => c.method == 'openSettings');
      expect(opened, hasLength(1));
      expect((opened.single.arguments as Map)['target'], 'battery');
    });

    testWidgets('a denied permission still advances rather than trapping', (
      tester,
    ) async {
      // A wizard that will not move on from a denied permission is a wizard
      // the user cannot escape.
      grantRequests = false;

      await pumpInApp(
        tester,
        PermissionWizard(
          onFinished: () {},
          initialStatus: const PermissionStatus(),
        ),
        surfaceSize: tall,
      );

      await tester.tap(find.byType(SodiumButton).first);
      await tester.pumpAndSettle();

      expect(find.text('STEP 2 OF 6'), findsOneWidget);
    });
  });

  group('settings targets match the native contract', () {
    test('each kind maps to a documented target string', () {
      expect(PermissionKind.camera.settingsTarget, 'app_settings');
      expect(PermissionKind.notifications.settingsTarget, 'app_settings');
      expect(PermissionKind.exactAlarm.settingsTarget, 'exact_alarm');
      expect(PermissionKind.fullScreenIntent.settingsTarget, 'fsi');
      expect(PermissionKind.batteryExemption.settingsTarget, 'battery');
      expect(PermissionKind.oemAutostart.settingsTarget, 'oem_autostart');
    });
  });
}
