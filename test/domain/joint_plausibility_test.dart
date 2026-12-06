import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/joint_plausibility.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// A frame with each elbow at its own angle, everything at full confidence —
/// which is how ML Kit reports a scrambled limb.
PoseFrame arms(double left, double right, int ms) {
  final marks = List<Landmark>.generate(
    Lm.count,
    (_) => const Landmark(x: 0.5, y: 0.5, confidence: 1),
  );
  void arm(int sh, int el, int wr, double deg, double x) {
    final rad = deg * math.pi / 180;
    marks[sh] = Landmark(x: x, y: 0.35, confidence: 1);
    marks[el] = Landmark(x: x, y: 0.5, confidence: 1);
    marks[wr] = Landmark(
      x: x + 0.15 * math.sin(rad),
      y: 0.5 - 0.15 * math.cos(rad),
      confidence: 1,
    );
  }

  arm(Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist, left, 0.4);
  arm(Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist, right, 0.6);
  return PoseFrame(landmarks: marks, timestampMs: ms);
}

void main() {
  final pushup = ExerciseProfile.of(ExerciseType.floorPushup);

  group('a frame no body can produce', () {
    test('an elbow folded past the anatomical floor', () {
      expect(JointPlausibility.ok(pushup, arms(7, 133, 0)), isFalse);
    });

    test('two arms telling different stories', () {
      // Each angle is possible; together they are not. Averaged they come
      // to about 70 degrees, the bottom of a real pushup.
      expect(JointPlausibility.ok(pushup, arms(140, 60, 0)), isFalse);
    });

    test('a real rep, both arms bending together, passes', () {
      expect(JointPlausibility.ok(pushup, arms(95, 102, 0)), isTrue);
      expect(JointPlausibility.ok(pushup, arms(170, 165, 0)), isTrue);
    });
  });

  test('looking behind you is not a pushup', () {
    // Replays the shape of a recorded session: arms straight, then one arm
    // scrambles for a few frames — 168, 7, 8, 142 — while the other stays
    // straight. The athlete only turned their head. This used to count.
    final sm = RepStateMachine(profile: pushup, repTarget: 20)..begin();
    var ms = 0;
    void feed(double l, double r, {int frames = 1}) {
      for (var i = 0; i < frames; i++) {
        ms += 100;
        sm.process(arms(l, r, ms));
      }
    }

    feed(170, 168, frames: 20); // hold still, calibrate
    expect(sm.phase, RepPhase.ready);

    for (var i = 0; i < 5; i++) {
      feed(168, 165, frames: 6);
      feed(7, 133, frames: 2);
      feed(8, 140, frames: 1);
      feed(142, 160, frames: 1);
      feed(170, 168, frames: 6);
    }

    expect(sm.reps, 0);
  });

  test('jumping jacks are not checked — arms rest near 20 degrees', () {
    final jack = ExerciseProfile.of(ExerciseType.jumpingJack);
    expect(jack.checksJointPlausibility, isFalse);
  });

  test('squats are not checked — knees differ more than elbows do', () {
    final squat = ExerciseProfile.of(ExerciseType.squat);
    expect(squat.checksJointPlausibility, isFalse);
  });
}
