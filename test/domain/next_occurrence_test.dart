import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/scheduling/next_occurrence.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// This function fails at 6am while the user is asleep, so it is over-tested on
/// purpose. The DST cases below use real transitions in real zones rather than
/// synthetic offsets, because the bugs live in the library's normalisation
/// behaviour and a fake zone would not exercise it.
///
/// Reference transitions used:
///   Europe/London  2026-03-29  01:00 → 02:00  (01:30 never happens)
///   Europe/London  2026-10-25  02:00 → 01:00  (01:30 happens twice)
///   America/New_York 2026-03-08 02:00 → 03:00
void main() {
  setUpAll(tzdata.initializeTimeZones);

  late tz.Location london;
  late tz.Location newYork;
  late tz.Location utc;

  setUp(() {
    london = tz.getLocation('Europe/London');
    newYork = tz.getLocation('America/New_York');
    utc = tz.UTC; // a built-in Location, not a database entry
  });

  Alarm alarmAt(
    int hour,
    int minute, {
    Repeat repeat = Repeat.once,
    bool enabled = true,
  }) => Alarm(
    id: 1,
    hour: hour,
    minute: minute,
    repeat: repeat,
    enabled: enabled,
  );

  tz.TZDateTime at(
    tz.Location loc,
    int y,
    int m,
    int d, [
    int h = 0,
    int min = 0,
  ]) => tz.TZDateTime(loc, y, m, d, h, min);

  group('one-off alarms', () {
    test('later today fires today', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2026, 8, 1, 6, 30));
    });

    test('already passed today fires tomorrow', () {
      final now = at(utc, 2026, 8, 1, 7, 0);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2026, 8, 2, 6, 30));
    });

    test('exactly now counts as passed and moves to tomorrow', () {
      // Strictly-after, not at-or-after. Scheduling an alarm for the current
      // instant would fire it immediately, which is never what was meant.
      final now = at(utc, 2026, 8, 1, 6, 30);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2026, 8, 2, 6, 30));
    });

    test('one second before fires today', () {
      final now = tz.TZDateTime(utc, 2026, 8, 1, 6, 29, 59);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2026, 8, 1, 6, 30));
    });

    test('crosses a month boundary', () {
      final now = at(utc, 2026, 8, 31, 23, 0);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2026, 9, 1, 6, 30));
    });

    test('crosses a year boundary', () {
      final now = at(utc, 2026, 12, 31, 23, 30);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2027, 1, 1, 6, 30));
    });

    test('crosses a leap day', () {
      final now = at(utc, 2028, 2, 28, 23, 30);
      final next = nextOccurrence(alarmAt(6, 30), now, utc);

      expect(next, at(utc, 2028, 2, 29, 6, 30));
    });

    test('midnight alarm', () {
      final now = at(utc, 2026, 8, 1, 23, 59);
      final next = nextOccurrence(alarmAt(0, 0), now, utc);

      expect(next, at(utc, 2026, 8, 2, 0, 0));
    });

    test('23:59 alarm later the same day', () {
      final now = at(utc, 2026, 8, 1, 0, 1);
      final next = nextOccurrence(alarmAt(23, 59), now, utc);

      expect(next, at(utc, 2026, 8, 1, 23, 59));
    });
  });

  group('disabled and invalid alarms never fire', () {
    test('a disabled alarm returns null', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      expect(nextOccurrence(alarmAt(6, 30, enabled: false), now, utc), isNull);
    });

    test('an out-of-range hour returns null rather than throwing', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      expect(nextOccurrence(alarmAt(25, 0), now, utc), isNull);
    });

    test('an invalid rep target returns null', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      const bad = Alarm(
        id: 1,
        hour: 6,
        minute: 30,
        mission: MissionConfig(repTarget: 0),
      );
      expect(nextOccurrence(bad, now, utc), isNull);
    });
  });

  group('repeating alarms', () {
    // 2026-08-01 is a Saturday.
    test('fires later the same day when today is a repeat day', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.weekends),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 1, 6, 30));
      expect(next!.weekday, DateTime.saturday);
    });

    test('skips to the next repeat day when today has already passed', () {
      final now = at(utc, 2026, 8, 1, 7, 0); // Saturday, after 06:30
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.weekends),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 2, 6, 30)); // Sunday
    });

    test('skips non-repeat days entirely', () {
      final now = at(utc, 2026, 8, 1, 7, 0); // Saturday
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.weekdays),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 3, 6, 30)); // Monday
      expect(next!.weekday, DateTime.monday);
    });

    test('a single-day repeat whose time has passed goes a full week out', () {
      // The reason the search runs to day 7 and not day 6.
      final now = at(utc, 2026, 8, 1, 7, 0); // Saturday
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: const Repeat(days: {Weekday.saturday})),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 8, 6, 30));
      expect(next!.weekday, DateTime.saturday);
    });

    test('every day behaves like a daily alarm', () {
      final now = at(utc, 2026, 8, 1, 7, 0);
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.everyDay),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 2, 6, 30));
    });

    test('every day, before the time, fires today', () {
      final now = at(utc, 2026, 8, 1, 5, 0);
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.everyDay),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 8, 1, 6, 30));
    });

    test('repeating across a month boundary', () {
      final now = at(utc, 2026, 8, 31, 23, 0); // Monday
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.weekdays),
        now,
        utc,
      );

      expect(next, at(utc, 2026, 9, 1, 6, 30)); // Tuesday
    });

    test('lands on a real repeat day for all seven single-day repeats', () {
      final now = at(utc, 2026, 8, 1, 12, 0);

      for (final day in Weekday.values) {
        final next = nextOccurrence(
          alarmAt(6, 30, repeat: Repeat(days: {day})),
          now,
          utc,
        );

        expect(next, isNotNull, reason: '$day');
        expect(next!.weekday, day.isoValue, reason: '$day');
        expect(next.isAfter(now), isTrue, reason: '$day');
        expect(next.hour, 6);
        expect(next.minute, 30);
      }
    });
  });

  group('DST — spring forward', () {
    test('an alarm outside the gap keeps its wall-clock time', () {
      // The critical property: adding a Duration of 24 hours across the
      // transition would land on 05:30 or 07:30. Calendar arithmetic must not.
      final now = at(london, 2026, 3, 28, 7, 0);
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.everyDay),
        now,
        london,
      );

      expect(next!.hour, 6);
      expect(next.minute, 30);
      expect(next.day, 29);
    });

    test(
      'an alarm inside the skipped hour still fires, normalised forward',
      () {
        // 01:30 does not exist on 2026-03-29 in London. Skipping the day would
        // be the worst outcome the product can produce, so we accept 02:30.
        final now = at(london, 2026, 3, 29, 0, 30);
        final next = nextOccurrence(alarmAt(1, 30), now, london);

        expect(next, isNotNull);
        expect(next!.day, 29);
        expect(next.hour, 2, reason: 'normalised forward out of the gap');
        expect(next.isAfter(now), isTrue);
      },
    );

    test(
      'the same holds in a second zone with a different transition date',
      () {
        // America/New_York springs forward on 2026-03-08, three weeks earlier.
        final now = at(newYork, 2026, 3, 8, 1, 0);
        final next = nextOccurrence(alarmAt(2, 30), now, newYork);

        expect(next, isNotNull);
        expect(next!.isAfter(now), isTrue);
        expect(next.day, 8);
        expect(next.hour, 3, reason: 'normalised out of the skipped hour');
      },
    );

    test('a repeating alarm still lands on the right weekday', () {
      // 2026-03-29 is a Sunday. Normalisation must not push the alarm into
      // Monday and change which day it belongs to.
      final now = at(london, 2026, 3, 28, 12, 0);
      final next = nextOccurrence(
        alarmAt(1, 30, repeat: const Repeat(days: {Weekday.sunday})),
        now,
        london,
      );

      expect(next!.weekday, DateTime.sunday);
      expect(next.day, 29);
    });
  });

  group('DST — fall back', () {
    test('an ambiguous time fires on the FIRST occurrence, not the second', () {
      // 01:30 happens twice on 2026-10-25 in London: once at UTC+1, then again
      // at UTC+0. Firing on the second means an alarm an hour late.
      final now = at(london, 2026, 10, 25, 0, 30);
      final next = nextOccurrence(alarmAt(1, 30), now, london);

      expect(next, isNotNull);
      expect(next!.hour, 1);
      expect(next.minute, 30);
      expect(
        next.timeZoneOffset,
        const Duration(hours: 1),
        reason: 'the first 01:30 is the BST one, at UTC+1',
      );
    });

    test('fires exactly once across the repeated hour', () {
      // Ask again from just after the first firing; the answer must move on
      // to the next day rather than offering the second 01:30.
      final first = nextOccurrence(
        alarmAt(1, 30),
        at(london, 2026, 10, 25, 0, 30),
        london,
      )!;

      final second = nextOccurrence(
        alarmAt(1, 30, repeat: Repeat.everyDay),
        first.add(const Duration(minutes: 1)),
        london,
      )!;

      expect(
        second.day,
        26,
        reason: 'must not fire a second time inside the repeated hour',
      );
    });

    test('an alarm outside the repeated hour keeps its wall-clock time', () {
      final now = at(london, 2026, 10, 24, 7, 0);
      final next = nextOccurrence(
        alarmAt(6, 30, repeat: Repeat.everyDay),
        now,
        london,
      );

      expect(next!.hour, 6);
      expect(next.minute, 30);
      expect(next.day, 25);
    });
  });

  group('timezone independence', () {
    test('the same wall-clock alarm yields different instants per zone', () {
      final alarm = alarmAt(6, 30);

      final inLondon = nextOccurrence(
        alarm,
        at(london, 2026, 8, 1, 5, 0),
        london,
      )!;
      final inNewYork = nextOccurrence(
        alarm,
        at(newYork, 2026, 8, 1, 5, 0),
        newYork,
      )!;

      expect(inLondon.hour, 6);
      expect(inNewYork.hour, 6);
      expect(
        inLondon.toUtc(),
        isNot(inNewYork.toUtc()),
        reason: '06:30 local is a different instant in each zone',
      );
    });

    test('accepts a UTC `now` and resolves into the target zone', () {
      final nowUtc = DateTime.utc(2026, 8, 1, 4, 0);
      final next = nextOccurrence(alarmAt(6, 30), nowUtc, newYork);

      // 04:00 UTC is midnight in New York, so 06:30 local is still ahead.
      expect(next!.hour, 6);
      expect(next.day, 1);
    });
  });

  group('isSpentAfterFiring', () {
    test('a one-off is spent, a repeating alarm is not', () {
      expect(isSpentAfterFiring(alarmAt(6, 30)), isTrue);
      expect(
        isSpentAfterFiring(alarmAt(6, 30, repeat: Repeat.weekdays)),
        isFalse,
      );
    });
  });

  group('formatGap', () {
    test('formats the shapes the alarm list actually shows', () {
      expect(formatGap(const Duration(hours: 7, minutes: 12)), '7h 12m');
      expect(formatGap(const Duration(minutes: 45)), '45m');
      expect(formatGap(const Duration(hours: 1)), '1h 0m');
      expect(formatGap(const Duration(days: 2, hours: 3)), '2d 3h');
      expect(formatGap(const Duration(days: 1)), '1d');
    });

    test('never shows a negative gap', () {
      expect(formatGap(const Duration(hours: -1)), '0m');
    });

    test('rounds down, so it never implies more sleep than there is', () {
      expect(formatGap(const Duration(minutes: 59, seconds: 59)), '59m');
    });
  });
}
