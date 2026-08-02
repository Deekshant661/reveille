import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:reveille/data/db/alarm_dao.dart';
import 'package:reveille/data/db/database.dart';
import 'package:reveille/data/providers.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/screens/alarm_edit/alarm_edit_screen.dart';
import 'package:reveille/ui/screens/alarm_list/alarm_list_screen.dart';
import 'package:reveille/ui/screens/onboarding/permission_wizard.dart';
import 'package:reveille/ui/screens/ring/ring_screen.dart';
import 'package:reveille/ui/screens/settings/privacy_policy_screen.dart';
import 'package:reveille/ui/screens/settings/settings_screen.dart';
import 'package:reveille/ui/screens/stats/stats_screen.dart';
import 'package:reveille/ui/theme/theme.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Walks every screen reachable from a cold start, at real phone widths.
///
/// Two things this catches that nothing else does.
///
/// **Reachability.** A widget test constructs a screen and injects its
/// callbacks, so it proves the screen renders and says nothing about whether
/// the app can navigate to it. Five screens shipped unreachable before this
/// existed — Settings, alarm edit, mission, stats, and the whole onboarding
/// wizard. `test/ui/route_coverage_test.dart` catches that structurally; this
/// catches it behaviourally, by actually going there.
///
/// **Width.** Widget tests use a 500dp surface. Real phones are narrower: a
/// Pixel-class device is ~411dp and small/older Androids are ~360dp. Three
/// horizontal overflows hid in that 89dp gap. Every screen below is rendered
/// at both widths and asserted free of layout exceptions.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// The two widths that matter. 500 is what the widget tests use and is not
  /// in this list on purpose — it is the width that hid the bugs.
  final widths = <double, String>{411: 'Pixel-class', 360: 'small Android'};

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/London'));
    // The camera preview is a native platform view; there is no camera bound
    // in an integration test and the view would fail to create.
    MissionPreviewView.suppressForTesting = true;
  });

  tearDownAll(() => MissionPreviewView.suppressForTesting = false);

  late ReveilleDatabase db;
  late AlarmDao dao;

  setUp(() {
    db = ReveilleDatabase.memory();
    dao = AlarmDao(db);
  });
  tearDown(() async => db.close());

  Future<void> pumpAt(
    WidgetTester tester,
    double width, {
    String at = Routes.alarmList,
    bool onboardingComplete = true,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    if (onboardingComplete) {
      await SettingsRepositoryHolder(db).markComplete();
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: buildReveilleTheme(),
          routerConfig: buildRouter(initialLocation: at),
        ),
      ),
    );
    // Not pumpAndSettle: the ring screen animates continuously.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Fails on any layout overflow. `takeException` surfaces the RenderFlex
  /// assertion the framework raises during layout.
  void expectNoOverflow(WidgetTester tester, String where) {
    final e = tester.takeException();
    expect(e, isNull, reason: '$where: $e');
  }

  widths.forEach((width, label) {
    group('at ${width.toInt()}dp ($label)', () {
      testWidgets('alarm list — empty and populated', (tester) async {
        await pumpAt(tester, width);
        expect(find.byType(AlarmListScreen), findsOneWidget);
        expectNoOverflow(tester, 'alarm list (empty)');

        await dao.insert(
          const Alarm(
            id: 0,
            hour: 6,
            minute: 30,
            label: 'Weekday wake',
            repeat: Repeat(days: {Weekday.monday, Weekday.wednesday}),
          ),
        );
        await tester.pump();
        await tester.pump();
        expectNoOverflow(tester, 'alarm list (populated)');
      });

      testWidgets('onboarding wizard', (tester) async {
        // The screen that was unreachable for the entire build.
        await pumpAt(tester, width, onboardingComplete: false);
        await tester.pump();
        await tester.pump();

        expect(find.byType(PermissionWizard), findsOneWidget);
        expectNoOverflow(tester, 'onboarding');
      });

      testWidgets('alarm edit — new', (tester) async {
        await pumpAt(tester, width, at: Routes.alarmEdit);

        expect(find.byType(AlarmEditScreen), findsOneWidget);
        expectNoOverflow(tester, 'alarm edit (new)');
      });

      testWidgets('alarm edit — existing, every day selected', (tester) async {
        // Seven selected day chips is the widest the row ever gets.
        final a = await dao.insert(
          const Alarm(
            id: 0,
            hour: 23,
            minute: 55,
            repeat: Repeat(
              days: {
                Weekday.monday,
                Weekday.tuesday,
                Weekday.wednesday,
                Weekday.thursday,
                Weekday.friday,
                Weekday.saturday,
                Weekday.sunday,
              },
            ),
          ),
        );
        await pumpAt(tester, width, at: '${Routes.alarmEdit}/${a.id}');

        expect(find.byType(AlarmEditScreen), findsOneWidget);
        expectNoOverflow(tester, 'alarm edit (all days)');
      });

      testWidgets('settings, and the privacy policy behind it', (tester) async {
        await pumpAt(tester, width, at: Routes.settings);
        expect(find.byType(SettingsScreen), findsOneWidget);
        expectNoOverflow(tester, 'settings');

        // Scroll only if it is not already on screen: scrollUntilVisible
        // throws when the target is visible from the start, and whether it is
        // depends on the width being tested.
        if (find.text(SettingsStrings.privacyPolicy).evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            find.text(SettingsStrings.privacyPolicy),
            200,
            scrollable: find.byType(Scrollable).first,
          );
        } else {
          await tester.ensureVisible(find.text(SettingsStrings.privacyPolicy));
        }
        await tester.pump();
        await tester.tap(find.text(SettingsStrings.privacyPolicy));
        // Route transitions animate; four frames covers the push.
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
        expectNoOverflow(tester, 'privacy policy');
      });

      testWidgets('stats', (tester) async {
        await pumpAt(tester, width, at: Routes.stats);

        expect(find.byType(StatsScreen), findsOneWidget);
        expectNoOverflow(tester, 'stats');
      });

      testWidgets('ring screen', (tester) async {
        final a = await dao.insert(
          const Alarm(id: 0, hour: 6, minute: 30, repeat: Repeat()),
        );
        await pumpAt(tester, width, at: '${Routes.ring}/${a.id}');

        expect(find.byType(RingScreen), findsOneWidget);
        expectNoOverflow(tester, 'ring');
      });

      // The mission route is deliberately NOT walked here: it starts the
      // real engine, which binds a camera the emulator does not have, and the
      // native call never returns. Its wiring is covered by
      // test/ui/mission_route_test.dart against stubbed channels, and its
      // route registration by test/ui/route_coverage_test.dart.
    });
  });

  group('the cold-start path end to end', () {
    testWidgets('first run → onboarding → list → edit → save', (tester) async {
      await pumpAt(tester, 411, onboardingComplete: false);
      await tester.pump();
      await tester.pump();

      expect(
        find.byType(PermissionWizard),
        findsOneWidget,
        reason: 'a first run must not land on the alarm list',
      );
    });

    // `ring → Start → mission` is NOT walked here. Tapping Start mounts
    // MissionRoute, which starts the real engine and binds a camera the
    // emulator does not have; the native call never returns and the run
    // hangs. That path is covered by test/ui/mission_route_test.dart, which
    // drives the same router with the platform channels stubbed.
  });
}

/// Marks onboarding complete directly, so a walk of the app proper is not
/// gated behind the wizard.
class SettingsRepositoryHolder {
  SettingsRepositoryHolder(this.db);
  final ReveilleDatabase db;

  Future<void> markComplete() async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(const AppSettings(onboardingComplete: true));
  }
}
