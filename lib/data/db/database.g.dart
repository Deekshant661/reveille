// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $AlarmsTable extends Alarms with TableInfo<$AlarmsTable, AlarmRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlarmsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _hourMeta = const VerificationMeta('hour');
  @override
  late final GeneratedColumn<int> hour = GeneratedColumn<int>(
    'hour',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<int> minute = GeneratedColumn<int>(
    'minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repeatDaysMeta = const VerificationMeta(
    'repeatDays',
  );
  @override
  late final GeneratedColumn<String> repeatDays = GeneratedColumn<String>(
    'repeat_days',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _exerciseMeta = const VerificationMeta(
    'exercise',
  );
  @override
  late final GeneratedColumn<String> exercise = GeneratedColumn<String>(
    'exercise',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('squat'),
  );
  static const VerificationMeta _repTargetMeta = const VerificationMeta(
    'repTarget',
  );
  @override
  late final GeneratedColumn<int> repTarget = GeneratedColumn<int>(
    'rep_target',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(20),
  );
  static const VerificationMeta _soundAssetMeta = const VerificationMeta(
    'soundAsset',
  );
  @override
  late final GeneratedColumn<String> soundAsset = GeneratedColumn<String>(
    'sound_asset',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _volumePercentMeta = const VerificationMeta(
    'volumePercent',
  );
  @override
  late final GeneratedColumn<int> volumePercent = GeneratedColumn<int>(
    'volume_percent',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(100),
  );
  static const VerificationMeta _vibrateMeta = const VerificationMeta(
    'vibrate',
  );
  @override
  late final GeneratedColumn<bool> vibrate = GeneratedColumn<bool>(
    'vibrate',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("vibrate" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    hour,
    minute,
    repeatDays,
    label,
    enabled,
    exercise,
    repTarget,
    soundAsset,
    volumePercent,
    vibrate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'alarms';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlarmRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('hour')) {
      context.handle(
        _hourMeta,
        hour.isAcceptableOrUnknown(data['hour']!, _hourMeta),
      );
    } else if (isInserting) {
      context.missing(_hourMeta);
    }
    if (data.containsKey('minute')) {
      context.handle(
        _minuteMeta,
        minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta),
      );
    } else if (isInserting) {
      context.missing(_minuteMeta);
    }
    if (data.containsKey('repeat_days')) {
      context.handle(
        _repeatDaysMeta,
        repeatDays.isAcceptableOrUnknown(data['repeat_days']!, _repeatDaysMeta),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('exercise')) {
      context.handle(
        _exerciseMeta,
        exercise.isAcceptableOrUnknown(data['exercise']!, _exerciseMeta),
      );
    }
    if (data.containsKey('rep_target')) {
      context.handle(
        _repTargetMeta,
        repTarget.isAcceptableOrUnknown(data['rep_target']!, _repTargetMeta),
      );
    }
    if (data.containsKey('sound_asset')) {
      context.handle(
        _soundAssetMeta,
        soundAsset.isAcceptableOrUnknown(data['sound_asset']!, _soundAssetMeta),
      );
    }
    if (data.containsKey('volume_percent')) {
      context.handle(
        _volumePercentMeta,
        volumePercent.isAcceptableOrUnknown(
          data['volume_percent']!,
          _volumePercentMeta,
        ),
      );
    }
    if (data.containsKey('vibrate')) {
      context.handle(
        _vibrateMeta,
        vibrate.isAcceptableOrUnknown(data['vibrate']!, _vibrateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AlarmRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlarmRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      hour: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hour'],
      )!,
      minute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minute'],
      )!,
      repeatDays: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_days'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      exercise: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise'],
      )!,
      repTarget: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_target'],
      )!,
      soundAsset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sound_asset'],
      )!,
      volumePercent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}volume_percent'],
      )!,
      vibrate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}vibrate'],
      )!,
    );
  }

  @override
  $AlarmsTable createAlias(String alias) {
    return $AlarmsTable(attachedDatabase, alias);
  }
}

class AlarmRow extends DataClass implements Insertable<AlarmRow> {
  final int id;
  final int hour;
  final int minute;

  /// ISO weekday numbers as a comma-separated string, e.g. `1,2,3,4,5`.
  /// Empty means a one-off alarm.
  final String repeatDays;
  final String label;
  final bool enabled;

