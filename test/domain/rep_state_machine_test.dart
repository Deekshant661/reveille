import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// Builds a frame whose hip–knee–ankle angle is exactly [kneeAngle] degrees, by
/// placing the hip, knee and ankle on a synthetic two-bone chain. Everything
/// else sits at a neutral position.
///
/// Geometry, because the seeded version of this helper got it backwards and the
/// resulting failures looked like counter bugs rather than fixture bugs:
///
/// Landmark coordinates are normalised image coordinates, so **y grows
/// downward**. The knee sits at the origin and the ankle hangs straight below it
/// at `(0, +0.1)`. For the angle at the knee to come out as `kneeAngle`, the hip
/// must sit at `knee + 0.1 * (sin θ, cos θ)`:
///
///   θ = 180  →  hip at (0, -0.1), directly above the knee — standing upright
///   θ =  90  →  hip level with the knee, offset horizontally — parallel squat
///   θ =  10  →  hip almost on top of the ankle — a fold no human makes
///
/// The seed used `-cos θ` for the y term, which produced `180 - θ` and put the
/// hip *below* the knee in every frame. `squatFrame(170)` therefore described a
/// 10° knee bend rather than someone standing up.
PoseFrame squatFrame(double kneeAngle, int t, {double confidence = 1.0}) {
  final marks = List.generate(
    Lm.count,
    (_) => Landmark(x: 0.5, y: 0.5, confidence: confidence),
  );

  const kneeX = 0.5;
  const kneeY = 0.5;
  final rad = kneeAngle * math.pi / 180.0;

  final hip = Landmark(
    x: kneeX + 0.1 * math.sin(rad),
    y: kneeY + 0.1 * math.cos(rad),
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

void main() {
  // The fixture builder is itself a piece of logic, and when it was wrong every
  // downstream failure pointed at the counter instead of at the fixture. These
  // assertions keep that misdirection from happening twice.
  group('squatFrame fixture', () {
    test('produces the knee angle it was asked for', () {
      for (final requested in <double>[170, 160, 130, 100, 90, 60]) {
        final f = squatFrame(requested, 0);
        expect(
          angleAt(f[Lm.leftHip], f[Lm.leftKnee], f[Lm.leftAnkle]),
          closeTo(requested, 0.01),
          reason: 'squatFrame($requested) must describe a $requested° knee',
        );
      }
    });

    test('places the hip above the knee when standing', () {
      final standing = squatFrame(170, 0);
      expect(
        standing[Lm.leftHip].y,
        lessThan(standing[Lm.leftKnee].y),
        reason: 'y grows downward, so a standing hip has the smaller y',
      );
    });
  });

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

  /// Holds a pose at camera rate and returns every hint raised meanwhile. A
  /// rep is timed from when the athlete left the top and faults must persist,
  /// so the cases about time need continuous frames, not two isolated ones.
  List<String> hold(double angle, int from, int to, {double confidence = 1}) {
    final hints = <String>[];
    for (var t = from; t < to; t += 33) {
      final hint = sm
          .process(squatFrame(angle, t, confidence: confidence))
          ?.hint;
      if (hint != null) hints.add(hint);
    }
    return hints;
  }

  test('rejects a rep that is too fast', () {
    hold(170, 1650, 2000);
    hold(90, 2000, 2300); // down and up inside 400ms
    final hints = hold(170, 2300, 2800);
    expect(hints, contains(Hint.tooFast));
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
    hold(170, 1650, 2000);
    hold(90, 2000, 2400);
    hold(90, 2400, 3200, confidence: 0.1); // lost for longer than the grace
    hold(170, 3200, 3700);
    expect(sm.reps, 0);
  });

  test('a dropout of a couple of frames does not cost the rep', () {
    // The pose model blinking is not the athlete leaving. One bad frame used
    // to cancel the rep in progress.
    hold(170, 1650, 2000);
    hold(90, 2000, 2400);
    hold(90, 2400, 2470, confidence: 0.1);
    hold(90, 2470, 2800);
    hold(170, 2800, 3300);
    expect(sm.reps, 1);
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
