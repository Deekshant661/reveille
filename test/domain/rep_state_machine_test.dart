import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// Builds a frame whose knee angle is [kneeAngle] degrees, by placing the hip,
/// knee and ankle on a synthetic two-bone chain. Everything else sits at a
/// neutral position with full confidence.
PoseFrame squatFrame(double kneeAngle, int t, {double confidence = 1.0}) {
  final marks = List.generate(
    Lm.count,
    (_) => Landmark(x: 0.5, y: 0.5, confidence: confidence),
  );

  // Knee at origin, ankle straight below, hip rotated by the desired angle.
  const kneeX = 0.5;
  const kneeY = 0.5;
  final rad = kneeAngle * 3.141592653589793 / 180.0;

  final hip = Landmark(
    x: kneeX + 0.1 * _sin(rad),
    y: kneeY - 0.1 * _cos(rad),
    confidence: confidence,
  );
  const ankle = Landmark(x: kneeX, y: kneeY + 0.1, confidence: 1.0);

  marks[Lm.leftHip] = hip;
  marks[Lm.rightHip] = hip;
  marks[Lm.leftKnee] = const Landmark(x: kneeX, y: kneeY, confidence: 1.0);
  marks[Lm.rightKnee] = const Landmark(x: kneeX, y: kneeY, confidence: 1.0);
  marks[Lm.leftAnkle] = ankle;
  marks[Lm.rightAnkle] = ankle;
  // Shoulders directly above the hip keeps the torso form gate satisfied.
  final shoulder = Landmark(x: hip.x, y: hip.y - 0.2, confidence: confidence);
  marks[Lm.leftShoulder] = shoulder;
  marks[Lm.rightShoulder] = shoulder;

  return PoseFrame(landmarks: marks, timestampMs: t);
}

double _sin(double r) => math.sin(r);
double _cos(double r) => math.cos(r);

void main() {
  late RepStateMachine sm;

  setUp(() {
    sm = RepStateMachine(
      profile: ExerciseProfile.of(ExerciseType.squat),
      repTarget: 3,
    );
    sm.begin();
    // Push enough stable frames to clear calibration.
    for (var i = 0; i < 50; i++) {
      sm.process(squatFrame(170, i * 33));
    }
  });

  test('reaches ready after stable calibration', () {
    expect(sm.phase, RepPhase.ready);
  });

  test('counts a clean rep', () {
    sm.process(squatFrame(90, 2000)); // down
    final e = sm.process(squatFrame(170, 3200)); // up, 1.2s elapsed
    expect(e?.repCounted, isTrue);
    expect(sm.reps, 1);
  });

  test('rejects a rep that is too fast', () {
    sm.process(squatFrame(90, 2000));
    final e = sm.process(squatFrame(170, 2300)); // 300ms < minRepMs
    expect(e?.hint, Hint.tooFast);
    expect(sm.reps, 0);
  });

  test('does not count a shallow rep', () {
    sm.process(squatFrame(130, 2000)); // never reaches downThreshold
    sm.process(squatFrame(170, 3500));
    expect(sm.reps, 0);
  });

  test('jitter at the threshold does not double count', () {
    sm.process(squatFrame(90, 2000));
    sm.process(squatFrame(101, 2100)); // wobble just above down gate
    sm.process(squatFrame(99, 2200)); // and back
    final e = sm.process(squatFrame(170, 3400));
    expect(e?.repCounted, isTrue);
    expect(sm.reps, 1);
  });

  test('losing tracking mid-descent invalidates the rep', () {
    sm.process(squatFrame(90, 2000));
    sm.process(squatFrame(90, 2100, confidence: 0.1)); // lost
    final e = sm.process(squatFrame(170, 3400));
    expect(e?.repCounted, isFalse);
    expect(sm.reps, 0);
  });

  test('a long stall at the bottom is not a rep', () {
    sm.process(squatFrame(90, 2000));
    final e = sm.process(squatFrame(90, 2000 + 9000));
    expect(e?.hint, Hint.tooSlow);
    expect(sm.reps, 0);
  });

  test('completes at the target and stops emitting', () {
    var t = 2000;
    for (var i = 0; i < 3; i++) {
      sm.process(squatFrame(90, t));
      sm.process(squatFrame(170, t + 1200));
      t += 2500;
    }
    expect(sm.reps, 3);
    expect(sm.phase, RepPhase.complete);
    expect(sm.process(squatFrame(90, t)), isNull);
  });
}
