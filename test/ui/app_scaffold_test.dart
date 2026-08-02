import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/app.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/screens/alarm_list/alarm_list_screen.dart';
import 'package:reveille/ui/screens/onboarding/permission_wizard.dart';
import 'package:reveille/ui/screens/ring/ring_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../support/app_harness.dart';

/// P0-1 asks for `flutter run` to show a blank themed screen with no counter.
/// There is no emulator or Xcode on this machine, so these assertions stand in
/// for the manual run — and they check more than a human glancing at a screen
/// would, including that the native ring route resolves.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  late AppHarness harness;

  setUp(() => harness = AppHarness());
  tearDown(() => harness.dispose());

  Future<void> pumpApp(WidgetTester tester, {String? at}) async {
    await tester.pumpWidget(
      harness.wrap(
        at == null ? ReveilleApp() : ReveilleApp(initialLocation: at),
      ),
    );
    // Three pumps, not pumpAndSettle: the first-run gate redirects from a
    // post-frame callback, so navigation needs a second frame to land — and
    // the ring screen animates continuously, so settling never terminates
    // there.
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  testWidgets('boots to the alarm list once onboarding is done', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(AlarmListScreen), findsOneWidget);
  });

  testWidgets('a first run goes to onboarding, not the alarm list', (
    tester,
  ) async {
    // `onboardingComplete` was persisted from P1-2 and never read, so the
    // wizard — built and widget-tested — was unreachable and a first run
    // landed on the list with no permissions granted.
    harness.dispose();
    harness = AppHarness(const <Alarm>[], false);

    await pumpApp(tester);

    expect(find.byType(PermissionWizard), findsOneWidget);
    expect(find.byType(AlarmListScreen), findsNothing);
  });

  testWidgets('no counter demo survives anywhere in the tree', (tester) async {
    await pumpApp(tester);

    expect(find.textContaining('counter'), findsNothing);
    expect(find.textContaining('Flutter Demo'), findsNothing);
  });

  testWidgets('theme is dark only and carries the Reveille tokens', (
    tester,
  ) async {
    await pumpApp(tester);

    final context = tester.element(find.byType(AlarmListScreen));
    final theme = Theme.of(context);

    expect(theme.brightness, Brightness.dark);
    expect(theme.extension<ReveilleColors>(), isNotNull);
    expect(ReveilleColors.of(context).sodium, ReveilleColors.sodiumValue);
  });

  group('the native ring route', () {
    testWidgets('resolves the path RingActivity actually boots onto', (
      tester,
    ) async {
      // RingActivity.getInitialRoute() builds this string in Kotlin. If the
      // two ever disagree a firing alarm lands on a 404 at 6am, which is the
      // single worst place for a routing bug.
      final saved = await harness.repository.add(
        const Alarm(id: 0, hour: 6, minute: 30),
      );

      await pumpApp(tester, at: Routes.ringFor(saved.id));

      expect(find.byType(RingScreen), findsOneWidget);
      expect(find.text('06:30'), findsOneWidget);
    });

    testWidgets('an unknown alarm id still renders a screen with a way out', (
      tester,
    ) async {
      // A stale registration, or an alarm deleted from another process. The
      // audio is playing regardless, so a blank screen would trap the user.
      await pumpApp(tester, at: Routes.ringFor(4242));

      expect(find.byType(RingScreen), findsOneWidget);
      expect(find.textContaining('Hold 10s to skip'), findsOneWidget);
    });

    testWidgets('the ring screen offers no snooze', (tester) async {
      final saved = await harness.repository.add(
        const Alarm(id: 0, hour: 6, minute: 30),
      );

      await pumpApp(tester, at: Routes.ringFor(saved.id));

      expect(find.textContaining('nooze'), findsNothing);
    });

    testWidgets('the only forward action is to start the exercise', (
      tester,
    ) async {
      final saved = await harness.repository.add(
        const Alarm(id: 0, hour: 6, minute: 30),
      );

      await pumpApp(tester, at: Routes.ringFor(saved.id));

      expect(find.text('Start squats'), findsOneWidget);
    });
  });
}
