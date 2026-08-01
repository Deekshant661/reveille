// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'alarm.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Repeat {

 Set<Weekday> get days;
/// Create a copy of Repeat
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RepeatCopyWith<Repeat> get copyWith => _$RepeatCopyWithImpl<Repeat>(this as Repeat, _$identity);

  /// Serializes this Repeat to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Repeat&&const DeepCollectionEquality().equals(other.days, days));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(days));

@override
String toString() {
  return 'Repeat(days: $days)';
}


}

/// @nodoc
abstract mixin class $RepeatCopyWith<$Res>  {
  factory $RepeatCopyWith(Repeat value, $Res Function(Repeat) _then) = _$RepeatCopyWithImpl;
@useResult
$Res call({
 Set<Weekday> days
});




}
/// @nodoc
class _$RepeatCopyWithImpl<$Res>
    implements $RepeatCopyWith<$Res> {
  _$RepeatCopyWithImpl(this._self, this._then);

  final Repeat _self;
  final $Res Function(Repeat) _then;

/// Create a copy of Repeat
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? days = null,}) {
  return _then(_self.copyWith(
days: null == days ? _self.days : days // ignore: cast_nullable_to_non_nullable
as Set<Weekday>,
  ));
}

}


/// Adds pattern-matching-related methods to [Repeat].
extension RepeatPatterns on Repeat {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Repeat value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Repeat() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Repeat value)  $default,){
final _that = this;
switch (_that) {
case _Repeat():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Repeat value)?  $default,){
final _that = this;
switch (_that) {
case _Repeat() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Set<Weekday> days)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Repeat() when $default != null:
return $default(_that.days);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Set<Weekday> days)  $default,) {final _that = this;
switch (_that) {
case _Repeat():
return $default(_that.days);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Set<Weekday> days)?  $default,) {final _that = this;
switch (_that) {
case _Repeat() when $default != null:
return $default(_that.days);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Repeat extends Repeat {
  const _Repeat({final  Set<Weekday> days = const <Weekday>{}}): _days = days,super._();
  factory _Repeat.fromJson(Map<String, dynamic> json) => _$RepeatFromJson(json);

 final  Set<Weekday> _days;
@override@JsonKey() Set<Weekday> get days {
  if (_days is EqualUnmodifiableSetView) return _days;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_days);
}


/// Create a copy of Repeat
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RepeatCopyWith<_Repeat> get copyWith => __$RepeatCopyWithImpl<_Repeat>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RepeatToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Repeat&&const DeepCollectionEquality().equals(other._days, _days));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_days));

@override
String toString() {
  return 'Repeat(days: $days)';
}


}

/// @nodoc
abstract mixin class _$RepeatCopyWith<$Res> implements $RepeatCopyWith<$Res> {
  factory _$RepeatCopyWith(_Repeat value, $Res Function(_Repeat) _then) = __$RepeatCopyWithImpl;
@override @useResult
$Res call({
 Set<Weekday> days
});




}
/// @nodoc
class __$RepeatCopyWithImpl<$Res>
    implements _$RepeatCopyWith<$Res> {
  __$RepeatCopyWithImpl(this._self, this._then);

  final _Repeat _self;
  final $Res Function(_Repeat) _then;

/// Create a copy of Repeat
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? days = null,}) {
  return _then(_Repeat(
days: null == days ? _self._days : days // ignore: cast_nullable_to_non_nullable
as Set<Weekday>,
  ));
}


}


/// @nodoc
mixin _$MissionConfig {

 ExerciseType get exercise; int get repTarget;
/// Create a copy of MissionConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MissionConfigCopyWith<MissionConfig> get copyWith => _$MissionConfigCopyWithImpl<MissionConfig>(this as MissionConfig, _$identity);

  /// Serializes this MissionConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MissionConfig&&(identical(other.exercise, exercise) || other.exercise == exercise)&&(identical(other.repTarget, repTarget) || other.repTarget == repTarget));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,exercise,repTarget);

@override
String toString() {
  return 'MissionConfig(exercise: $exercise, repTarget: $repTarget)';
}


}

