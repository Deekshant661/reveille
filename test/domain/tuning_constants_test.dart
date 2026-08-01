import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';

/// P2-2 requires every tuning threshold to live in one block in
/// `exercise_profile.dart`, "so tuning is a single-file edit and the test suite
/// immediately reports collateral damage to other exercises".
///
/// Two constants had already escaped into `signal_fusion.dart` by the time the
/// seed was reviewed. Prose in a doc comment does not stop that happening
/// again; this does.
void main() {
  group('the tuning block is the only home for thresholds', () {
    test('no bare numeric threshold hides in the rep engine', () {
      // Scans the rep engine for float literals outside the profile file.
      // Structural values (0, 1, 2, 0.5 for a midpoint, 180 for degrees, small
      // epsilons) are not tuning knobs and are allowed.
      const allowed = <String>{
        '0',
        '0.0',
        '1',
        '1.0',
        '2',
        '2.0',
        '3',
        '180',
        '180.0',
        '360',
        '0.5',
        '100',
        '1e-6',
        '1e-4',
        '1e-9',
      };

      final offenders = <String>[];
      final dir = Directory('lib/domain/rep');

      for (final file in dir.listSync().whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        if (file.path.endsWith('exercise_profile.dart')) continue;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final code = line.split('//').first;
          if (code.trim().isEmpty) continue;

          for (final match in RegExp(
            r'(?<![\w.])\d+\.\d+(?![\w.])',
          ).allMatches(code)) {
            final literal = match.group(0)!;
            if (allowed.contains(literal)) continue;
            offenders.add('${file.path}:${i + 1}  $literal');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'tuning constants must live in exercise_profile.dart so Phase 5 '
            'is a single-file edit:\n${offenders.join('\n')}',
      );
    });

    test('the pushup fusion constants are exported from the block', () {
      expect(pushupFullDisplacementTorsoFraction, greaterThan(0));
      expect(pushupFullDisplacementTorsoFraction, lessThan(1));
      expect(pushupSignalDisagreementLimit, greaterThan(0));
      expect(pushupSignalDisagreementLimit, lessThanOrEqualTo(1));
    });
  });

  group('the state machine has no exercise-specific branches', () {
    test('rep_state_machine.dart never mentions a concrete exercise', () {
      // P2-17: "No branching inside the state machine's transition logic —
      // inject a signal provider per profile." Squats and jumping jacks work;
      // a pushup change must not be able to break them, and it cannot if the
      // counting logic does not know which exercise it is running.
      final source = File(
        'lib/domain/rep/rep_state_machine.dart',
      ).readAsLinesSync();

      final offenders = <String>[];
      for (var i = 0; i < source.length; i++) {
        final code = source[i].split('//').first;
        for (final needle in <String>[
          'ExerciseType.',
          'usesSignalFusion',
          'requiresSideLock',
          'isPushup',
        ]) {
          if (code.contains(needle)) {
            offenders.add('line ${i + 1}: $needle');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'the counting logic must not know which exercise it is '
            'running:\n${offenders.join('\n')}',
      );
    });

    test('every profile declares exactly one counting strategy', () {
      for (final type in ExerciseType.values) {
        final p = ExerciseProfile.of(type);
        expect(
          p.usesSignalFusion,
          p.primaryJoints.isEmpty,
          reason:
              '\${type.name}: a profile either fuses signals or names a joint '
              'triple, never both and never neither',
        );
      }
    });
  });

  group('profile invariants', () {
    test('every profile is internally consistent', () {
      for (final type in ExerciseType.values) {
        final p = ExerciseProfile.of(type);

        expect(p.isConsistent, isTrue, reason: type.name);
        expect(p.hysteresisGap, greaterThan(0), reason: type.name);
        expect(p.minRepMs, lessThan(p.maxRepMs), reason: type.name);
        expect(p.downThreshold, inInclusiveRange(0, 180), reason: type.name);
        expect(p.upThreshold, inInclusiveRange(0, 180), reason: type.name);
        expect(p.requiredLandmarks, isNotEmpty, reason: type.name);
        expect(p.confidenceFloor, inInclusiveRange(0, 1), reason: type.name);
      }
    });

    test('fusion weights sum to one wherever fusion is used', () {
      for (final type in ExerciseType.values) {
        final p = ExerciseProfile.of(type);
        if (!p.usesSignalFusion) continue;

        expect(
          p.elbowWeight + p.displacementWeight,
          closeTo(1.0, 1e-9),
          reason: type.name,
        );
      }
    });

    test('the hysteresis gap is wide enough to reject landmark jitter', () {
      // A gap of a degree or two would let normal detector noise oscillate
      // across the threshold and double-count. Ten degrees is the floor.
      for (final type in ExerciseType.values) {
        expect(
          ExerciseProfile.of(type).hysteresisGap,
          greaterThanOrEqualTo(10),
          reason: type.name,
        );
      }
    });

    test('minRepMs rejects hand-waving without rejecting a fast athlete', () {
      for (final type in ExerciseType.values) {
        final p = ExerciseProfile.of(type);
        expect(p.minRepMs, greaterThanOrEqualTo(300), reason: type.name);
        expect(p.minRepMs, lessThanOrEqualTo(1500), reason: type.name);
      }
    });

    test('every pushup variant locks a side and fuses signals', () {
      for (final type in ExerciseType.values.where((e) => e.isPushup)) {
        final p = ExerciseProfile.of(type);
        expect(p.requiresSideLock, isTrue, reason: type.name);
        expect(p.usesSignalFusion, isTrue, reason: type.name);
      }
    });

    test('squats and jacks stay on the simple single-signal path', () {
      for (final type in <ExerciseType>[
        ExerciseType.squat,
        ExerciseType.jumpingJack,
      ]) {
        final p = ExerciseProfile.of(type);
        expect(p.usesSignalFusion, isFalse, reason: type.name);
        expect(p.requiresSideLock, isFalse, reason: type.name);
      }
    });

    test('knee pushups do not require ankles in frame', () {
      // The feet are usually out of shot for this variant, and demanding them
      // would block a legitimate exercise.
      final p = ExerciseProfile.of(ExerciseType.kneePushup);
      expect(p.requiredLandmarks, isNot(contains(Lm.leftAnkle)));
      expect(p.requiredLandmarks, isNot(contains(Lm.rightAnkle)));
    });
  });
}
