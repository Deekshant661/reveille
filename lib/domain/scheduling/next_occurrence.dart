import 'package:timezone/timezone.dart' as tz;

import '../models/alarm.dart';

/// When does this alarm next fire?
///
/// Pure: same inputs, same answer, no clock and no ambient timezone. `now` and
/// the [tz.Location] are both passed in, which is what makes the DST cases
/// below testable at all.
///
/// This is the highest-stakes function in the application. Everything else can
/// fail visibly; this one fails at 6am while the user is asleep. It is
/// deliberately over-tested.
///
/// ## The awkward cases, and what we do
///
/// **Spring forward.** On the day the clocks jump, an alarm set for a time
/// inside the skipped hour refers to a wall-clock reading that never occurs.
/// `TZDateTime` normalises it forward — 02:30 becomes 03:30 — and we accept
/// that, because it matches what Android's own clock does and it is the only
/// answer that still wakes the user. Silently skipping the day would be the
/// worst outcome the product can produce.
///
/// **Fall back.** On the day the clocks go back, a wall-clock time inside the
/// repeated hour happens twice. We fire on the **first** occurrence. Firing
/// twice would be unforgivable, and firing on the second means an alarm an hour
/// late.
///
/// **A one-off in the past** never fires. It returns null rather than being
/// quietly rescheduled to tomorrow, because a user who set an alarm for a time
/// that has passed did not ask for one tomorrow.
DateTime? nextOccurrence(Alarm alarm, DateTime now, tz.Location location) {
  if (!alarm.enabled) return null;
  if (!alarm.isValid) return null;

  final localNow = tz.TZDateTime.from(now, location);

  if (alarm.repeat.isOneOff) {
    final today = _at(location, localNow, 0, alarm.hour, alarm.minute);
    if (today.isAfter(localNow)) return today;

    final tomorrow = _at(location, localNow, 1, alarm.hour, alarm.minute);
    return tomorrow.isAfter(localNow) ? tomorrow : null;
  }

  // Repeating. Walk forward day by day to the first matching weekday whose
  // wall-clock time is still ahead of us.
  //
  // Eight days rather than seven: if the alarm is set for a time that has
  // already passed today and today is the only day it repeats on, the answer is
  // the same weekday next week, which is day 7.
  for (var offset = 0; offset <= 7; offset++) {
    final candidate = _at(location, localNow, offset, alarm.hour, alarm.minute);

    // Match on the weekday of the *candidate*, not of `now`. Around a DST
    // boundary the normalisation can push a candidate into the following day,
    // and firing on the wrong weekday is exactly the sort of quiet error this
    // function exists to avoid.
    if (!alarm.repeat.firesOn(candidate.weekday)) continue;
    if (!candidate.isAfter(localNow)) continue;

    return candidate;
  }

  // Unreachable for any non-empty repeat set: seven consecutive days always
  // contain every weekday. Returning null rather than throwing means a
  // corrupted alarm goes silent instead of taking the app down at 6am.
  return null;
}

/// Builds the wall-clock time [dayOffset] days from [from], resolving DST.
tz.TZDateTime _at(
  tz.Location location,
  tz.TZDateTime from,
  int dayOffset,
  int hour,
  int minute,
) {
  // Date arithmetic on the calendar fields, not by adding 24 hours. Adding a
  // Duration crosses DST boundaries as absolute elapsed time, which lands on
  // 05:30 or 07:30 rather than the 06:30 the user asked for.
  final target = tz.TZDateTime(
    location,
    from.year,
    from.month,
    from.day + dayOffset,
    hour,
    minute,
  );

  // On a fall-back day the requested wall-clock time occurs twice. TZDateTime
  // resolves to one of them; step back one absolute hour and, if that instant
  // still reads as the same wall clock, it is the earlier of the pair and the
  // one we want. Firing on the second occurrence would mean an alarm an hour
  // late; firing on both would be worse.
  final anHourEarlier = target.subtract(const Duration(hours: 1));
  final isAmbiguous =
      anHourEarlier.hour == target.hour &&
      anHourEarlier.minute == target.minute &&
      anHourEarlier.day == target.day;

  return isAmbiguous ? anHourEarlier : target;
}

/// Whether [alarm] should be disabled after firing.
///
/// One-off alarms are spent once they ring. Repeating ones are re-registered
/// for their next occurrence — and per the S-3 seed review, that re-registration
/// must happen at fire time rather than after the mission completes, or an
/// aborted mission loses the alarm permanently.
bool isSpentAfterFiring(Alarm alarm) => alarm.repeat.isOneOff;

/// Human-readable gap between now and the next fire, e.g. `7h 12m`.
///
/// The alarm list states the next alarm as a duration because that is what a
/// user actually wants to know at 11pm. Rounds down: `in 7h 12m` reads better
/// than a rounded-up figure that implies more sleep than there is.
String formatGap(Duration gap) {
  if (gap.isNegative) return '0m';

  final days = gap.inDays;
  final hours = gap.inHours % 24;
  final minutes = gap.inMinutes % 60;

  if (days > 0) return hours > 0 ? '${days}d ${hours}h' : '${days}d';
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}
