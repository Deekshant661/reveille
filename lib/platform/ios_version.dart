import 'dart:io' show Platform;

/// Whether this device can run Reveille at all.
///
/// AlarmKit arrived in iOS 26 and is the only way a third-party app rings like
/// a real alarm. Below it the app would be a notification, so P3-4 gates the
/// whole tree rather than degrading — see `IosGateScreen`.
///
/// Android is never gated here: its alarm path is `setAlarmClock` plus a
/// full-screen intent, which has worked since long before any version we
/// support.
abstract final class IosVersion {
  /// First version with AlarmKit.
  static const int minimumMajor = 26;

  /// Overridable so the gate is testable off-device. Null means "ask the
  /// platform", which is what every non-test caller gets.
  static String? overrideForTesting;

  /// True when the app must show the gate instead of the alarm list.
  static bool get isUnsupported {
    final version = overrideForTesting;
    if (version == null) {
      if (!Platform.isIOS) return false;
      return _majorOf(Platform.operatingSystemVersion) < minimumMajor;
    }
    return _majorOf(version) < minimumMajor;
  }

  /// Parses the leading major version out of a string like
  /// `"Version 26.1 (Build 23B74)"`.
  ///
  /// An unparseable string returns [minimumMajor] — supported. Gating the app
  /// shut because a version string had an unexpected shape would lock out a
  /// user whose device is fine, and that is the worse of the two errors: a
  /// wrongly-gated user cannot use the app at all, while a wrongly-admitted one
  /// gets a catchable `PlatformException` from AlarmKit.
  static int _majorOf(String raw) {
    final match = RegExp(r'(\d+)').firstMatch(raw);
    if (match == null) return minimumMajor;
    return int.tryParse(match.group(1)!) ?? minimumMajor;
  }
}
