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
import 'package:reveille/router.dart';
import 'package:reveille/ui/theme/theme.dart';
import 'package:reveille/ui/widgets/alarm_card.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The alarm list, driven against the **real Drift database**.
///
/// Every other test of this screen uses `FakeAlarmRepository`, and for good
/// reason: Drift schedules a zero-duration cleanup timer when its last stream
/// subscriber goes away, `testWidgets` runs inside a FakeAsync zone that never
/// advances it, and the test either fails with "a Timer is still pending" or
/// deadlocks awaiting `close()`.
///
/// An integration test has no FakeAsync zone, so those timers drain normally.
/// That makes this the only place the screens meet real SQL — real streams,
/// real transactions, real auto-increment ids — and it closes the gap the fake
/// leaves: a repository that satisfies the interface but disagrees with the
/// database about, say, whether a write is visible to an already-open stream.
///
/// Run with:
///
/// ```sh
/// flutter test integration_test/alarm_flow_test.dart   # needs a device
/// ```
///
/// It is deliberately **not** part of `tool/verify.sh`: it needs a connected
/// device or emulator, and a gate that cannot run on the build machine is a
/// gate people learn to skip.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The same two calls `main()` makes. `initializeTimeZones()` alone is not
  // enough — it loads the database without choosing a local zone, so `tz.local`
  // throws until `setLocalLocation` runs. That was a real launch crash, found
  // by this test: every widget test injects `location: tz.UTC`, so the
  // `tz.local` path the app actually takes had never been exercised.
  //
  // A fixed zone rather than the device's, so the test is deterministic
  // wherever it runs.
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/London'));
  });

  late ReveilleDatabase db;
  late AlarmDao dao;

  setUp(() {
    db = ReveilleDatabase.memory();
    dao = AlarmDao(db);
  });
  tearDown(() async => db.close());

  /// The real app, wired to a real in-memory database.
  ///
  /// In-memory rather than the encrypted on-disk one: SQLCipher and the
  /// platform keystore are P1-3's concern and are covered by
  /// `test/data/database_test.dart`. What is under test here is that the
  /// screens and the DAO agree, and an in-memory Drift database is the same
  /// Drift, the same SQL and the same streams.
  Future<void> pumpApp(WidgetTester tester) async {
    // Mark onboarding done. A real empty database has `onboardingComplete`
    // false, which is correct — and now sends a cold start to the permission
    // wizard instead of the alarm list. This test is about the alarm list, so
    // it starts past the gate.
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container
        .read(settingsRepositoryProvider)
        .save(const AppSettings(onboardingComplete: true));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: buildReveilleTheme(),
          routerConfig: buildRouter(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The first-run gate holds on ink until the settings stream emits, and
    // Drift's stream resolves on a real async tick.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('create, appear, toggle, delete — against real SQL', (
    tester,
  ) async {
    await pumpApp(tester);

    // --- Empty state, from an empty table rather than an empty fake.
    expect(find.text(AlarmListStrings.emptyState), findsOneWidget);

    // --- Create.
    await tester.tap(find.text(AlarmListStrings.addAlarm));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AlarmEditStrings.save));
    await tester.pumpAndSettle();

    // --- It appears, which means the insert committed *and* the open stream
    // re-emitted. The fake cannot prove the second half.
    expect(find.text(AlarmListStrings.emptyState), findsNothing);
    final created = await dao.getAll();
    expect(created, hasLength(1));
    expect(
      created.single.id,
      greaterThan(0),
      reason: 'the row should have taken a real auto-increment id',
    );

    // --- Toggle off. Assert the database, not the switch: a toggle that
    // animates but does not persist looks identical on screen.
    await tester.tap(find.byType(AlarmToggle).first);
    await tester.pumpAndSettle();

    expect((await dao.getAll()).single.enabled, isFalse);

    // --- Toggle back on.
    await tester.tap(find.byType(AlarmToggle).first);
    await tester.pumpAndSettle();

    expect((await dao.getAll()).single.enabled, isTrue);

    // --- Delete, through the two-step the edit screen enforces. Deleting an
    // alarm is destructive and unrecoverable — no undo, no bin — which is why
    // it is two taps rather than one.
    await tester.tap(find.byType(AlarmCard).first);
    await tester.pumpAndSettle();

    // Scroll to it: on a real phone the delete control sits below the fold,
    // which the 500x2000 surfaces the widget tests use never reveals.
    await tester.scrollUntilVisible(
      find.text(AlarmEditStrings.delete),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(AlarmEditStrings.delete));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(AlarmEditStrings.deleteConfirm),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AlarmEditStrings.deleteConfirm));
    await tester.pumpAndSettle();

    // Gone from SQL, and the empty state is back — the delete propagated
    // through the same open stream the insert did.
    expect(await dao.getAll(), isEmpty);
    expect(find.text(AlarmListStrings.emptyState), findsOneWidget);
  });

  testWidgets('a second alarm gets a distinct id and both survive', (
    tester,
  ) async {
    // Auto-increment is the DAO's job, and the fake fakes it. This is the only
    // test where the ids come from SQLite.
    await pumpApp(tester);

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text(AlarmListStrings.addAlarm));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AlarmEditStrings.save));
      await tester.pumpAndSettle();
    }

    final all = await dao.getAll();
    expect(all, hasLength(2));
    expect(all.map((Alarm a) => a.id).toSet(), hasLength(2));
  });

  testWidgets('a write made outside the UI reaches the open screen', (
    tester,
  ) async {
    // The property the fake cannot honestly stand in for: Drift's stream is
    // backed by a table watcher, so a write from anywhere — the reconciler,
    // a mission completing — pushes to a screen that is already open.
    await pumpApp(tester);
    expect(find.text(AlarmListStrings.emptyState), findsOneWidget);

    await dao.insert(const Alarm(id: 0, hour: 6, minute: 30, repeat: Repeat()));
    await tester.pumpAndSettle();

    expect(find.text(AlarmListStrings.emptyState), findsNothing);
  });
}
