import '../domain/models/alarm.dart';
import '../domain/models/mission.dart';
import '../l10n/strings.dart';

/// Presentation-only formatting.
///
/// Lives in `ui/` rather than `domain/` because these are display decisions —
/// a 12/24-hour preference and a locale's weekday abbreviations are not domain
/// rules. Pure functions so they can be tested without pumping a widget.
abstract final class Fmt {
  /// `06:30`, or `6:30 am` when the user prefers 12-hour.
  ///
  /// Zero-padded in 24-hour mode so the alarm list's times align in a column;
  /// a ragged left edge is harder to scan at 11pm.
  static String time(int hour, int minute, {bool use24Hour = true}) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hour) return '${hour.toString().padLeft(2, '0')}:$mm';

    final suffix = hour < 12 ? 'am' : 'pm';
    final h12 = switch (hour % 12) {
      0 => 12,
      final h => h,
    };
    return '$h12:$mm $suffix';
  }

  static String alarmTime(Alarm alarm, {bool use24Hour = true}) =>
      time(alarm.hour, alarm.minute, use24Hour: use24Hour);

  /// `Once`, `Every day`, `Mon–Fri`, `Sat Sun`, or `Mon Wed Fri`.
  ///
  /// Collapses the three common patterns to a name because that is how people
  /// describe them, and lists the days otherwise.
  static String repeat(Repeat repeat) {
    if (repeat.isOneOff) return AlarmEditStrings.repeatOnce;
    if (repeat.days.length == 7) return AlarmEditStrings.repeatEveryDay;
    if (repeat == Repeat.weekdays) return AlarmEditStrings.repeatWeekdays;
    if (repeat == Repeat.weekends) return AlarmEditStrings.repeatWeekends;

    return repeat.isoDays.map((iso) => WeekdayStrings.short[iso - 1]).join(' ');
  }

  /// `20 squats`.
  static String mission(MissionConfig mission) => ExerciseStrings.summary(
    mission.repTarget,
    exerciseName(mission.exercise),
  );

  /// Where the phone goes for an exercise: a heading, the steps, and an
  /// aside.
  ///
  /// Lives here rather than inside the calibration view because the editor
  /// needs it too. Someone choosing "Pushups, phone flat" at 11pm has no way
  /// of knowing that it means the phone lies on the floor under their face,
  /// and finding out while an alarm is going is too late.
  static (String title, String body, String aside) placement(
    ExerciseType type,
  ) => switch (type) {
    ExerciseType.floorPushup => (
      MissionStrings.flatTitle,
      MissionStrings.flatBody,
      MissionStrings.flatSuggestion,
    ),
    ExerciseType.pushup ||
    ExerciseType.kneePushup ||
    ExerciseType.inclinePushup => (
      MissionStrings.propTitle,
      MissionStrings.propBody,
      MissionStrings.propSuggestion,
    ),
    ExerciseType.jumpingJack => (
      MissionStrings.jackTitle,
      MissionStrings.jackBody,
      MissionStrings.jackSuggestion,
    ),
    ExerciseType.squat => (
      MissionStrings.squatTitle,
      MissionStrings.squatBody,
      MissionStrings.squatSuggestion,
    ),
  };

  static String exerciseName(ExerciseType type) => switch (type) {
    ExerciseType.squat => ExerciseStrings.squat,
    ExerciseType.jumpingJack => ExerciseStrings.jumpingJack,
    ExerciseType.pushup => ExerciseStrings.pushup,
    ExerciseType.kneePushup => ExerciseStrings.kneePushup,
    ExerciseType.inclinePushup => ExerciseStrings.inclinePushup,
    ExerciseType.floorPushup => ExerciseStrings.floorPushup,
  };

  /// `7h 12m` — the gap to the next alarm.
  ///
  /// Rounds **down**, deliberately. `in 7h 12m` when there are 7h 12m 50s left
  /// is honest; rounding up to 7h 13m tells someone at 11pm they have more
  /// sleep than they do.
  static String gap(Duration gap) {
    if (gap.isNegative) return '0m';

    final days = gap.inDays;
    final hours = gap.inHours % 24;
    final minutes = gap.inMinutes % 60;

    if (days > 0) return hours > 0 ? '${days}d ${hours}h' : '${days}d';
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  /// `1:14` — a mission duration.
  static String elapsed(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
