import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// An arm seen from a phone lying on the floor underneath the athlete.
///
/// This mode used to count how far apart the eyes looked, on the theory that
/// a face filling the frame is the bottom of a pushup. Two recorded sets of
/// 22 and 23 real reps counted **zero**: the eye gap moved by about a tenth
/// across a whole set, because ML Kit's eye points come from a whole-body
/// pose model and are a few pixels apart at that range. The same recordings
/// show the elbow opening and closing cleanly once per rep, so that is what
/// it counts now.
PoseFrame arm(double elbowDegrees, int ms, {double confidence = 0.9}) {
  final rad = elbowDegrees * math.pi / 180;
  // Shoulder above the elbow, wrist swung out by the joint angle.
  const ex = 0.5, ey = 0.5;
  final marks = List<Landmark>.generate(
    Lm.count,
    (_) => Landmark(x: ex, y: ey, confidence: confidence),
  );
  final shoulder = Landmark(x: ex, y: ey - 0.15, confidence: confidence);
  final wrist = Landmark(
    x: ex + 0.15 * math.sin(rad),
    y: ey - 0.15 * math.cos(rad),
    confidence: confidence,
  );
  for (final i in <int>[Lm.leftShoulder, Lm.rightShoulder]) {
    marks[i] = shoulder;
  }
  for (final i in <int>[Lm.leftWrist, Lm.rightWrist]) {
    marks[i] = wrist;
  }
  for (final i in <int>[Lm.leftElbow, Lm.rightElbow]) {
    marks[i] = Landmark(x: ex, y: ey, confidence: confidence);
  }
  return PoseFrame(landmarks: marks, timestampMs: ms);
}

void main() {
  // Arms straight at the top; a counted rep must bend past the profile's
  // down threshold, which is shallower here than side-on because the camera
  // is underneath and the forearm is foreshortened.
  const top = 175.0;
  final profile = ExerciseProfile.of(ExerciseType.floorPushup);

  late RepStateMachine sm;
  late int ms;

  void feed(double degrees, {int frames = 10, double confidence = 0.9}) {
    for (var i = 0; i < frames; i++) {
      ms += 100;
      sm.process(arm(degrees, ms, confidence: confidence));
    }
  }

  setUp(() {
    sm = RepStateMachine(profile: profile, repTarget: 3)..begin();
    ms = 0;
    feed(top, frames: 20); // hold still with arms straight, to calibrate
    expect(sm.phase, RepPhase.ready);
  });

  test('the threshold is the foreshortened one, not the side-on one', () {
    // Pins the figure the recordings produced. A port or a tidy-up that
    // reverts this to the side-on 100 degrees counts nothing again.
    expect(profile.downThreshold, 125);
    expect(profile.upThreshold, 155);
  });

  test('bending the elbow and straightening counts a rep', () {
    feed(100);
    expect(sm.phase, RepPhase.down);
    feed(top);
    expect(sm.reps, 1);
  });

  test('a shallow dip does not count', () {
    feed(150);
    feed(top);
    expect(sm.reps, 0);
  });

  test('a rep does not survive losing tracking', () {
    // It used to. That was right when the mode counted apparent face size:
    // a face a hand's width from the lens cannot be tracked, so losing it at
    // the bottom was what a good rep looked like. Counting the elbow, the
    // arms do not vanish at the bottom — and carrying a descent across a
    // blind gap let the engine re-acquire in a different pose and count it.
    // One real session counted 18 reps with the arms invisible in over 90%
    // of frames; the athlete called it "counting air" and was right.
    feed(100);
    feed(100, confidence: 0, frames: 20);
    feed(top);
    expect(sm.reps, 0);
  });

  test('losing tracking before reaching depth still counts nothing', () {
    feed(150);
    feed(150, confidence: 0);
    feed(top);
    expect(sm.reps, 0);
  });
}
