import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/personal_calibration.dart';

/// P2-20's verification: derived thresholds fall within sane bounds, a
/// degenerate input is rejected rather than stored, and the fallback works.
///
/// The reason this is the highest-value accuracy work in the project is that
/// the global constants are a compromise nobody actually fits. Someone with
/// limited shoulder mobility never reaches a 100° elbow angle, so every rep
/// they do reads as "not deep enough" and the app is unusable for them. Someone
/// very flexible passes the threshold before they have done anything and gets a
/// false count. The two need opposite corrections, so no single global number
/// fixes either.
void main() {
  final squat = ExerciseProfile.of(ExerciseType.squat);
  final pushup = ExerciseProfile.of(ExerciseType.pushup);

  /// A trace of [reps] sinusoidal reps sweeping between [top] and [bottom].
  List<double> trace({
    required double top,
    required double bottom,
    int reps = 3,
    int samplesPerRep = 20,
  }) => <double>[
    for (var i = 0; i < reps * samplesPerRep; i++)
      top -
          (top - bottom) * (1 - math.cos(2 * math.pi * i / samplesPerRep)) / 2,
  ];

  group('a real recording', () {
    test('derives thresholds inside the observed range', () {
      // Inside, not at the extremes: a threshold set to the user's single best
      // rep means they must match their best rep exactly, every rep, forever.
      final result = PersonalCalibration.derive(
        squat,
        trace(top: 172, bottom: 82),
      );

      final t = result.thresholds!;
      expect(t.downThreshold, greaterThan(82));
      expect(t.upThreshold, lessThan(172));
      expect(t.downThreshold, lessThan(t.upThreshold));
    });

    test('a limited range of motion produces a shallower down threshold', () {
      // The case the whole feature exists for: this user never reaches the
      // global 90°, and without calibration every rep they do is refused.
      final limited = PersonalCalibration.derive(
        squat,
        trace(top: 170, bottom: 110),
      ).thresholds!;

      expect(limited.downThreshold, greaterThan(squat.downThreshold));
    });

    test('a deep range produces a stricter one', () {
      final deep = PersonalCalibration.derive(
        squat,
        trace(top: 178, bottom: 62),
      ).thresholds!;

      expect(deep.downThreshold, lessThan(squat.downThreshold));
    });

    test('the hysteresis gap survives, so jitter cannot double-count', () {
      // A threshold pair with no gap between them turns one shaky frame at the
      // boundary into two reps.
      final t = PersonalCalibration.derive(
        squat,
        trace(top: 172, bottom: 82),
      ).thresholds!;

      expect(t.upThreshold - t.downThreshold, greaterThan(20));
    });

    test('one wild frame does not become a permanent threshold', () {
      // Robust percentiles rather than min and max. A mis-detected wrist at the
      // moment of deepest flexion would otherwise be stored for good, and the
      // user would have no idea why the app stopped counting.
      final clean = trace(top: 170, bottom: 90);
      final withGlitch = <double>[...clean, 5, 179];

      final a = PersonalCalibration.derive(squat, clean).thresholds!;
      final b = PersonalCalibration.derive(squat, withGlitch).thresholds!;

      expect(b.downThreshold, closeTo(a.downThreshold, 6));
      expect(b.upThreshold, closeTo(a.upThreshold, 6));
    });

    test('it works for the fused pushup profile too', () {
      final t = PersonalCalibration.derive(
        pushup,
        trace(top: 168, bottom: 88),
      ).thresholds!;

      expect(t.downThreshold, greaterThan(88));
      expect(t.upThreshold, lessThan(168));
    });
  });

  group('sane bounds', () {
    test('nothing derived can fall outside a human joint', () {
      for (final profile in <ExerciseProfile>[squat, pushup]) {
        for (final bottom in <double>[10, 40, 80, 120]) {
          final t = PersonalCalibration.derive(
            profile,
            trace(top: bottom + 90, bottom: bottom),
          ).thresholds;
          if (t == null) continue;

          expect(t.downThreshold, greaterThanOrEqualTo(0));
          expect(t.upThreshold, lessThanOrEqualTo(180));
          expect(t.downThreshold, lessThan(t.upThreshold));
        }
      }
    });

    test('a range far wider than the profile is refused', () {
      // Not motion — noise. Storing it would leave the user with an exercise
      // they can never complete, which is the failure that matters here
      // because the alarm is ringing while they try.
      final result = PersonalCalibration.derive(
        squat,
        trace(top: 180, bottom: 0),
      );

      expect(result.thresholds, isNull);
      expect(result.rejection, CalibrationRejection.outOfBounds);
    });

    test('a range far narrower than the profile is refused', () {
      final result = PersonalCalibration.derive(
        squat,
        trace(top: 150, bottom: 118),
      );

      expect(result.thresholds, isNull);
      expect(result.rejection, CalibrationRejection.outOfBounds);
    });

    test('a derived profile is still internally consistent', () {
      // `isConsistent` is the invariant the whole engine assumes. A personal
      // threshold pair that broke it would be a rep counter that never fires.
      final t = PersonalCalibration.derive(
        squat,
        trace(top: 172, bottom: 82),
      ).thresholds!;

      expect(squat.personalised(t).isConsistent, isTrue);
    });
  });

  group('degenerate input is rejected, not stored', () {
    test('standing still', () {
      final result = PersonalCalibration.derive(
        squat,
        List<double>.filled(60, 175),
      );

      expect(result.thresholds, isNull);
      expect(result.rejection, CalibrationRejection.noMovement);
    });

    test('a barely perceptible wobble', () {
      final result = PersonalCalibration.derive(
        squat,
        trace(top: 175, bottom: 168),
      );

      expect(result.rejection, CalibrationRejection.noMovement);
    });

    test('too few samples to be three reps', () {
      // A single accidental frame must not be able to become someone's
      // permanent threshold.
      final result = PersonalCalibration.derive(squat, <double>[170, 90, 170]);

      expect(result.thresholds, isNull);
      expect(result.rejection, CalibrationRejection.tooFewSamples);
    });

    test('no samples at all', () {
      final result = PersonalCalibration.derive(squat, const <double>[]);

      expect(result.rejection, CalibrationRejection.tooFewSamples);
    });

    test('a rejection always says why', () {
      // The setup flow has to tell the user what went wrong so they can retry.
      // A silent fallback to the global constants looks exactly like success.
      for (final samples in <List<double>>[
        const <double>[],
        List<double>.filled(60, 175),
        trace(top: 180, bottom: 0),
      ]) {
        final result = PersonalCalibration.derive(squat, samples);
        expect(result.thresholds, isNull);
        expect(result.rejection, isNotNull);
      }
    });

    test('a successful derivation never carries a rejection', () {
      final result = PersonalCalibration.derive(
        squat,
        trace(top: 172, bottom: 82),
      );

      expect(result.thresholds, isNotNull);
      expect(result.rejection, isNull);
    });
  });

  group('the fallback', () {
    test('a null calibration leaves the profile exactly as it was', () {
      // Skipping the setup flow is legal and expected, so this is the common
      // path rather than the error path.
      expect(squat.personalised(null).downThreshold, squat.downThreshold);
      expect(squat.personalised(null).upThreshold, squat.upThreshold);
    });

    test('it applies to every exercise', () {
      for (final type in ExerciseType.values) {
        final profile = ExerciseProfile.of(type);
        expect(profile.personalised(null), same(profile), reason: type.name);
      }
    });

    test('applying thresholds changes only the range of motion', () {
      // Widening this into a general copyWith is how a per-user setting would
      // quietly become a way to switch off the form checks.
      final personal = squat.personalised(
        const PersonalThresholds(downThreshold: 95, upThreshold: 165),
      );

      expect(personal.downThreshold, 95);
      expect(personal.upThreshold, 165);
      expect(personal.confidenceFloor, squat.confidenceFloor);
      expect(personal.requiredLandmarks, squat.requiredLandmarks);
      expect(personal.minRepMs, squat.minRepMs);
      expect(personal.maxRepMs, squat.maxRepMs);
      expect(personal.formJointTolerance, squat.formJointTolerance);
      expect(personal.usesSignalFusion, squat.usesSignalFusion);
      expect(personal.primaryJoints, squat.primaryJoints);
      expect(personal.type, squat.type);
    });

    test('the fused pushup weights survive personalisation', () {
      final personal = pushup.personalised(
        const PersonalThresholds(downThreshold: 105, upThreshold: 160),
      );

      expect(personal.elbowWeight, pushup.elbowWeight);
      expect(personal.displacementWeight, pushup.displacementWeight);
      expect(personal.isConsistent, isTrue);
    });
  });

  group('serialisation', () {
    test('round-trips', () {
      const t = PersonalThresholds(downThreshold: 95.5, upThreshold: 164.25);

      expect(PersonalThresholds.fromJson(t.toJson()), t);
    });

    test('a malformed entry decodes to null rather than throwing', () {
      // The alarm is ringing; a corrupt settings row is not worth failing a
      // mission over. Null means "not calibrated", which is a supported state.
      expect(
        PersonalThresholds.fromJson(<String, Object?>{'down': 'ninety'}),
        isNull,
      );
      expect(PersonalThresholds.fromJson(<String, Object?>{}), isNull);
      expect(
        PersonalThresholds.fromJson(<String, Object?>{'down': 90}),
        isNull,
      );
    });

    test('integers decode, because JSON does not distinguish them', () {
      expect(
        PersonalThresholds.fromJson(<String, Object?>{'down': 90, 'up': 165}),
        const PersonalThresholds(downThreshold: 90, upThreshold: 165),
      );
    });
  });
}
