import 'package:timezone/timezone.dart' as tz;

import '../../../domain/models/alarm.dart';
import '../../../domain/scheduling/next_occurrence.dart';

/// The alarm that will fire next, and when.
class NextAlarm {
  const NextAlarm({required this.alarm, required this.firesAt});

  final Alarm alarm;
  final DateTime firesAt;

  Duration gapFrom(DateTime now) => firesAt.difference(now);
}

/// Picks the soonest-firing enabled alarm.
///
/// Pure, and separated from the widget, because "which alarm is next" is not
/// the same question as "which alarm is earliest in the day". A 06:30 weekday
/// alarm and a 08:00 weekend alarm order differently depending on what day it
/// is — the list is sorted by time of day, but the hero has to be sorted by
/// actual next fire instant.
NextAlarm? findNextAlarm(
  List<Alarm> alarms,
  DateTime now,
  tz.Location location,
) {
  NextAlarm? soonest;

  for (final alarm in alarms) {
    if (!alarm.enabled) continue;

    final firesAt = nextOccurrence(alarm, now, location);
    if (firesAt == null) continue;

    if (soonest == null || firesAt.isBefore(soonest.firesAt)) {
      soonest = NextAlarm(alarm: alarm, firesAt: firesAt);
    }
  }

  return soonest;
}
