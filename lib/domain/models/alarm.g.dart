// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'alarm.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Repeat _$RepeatFromJson(Map<String, dynamic> json) => _Repeat(
  days:
      (json['days'] as List<dynamic>?)
          ?.map((e) => $enumDecode(_$WeekdayEnumMap, e))
          .toSet() ??
      const <Weekday>{},
);

Map<String, dynamic> _$RepeatToJson(_Repeat instance) => <String, dynamic>{
  'days': instance.days.map((e) => _$WeekdayEnumMap[e]!).toList(),
};

const _$WeekdayEnumMap = {
  Weekday.monday: 'monday',
  Weekday.tuesday: 'tuesday',
  Weekday.wednesday: 'wednesday',
  Weekday.thursday: 'thursday',
  Weekday.friday: 'friday',
  Weekday.saturday: 'saturday',
  Weekday.sunday: 'sunday',
};

_MissionConfig _$MissionConfigFromJson(Map<String, dynamic> json) =>
    _MissionConfig(
      exercise:
          $enumDecodeNullable(_$ExerciseTypeEnumMap, json['exercise']) ??
          ExerciseType.squat,
      repTarget: (json['repTarget'] as num?)?.toInt() ?? 20,
    );

Map<String, dynamic> _$MissionConfigToJson(_MissionConfig instance) =>
    <String, dynamic>{
      'exercise': _$ExerciseTypeEnumMap[instance.exercise]!,
      'repTarget': instance.repTarget,
    };

const _$ExerciseTypeEnumMap = {
  ExerciseType.squat: 'squat',
  ExerciseType.jumpingJack: 'jumpingJack',
  ExerciseType.pushup: 'pushup',
  ExerciseType.kneePushup: 'kneePushup',
  ExerciseType.inclinePushup: 'inclinePushup',
  ExerciseType.floorPushup: 'floorPushup',
};

_Alarm _$AlarmFromJson(Map<String, dynamic> json) => _Alarm(
  id: (json['id'] as num).toInt(),
  hour: (json['hour'] as num).toInt(),
  minute: (json['minute'] as num).toInt(),
  repeat: json['repeat'] == null
      ? Repeat.once
      : Repeat.fromJson(json['repeat'] as Map<String, dynamic>),
  label: json['label'] as String? ?? '',
  enabled: json['enabled'] as bool? ?? true,
  mission: json['mission'] == null
      ? const MissionConfig()
      : MissionConfig.fromJson(json['mission'] as Map<String, dynamic>),
  soundAsset: json['soundAsset'] as String? ?? '',
  volumePercent: (json['volumePercent'] as num?)?.toInt() ?? 100,
  vibrate: json['vibrate'] as bool? ?? true,
);

Map<String, dynamic> _$AlarmToJson(_Alarm instance) => <String, dynamic>{
  'id': instance.id,
  'hour': instance.hour,
  'minute': instance.minute,
  'repeat': instance.repeat.toJson(),
  'label': instance.label,
  'enabled': instance.enabled,
  'mission': instance.mission.toJson(),
  'soundAsset': instance.soundAsset,
  'volumePercent': instance.volumePercent,
  'vibrate': instance.vibrate,
};