/// @nodoc
abstract mixin class $MissionConfigCopyWith<$Res>  {
  factory $MissionConfigCopyWith(MissionConfig value, $Res Function(MissionConfig) _then) = _$MissionConfigCopyWithImpl;
@useResult
$Res call({
 ExerciseType exercise, int repTarget
});




}
/// @nodoc
class _$MissionConfigCopyWithImpl<$Res>
    implements $MissionConfigCopyWith<$Res> {
  _$MissionConfigCopyWithImpl(this._self, this._then);

  final MissionConfig _self;
  final $Res Function(MissionConfig) _then;

/// Create a copy of MissionConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? exercise = null,Object? repTarget = null,}) {
  return _then(_self.copyWith(
exercise: null == exercise ? _self.exercise : exercise // ignore: cast_nullable_to_non_nullable
as ExerciseType,repTarget: null == repTarget ? _self.repTarget : repTarget // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MissionConfig].
extension MissionConfigPatterns on MissionConfig {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MissionConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MissionConfig() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MissionConfig value)  $default,){
final _that = this;
switch (_that) {
case _MissionConfig():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MissionConfig value)?  $default,){
final _that = this;
switch (_that) {
case _MissionConfig() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ExerciseType exercise,  int repTarget)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MissionConfig() when $default != null:
return $default(_that.exercise,_that.repTarget);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ExerciseType exercise,  int repTarget)  $default,) {final _that = this;
switch (_that) {
case _MissionConfig():
return $default(_that.exercise,_that.repTarget);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ExerciseType exercise,  int repTarget)?  $default,) {final _that = this;
switch (_that) {
case _MissionConfig() when $default != null:
return $default(_that.exercise,_that.repTarget);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MissionConfig extends MissionConfig {
  const _MissionConfig({this.exercise = ExerciseType.squat, this.repTarget = 20}): super._();
  factory _MissionConfig.fromJson(Map<String, dynamic> json) => _$MissionConfigFromJson(json);

@override@JsonKey() final  ExerciseType exercise;
@override@JsonKey() final  int repTarget;

/// Create a copy of MissionConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MissionConfigCopyWith<_MissionConfig> get copyWith => __$MissionConfigCopyWithImpl<_MissionConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MissionConfigToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MissionConfig&&(identical(other.exercise, exercise) || other.exercise == exercise)&&(identical(other.repTarget, repTarget) || other.repTarget == repTarget));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,exercise,repTarget);

@override
String toString() {
  return 'MissionConfig(exercise: $exercise, repTarget: $repTarget)';
}


}

/// @nodoc
abstract mixin class _$MissionConfigCopyWith<$Res> implements $MissionConfigCopyWith<$Res> {
  factory _$MissionConfigCopyWith(_MissionConfig value, $Res Function(_MissionConfig) _then) = __$MissionConfigCopyWithImpl;
@override @useResult
$Res call({
 ExerciseType exercise, int repTarget
});




}
/// @nodoc
class __$MissionConfigCopyWithImpl<$Res>
    implements _$MissionConfigCopyWith<$Res> {
  __$MissionConfigCopyWithImpl(this._self, this._then);

  final _MissionConfig _self;
  final $Res Function(_MissionConfig) _then;

/// Create a copy of MissionConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? exercise = null,Object? repTarget = null,}) {
  return _then(_MissionConfig(
exercise: null == exercise ? _self.exercise : exercise // ignore: cast_nullable_to_non_nullable
as ExerciseType,repTarget: null == repTarget ? _self.repTarget : repTarget // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$Alarm {

 int get id; int get hour; int get minute; Repeat get repeat; String get label; bool get enabled; MissionConfig get mission; String get soundAsset; int get volumePercent; bool get vibrate;
/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AlarmCopyWith<Alarm> get copyWith => _$AlarmCopyWithImpl<Alarm>(this as Alarm, _$identity);

  /// Serializes this Alarm to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Alarm&&(identical(other.id, id) || other.id == id)&&(identical(other.hour, hour) || other.hour == hour)&&(identical(other.minute, minute) || other.minute == minute)&&(identical(other.repeat, repeat) || other.repeat == repeat)&&(identical(other.label, label) || other.label == label)&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.mission, mission) || other.mission == mission)&&(identical(other.soundAsset, soundAsset) || other.soundAsset == soundAsset)&&(identical(other.volumePercent, volumePercent) || other.volumePercent == volumePercent)&&(identical(other.vibrate, vibrate) || other.vibrate == vibrate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,hour,minute,repeat,label,enabled,mission,soundAsset,volumePercent,vibrate);

@override
String toString() {
  return 'Alarm(id: $id, hour: $hour, minute: $minute, repeat: $repeat, label: $label, enabled: $enabled, mission: $mission, soundAsset: $soundAsset, volumePercent: $volumePercent, vibrate: $vibrate)';
}


}

/// @nodoc
abstract mixin class $AlarmCopyWith<$Res>  {
  factory $AlarmCopyWith(Alarm value, $Res Function(Alarm) _then) = _$AlarmCopyWithImpl;
@useResult
$Res call({
 int id, int hour, int minute, Repeat repeat, String label, bool enabled, MissionConfig mission, String soundAsset, int volumePercent, bool vibrate
});


$RepeatCopyWith<$Res> get repeat;$MissionConfigCopyWith<$Res> get mission;

}
/// @nodoc
class _$AlarmCopyWithImpl<$Res>
    implements $AlarmCopyWith<$Res> {
  _$AlarmCopyWithImpl(this._self, this._then);

  final Alarm _self;
  final $Res Function(Alarm) _then;

/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? hour = null,Object? minute = null,Object? repeat = null,Object? label = null,Object? enabled = null,Object? mission = null,Object? soundAsset = null,Object? volumePercent = null,Object? vibrate = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,repeat: null == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as Repeat,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,mission: null == mission ? _self.mission : mission // ignore: cast_nullable_to_non_nullable
as MissionConfig,soundAsset: null == soundAsset ? _self.soundAsset : soundAsset // ignore: cast_nullable_to_non_nullable
as String,volumePercent: null == volumePercent ? _self.volumePercent : volumePercent // ignore: cast_nullable_to_non_nullable
as int,vibrate: null == vibrate ? _self.vibrate : vibrate // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RepeatCopyWith<$Res> get repeat {
  
  return $RepeatCopyWith<$Res>(_self.repeat, (value) {
    return _then(_self.copyWith(repeat: value));
  });
}/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MissionConfigCopyWith<$Res> get mission {
  
  return $MissionConfigCopyWith<$Res>(_self.mission, (value) {
    return _then(_self.copyWith(mission: value));
  });
}
}


/// Adds pattern-matching-related methods to [Alarm].
extension AlarmPatterns on Alarm {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Alarm value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Alarm() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Alarm value)  $default,){
final _that = this;
switch (_that) {
case _Alarm():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Alarm value)?  $default,){
final _that = this;
switch (_that) {
case _Alarm() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int hour,  int minute,  Repeat repeat,  String label,  bool enabled,  MissionConfig mission,  String soundAsset,  int volumePercent,  bool vibrate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Alarm() when $default != null:
return $default(_that.id,_that.hour,_that.minute,_that.repeat,_that.label,_that.enabled,_that.mission,_that.soundAsset,_that.volumePercent,_that.vibrate);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int hour,  int minute,  Repeat repeat,  String label,  bool enabled,  MissionConfig mission,  String soundAsset,  int volumePercent,  bool vibrate)  $default,) {final _that = this;
switch (_that) {
case _Alarm():
return $default(_that.id,_that.hour,_that.minute,_that.repeat,_that.label,_that.enabled,_that.mission,_that.soundAsset,_that.volumePercent,_that.vibrate);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int hour,  int minute,  Repeat repeat,  String label,  bool enabled,  MissionConfig mission,  String soundAsset,  int volumePercent,  bool vibrate)?  $default,) {final _that = this;
switch (_that) {
case _Alarm() when $default != null:
return $default(_that.id,_that.hour,_that.minute,_that.repeat,_that.label,_that.enabled,_that.mission,_that.soundAsset,_that.volumePercent,_that.vibrate);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Alarm extends Alarm {
  const _Alarm({required this.id, required this.hour, required this.minute, this.repeat = Repeat.once, this.label = '', this.enabled = true, this.mission = const MissionConfig(), this.soundAsset = '', this.volumePercent = 100, this.vibrate = true}): super._();
  factory _Alarm.fromJson(Map<String, dynamic> json) => _$AlarmFromJson(json);

@override final  int id;
@override final  int hour;
@override final  int minute;
@override@JsonKey() final  Repeat repeat;
@override@JsonKey() final  String label;
@override@JsonKey() final  bool enabled;
@override@JsonKey() final  MissionConfig mission;
@override@JsonKey() final  String soundAsset;
@override@JsonKey() final  int volumePercent;
@override@JsonKey() final  bool vibrate;

/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AlarmCopyWith<_Alarm> get copyWith => __$AlarmCopyWithImpl<_Alarm>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AlarmToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Alarm&&(identical(other.id, id) || other.id == id)&&(identical(other.hour, hour) || other.hour == hour)&&(identical(other.minute, minute) || other.minute == minute)&&(identical(other.repeat, repeat) || other.repeat == repeat)&&(identical(other.label, label) || other.label == label)&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.mission, mission) || other.mission == mission)&&(identical(other.soundAsset, soundAsset) || other.soundAsset == soundAsset)&&(identical(other.volumePercent, volumePercent) || other.volumePercent == volumePercent)&&(identical(other.vibrate, vibrate) || other.vibrate == vibrate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,hour,minute,repeat,label,enabled,mission,soundAsset,volumePercent,vibrate);

@override
String toString() {
  return 'Alarm(id: $id, hour: $hour, minute: $minute, repeat: $repeat, label: $label, enabled: $enabled, mission: $mission, soundAsset: $soundAsset, volumePercent: $volumePercent, vibrate: $vibrate)';
}


}

/// @nodoc
abstract mixin class _$AlarmCopyWith<$Res> implements $AlarmCopyWith<$Res> {
  factory _$AlarmCopyWith(_Alarm value, $Res Function(_Alarm) _then) = __$AlarmCopyWithImpl;
@override @useResult
$Res call({
 int id, int hour, int minute, Repeat repeat, String label, bool enabled, MissionConfig mission, String soundAsset, int volumePercent, bool vibrate
});


@override $RepeatCopyWith<$Res> get repeat;@override $MissionConfigCopyWith<$Res> get mission;

}
/// @nodoc
class __$AlarmCopyWithImpl<$Res>
    implements _$AlarmCopyWith<$Res> {
  __$AlarmCopyWithImpl(this._self, this._then);

  final _Alarm _self;
  final $Res Function(_Alarm) _then;

/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? hour = null,Object? minute = null,Object? repeat = null,Object? label = null,Object? enabled = null,Object? mission = null,Object? soundAsset = null,Object? volumePercent = null,Object? vibrate = null,}) {
  return _then(_Alarm(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,repeat: null == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as Repeat,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,mission: null == mission ? _self.mission : mission // ignore: cast_nullable_to_non_nullable
as MissionConfig,soundAsset: null == soundAsset ? _self.soundAsset : soundAsset // ignore: cast_nullable_to_non_nullable
as String,volumePercent: null == volumePercent ? _self.volumePercent : volumePercent // ignore: cast_nullable_to_non_nullable
as int,vibrate: null == vibrate ? _self.vibrate : vibrate // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RepeatCopyWith<$Res> get repeat {
  
  return $RepeatCopyWith<$Res>(_self.repeat, (value) {
    return _then(_self.copyWith(repeat: value));
  });
}/// Create a copy of Alarm
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MissionConfigCopyWith<$Res> get mission {
  
  return $MissionConfigCopyWith<$Res>(_self.mission, (value) {
    return _then(_self.copyWith(mission: value));
  });
}
}

// dart format on
