import 'package:flutter/services.dart';

import '../core/log.dart';
import '../core/result.dart';

/// Manufacturer profiles with bespoke autostart instructions.
///
/// Resolved natively from `Build.MANUFACTURER` lowercased. These seven are the
/// vendors whose battery managers are known to kill background apps and drop
/// alarms; everything else gets [generic].
enum OemProfile {
  xiaomi,
  samsung,
  huawei,
  oppo,
  vivo,
  oneplus,
  realme,
  generic;

  /// Maps the string the native side sends. Unknown values fall back to
  /// [generic] rather than throwing — a phone from a vendor we have never
  /// heard of must still get through onboarding.
  static OemProfile fromWire(String? name) {
    for (final p in OemProfile.values) {
      if (p.name == name) return p;
    }
    return OemProfile.generic;
  }

  /// Whether this vendor needs the bespoke autostart step at all.
  bool get needsAutostartStep => this != OemProfile.generic;
}

/// A permission the wizard walks through, in the order it asks.
///
/// Ordered cheapest-and-most-standard first. Camera and notifications are
/// familiar system dialogs; the last three are settings-screen round trips that
/// need explaining, and asking for those first would read as alarming.
enum PermissionKind {
  camera,
  notifications,
  exactAlarm,
  fullScreenIntent,
  batteryExemption,
  oemAutostart;

  /// The `target` string `openSettings` expects, per
  /// docs/05_NATIVE_CONTRACTS.md.
  String get settingsTarget => switch (this) {
    PermissionKind.camera => 'app_settings',
    PermissionKind.notifications => 'app_settings',
    PermissionKind.exactAlarm => 'exact_alarm',
    PermissionKind.fullScreenIntent => 'fsi',
    PermissionKind.batteryExemption => 'battery',
    PermissionKind.oemAutostart => 'oem_autostart',
  };

  /// Whether skipping this one still leaves a working alarm.
  ///
  /// Only the camera is truly fatal — without it there is no way to complete a
  /// mission and therefore no way to silence the alarm. The others degrade:
  /// the alarm may be late, or may not take over the screen, but it still
  /// rings. The wizard says so rather than pretending everything is mandatory,
  /// because a user who is told everything is critical stops believing any of
  /// it.
  bool get isRequired => this == PermissionKind.camera;
}

/// The current grant state of everything the wizard cares about.
class PermissionStatus {
  const PermissionStatus({
    this.camera = false,
    this.notifications = false,
    this.exactAlarm = false,
    this.fullScreenIntent = false,
    this.batteryExempt = false,
    this.manufacturer = '',
    this.oemProfile = OemProfile.generic,
  });

  final bool camera;
  final bool notifications;
  final bool exactAlarm;
  final bool fullScreenIntent;
  final bool batteryExempt;
  final String manufacturer;
  final OemProfile oemProfile;

  bool isGranted(PermissionKind kind) => switch (kind) {
    PermissionKind.camera => camera,
    PermissionKind.notifications => notifications,
    PermissionKind.exactAlarm => exactAlarm,
    PermissionKind.fullScreenIntent => fullScreenIntent,
    PermissionKind.batteryExemption => batteryExempt,
    // There is no API to read an OEM autostart setting. We cannot know, so we
    // never claim to — the step is always shown and always advisory.
    PermissionKind.oemAutostart => false,
  };

  /// Everything the alarm genuinely cannot work without.
  bool get hasEssentials => camera;

  static PermissionStatus fromMap(Map<String, Object?> map) => PermissionStatus(
    camera: map['camera'] == true,
    notifications: map['notifications'] == true,
    exactAlarm: map['exactAlarm'] == true,
    fullScreenIntent: map['fullScreenIntent'] == true,
    batteryExempt: map['batteryExempt'] == true,
    manufacturer: map['manufacturer'] as String? ?? '',
    oemProfile: OemProfile.fromWire(map['oemProfile'] as String?),
  );
}

enum PermissionFailure { unavailable, unknown }

/// Dart side of `dev.reveille/permissions`.
///
/// The only place this channel is touched. Returns [Result] for the same
/// reason the alarm channel does: a denied permission is an expected state the
/// wizard routes on, not an exception to swallow.
class PermissionsChannel {
  const PermissionsChannel([this._channel = const MethodChannel(channelName)]);

  final MethodChannel _channel;

  static const String channelName = 'dev.reveille/permissions';

  Future<Result<PermissionStatus, PermissionFailure>> status() async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>('status');
      if (reply == null) {
        return const Err<PermissionStatus, PermissionFailure>(
          PermissionFailure.unknown,
        );
      }
      return Ok<PermissionStatus, PermissionFailure>(
        PermissionStatus.fromMap(reply),
      );
    } on PlatformException catch (e, s) {
      AppLog.error(
        'permission status failed',
        name: 'permissions',
        err: e,
        stackTrace: s,
      );
      return const Err<PermissionStatus, PermissionFailure>(
        PermissionFailure.unknown,
      );
    } on MissingPluginException {
      return const Err<PermissionStatus, PermissionFailure>(
        PermissionFailure.unavailable,
      );
    }
  }

  /// Requests [kind]. Returns whether it ended up granted.
  Future<Result<bool, PermissionFailure>> request(PermissionKind kind) async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'request',
        <String, Object?>{'permission': kind.name},
      );
      return Ok<bool, PermissionFailure>(reply?['granted'] == true);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'permission request failed for ${kind.name}',
        name: 'permissions',
        err: e,
        stackTrace: s,
      );
      return const Err<bool, PermissionFailure>(PermissionFailure.unknown);
    } on MissingPluginException {
      return const Err<bool, PermissionFailure>(PermissionFailure.unavailable);
    }
  }

  /// Opens the settings screen for [target].
  Future<Result<bool, PermissionFailure>> openSettings(String target) async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'openSettings',
        <String, Object?>{'target': target},
      );
      return Ok<bool, PermissionFailure>(reply?['opened'] == true);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'openSettings failed for $target',
        name: 'permissions',
        err: e,
        stackTrace: s,
      );
      return const Err<bool, PermissionFailure>(PermissionFailure.unknown);
    } on MissingPluginException {
      return const Err<bool, PermissionFailure>(PermissionFailure.unavailable);
    }
  }
}
