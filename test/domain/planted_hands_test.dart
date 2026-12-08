import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// Both elbows at [deg], seen from a phone on the floor. The shoulder and
/// wrist are fixed and the elbow is placed to make the angle — which is how a
/// real pushup works: the hand stays planted and the elbow moves. [handShift]
/// slides both wrists sideways, in frame widths, to fake a rep with the hands.
PoseFrame frame(double deg, int ms, {double handShift = 0}) {
  final marks = List<Landmark>.generate(
    Lm.count,
    (_) => const Landmark(x: 0.5, y: 0.5, confidence: 1),
  );
  final half = deg * math.pi / 360;
  void arm(int sh, int el, int wr, double x, double side) {
    const sy = 0.40;
    const wy = 0.70;
    final wx = x + side * 0.04 + handShift;
    marks[sh] = Landmark(x: x, y: sy, confidence: 1);
    marks[wr] = Landmark(x: wx, y: wy, confidence: 1);
    // Elbow on the perpendicular bisector of shoulder-wrist, pushed outward
    // far enough that the angle at it is [deg].
    final mx = (x + wx) / 2;
    const my = (sy + wy) / 2;
    final dx = wx - x;
    const dy = wy - sy;
    final d = math.sqrt(dx * dx + dy * dy);
    final h = (d / 2) / math.tan(half);
    final nx = -dy / d * side;
    final ny = dx / d * side;
    marks[el] = Landmark(x: mx + nx * h, y: my + ny * h, confidence: 1);
  }

  arm(Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist, 0.40, -1);
  arm(Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist, 0.60, 1);
  return PoseFrame(landmarks: marks, timestampMs: ms);
}

void main() {
  final flat = ExerciseProfile.of(ExerciseType.floorPushup);

  RepStateMachine calibrated() {
    final sm = RepStateMachine(profile: flat, repTarget: 20)..begin();
    for (var i = 0; i < 20; i++) {
      sm.process(frame(170, i * 100));
    }
    expect(sm.phase, RepPhase.ready);
    return sm;
  }

  test('waving the hands is not a pushup', () {
    // The elbow swings through a full rep's worth while the body stays put —
    // which is what the athlete reported doing, and what used to count.
    final sm = calibrated();
    var ms = 2000;
    for (var rep = 0; rep < 4; rep++) {
      for (var i = 0; i <= 10; i++) {
        ms += 100;
        final t = i / 10;
        sm.process(
          frame(
            170 - 80 * math.sin(math.pi * t),
            ms,
            handShift: 0.12 * math.sin(math.pi * t),
          ),
        );
      }
      for (var i = 0; i < 6; i++) {
        ms += 100;
        sm.process(frame(170, ms));
      }
    }
    expect(sm.reps, 0);
  });

  test('a real pushup, hands planted, still counts', () {
    final sm = calibrated();
    var ms = 2000;
    for (var rep = 0; rep < 3; rep++) {
      for (var i = 0; i <= 10; i++) {
        ms += 100;
        sm.process(frame(170 - 80 * math.sin(math.pi * i / 10), ms));
      }
      for (var i = 0; i < 6; i++) {
        ms += 100;
        sm.process(frame(170, ms));
      }
    }
    expect(sm.reps, 3);
  });

  test('only the flat-phone mode checks it', () {
    // Measured in shoulder widths, which collapse side-on where the shoulders
    // overlap; turned on there it halved detection on public footage.
    expect(flat.requiresPlantedHands, isTrue);
    for (final t in <ExerciseType>[
      ExerciseType.pushup,
      ExerciseType.kneePushup,
      ExerciseType.inclinePushup,
      ExerciseType.squat,
      ExerciseType.jumpingJack,
    ]) {
      expect(
        ExerciseProfile.of(t).requiresPlantedHands,
        isFalse,
        reason: t.name,
      );
    }
  });
}
