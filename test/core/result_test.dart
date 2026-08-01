import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/core/result.dart';

/// Stands in for the typed failure enums the platform channels produce.
enum ScheduleFailure { exactAlarmDenied, fsiDenied, unknown }

void main() {
  group('construction and interrogation', () {
    test('Ok reports success and carries its value', () {
      const r = Result<int, String>.ok(7);

      expect(r.isOk, isTrue);
      expect(r.isErr, isFalse);
      expect(r.valueOrNull, 7);
      expect(r.errorOrNull, isNull);
    });

    test('Err reports failure and carries its error', () {
      const r = Result<int, String>.err('nope');

      expect(r.isOk, isFalse);
      expect(r.isErr, isTrue);
      expect(r.valueOrNull, isNull);
      expect(r.errorOrNull, 'nope');
    });

    test('an Ok holding null is still a success', () {
      // valueOrNull cannot distinguish these, which is exactly why callers
      // should pattern match rather than null-check.
      const r = Result<int?, String>.ok(null);

      expect(r.isOk, isTrue);
      expect(r.valueOrNull, isNull);
    });
  });

  group('map', () {
    test('transforms a success', () {
      expect(
        const Ok<int, String>(21).map((v) => v * 2),
        const Ok<int, String>(42),
      );
    });

    test('leaves a failure untouched and changes its value type', () {
      final r = const Err<int, String>('boom').map((v) => v.toString());

      expect(r, const Err<String, String>('boom'));
    });

    test('does not invoke the transform on a failure', () {
      var called = false;
      const Err<int, String>('boom').map((v) {
        called = true;
        return v;
      });

      expect(called, isFalse);
    });
  });

  group('mapErr', () {
    test('turns a raw channel reason into a typed failure', () {
      // The real use: the alarm channel hands back a `reason` string and the
      // repository needs an enum the permission wizard can switch on.
      final r = const Err<bool, String>('exact_alarm_denied').mapErr(
        (reason) => switch (reason) {
          'exact_alarm_denied' => ScheduleFailure.exactAlarmDenied,
          'fsi_denied' => ScheduleFailure.fsiDenied,
          _ => ScheduleFailure.unknown,
        },
      );

      expect(
        r,
        const Err<bool, ScheduleFailure>(ScheduleFailure.exactAlarmDenied),
      );
    });

    test('leaves a success untouched', () {
      final r = const Ok<int, String>(1).mapErr((e) => e.length);

      expect(r, const Ok<int, int>(1));
    });
  });

  group('flatMap', () {
    test('chains a second successful operation', () {
      final r = const Ok<int, String>(
        4,
      ).flatMap((v) => Ok<String, String>('got $v'));

      expect(r, const Ok<String, String>('got 4'));
    });

    test('short-circuits on the first failure', () {
      var reached = false;
      final r = const Err<int, String>('first').flatMap((v) {
        reached = true;
        return const Ok<String, String>('unreachable');
      });

      expect(r, const Err<String, String>('first'));
      expect(reached, isFalse);
    });

    test('propagates a failure raised by the chained operation', () {
      final r = const Ok<int, String>(
        1,
      ).flatMap((v) => const Err<String, String>('second'));

      expect(r, const Err<String, String>('second'));
    });
  });

  group('unwrapOr / unwrapOrElse', () {
    test('unwrapOr returns the value on success', () {
      expect(const Ok<int, String>(5).unwrapOr(99), 5);
    });

    test('unwrapOr returns the fallback on failure', () {
      expect(const Err<int, String>('x').unwrapOr(99), 99);
    });

    test('unwrapOrElse can derive the fallback from the error', () {
      expect(const Err<int, String>('abcd').unwrapOrElse((e) => e.length), 4);
    });

    test('unwrapOrElse does not run the recovery on success', () {
      var called = false;
      const Ok<int, String>(5).unwrapOrElse((e) {
        called = true;
        return 0;
      });

      expect(called, isFalse);
    });
  });

  group('fold', () {
    test('collapses both branches', () {
      String describe(Result<int, String> r) =>
          r.fold((v) => 'ok:$v', (e) => 'err:$e');

      expect(describe(const Ok<int, String>(3)), 'ok:3');
      expect(describe(const Err<int, String>('bad')), 'err:bad');
    });
  });

  group('exhaustiveness', () {
    test('a switch over the sealed type needs no default clause', () {
      // If this compiles, the analyzer is enforcing exhaustive handling —
      // which is the entire reason for using a sealed class here rather than
      // throwing.
      String describe(Result<int, String> r) => switch (r) {
        Ok<int, String>(:final value) => 'ok:$value',
        Err<int, String>(:final error) => 'err:$error',
      };

      expect(describe(const Ok<int, String>(1)), 'ok:1');
      expect(describe(const Err<int, String>('e')), 'err:e');
    });
  });

  group('equality', () {
    test('same-typed Oks with equal values are equal', () {
      expect(const Ok<int, String>(1), const Ok<int, String>(1));
      expect(
        const Ok<int, String>(1).hashCode,
        const Ok<int, String>(1).hashCode,
      );
    });

    test('same-typed Errs with equal errors are equal', () {
      expect(const Err<int, String>('e'), const Err<int, String>('e'));
    });

    test('an Ok never equals an Err', () {
      expect(const Ok<int, String>(1), isNot(const Err<int, String>('e')));
    });
  });
}
