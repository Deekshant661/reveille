import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/joint_angle.dart';

Landmark lm(double x, double y, [double c = 1.0]) =>
    Landmark(x: x, y: y, confidence: c);

void main() {
  group('angleAt', () {
    test('right angle returns 90', () {
      final a = lm(0, 1);
      final b = lm(0, 0);
      final c = lm(1, 0);
      expect(angleAt(a, b, c), closeTo(90, 0.01));
    });

    test('straight line returns 180', () {
      expect(angleAt(lm(0, 0), lm(1, 0), lm(2, 0)), closeTo(180, 0.01));
    });

    test('coincident points return null rather than NaN', () {
      expect(angleAt(lm(0, 0), lm(0, 0), lm(1, 0)), isNull);
    });

    test('numerically stable at near-collinear inputs', () {
      final result = angleAt(lm(0, 0), lm(1, 0), lm(2, 1e-9));
      expect(result, isNotNull);
      expect(result!.isNaN, isFalse);
    });
  });

  group('PoseFrame.minConfidence', () {
    test('returns the lowest across requested indices', () {
      final marks = List.generate(Lm.count, (i) => lm(0.5, 0.5, 0.9));
      marks[Lm.leftKnee] = lm(0.5, 0.5, 0.2);
      final frame = PoseFrame(landmarks: marks, timestampMs: 0);
      expect(
        frame.minConfidence({Lm.leftHip, Lm.leftKnee}),
        closeTo(0.2, 1e-9),
      );
    });
  });
}
