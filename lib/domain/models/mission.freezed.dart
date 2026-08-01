// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mission.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MissionSession {

 int get id; int get alarmId; ExerciseType get exercise; int get repTarget; int get repsCompleted; DateTime get startedAt; Duration get duration; MissionOutcome get outcome;
/// Create a copy of MissionSession
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MissionSessionCopyWith<MissionSession> get copyWith => _$MissionSessionCopyWithImpl<MissionSession>(this as MissionSession, _$identity);

  /// Serializes this MissionSession to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MissionSession&&(identical(other.id, id) || other.id == id)&&(identical(other.alarmId, alarmId) || other.alarmId == alarmId)&&(identical(other.exercise, exercise) || other.exercise == exercise)&&(identical(other.repTarget, repTarget) || other.repTarget == repTarget)&&(identical(other.repsCompleted, repsCompleted) || other.repsCompleted == repsCompleted)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.outcome, outcome) || other.outcome == outcome));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,alarmId,exercise,repTarget,repsCompleted,startedAt,duration,outcome);

@override
String toString() {
  return 'MissionSession(id: $id, alarmId: $alarmId, exercise: $exercise, repTarget: $repTarget, repsCompleted: $repsCompleted, startedAt: $startedAt, duration: $duration, outcome: $outcome)';
}


}

/// @nodoc
abstract mixin class $MissionSessionCopyWith<$Res>  {
  factory $MissionSessionCopyWith(MissionSession value, $Res Function(MissionSession) _then) = _$MissionSessionCopyWithImpl;
@useResult
$Res call({
 int id, int alarmId, ExerciseType exercise, int repTarget, int repsCompleted, DateTime startedAt, Duration duration, MissionOutcome outcome
});




}
/// @nodoc
class _$MissionSessionCopyWithImpl<$Res>
    implements $MissionSessionCopyWith<$Res> {
  _$MissionSessionCopyWithImpl(this._self, this._then);

  final MissionSession _self;
  final $Res Function(MissionSession) _then;

/// Create a copy of MissionSession
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? alarmId = null,Object? exercise = null,Object? repTarget = null,Object? repsCompleted = null,Object? startedAt = null,Object? duration = null,Object? outcome = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,alarmId: null == alarmId ? _self.alarmId : alarmId // ignore: cast_nullable_to_non_nullable
as int,exercise: null == exercise ? _self.exercise : exercise // ignore: cast_nullable_to_non_nullable
as ExerciseType,repTarget: null == repTarget ? _self.repTarget : repTarget // ignore: cast_nullable_to_non_nullable
as int,repsCompleted: null == repsCompleted ? _self.repsCompleted : repsCompleted // ignore: cast_nullable_to_non_nullable
as int,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,duration: null == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as Duration,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as MissionOutcome,
  ));
}

}


