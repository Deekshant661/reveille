import 'package:flutter/services.dart';

import '../core/log.dart';
import '../core/result.dart';
import '../domain/models/alarm.dart';

/// Why a `schedule` call did not succeed.
///
/// Typed rather than left as the raw `reason` string from the platform,
/// because two of these are permission states the wizard has to route on, not
/// errors to display. Deriving the enum at the boundary means the rest of the
/// app can switch exhaustively and the analyzer will catch a missed case.
enum AlarmFailure {
  /// The OS will not accept exact alarms from us. Send the user to the
  /// `SCHEDULE_EXACT_ALARM` settings screen.
  exactAlarmDenied,

  /// Full-screen intent is not permitted. The alarm will still ring as a
  /// heads-up notification, so this is a degradation rather than a failure.
  fsiDenied,

  /// Anything else, including a malformed reply.
  unknown;

  /// Maps the stable `reason` strings in docs/05_NATIVE_CONTRACTS.md.
  static AlarmFailure fromReason(String? reason) => switch (reason) {
    'exact_alarm_denied' => AlarmFailure.exactAlarmDenied,
    'fsi_denied' => AlarmFailure.fsiDenied,
    _ => AlarmFailure.unknown,
  };

  /// The alarm still makes noise, so the user still wakes up.
  bool get isDegradationNotFailure => this == AlarmFailure.fsiDenied;
}

/// Dart side of `dev.reveille/alarm`.
///
/// The **only** place the alarm `MethodChannel` is touched — CLAUDE.md confines
/// channels to `lib/platform/`. Every method returns a [Result] rather than
/// throwing: the failures here are expected, enumerable permission states, and
/// an exception invites a bare `catch` that swallows one. A swallowed alarm
/// failure is a user who does not wake up.
class AlarmChannel {
  const AlarmChannel([this._channel = const MethodChannel(channelName)]);

  final MethodChannel _channel;

  static const String channelName = 'dev.reveille/alarm';

  /// Registers [alarm] to fire at [triggerAt].
  ///
  /// [triggerAt] is passed as absolute epoch milliseconds in UTC and is
  /// computed by `domain/scheduling/next_occurrence.dart`, not here. Deriving
  /// the fire time at the channel boundary would put the DST logic somewhere
  /// unit tests cannot reach it.
  Future<Result<void, AlarmFailure>> schedule(
    Alarm alarm,
    DateTime triggerAt,
  ) async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'schedule',
        <String, Object?>{
          'id': alarm.id,
          'triggerAtMs': triggerAt.toUtc().millisecondsSinceEpoch,
          'label': alarm.label,
          'soundAsset': alarm.soundAsset,
          'volumePercent': alarm.volumePercent,
          'vibrate': alarm.vibrate,
          'exercise': alarm.mission.exercise.wireName,
          'repTarget': alarm.mission.repTarget,
          // Extension to the documented contract — see DECISIONS.md (P1-7).
          // The native mirror needs the repeat rule so AlarmReceiver can roll
          // a repeating alarm forward at fire time; without it a mission the
          // user aborts loses the alarm permanently.
          'repeatDays': alarm.repeat.isoDays,
        },
      );

      if (reply?['scheduled'] == true) {
        return const Ok<void, AlarmFailure>(null);
      }

      final failure = AlarmFailure.fromReason(reply?['reason'] as String?);
      AppLog.warn(
        'Alarm ${alarm.id} not scheduled: ${failure.name}',
        name: 'alarm',
      );
      return Err<void, AlarmFailure>(failure);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'schedule failed for alarm ${alarm.id}',
        name: 'alarm',
        err: e,
        stackTrace: s,
      );
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    } on MissingPluginException catch (e) {
      // Happens in a widget test with no native side attached, and on a
      // platform where the channel is not implemented. Not worth crashing.
      AppLog.warn('Alarm channel unavailable: $e', name: 'alarm');
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    }
  }

  Future<Result<void, AlarmFailure>> cancel(int id) async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'cancel',
        <String, Object?>{'id': id},
      );
      return reply?['cancelled'] == true
          ? const Ok<void, AlarmFailure>(null)
          : const Err<void, AlarmFailure>(AlarmFailure.unknown);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'cancel failed for $id',
        name: 'alarm',
        err: e,
        stackTrace: s,
      );
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    } on MissingPluginException {
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    }
  }

  /// Ids the OS currently holds.
  ///
  /// Used on every app foreground to reconcile against the database. This is
  /// the main defence against OEM battery managers silently dropping alarms,
  /// so an empty list on failure would be actively dangerous — it would read as
  /// "nothing scheduled" and trigger a full re-register storm, which Huawei's
  /// PowerGenie flags as frequent waking. Failure returns an `Err` instead.
  Future<Result<List<int>, AlarmFailure>> scheduledIds() async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'scheduledIds',
        <String, Object?>{},
      );

      final raw = reply?['ids'];
      if (raw is! List) {
        AppLog.warn('scheduledIds returned no id list', name: 'alarm');
        return const Err<List<int>, AlarmFailure>(AlarmFailure.unknown);
      }

      return Ok<List<int>, AlarmFailure>(raw.whereType<int>().toList());
    } on PlatformException catch (e, s) {
      AppLog.error('scheduledIds failed', name: 'alarm', err: e, stackTrace: s);
      return const Err<List<int>, AlarmFailure>(AlarmFailure.unknown);
    } on MissingPluginException {
      return const Err<List<int>, AlarmFailure>(AlarmFailure.unknown);
    }
  }

  /// Stops the alarm: audio, wake lock, notification, and `RingActivity`.
  ///
  /// Called when a mission completes or is aborted. Must be robust — if this
  /// silently fails the alarm keeps ringing with no way to stop it.
  Future<Result<void, AlarmFailure>> dismiss({
    required int id,
    required bool completed,
    required int repsDone,
  }) async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'dismiss',
        <String, Object?>{
          'id': id,
          'completed': completed,
          'repsDone': repsDone,
        },
      );
      return reply?['ok'] == true
          ? const Ok<void, AlarmFailure>(null)
          : const Err<void, AlarmFailure>(AlarmFailure.unknown);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'dismiss failed for $id',
        name: 'alarm',
        err: e,
        stackTrace: s,
      );
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    } on MissingPluginException {
      return const Err<void, AlarmFailure>(AlarmFailure.unknown);
    }
  }
}
