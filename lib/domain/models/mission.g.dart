// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mission.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MissionSession _$MissionSessionFromJson(Map<String, dynamic> json) =>
    _MissionSession(
      id: (json['id'] as num).toInt(),
      alarmId: (json['alarmId'] as num).toInt(),
      exercise: $enumDecode(_$ExerciseTypeEnumMap, json['exercise']),
      repTarget: (json['repTarget'] as num).toInt(),
      repsCompleted: (json['repsCompleted'] as num).toInt(),
      startedAt: DateTime.parse(json['startedAt'] as String),
      duration: Duration(microseconds: (json['duration'] as num).toInt()),
      outcome: $enumDecode(_$MissionOutcomeEnumMap, json['outcome']),
    );

Map<String, dynamic> _$MissionSessionToJson(_MissionSession instance) =>
    <String, dynamic>{
      'id': instance.id,
      'alarmId': instance.alarmId,
      'exercise': _$ExerciseTypeEnumMap[instance.exercise]!,
      'repTarget': instance.repTarget,
      'repsCompleted': instance.repsCompleted,
      'startedAt': instance.startedAt.toIso8601String(),
      'duration': instance.duration.inMicroseconds,
      'outcome': _$MissionOutcomeEnumMap[instance.outcome]!,
    };

const _$ExerciseTypeEnumMap = {
  ExerciseType.squat: 'squat',
  ExerciseType.jumpingJack: 'jumpingJack',
  ExerciseType.pushup: 'pushup',
  ExerciseType.kneePushup: 'kneePushup',
  ExerciseType.inclinePushup: 'inclinePushup',
  ExerciseType.floorPushup: 'floorPushup',
};

const _$MissionOutcomeEnumMap = {
  MissionOutcome.completed: 'completed',
  MissionOutcome.aborted: 'aborted',
  MissionOutcome.failed: 'failed',
};

_WireLandmark _$WireLandmarkFromJson(Map<String, dynamic> json) =>
    _WireLandmark(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      confidence: (json['confidence'] as num).toDouble(),
    );

Map<String, dynamic> _$WireLandmarkToJson(_WireLandmark instance) =>
    <String, dynamic>{
      'x': instance.x,
      'y': instance.y,
      'confidence': instance.confidence,
    };
