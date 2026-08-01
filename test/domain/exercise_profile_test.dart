import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';

void main() {
  test('every profile is internally consistent', () {
    for (final type in ExerciseType.values) {
      final p = ExerciseProfile.of(type);
      expect(p.isConsistent, isTrue, reason: 'inconsistent profile: $type');
      expect(p.hysteresisGap, greaterThan(0), reason: '$type needs hysteresis');
      expect(p.minRepMs, lessThan(p.maxRepMs), reason: '$type rep duration');
      expect(p.requiredLandmarks, isNotEmpty, reason: '$type landmarks');
    }
  });

  test('pushup variants use side lock and fusion', () {
    for (final type in ExerciseType.values.where((e) => e.isPushup)) {
      final p = ExerciseProfile.of(type);
      expect(p.requiresSideLock, isTrue);
      expect(p.usesSignalFusion, isTrue);
      expect(p.elbowWeight + p.displacementWeight, closeTo(1.0, 1e-9));
    }
  });

  test('knee pushups do not require ankles in frame', () {
    final p = ExerciseProfile.of(ExerciseType.kneePushup);
    expect(p.requiredLandmarks.contains(27), isFalse);
    expect(p.requiredLandmarks.contains(28), isFalse);
  });

  test('squats and jacks stay on the simple single-signal path', () {
    for (final type in [ExerciseType.squat, ExerciseType.jumpingJack]) {
      expect(ExerciseProfile.of(type).usesSignalFusion, isFalse);
    }
  });
}