/// Adds pattern-matching-related methods to [MissionSession].
extension MissionSessionPatterns on MissionSession {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MissionSession value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MissionSession() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MissionSession value)  $default,){
final _that = this;
switch (_that) {
case _MissionSession():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MissionSession value)?  $default,){
final _that = this;
switch (_that) {
case _MissionSession() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int alarmId,  ExerciseType exercise,  int repTarget,  int repsCompleted,  DateTime startedAt,  Duration duration,  MissionOutcome outcome)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MissionSession() when $default != null:
return $default(_that.id,_that.alarmId,_that.exercise,_that.repTarget,_that.repsCompleted,_that.startedAt,_that.duration,_that.outcome);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int alarmId,  ExerciseType exercise,  int repTarget,  int repsCompleted,  DateTime startedAt,  Duration duration,  MissionOutcome outcome)  $default,) {final _that = this;
switch (_that) {
case _MissionSession():
return $default(_that.id,_that.alarmId,_that.exercise,_that.repTarget,_that.repsCompleted,_that.startedAt,_that.duration,_that.outcome);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int alarmId,  ExerciseType exercise,  int repTarget,  int repsCompleted,  DateTime startedAt,  Duration duration,  MissionOutcome outcome)?  $default,) {final _that = this;
switch (_that) {
case _MissionSession() when $default != null:
return $default(_that.id,_that.alarmId,_that.exercise,_that.repTarget,_that.repsCompleted,_that.startedAt,_that.duration,_that.outcome);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MissionSession extends MissionSession {
  const _MissionSession({required this.id, required this.alarmId, required this.exercise, required this.repTarget, required this.repsCompleted, required this.startedAt, required this.duration, required this.outcome}): super._();
  factory _MissionSession.fromJson(Map<String, dynamic> json) => _$MissionSessionFromJson(json);

@override final  int id;
@override final  int alarmId;
@override final  ExerciseType exercise;
@override final  int repTarget;
@override final  int repsCompleted;
@override final  DateTime startedAt;
@override final  Duration duration;
@override final  MissionOutcome outcome;

/// Create a copy of MissionSession
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MissionSessionCopyWith<_MissionSession> get copyWith => __$MissionSessionCopyWithImpl<_MissionSession>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MissionSessionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MissionSession&&(identical(other.id, id) || other.id == id)&&(identical(other.alarmId, alarmId) || other.alarmId == alarmId)&&(identical(other.exercise, exercise) || other.exercise == exercise)&&(identical(other.repTarget, repTarget) || other.repTarget == repTarget)&&(identical(other.repsCompleted, repsCompleted) || other.repsCompleted == repsCompleted)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.outcome, outcome) || other.outcome == outcome));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,alarmId,exercise,repTarget,repsCompleted,startedAt,duration,outcome);

@override
String toString() {
  return 'MissionSession(id: $id, alarmId: $alarmId, exercise: $exercise, repTarget: $repTarget, repsCompleted: $repsCompleted, startedAt: $startedAt, duration: $duration, outcome: $outcome)';
}


}

/// @nodoc
abstract mixin class _$MissionSessionCopyWith<$Res> implements $MissionSessionCopyWith<$Res> {
  factory _$MissionSessionCopyWith(_MissionSession value, $Res Function(_MissionSession) _then) = __$MissionSessionCopyWithImpl;
@override @useResult
$Res call({
 int id, int alarmId, ExerciseType exercise, int repTarget, int repsCompleted, DateTime startedAt, Duration duration, MissionOutcome outcome
});




}
/// @nodoc
class __$MissionSessionCopyWithImpl<$Res>
    implements _$MissionSessionCopyWith<$Res> {
  __$MissionSessionCopyWithImpl(this._self, this._then);

  final _MissionSession _self;
  final $Res Function(_MissionSession) _then;

/// Create a copy of MissionSession
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? alarmId = null,Object? exercise = null,Object? repTarget = null,Object? repsCompleted = null,Object? startedAt = null,Object? duration = null,Object? outcome = null,}) {
  return _then(_MissionSession(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,alarmId: null == alarmId ? _self.alarmId : alarmId // ignore: cast_nullable_to_non_nullable
as int,exercise: null == exercise ? _self.exercise : exercise // ignore: cast_nullable_to_non_nullable
as ExerciseType,repTarget: null == repTarget ? _self.repTarget : repTarget // ignore: cast_nullable_to_non_nullable
as int,repsCompleted: null == repsCompleted ? _self.repsCompleted : repsCompleted // ignore: cast_nullable_to_non_nullable
as int,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,duration: null == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as Duration,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as MissionOutcome,
  ));
}


}


/// @nodoc
mixin _$WireLandmark {

 double get x; double get y; double get confidence;
/// Create a copy of WireLandmark
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WireLandmarkCopyWith<WireLandmark> get copyWith => _$WireLandmarkCopyWithImpl<WireLandmark>(this as WireLandmark, _$identity);

  /// Serializes this WireLandmark to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WireLandmark&&(identical(other.x, x) || other.x == x)&&(identical(other.y, y) || other.y == y)&&(identical(other.confidence, confidence) || other.confidence == confidence));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,x,y,confidence);

@override
String toString() {
  return 'WireLandmark(x: $x, y: $y, confidence: $confidence)';
}


}

