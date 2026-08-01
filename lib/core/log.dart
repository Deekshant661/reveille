import 'dart:developer' as developer;

/// Severity of a log record.
///
/// Values map onto the `dart:developer` convention, which is the same scale
/// `package:logging` uses, so records read sensibly in DevTools without any
/// extra configuration.
enum LogLevel {
  debug(500, 'DEBUG'),
  info(800, 'INFO'),
  warn(900, 'WARN'),
  error(1000, 'ERROR');

  const LogLevel(this.value, this.label);

  /// The numeric level `dart:developer` sorts and filters by.
  final int value;

  /// Short human-readable tag, used as the prefix in the emitted message.
  final String label;
}

/// The only logging entry point in the app. `print` is banned outright — the
/// `avoid_print` lint is set to `error` and `tool/verify.sh` greps for it.
///
/// Why a wrapper rather than `package:logging` or `debugPrint`: this is an app
/// with no analytics and no crash reporting by design, so logs never leave the
/// device and exist purely for development and for the Phase 5 tuning work.
/// That makes two properties matter more than features.
///
/// First, **it must vanish in release.** Every method returns immediately in a
/// product build, so no log message survives into a shipped binary — nothing to
/// leak through logcat on a user's phone, and nothing to slow down the pose
/// loop, which runs at camera framerate and cannot afford string formatting on
/// the hot path.
///
/// Second, **it must not drag Flutter into pure Dart.** `kReleaseMode` would
/// mean importing `package:flutter/foundation.dart`, and `lib/domain/` is
/// required to have zero Flutter imports. `bool.fromEnvironment('dart.vm.product')`
/// is a compile-time constant the Dart VM and AOT compiler both define, so the
/// release check is const-folded and the dead branch is tree-shaken away.
abstract final class AppLog {
  /// True in a release (product) build. Compile-time constant, so the guards
  /// below fold away rather than being evaluated at runtime.
  static const bool isRelease = bool.fromEnvironment('dart.vm.product');

  /// Verbose detail. Frame-level tracing, state machine transitions.
  static void debug(String message, {String? name}) =>
      _emit(LogLevel.debug, message, name: name);

  /// Notable lifecycle events: an alarm scheduled, a mission started.
  static void info(String message, {String? name}) =>
      _emit(LogLevel.info, message, name: name);

  /// Something recoverable went wrong, or an invariant looks suspicious.
  /// Alarm reconciliation discrepancies land here — they are our only
  /// telemetry for OEM alarm killers, and they stay on the device.
  static void warn(String message, {String? name}) =>
      _emit(LogLevel.warn, message, name: name);

  /// A failure the user may notice.
  static void error(
    String message, {
    String? name,
    Object? err,
    StackTrace? stackTrace,
  }) => _emit(
    LogLevel.error,
    message,
    name: name,
    err: err,
    stackTrace: stackTrace,
  );

  static void _emit(
    LogLevel level,
    String message, {
    String? name,
    Object? err,
    StackTrace? stackTrace,
  }) {
    if (isRelease) return;

    final record = LogRecord(
      level: level,
      message: message,
      name: name ?? _defaultName,
      error: err,
      stackTrace: stackTrace,
    );

    final sink = _testSink;
    if (sink != null) {
      sink(record);
      return;
    }

    developer.log(
      record.formatted,
      name: record.name,
      level: level.value,
      error: err,
      stackTrace: stackTrace,
    );
  }

  static const String _defaultName = 'reveille';

  static void Function(LogRecord)? _testSink;

  /// Redirects records to [sink] instead of `dart:developer`.
  ///
  /// `developer.log` writes to a VM service stream that a test cannot read
  /// back, so without this the only assertable property would be "did not
  /// throw". Since every diagnostic in the app funnels through here — including
  /// the alarm reconciliation warnings that are our sole telemetry for OEM
  /// alarm killers — it is worth being able to assert what was actually logged.
  static void captureForTesting(void Function(LogRecord) sink) =>
      _testSink = sink;

  /// Restores normal `dart:developer` output. Call from `tearDown`.
  static void stopCapturing() => _testSink = null;
}

/// One emitted log record. Only constructed in debug builds.
class LogRecord {
  const LogRecord({
    required this.level,
    required this.message,
    required this.name,
    this.error,
    this.stackTrace,
  });

  final LogLevel level;
  final String message;
  final String name;
  final Object? error;
  final StackTrace? stackTrace;

  String get formatted => '[${level.label}] $message';

  @override
  String toString() => '$name: $formatted';
}