  /// Stored by *name*, never by index. An index would silently remap every
  /// saved alarm the moment a value were inserted into the middle of the enum.
  final String exercise;
  final int repTarget;
  final String soundAsset;
  final int volumePercent;
  final bool vibrate;
  const AlarmRow({
    required this.id,
    required this.hour,
    required this.minute,
    required this.repeatDays,
    required this.label,
    required this.enabled,
    required this.exercise,
    required this.repTarget,
    required this.soundAsset,
    required this.volumePercent,
    required this.vibrate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['hour'] = Variable<int>(hour);
    map['minute'] = Variable<int>(minute);
    map['repeat_days'] = Variable<String>(repeatDays);
    map['label'] = Variable<String>(label);
    map['enabled'] = Variable<bool>(enabled);
    map['exercise'] = Variable<String>(exercise);
    map['rep_target'] = Variable<int>(repTarget);
    map['sound_asset'] = Variable<String>(soundAsset);
    map['volume_percent'] = Variable<int>(volumePercent);
    map['vibrate'] = Variable<bool>(vibrate);
    return map;
  }

  AlarmsCompanion toCompanion(bool nullToAbsent) {
    return AlarmsCompanion(
      id: Value(id),
      hour: Value(hour),
      minute: Value(minute),
      repeatDays: Value(repeatDays),
      label: Value(label),
      enabled: Value(enabled),
      exercise: Value(exercise),
      repTarget: Value(repTarget),
      soundAsset: Value(soundAsset),
      volumePercent: Value(volumePercent),
      vibrate: Value(vibrate),
    );
  }

  factory AlarmRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlarmRow(
      id: serializer.fromJson<int>(json['id']),
      hour: serializer.fromJson<int>(json['hour']),
      minute: serializer.fromJson<int>(json['minute']),
      repeatDays: serializer.fromJson<String>(json['repeatDays']),
      label: serializer.fromJson<String>(json['label']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      exercise: serializer.fromJson<String>(json['exercise']),
      repTarget: serializer.fromJson<int>(json['repTarget']),
      soundAsset: serializer.fromJson<String>(json['soundAsset']),
      volumePercent: serializer.fromJson<int>(json['volumePercent']),
      vibrate: serializer.fromJson<bool>(json['vibrate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'hour': serializer.toJson<int>(hour),
      'minute': serializer.toJson<int>(minute),
      'repeatDays': serializer.toJson<String>(repeatDays),
      'label': serializer.toJson<String>(label),
      'enabled': serializer.toJson<bool>(enabled),
      'exercise': serializer.toJson<String>(exercise),
      'repTarget': serializer.toJson<int>(repTarget),
      'soundAsset': serializer.toJson<String>(soundAsset),
      'volumePercent': serializer.toJson<int>(volumePercent),
      'vibrate': serializer.toJson<bool>(vibrate),
    };
  }

  AlarmRow copyWith({
    int? id,
    int? hour,
    int? minute,
    String? repeatDays,
    String? label,
    bool? enabled,
    String? exercise,
    int? repTarget,
    String? soundAsset,
    int? volumePercent,
    bool? vibrate,
  }) => AlarmRow(
    id: id ?? this.id,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    repeatDays: repeatDays ?? this.repeatDays,
    label: label ?? this.label,
    enabled: enabled ?? this.enabled,
    exercise: exercise ?? this.exercise,
    repTarget: repTarget ?? this.repTarget,
    soundAsset: soundAsset ?? this.soundAsset,
    volumePercent: volumePercent ?? this.volumePercent,
    vibrate: vibrate ?? this.vibrate,
  );
  AlarmRow copyWithCompanion(AlarmsCompanion data) {
    return AlarmRow(
      id: data.id.present ? data.id.value : this.id,
      hour: data.hour.present ? data.hour.value : this.hour,
      minute: data.minute.present ? data.minute.value : this.minute,
      repeatDays: data.repeatDays.present
          ? data.repeatDays.value
          : this.repeatDays,
      label: data.label.present ? data.label.value : this.label,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      exercise: data.exercise.present ? data.exercise.value : this.exercise,
      repTarget: data.repTarget.present ? data.repTarget.value : this.repTarget,
      soundAsset: data.soundAsset.present
          ? data.soundAsset.value
          : this.soundAsset,
      volumePercent: data.volumePercent.present
          ? data.volumePercent.value
          : this.volumePercent,
      vibrate: data.vibrate.present ? data.vibrate.value : this.vibrate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlarmRow(')
          ..write('id: $id, ')
          ..write('hour: $hour, ')
          ..write('minute: $minute, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('label: $label, ')
          ..write('enabled: $enabled, ')
          ..write('exercise: $exercise, ')
          ..write('repTarget: $repTarget, ')
          ..write('soundAsset: $soundAsset, ')
          ..write('volumePercent: $volumePercent, ')
          ..write('vibrate: $vibrate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    hour,
    minute,
    repeatDays,
    label,
    enabled,
    exercise,
    repTarget,
    soundAsset,
    volumePercent,
    vibrate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlarmRow &&
          other.id == this.id &&
          other.hour == this.hour &&
          other.minute == this.minute &&
          other.repeatDays == this.repeatDays &&
          other.label == this.label &&
          other.enabled == this.enabled &&
          other.exercise == this.exercise &&
          other.repTarget == this.repTarget &&
          other.soundAsset == this.soundAsset &&
          other.volumePercent == this.volumePercent &&
          other.vibrate == this.vibrate);
}

class AlarmsCompanion extends UpdateCompanion<AlarmRow> {
  final Value<int> id;
  final Value<int> hour;
  final Value<int> minute;
  final Value<String> repeatDays;
  final Value<String> label;
  final Value<bool> enabled;
  final Value<String> exercise;
  final Value<int> repTarget;
  final Value<String> soundAsset;
  final Value<int> volumePercent;
  final Value<bool> vibrate;
  const AlarmsCompanion({
    this.id = const Value.absent(),
    this.hour = const Value.absent(),
    this.minute = const Value.absent(),
    this.repeatDays = const Value.absent(),
    this.label = const Value.absent(),
    this.enabled = const Value.absent(),
    this.exercise = const Value.absent(),
    this.repTarget = const Value.absent(),
    this.soundAsset = const Value.absent(),
    this.volumePercent = const Value.absent(),
    this.vibrate = const Value.absent(),
  });
  AlarmsCompanion.insert({
    this.id = const Value.absent(),
    required int hour,
    required int minute,
    this.repeatDays = const Value.absent(),
    this.label = const Value.absent(),
    this.enabled = const Value.absent(),
    this.exercise = const Value.absent(),
    this.repTarget = const Value.absent(),
    this.soundAsset = const Value.absent(),
    this.volumePercent = const Value.absent(),
    this.vibrate = const Value.absent(),
  }) : hour = Value(hour),
       minute = Value(minute);
  static Insertable<AlarmRow> custom({
    Expression<int>? id,
    Expression<int>? hour,
    Expression<int>? minute,
    Expression<String>? repeatDays,
    Expression<String>? label,
    Expression<bool>? enabled,
    Expression<String>? exercise,
    Expression<int>? repTarget,
    Expression<String>? soundAsset,
    Expression<int>? volumePercent,
    Expression<bool>? vibrate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (hour != null) 'hour': hour,
      if (minute != null) 'minute': minute,
      if (repeatDays != null) 'repeat_days': repeatDays,
      if (label != null) 'label': label,
      if (enabled != null) 'enabled': enabled,
      if (exercise != null) 'exercise': exercise,
      if (repTarget != null) 'rep_target': repTarget,
      if (soundAsset != null) 'sound_asset': soundAsset,
      if (volumePercent != null) 'volume_percent': volumePercent,
      if (vibrate != null) 'vibrate': vibrate,
    });
  }

  AlarmsCompanion copyWith({
    Value<int>? id,
    Value<int>? hour,
    Value<int>? minute,
    Value<String>? repeatDays,
    Value<String>? label,
    Value<bool>? enabled,
    Value<String>? exercise,
    Value<int>? repTarget,
    Value<String>? soundAsset,
    Value<int>? volumePercent,
    Value<bool>? vibrate,
  }) {
    return AlarmsCompanion(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatDays: repeatDays ?? this.repeatDays,
      label: label ?? this.label,
      enabled: enabled ?? this.enabled,
      exercise: exercise ?? this.exercise,
      repTarget: repTarget ?? this.repTarget,
      soundAsset: soundAsset ?? this.soundAsset,
      volumePercent: volumePercent ?? this.volumePercent,
      vibrate: vibrate ?? this.vibrate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (hour.present) {
      map['hour'] = Variable<int>(hour.value);
    }
    if (minute.present) {
      map['minute'] = Variable<int>(minute.value);
    }
    if (repeatDays.present) {
      map['repeat_days'] = Variable<String>(repeatDays.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (exercise.present) {
      map['exercise'] = Variable<String>(exercise.value);
    }
    if (repTarget.present) {
      map['rep_target'] = Variable<int>(repTarget.value);
    }
    if (soundAsset.present) {
      map['sound_asset'] = Variable<String>(soundAsset.value);
    }
    if (volumePercent.present) {
      map['volume_percent'] = Variable<int>(volumePercent.value);
    }
    if (vibrate.present) {
      map['vibrate'] = Variable<bool>(vibrate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlarmsCompanion(')
          ..write('id: $id, ')
          ..write('hour: $hour, ')
          ..write('minute: $minute, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('label: $label, ')
          ..write('enabled: $enabled, ')
          ..write('exercise: $exercise, ')
          ..write('repTarget: $repTarget, ')
          ..write('soundAsset: $soundAsset, ')
          ..write('volumePercent: $volumePercent, ')
          ..write('vibrate: $vibrate')
          ..write(')'))
        .toString();
  }
}

class $MissionSessionsTable extends MissionSessions
    with TableInfo<$MissionSessionsTable, MissionSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MissionSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _alarmIdMeta = const VerificationMeta(
    'alarmId',
  );
  @override
  late final GeneratedColumn<int> alarmId = GeneratedColumn<int>(
    'alarm_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseMeta = const VerificationMeta(
    'exercise',
  );
  @override
  late final GeneratedColumn<String> exercise = GeneratedColumn<String>(
    'exercise',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repTargetMeta = const VerificationMeta(
    'repTarget',
  );
  @override
  late final GeneratedColumn<int> repTarget = GeneratedColumn<int>(
    'rep_target',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repsCompletedMeta = const VerificationMeta(
    'repsCompleted',
  );
  @override
  late final GeneratedColumn<int> repsCompleted = GeneratedColumn<int>(
    'reps_completed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  @override
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    alarmId,
    exercise,
    repTarget,
    repsCompleted,
    startedAt,
    durationMs,
    outcome,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'mission_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<MissionSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('alarm_id')) {
      context.handle(
        _alarmIdMeta,
        alarmId.isAcceptableOrUnknown(data['alarm_id']!, _alarmIdMeta),
      );
    } else if (isInserting) {
      context.missing(_alarmIdMeta);
    }
    if (data.containsKey('exercise')) {
      context.handle(
        _exerciseMeta,
        exercise.isAcceptableOrUnknown(data['exercise']!, _exerciseMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseMeta);
    }
    if (data.containsKey('rep_target')) {
      context.handle(
        _repTargetMeta,
        repTarget.isAcceptableOrUnknown(data['rep_target']!, _repTargetMeta),
      );
    } else if (isInserting) {
      context.missing(_repTargetMeta);
    }
    if (data.containsKey('reps_completed')) {
      context.handle(
        _repsCompletedMeta,
        repsCompleted.isAcceptableOrUnknown(
          data['reps_completed']!,
          _repsCompletedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_repsCompletedMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MissionSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MissionSessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      alarmId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}alarm_id'],
      )!,
      exercise: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise'],
      )!,
      repTarget: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_target'],
      )!,
      repsCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reps_completed'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
    );
  }

  @override
  $MissionSessionsTable createAlias(String alias) {
    return $MissionSessionsTable(attachedDatabase, alias);
  }
}

class MissionSessionRow extends DataClass
    implements Insertable<MissionSessionRow> {
  final int id;
  final int alarmId;
  final String exercise;
  final int repTarget;
  final int repsCompleted;
  final DateTime startedAt;
  final int durationMs;
  final String outcome;
  const MissionSessionRow({
    required this.id,
    required this.alarmId,
    required this.exercise,
    required this.repTarget,
    required this.repsCompleted,
    required this.startedAt,
    required this.durationMs,
    required this.outcome,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['alarm_id'] = Variable<int>(alarmId);
    map['exercise'] = Variable<String>(exercise);
    map['rep_target'] = Variable<int>(repTarget);
    map['reps_completed'] = Variable<int>(repsCompleted);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['duration_ms'] = Variable<int>(durationMs);
    map['outcome'] = Variable<String>(outcome);
    return map;
  }

  MissionSessionsCompanion toCompanion(bool nullToAbsent) {
    return MissionSessionsCompanion(
      id: Value(id),
      alarmId: Value(alarmId),
      exercise: Value(exercise),
      repTarget: Value(repTarget),
      repsCompleted: Value(repsCompleted),
      startedAt: Value(startedAt),
      durationMs: Value(durationMs),
      outcome: Value(outcome),
    );
  }

  factory MissionSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MissionSessionRow(
      id: serializer.fromJson<int>(json['id']),
      alarmId: serializer.fromJson<int>(json['alarmId']),
      exercise: serializer.fromJson<String>(json['exercise']),
      repTarget: serializer.fromJson<int>(json['repTarget']),
      repsCompleted: serializer.fromJson<int>(json['repsCompleted']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      outcome: serializer.fromJson<String>(json['outcome']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'alarmId': serializer.toJson<int>(alarmId),
      'exercise': serializer.toJson<String>(exercise),
      'repTarget': serializer.toJson<int>(repTarget),
      'repsCompleted': serializer.toJson<int>(repsCompleted),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'durationMs': serializer.toJson<int>(durationMs),
      'outcome': serializer.toJson<String>(outcome),
    };
  }

  MissionSessionRow copyWith({
    int? id,
    int? alarmId,
    String? exercise,
    int? repTarget,
    int? repsCompleted,
    DateTime? startedAt,
    int? durationMs,
    String? outcome,
  }) => MissionSessionRow(
    id: id ?? this.id,
    alarmId: alarmId ?? this.alarmId,
    exercise: exercise ?? this.exercise,
    repTarget: repTarget ?? this.repTarget,
    repsCompleted: repsCompleted ?? this.repsCompleted,
    startedAt: startedAt ?? this.startedAt,
    durationMs: durationMs ?? this.durationMs,
    outcome: outcome ?? this.outcome,
  );
  MissionSessionRow copyWithCompanion(MissionSessionsCompanion data) {
    return MissionSessionRow(
      id: data.id.present ? data.id.value : this.id,
      alarmId: data.alarmId.present ? data.alarmId.value : this.alarmId,
      exercise: data.exercise.present ? data.exercise.value : this.exercise,
      repTarget: data.repTarget.present ? data.repTarget.value : this.repTarget,
      repsCompleted: data.repsCompleted.present
          ? data.repsCompleted.value
          : this.repsCompleted,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MissionSessionRow(')
          ..write('id: $id, ')
          ..write('alarmId: $alarmId, ')
          ..write('exercise: $exercise, ')
          ..write('repTarget: $repTarget, ')
          ..write('repsCompleted: $repsCompleted, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('outcome: $outcome')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    alarmId,
    exercise,
    repTarget,
    repsCompleted,
    startedAt,
    durationMs,
    outcome,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MissionSessionRow &&
          other.id == this.id &&
          other.alarmId == this.alarmId &&
          other.exercise == this.exercise &&
          other.repTarget == this.repTarget &&
          other.repsCompleted == this.repsCompleted &&
          other.startedAt == this.startedAt &&
          other.durationMs == this.durationMs &&
          other.outcome == this.outcome);
}

class MissionSessionsCompanion extends UpdateCompanion<MissionSessionRow> {
  final Value<int> id;
  final Value<int> alarmId;
  final Value<String> exercise;
  final Value<int> repTarget;
  final Value<int> repsCompleted;
  final Value<DateTime> startedAt;
  final Value<int> durationMs;
  final Value<String> outcome;
  const MissionSessionsCompanion({
    this.id = const Value.absent(),
    this.alarmId = const Value.absent(),
    this.exercise = const Value.absent(),
    this.repTarget = const Value.absent(),
    this.repsCompleted = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.outcome = const Value.absent(),
  });
  MissionSessionsCompanion.insert({
    this.id = const Value.absent(),
    required int alarmId,
    required String exercise,
    required int repTarget,
    required int repsCompleted,
    required DateTime startedAt,
    required int durationMs,
    required String outcome,
  }) : alarmId = Value(alarmId),
       exercise = Value(exercise),
       repTarget = Value(repTarget),
       repsCompleted = Value(repsCompleted),
       startedAt = Value(startedAt),
       durationMs = Value(durationMs),
       outcome = Value(outcome);
  static Insertable<MissionSessionRow> custom({
    Expression<int>? id,
    Expression<int>? alarmId,
    Expression<String>? exercise,
    Expression<int>? repTarget,
    Expression<int>? repsCompleted,
    Expression<DateTime>? startedAt,
    Expression<int>? durationMs,
    Expression<String>? outcome,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (alarmId != null) 'alarm_id': alarmId,
      if (exercise != null) 'exercise': exercise,
      if (repTarget != null) 'rep_target': repTarget,
      if (repsCompleted != null) 'reps_completed': repsCompleted,
      if (startedAt != null) 'started_at': startedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (outcome != null) 'outcome': outcome,
    });
  }

  MissionSessionsCompanion copyWith({
    Value<int>? id,
    Value<int>? alarmId,
    Value<String>? exercise,
    Value<int>? repTarget,
    Value<int>? repsCompleted,
    Value<DateTime>? startedAt,
    Value<int>? durationMs,
    Value<String>? outcome,
  }) {
    return MissionSessionsCompanion(
      id: id ?? this.id,
      alarmId: alarmId ?? this.alarmId,
      exercise: exercise ?? this.exercise,
      repTarget: repTarget ?? this.repTarget,
      repsCompleted: repsCompleted ?? this.repsCompleted,
      startedAt: startedAt ?? this.startedAt,
      durationMs: durationMs ?? this.durationMs,
      outcome: outcome ?? this.outcome,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (alarmId.present) {
      map['alarm_id'] = Variable<int>(alarmId.value);
    }
    if (exercise.present) {
      map['exercise'] = Variable<String>(exercise.value);
    }
    if (repTarget.present) {
      map['rep_target'] = Variable<int>(repTarget.value);
    }
    if (repsCompleted.present) {
      map['reps_completed'] = Variable<int>(repsCompleted.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MissionSessionsCompanion(')
          ..write('id: $id, ')
          ..write('alarmId: $alarmId, ')
          ..write('exercise: $exercise, ')
          ..write('repTarget: $repTarget, ')
          ..write('repsCompleted: $repsCompleted, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('outcome: $outcome')
          ..write(')'))
        .toString();
  }
}

class $SettingsRowsTable extends SettingsRows
    with TableInfo<$SettingsRowsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsRowsTable createAlias(String alias) {
    return $SettingsRowsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsRowsCompanion toCompanion(bool nullToAbsent) {
    return SettingsRowsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsRowsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsRowsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsRowsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsRowsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsRowsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsRowsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsRowsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ReveilleDatabase extends GeneratedDatabase {
  _$ReveilleDatabase(QueryExecutor e) : super(e);
  $ReveilleDatabaseManager get managers => $ReveilleDatabaseManager(this);
  late final $AlarmsTable alarms = $AlarmsTable(this);
  late final $MissionSessionsTable missionSessions = $MissionSessionsTable(
    this,
  );
  late final $SettingsRowsTable settingsRows = $SettingsRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    alarms,
    missionSessions,
    settingsRows,
  ];
}

typedef $$AlarmsTableCreateCompanionBuilder =
    AlarmsCompanion Function({
      Value<int> id,
      required int hour,
      required int minute,
      Value<String> repeatDays,
      Value<String> label,
      Value<bool> enabled,
      Value<String> exercise,
      Value<int> repTarget,
      Value<String> soundAsset,
      Value<int> volumePercent,
      Value<bool> vibrate,
    });
typedef $$AlarmsTableUpdateCompanionBuilder =
    AlarmsCompanion Function({
      Value<int> id,
      Value<int> hour,
      Value<int> minute,
      Value<String> repeatDays,
      Value<String> label,
      Value<bool> enabled,
      Value<String> exercise,
      Value<int> repTarget,
      Value<String> soundAsset,
      Value<int> volumePercent,
      Value<bool> vibrate,
    });

class $$AlarmsTableFilterComposer
    extends Composer<_$ReveilleDatabase, $AlarmsTable> {
  $$AlarmsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hour => $composableBuilder(
    column: $table.hour,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exercise => $composableBuilder(
    column: $table.exercise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repTarget => $composableBuilder(
    column: $table.repTarget,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get soundAsset => $composableBuilder(
    column: $table.soundAsset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get volumePercent => $composableBuilder(
    column: $table.volumePercent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get vibrate => $composableBuilder(
    column: $table.vibrate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlarmsTableOrderingComposer
    extends Composer<_$ReveilleDatabase, $AlarmsTable> {
  $$AlarmsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hour => $composableBuilder(
    column: $table.hour,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exercise => $composableBuilder(
    column: $table.exercise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repTarget => $composableBuilder(
    column: $table.repTarget,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get soundAsset => $composableBuilder(
    column: $table.soundAsset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get volumePercent => $composableBuilder(
    column: $table.volumePercent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get vibrate => $composableBuilder(
    column: $table.vibrate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlarmsTableAnnotationComposer
    extends Composer<_$ReveilleDatabase, $AlarmsTable> {
  $$AlarmsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get hour =>
      $composableBuilder(column: $table.hour, builder: (column) => column);

  GeneratedColumn<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => column);

  GeneratedColumn<String> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get exercise =>
      $composableBuilder(column: $table.exercise, builder: (column) => column);

  GeneratedColumn<int> get repTarget =>
      $composableBuilder(column: $table.repTarget, builder: (column) => column);

  GeneratedColumn<String> get soundAsset => $composableBuilder(
    column: $table.soundAsset,
    builder: (column) => column,
  );

  GeneratedColumn<int> get volumePercent => $composableBuilder(
    column: $table.volumePercent,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get vibrate =>
      $composableBuilder(column: $table.vibrate, builder: (column) => column);
}

class $$AlarmsTableTableManager
    extends
        RootTableManager<
          _$ReveilleDatabase,
          $AlarmsTable,
          AlarmRow,
          $$AlarmsTableFilterComposer,
          $$AlarmsTableOrderingComposer,
          $$AlarmsTableAnnotationComposer,
          $$AlarmsTableCreateCompanionBuilder,
          $$AlarmsTableUpdateCompanionBuilder,
          (
            AlarmRow,
            BaseReferences<_$ReveilleDatabase, $AlarmsTable, AlarmRow>,
          ),
          AlarmRow,
          PrefetchHooks Function()
        > {
  $$AlarmsTableTableManager(_$ReveilleDatabase db, $AlarmsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlarmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlarmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlarmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> hour = const Value.absent(),
                Value<int> minute = const Value.absent(),
                Value<String> repeatDays = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String> exercise = const Value.absent(),
                Value<int> repTarget = const Value.absent(),
                Value<String> soundAsset = const Value.absent(),
                Value<int> volumePercent = const Value.absent(),
                Value<bool> vibrate = const Value.absent(),
              }) => AlarmsCompanion(
                id: id,
                hour: hour,
                minute: minute,
                repeatDays: repeatDays,
                label: label,
                enabled: enabled,
                exercise: exercise,
                repTarget: repTarget,
                soundAsset: soundAsset,
                volumePercent: volumePercent,
                vibrate: vibrate,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int hour,
                required int minute,
                Value<String> repeatDays = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String> exercise = const Value.absent(),
                Value<int> repTarget = const Value.absent(),
                Value<String> soundAsset = const Value.absent(),
                Value<int> volumePercent = const Value.absent(),
                Value<bool> vibrate = const Value.absent(),
              }) => AlarmsCompanion.insert(
                id: id,
                hour: hour,
                minute: minute,
                repeatDays: repeatDays,
                label: label,
                enabled: enabled,
                exercise: exercise,
                repTarget: repTarget,
                soundAsset: soundAsset,
                volumePercent: volumePercent,
                vibrate: vibrate,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlarmsTableProcessedTableManager =
    ProcessedTableManager<
      _$ReveilleDatabase,
      $AlarmsTable,
      AlarmRow,
      $$AlarmsTableFilterComposer,
      $$AlarmsTableOrderingComposer,
      $$AlarmsTableAnnotationComposer,
      $$AlarmsTableCreateCompanionBuilder,
      $$AlarmsTableUpdateCompanionBuilder,
      (AlarmRow, BaseReferences<_$ReveilleDatabase, $AlarmsTable, AlarmRow>),
      AlarmRow,
      PrefetchHooks Function()
    >;
typedef $$MissionSessionsTableCreateCompanionBuilder =
    MissionSessionsCompanion Function({
      Value<int> id,
      required int alarmId,
      required String exercise,
      required int repTarget,
      required int repsCompleted,
      required DateTime startedAt,
      required int durationMs,
      required String outcome,
    });
typedef $$MissionSessionsTableUpdateCompanionBuilder =
    MissionSessionsCompanion Function({
      Value<int> id,
      Value<int> alarmId,
      Value<String> exercise,
      Value<int> repTarget,
      Value<int> repsCompleted,
      Value<DateTime> startedAt,
      Value<int> durationMs,
      Value<String> outcome,
    });

class $$MissionSessionsTableFilterComposer
    extends Composer<_$ReveilleDatabase, $MissionSessionsTable> {
  $$MissionSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get alarmId => $composableBuilder(
    column: $table.alarmId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exercise => $composableBuilder(
    column: $table.exercise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repTarget => $composableBuilder(
    column: $table.repTarget,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repsCompleted => $composableBuilder(
    column: $table.repsCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MissionSessionsTableOrderingComposer
    extends Composer<_$ReveilleDatabase, $MissionSessionsTable> {
  $$MissionSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get alarmId => $composableBuilder(
    column: $table.alarmId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exercise => $composableBuilder(
    column: $table.exercise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repTarget => $composableBuilder(
    column: $table.repTarget,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repsCompleted => $composableBuilder(
    column: $table.repsCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MissionSessionsTableAnnotationComposer
    extends Composer<_$ReveilleDatabase, $MissionSessionsTable> {
  $$MissionSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get alarmId =>
      $composableBuilder(column: $table.alarmId, builder: (column) => column);

  GeneratedColumn<String> get exercise =>
      $composableBuilder(column: $table.exercise, builder: (column) => column);

  GeneratedColumn<int> get repTarget =>
      $composableBuilder(column: $table.repTarget, builder: (column) => column);

  GeneratedColumn<int> get repsCompleted => $composableBuilder(
    column: $table.repsCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);
}

class $$MissionSessionsTableTableManager
    extends
        RootTableManager<
          _$ReveilleDatabase,
          $MissionSessionsTable,
          MissionSessionRow,
          $$MissionSessionsTableFilterComposer,
          $$MissionSessionsTableOrderingComposer,
          $$MissionSessionsTableAnnotationComposer,
          $$MissionSessionsTableCreateCompanionBuilder,
          $$MissionSessionsTableUpdateCompanionBuilder,
          (
            MissionSessionRow,
            BaseReferences<
              _$ReveilleDatabase,
              $MissionSessionsTable,
              MissionSessionRow
            >,
          ),
          MissionSessionRow,
          PrefetchHooks Function()
        > {
  $$MissionSessionsTableTableManager(
    _$ReveilleDatabase db,
    $MissionSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MissionSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MissionSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MissionSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> alarmId = const Value.absent(),
                Value<String> exercise = const Value.absent(),
                Value<int> repTarget = const Value.absent(),
                Value<int> repsCompleted = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> outcome = const Value.absent(),
              }) => MissionSessionsCompanion(
                id: id,
                alarmId: alarmId,
                exercise: exercise,
                repTarget: repTarget,
                repsCompleted: repsCompleted,
                startedAt: startedAt,
                durationMs: durationMs,
                outcome: outcome,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int alarmId,
                required String exercise,
                required int repTarget,
                required int repsCompleted,
                required DateTime startedAt,
                required int durationMs,
                required String outcome,
              }) => MissionSessionsCompanion.insert(
                id: id,
                alarmId: alarmId,
                exercise: exercise,
                repTarget: repTarget,
                repsCompleted: repsCompleted,
                startedAt: startedAt,
                durationMs: durationMs,
                outcome: outcome,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MissionSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$ReveilleDatabase,
      $MissionSessionsTable,
      MissionSessionRow,
      $$MissionSessionsTableFilterComposer,
      $$MissionSessionsTableOrderingComposer,
      $$MissionSessionsTableAnnotationComposer,
      $$MissionSessionsTableCreateCompanionBuilder,
      $$MissionSessionsTableUpdateCompanionBuilder,
      (
        MissionSessionRow,
        BaseReferences<
          _$ReveilleDatabase,
          $MissionSessionsTable,
          MissionSessionRow
        >,
      ),
      MissionSessionRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsRowsTableCreateCompanionBuilder =
    SettingsRowsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SettingsRowsTableUpdateCompanionBuilder =
    SettingsRowsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SettingsRowsTableFilterComposer
    extends Composer<_$ReveilleDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsRowsTableOrderingComposer
    extends Composer<_$ReveilleDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsRowsTableAnnotationComposer
    extends Composer<_$ReveilleDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsRowsTableTableManager
    extends
        RootTableManager<
          _$ReveilleDatabase,
          $SettingsRowsTable,
          SettingRow,
          $$SettingsRowsTableFilterComposer,
          $$SettingsRowsTableOrderingComposer,
          $$SettingsRowsTableAnnotationComposer,
          $$SettingsRowsTableCreateCompanionBuilder,
          $$SettingsRowsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$ReveilleDatabase, $SettingsRowsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsRowsTableTableManager(
    _$ReveilleDatabase db,
    $SettingsRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettingsRowsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SettingsRowsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$ReveilleDatabase,
      $SettingsRowsTable,
      SettingRow,
      $$SettingsRowsTableFilterComposer,
      $$SettingsRowsTableOrderingComposer,
      $$SettingsRowsTableAnnotationComposer,
      $$SettingsRowsTableCreateCompanionBuilder,
      $$SettingsRowsTableUpdateCompanionBuilder,
      (
        SettingRow,
        BaseReferences<_$ReveilleDatabase, $SettingsRowsTable, SettingRow>,
      ),
      SettingRow,
      PrefetchHooks Function()
    >;

class $ReveilleDatabaseManager {
  final _$ReveilleDatabase _db;
  $ReveilleDatabaseManager(this._db);
  $$AlarmsTableTableManager get alarms =>
      $$AlarmsTableTableManager(_db, _db.alarms);
  $$MissionSessionsTableTableManager get missionSessions =>
      $$MissionSessionsTableTableManager(_db, _db.missionSessions);
  $$SettingsRowsTableTableManager get settingsRows =>
      $$SettingsRowsTableTableManager(_db, _db.settingsRows);
}