/// @nodoc
abstract mixin class $WireLandmarkCopyWith<$Res>  {
  factory $WireLandmarkCopyWith(WireLandmark value, $Res Function(WireLandmark) _then) = _$WireLandmarkCopyWithImpl;
@useResult
$Res call({
 double x, double y, double confidence
});




}
/// @nodoc
class _$WireLandmarkCopyWithImpl<$Res>
    implements $WireLandmarkCopyWith<$Res> {
  _$WireLandmarkCopyWithImpl(this._self, this._then);

  final WireLandmark _self;
  final $Res Function(WireLandmark) _then;

/// Create a copy of WireLandmark
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? x = null,Object? y = null,Object? confidence = null,}) {
  return _then(_self.copyWith(
x: null == x ? _self.x : x // ignore: cast_nullable_to_non_nullable
as double,y: null == y ? _self.y : y // ignore: cast_nullable_to_non_nullable
as double,confidence: null == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [WireLandmark].
extension WireLandmarkPatterns on WireLandmark {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WireLandmark value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WireLandmark() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WireLandmark value)  $default,){
final _that = this;
switch (_that) {
case _WireLandmark():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WireLandmark value)?  $default,){
final _that = this;
switch (_that) {
case _WireLandmark() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double x,  double y,  double confidence)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WireLandmark() when $default != null:
return $default(_that.x,_that.y,_that.confidence);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double x,  double y,  double confidence)  $default,) {final _that = this;
switch (_that) {
case _WireLandmark():
return $default(_that.x,_that.y,_that.confidence);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double x,  double y,  double confidence)?  $default,) {final _that = this;
switch (_that) {
case _WireLandmark() when $default != null:
return $default(_that.x,_that.y,_that.confidence);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _WireLandmark implements WireLandmark {
  const _WireLandmark({required this.x, required this.y, required this.confidence});
  factory _WireLandmark.fromJson(Map<String, dynamic> json) => _$WireLandmarkFromJson(json);

@override final  double x;
@override final  double y;
@override final  double confidence;

/// Create a copy of WireLandmark
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WireLandmarkCopyWith<_WireLandmark> get copyWith => __$WireLandmarkCopyWithImpl<_WireLandmark>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$WireLandmarkToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _WireLandmark&&(identical(other.x, x) || other.x == x)&&(identical(other.y, y) || other.y == y)&&(identical(other.confidence, confidence) || other.confidence == confidence));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,x,y,confidence);

@override
String toString() {
  return 'WireLandmark(x: $x, y: $y, confidence: $confidence)';
}


}

/// @nodoc
abstract mixin class _$WireLandmarkCopyWith<$Res> implements $WireLandmarkCopyWith<$Res> {
  factory _$WireLandmarkCopyWith(_WireLandmark value, $Res Function(_WireLandmark) _then) = __$WireLandmarkCopyWithImpl;
@override @useResult
$Res call({
 double x, double y, double confidence
});




}
/// @nodoc
class __$WireLandmarkCopyWithImpl<$Res>
    implements _$WireLandmarkCopyWith<$Res> {
  __$WireLandmarkCopyWithImpl(this._self, this._then);

  final _WireLandmark _self;
  final $Res Function(_WireLandmark) _then;

/// Create a copy of WireLandmark
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? x = null,Object? y = null,Object? confidence = null,}) {
  return _then(_WireLandmark(
x: null == x ? _self.x : x // ignore: cast_nullable_to_non_nullable
as double,y: null == y ? _self.y : y // ignore: cast_nullable_to_non_nullable
as double,confidence: null == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

// dart format on
