import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/core/log.dart';

void main() {
  late List<LogRecord> captured;

  setUp(() {
    captured = <LogRecord>[];
    AppLog.captureForTesting(captured.add);
  });

  tearDown(AppLog.stopCapturing);

  group('LogLevel', () {
    test('levels ascend and carry an uppercase label', () {
      expect(LogLevel.debug.value, lessThan(LogLevel.info.value));
      expect(LogLevel.info.value, lessThan(LogLevel.warn.value));
      expect(LogLevel.warn.value, lessThan(LogLevel.error.value));

      for (final level in LogLevel.values) {
        expect(level.label, isNotEmpty);
        expect(level.label, level.label.toUpperCase());
      }
    });
  });

  group('AppLog', () {
    test('is not compiled out under test', () {
      // Guards the guard. If this ever flips to true, every assertion below
      // would pass vacuously while proving nothing.
      expect(AppLog.isRelease, isFalse);
    });

    test('records the level it was called at', () {
      AppLog.debug('descending');
      AppLog.info('alarm scheduled');
      AppLog.warn('reconciliation found a missing id');
      AppLog.error('camera bind failed');

      expect(captured.map((r) => r.level), [
        LogLevel.debug,
        LogLevel.info,
        LogLevel.warn,
        LogLevel.error,
      ]);
    });

    test('prefixes the message with the level label', () {
      AppLog.warn('OEM killer suspected');

      expect(captured.single.message, 'OEM killer suspected');
      expect(captured.single.formatted, '[WARN] OEM killer suspected');
    });

    test('defaults the channel name and honours an override', () {
      AppLog.info('no name given');
      AppLog.info('named', name: 'alarm');

      expect(captured.first.name, 'reveille');
      expect(captured.last.name, 'alarm');
    });

    test('error carries the exception and stack trace through', () {
      final cause = StateError('camera unavailable');
      final trace = StackTrace.current;

      AppLog.error('mission engine died', err: cause, stackTrace: trace);

      expect(captured.single.error, same(cause));
      expect(captured.single.stackTrace, same(trace));
      expect(captured.single.level, LogLevel.error);
    });

    test('stopCapturing detaches the sink', () {
      AppLog.stopCapturing();
      AppLog.info('goes to dart:developer, not to us');

      expect(captured, isEmpty);
    });
  });
}
