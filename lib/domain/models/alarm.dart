import 'package:freezed_annotation/freezed_annotation.dart';

import '../rep/exercise_profile.dart';

part 'alarm.freezed.dart';
part 'alarm.g.dart';

/// Days of the week an alarm repeats on.
///
/// ISO-8601 numbering (Monday = 1 … Sunday = 7) so it lines up with
/// `DateTime.weekday` and needs no translation when computing the next
/// occurrence. That function is where alarm bugs hide, and an off-by-one in
/// day numbering is the classic way to arrive there.
enum Weekday {
  monday(DateTime.monday),
  tuesday(DateTime.tuesday),
  wednesday(DateTime.wednesday),
  thursday(DateTime.thursday),
  friday(DateTime.friday),
  saturday(DateTime.saturday),
  sunday(DateTime.sunday);

  const Weekday(this.isoValue);

  /// 1 = Monday … 7 = Sunday, matching `DateTime.weekday`.
  final int isoValue;

  static Weekday fromIso(int iso) =>
      Weekday.values.firstWhere((d) => d.isoValue == iso);
}

/// Which days an alarm fires on.
///
/// An empty [days] set means a one-off alarm: it fires at its next occurrence
/// and is then disabled. This is modelled as an empty set rather than a
/// separate `isRepeating` flag so there is exactly one representation of
/// "does not repeat" and no way for two fields to disagree.
@freezed
abstract class Repeat with _$Repeat {
  const factory Repeat({@Default(<Weekday>{}) Set<Weekday> days}) = _Repeat;

  const Repeat._();

  factory Repeat.fromJson(Map<String, dynamic> json) => _$RepeatFromJson(json);

  /// A one-off alarm.
  static const Repeat once = Repeat();

  static const Repeat everyDay = Repeat(
    days: <Weekday>{
      Weekday.monday,
      Weekday.tuesday,
      Weekday.wednesday,
      Weekday.thursday,
      Weekday.friday,
      Weekday.saturday,
      Weekday.sunday,
    },
  );

  static const Repeat weekdays = Repeat(
    days: <Weekday>{
      Weekday.monday,
      Weekday.tuesday,
      Weekday.wednesday,
      Weekday.thursday,
      Weekday.friday,
    },
  );

  static const Repeat weekends = Repeat(
    days: <Weekday>{Weekday.saturday, Weekday.sunday},
  );

  bool get isOneOff => days.isEmpty;
  bool get isRepeating => days.isNotEmpty;

  bool firesOn(int isoWeekday) => days.any((d) => d.isoValue == isoWeekday);

  /// ISO weekday numbers, ascending. Convenient for the native mirror, which
  /// stores plain integers.
  List<int> get isoDays => (days.map((d) => d.isoValue).toList()..sort());
}

/// What the user has to do to silence the alarm.
@freezed
abstract class MissionConfig with _$MissionConfig {
  const factory MissionConfig({
    @Default(ExerciseType.squat) ExerciseType exercise,
    @Default(20) int repTarget,
  }) = _MissionConfig;

  const MissionConfig._();

  factory MissionConfig.fromJson(Map<String, dynamic> json) =>
      _$MissionConfigFromJson(json);

  /// Rep targets outside this range are rejected at the edit screen. One rep is
  /// not a mission; a hundred at 5am is a reason to uninstall the app.
  static const int minReps = 1;
  static const int maxReps = 100;

  bool get isValid => repTarget >= minReps && repTarget <= maxReps;
}

/// A single alarm.
///
/// Deliberately holds a wall-clock [hour] and [minute] rather than an absolute
/// instant. A repeating alarm set for 06:30 must fire at 06:30 local time
/// tomorrow even if the timezone changed overnight or the clocks went forward —
/// storing an instant would silently drift. The absolute fire time is derived
/// by `domain/scheduling/next_occurrence.dart`, which is where all the
/// DST-awkwardness is concentrated and tested.
@freezed
abstract class Alarm with _$Alarm {
  const factory Alarm({
    required int id,
    required int hour,
    required int minute,
    @Default(Repeat.once) Repeat repeat,
    @Default('') String label,
    @Default(true) bool enabled,
    @Default(MissionConfig()) MissionConfig mission,
    @Default('') String soundAsset,
    @Default(100) int volumePercent,
    @Default(true) bool vibrate,
  }) = _Alarm;

  const Alarm._();

  factory Alarm.fromJson(Map<String, dynamic> json) => _$AlarmFromJson(json);

  bool get isValid =>
      hour >= 0 &&
      hour <= 23 &&
      minute >= 0 &&
      minute <= 59 &&
      volumePercent >= 0 &&
      volumePercent <= 100 &&
      mission.isValid;

  /// Minutes since midnight. Handy for sorting the list.
  int get minutesOfDay => hour * 60 + minute;
}
