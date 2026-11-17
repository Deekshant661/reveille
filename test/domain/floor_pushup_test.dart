import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// A face seen from a phone lying on the floor. [eyeGap] is how far apart the
/// eyes look: it grows as the face comes down towards the lens.
PoseFrame face(double eyeGap, int ms, {double confidence = 0.9}) => PoseFrame(
  timestampMs: ms,
  landmarks: List<Landmark>.generate(Lm.count, (i) {
    final x = switch (i) {
      Lm.leftEye => 0.5 - eyeGap / 2,
      Lm.rightEye => 0.5 + eyeGap / 2,
      _ => 0.5,
    };
    return Landmark(x: x, y: 0.5, confidence: confidence);
  }),
);

void main() {
  const top = 0.10;
  late RepStateMachine sm;
  late int ms;

  void feed(double eyeGap, {int frames = 10, double confidence = 0.9}) {
    for (var i = 0; i < frames; i++) {
      ms += 100;
      sm.process(face(eyeGap, ms, confidence: confidence));
    }
  }

  setUp(() {
    sm = RepStateMachine(
      profile: ExerciseProfile.of(ExerciseType.floorPushup),
      repTarget: 3,
    )..begin();
    ms = 0;
    feed(top, frames: 20); // hold still at the top to calibrate
    expect(sm.phase, RepPhase.ready);
  });

  test('coming down to the phone and back up counts a rep', () {
    feed(top * 2);
    expect(sm.phase, RepPhase.down);
    feed(top);
    expect(sm.reps, 1);
  });

  test('a shallow dip does not count', () {
    feed(top * 1.4);
    feed(top);
    expect(sm.reps, 0);
  });

  test('losing the face at the bottom does not lose the rep', () {
    // A face a hand's width from the lens cannot be tracked. That is what
    // the bottom of a good rep looks like here, not a reason to discard it.
    feed(top * 2);
    feed(top * 2, confidence: 0);
    feed(top);
    expect(sm.reps, 1);
  });

  test('losing the face before reaching depth still counts nothing', () {
    feed(top * 1.4);
    feed(top * 1.4, confidence: 0);
    feed(top);
    expect(sm.reps, 0);
  });
}
