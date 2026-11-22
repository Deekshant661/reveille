import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/ui/screens/alarm_list/alarm_list_screen.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/alarm_card.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../support/app_harness.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late AppHarness harness;

  setUp(() => harness = AppHarness());
  tearDown(() => harness.dispose());

  // 2026-08-01 is a Saturday.
  final now = DateTime.utc(2026, 8, 1, 5, 0);

  Future<void> pumpList(WidgetTester tester, {double textScale = 1.0}) =>
      pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(now: now, location: tz.UTC),
        textScale: textScale,
      );

  const daily = Alarm(
    id: 0,
    hour: 6,
    minute: 30,
    repeat: Repeat.everyDay,
    mission: MissionConfig(repTarget: 20),
  );

  group('empty state', () {
    testWidgets('shows the spec copy, not a blank screen', (tester) async {
      await pumpList(tester);

      expect(
        find.text("No alarms yet. Add one and it'll wake you properly."),
        findsOneWidget,
      );
    });

    testWidgets('the hero says there is no alarm rather than showing a time', (
      tester,
    ) async {
      await pumpList(tester);

      expect(find.text('No alarm set'), findsOneWidget);
      expect(find.textContaining('in '), findsNothing);
    });

    testWidgets('the add button is still reachable', (tester) async {
      await pumpList(tester);

      expect(find.text('Add alarm'), findsOneWidget);
    });
  });

  group('a single alarm', () {
    testWidgets('renders time, repeat and mission', (tester) async {
      await harness.repository.add(daily);
      await pumpList(tester);

      // 06:30 appears twice: once in the hero, once in the list row.
      expect(find.text('06:30'), findsNWidgets(2));
      expect(find.text('Every day'), findsOneWidget);
      expect(find.textContaining('20 squats'), findsWidgets);
    });

    testWidgets('the empty-state copy is gone', (tester) async {
      await harness.repository.add(daily);
      await pumpList(tester);

      expect(find.textContaining('No alarms yet'), findsNothing);
    });
  });

  group('the next-alarm hero', () {
    testWidgets('states the gap as a duration, not a clock time', (
      tester,
    ) async {
      // now is 05:00; a daily 06:30 alarm is 1h 30m away.
      await harness.repository.add(daily);
      await pumpList(tester);

      expect(find.textContaining('in 1h 30m'), findsOneWidget);
    });

    testWidgets('the duration includes the mission summary', (tester) async {
      await harness.repository.add(daily);
      await pumpList(tester);

      expect(find.textContaining('in 1h 30m · 20 squats'), findsOneWidget);
    });

    testWidgets('picks the soonest to FIRE, not the earliest in the day', (
      tester,
    ) async {
      // The distinction the hero exists for. A 06:00 alarm that only repeats on
      // Mondays is further away than a 08:00 daily alarm, even though 06:00
      // sorts first in the list.
      await harness.repository.add(
        daily.copyWith(
          hour: 6,
          minute: 0,
          repeat: const Repeat(days: {Weekday.monday}),
        ),
      );
      await harness.repository.add(daily.copyWith(hour: 8, minute: 0));

      await pumpList(tester);

      // 08:00 today is 3h away; the Monday 06:00 is two days out.
      expect(find.textContaining('in 3h 0m'), findsOneWidget);
    });

    testWidgets('ignores disabled alarms when choosing the next', (
      tester,
    ) async {
      final soon = await harness.repository.add(daily.copyWith(hour: 6));
      await harness.repository.add(daily.copyWith(hour: 9));
      await harness.repository.setEnabled(soon.id, enabled: false);

      await pumpList(tester);

      // 09:30 from 05:00. The disabled 06:30 must not win.
      expect(find.textContaining('in 4h 30m'), findsOneWidget);
    });

    testWidgets('shows no alarm when every alarm is disabled', (tester) async {
      final saved = await harness.repository.add(daily);
      await harness.repository.setEnabled(saved.id, enabled: false);

      await pumpList(tester);

      expect(find.text('No alarm set'), findsOneWidget);
    });

    testWidgets('renders the hero time in chalk, not the accent', (
      tester,
    ) async {
      // The accent marks what to act on. At 104sp the clock is the biggest
      // block of colour in the app, and painting it with the accent made the
      // accent mean "large" instead — while throwing a lot of bright pixels
      // at someone glancing at the time in a dark room.
      await harness.repository.add(daily);
      await pumpList(tester);

      final hero = tester.widgetList<Text>(find.text('06:30')).first;
      expect(hero.style!.color, ReveilleColors.chalkValue);
    });
  });

  group('ordering', () {
    testWidgets('rows are ordered by time of day', (tester) async {
      await harness.repository.add(daily.copyWith(hour: 9, minute: 0));
      await harness.repository.add(daily.copyWith(hour: 6, minute: 45));
      await harness.repository.add(daily.copyWith(hour: 7, minute: 15));

      await pumpList(tester);

      final cards = tester
          .widgetList<AlarmCard>(find.byType(AlarmCard))
          .map((c) => c.time)
          .toList();
      expect(cards, <String>['06:45', '07:15', '09:00']);
    });
  });

  group('the toggle', () {
    testWidgets('disabling writes through and the row dims', (tester) async {
      await harness.repository.add(daily);
      await pumpList(tester);

      await tester.tap(find.byType(AlarmToggle));
      await tester.pumpAndSettle();

      final stored = (await harness.repository.getAll()).single;
      expect(stored.enabled, isFalse);

      final card = tester.widget<AlarmCard>(find.byType(AlarmCard));
      expect(card.enabled, isFalse);
    });

    testWidgets('re-enabling writes through too', (tester) async {
      final saved = await harness.repository.add(daily);
      await harness.repository.setEnabled(saved.id, enabled: false);
      await pumpList(tester);

      await tester.tap(find.byType(AlarmToggle));
      await tester.pumpAndSettle();

      expect((await harness.repository.getAll()).single.enabled, isTrue);
    });

    testWidgets('toggling updates the hero, not just the row', (tester) async {
      await harness.repository.add(daily);
      await pumpList(tester);
      expect(find.text('No alarm set'), findsNothing);

      await tester.tap(find.byType(AlarmToggle));
      await tester.pumpAndSettle();

      expect(
        find.text('No alarm set'),
        findsOneWidget,
        reason: 'the hero must react to the same stream the list does',
      );
    });
  });

  group('navigation callbacks', () {
    testWidgets('tapping a row asks to edit that alarm', (tester) async {
      final saved = await harness.repository.add(daily);
      Alarm? edited;

      await pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(
          now: now,
          location: tz.UTC,
          onEditAlarm: (a) => edited = a,
        ),
      );

      await tester.tap(find.byType(AlarmCard));
      await tester.pumpAndSettle();

      expect(edited?.id, saved.id);
    });

    testWidgets('the add button fires its callback', (tester) async {
      var added = 0;

      await pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(now: now, location: tz.UTC, onAddAlarm: () => added++),
      );

      await tester.tap(find.text('Add alarm'));
      await tester.pumpAndSettle();

      expect(added, 1);
    });

    testWidgets('the settings control is labelled and fires', (tester) async {
      var opened = 0;

      await pumpWithHarness(
        tester,
        harness,
        AlarmListScreen(
          now: now,
          location: tz.UTC,
          onOpenSettings: () => opened++,
        ),
      );

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();

      expect(opened, 1);
    });
  });

  group('layout', () {
    testWidgets('survives 200% text scale without overflowing', (tester) async {
      // P1-16 does the full sweep, but the list is the screen most likely to
      // overflow and it is cheap to catch here.
      await harness.repository.add(daily.copyWith(label: 'Morning workout'));
      await harness.repository.add(daily.copyWith(hour: 9));

      await pumpList(tester, textScale: 2.0);

      expect(tester.takeException(), isNull);
    });
  });
}
