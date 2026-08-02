import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';
import 'package:reveille/domain/rep/side_lock.dart';

/// P2-15's verification: degrading the left chain picks the right side, and the
/// lock does not move once counting has started.
///
/// Why this matters more than it reads: in a pushup seen from the side, the far
/// limbs are occluded by the near ones. The detector still reports them, often
/// with plausible coordinates, so averaging left and right actively poisons the
/// signal rather than smoothing it. Picking the wrong side is not a small loss
/// of accuracy — it is counting against a limb the camera cannot see.
void main() {
  const chainLeft = <int>[
    Lm.leftShoulder,
    Lm.leftElbow,
    Lm.leftWrist,
    Lm.leftHip,
    Lm.leftKnee,
  ];
  const chainRight = <int>[
    Lm.rightShoulder,
    Lm.rightElbow,
    Lm.rightWrist,
    Lm.rightHip,
    Lm.rightKnee,
  ];

  /// A frame where the two limb chains carry the given confidences and nothing
  /// else varies. Geometry is irrelevant to the lock — it reads confidence
  /// only — so it is held constant to keep the test about the one thing.
  PoseFrame frame({required double left, required double right, int t = 0}) {
    final marks = List<Landmark>.generate(
      Lm.count,
      (_) => const Landmark(x: 0.5, y: 0.5, confidence: 1),
    );
    for (final i in chainLeft) {
      marks[i] = Landmark(x: 0.4, y: 0.5, confidence: left);
    }
    for (final i in chainRight) {
      marks[i] = Landmark(x: 0.6, y: 0.5, confidence: right);
    }
    return PoseFrame(landmarks: marks, timestampMs: t);
  }

  group('choosing a side', () {
    test('a degraded left chain picks the right', () {
      final lock = SideLock();
      for (var t = 0; t < 1000; t += 100) {
        lock.observe(frame(left: 0.2, right: 0.9, t: t));
      }

      expect(lock.commit(), BodySide.right);
      expect(lock.lockedSide, BodySide.right);
    });

    test('a degraded right chain picks the left', () {
      final lock = SideLock();
      for (var t = 0; t < 1000; t += 100) {
        lock.observe(frame(left: 0.95, right: 0.15, t: t));
      }

      expect(lock.commit(), BodySide.left);
    });

    test('the choice is on the accumulated mean, not the last frame', () {
      // A single clear frame at the end of calibration should not overturn a
      // second of evidence. Occlusion flickers; the underlying geometry of
      // where the phone is does not.
      final lock = SideLock();
      for (var t = 0; t < 900; t += 100) {
        lock.observe(frame(left: 0.2, right: 0.9, t: t));
      }
      lock.observe(frame(left: 0.99, right: 0.3, t: 900));

      expect(lock.commit(), BodySide.right);
    });

    test('a dead heat resolves rather than leaving no side locked', () {
      // A head-on view is a bad view, but refusing to lock would leave the
      // pushup path with no side at all and no reps countable.
      final lock = SideLock();
      lock.observe(frame(left: 0.7, right: 0.7));

      expect(lock.commit(), isNotNull);
    });

    test('committing with no observations locks nothing', () {
      // Better than defaulting to the left: the engine can tell "we never saw
      // a calibration frame" apart from "we saw one and chose".
      final lock = SideLock();

      expect(lock.commit(), isNull);
      expect(lock.isLocked, isFalse);
    });
  });

  group('the margin', () {
    test('is the confidence gap between the chosen and rejected chains', () {
      final lock = SideLock();
      lock.observe(frame(left: 0.2, right: 0.9));

      expect(lock.margin, closeTo(0.7, 1e-9));
    });

    test('is near zero for a head-on view, which is the placement fault', () {
      final lock = SideLock();
      lock.observe(frame(left: 0.71, right: 0.7));

      expect(lock.margin, lessThan(0.05));
    });

    test('is zero before anything has been observed', () {
      expect(SideLock().margin, 0);
    });
  });

  group('the lock does not move once counting starts', () {
    test('further observations after commit are ignored', () {
      // Switching mid-set would reset the displacement baseline and corrupt
      // whichever rep was in progress.
      final lock = SideLock();
      lock.observe(frame(left: 0.2, right: 0.9));
      lock.commit();

      for (var t = 0; t < 2000; t += 100) {
        lock.observe(frame(left: 0.99, right: 0.05, t: t));
      }

      expect(lock.lockedSide, BodySide.right);
    });

    test('committing again does not re-decide', () {
      final lock = SideLock();
      lock.observe(frame(left: 0.2, right: 0.9));
      lock.commit();

      lock.observe(frame(left: 0.99, right: 0.05));

      expect(lock.commit(), BodySide.right);
    });

    test('only an explicit reset re-opens the choice', () {
      final lock = SideLock();
      lock.observe(frame(left: 0.2, right: 0.9));
      lock.commit();

      lock.reset();
      expect(lock.lockedSide, isNull);
      expect(lock.margin, 0);

      lock.observe(frame(left: 0.99, right: 0.05));
      expect(lock.commit(), BodySide.left);
    });
  });

  group('through the state machine', () {
    /// A prone pushup frame with the elbow bent to [elbowAngle], where the two
    /// limb chains carry different confidences.
    PoseFrame pushupFrame(
      double elbowAngle, {
      required double left,
      required double right,
      required int t,
    }) {
      final marks = List<Landmark>.generate(
        Lm.count,
        (_) => const Landmark(x: 0.5, y: 0.5, confidence: 1),
      );

      for (final side in <bool>[true, false]) {
        final conf = side ? left : right;
        final shoulder = side ? Lm.leftShoulder : Lm.rightShoulder;
        final elbow = side ? Lm.leftElbow : Lm.rightElbow;
        final wrist = side ? Lm.leftWrist : Lm.rightWrist;
        final hip = side ? Lm.leftHip : Lm.rightHip;
        final knee = side ? Lm.leftKnee : Lm.rightKnee;
        final ankle = side ? Lm.leftAnkle : Lm.rightAnkle;

        // Prone: shoulders, hips, knees and ankles along a near-horizontal
        // line, so the calibration tilt gate is satisfied.
        marks[shoulder] = Landmark(x: 0.25, y: 0.5, confidence: conf);
        marks[hip] = Landmark(x: 0.55, y: 0.52, confidence: conf);
        marks[knee] = Landmark(x: 0.75, y: 0.53, confidence: conf);
        marks[ankle] = Landmark(x: 0.9, y: 0.54, confidence: conf);

        // Elbow below the shoulder; the wrist swings to set the angle.
        marks[elbow] = Landmark(x: 0.25, y: 0.62, confidence: conf);
        final rad = elbowAngle * math.pi / 180.0;
        marks[wrist] = Landmark(
          x: 0.25 + 0.12 * math.sin(rad),
          y: 0.62 - 0.12 * math.cos(rad),
          confidence: conf,
        );
      }

      return PoseFrame(landmarks: marks, timestampMs: t);
    }

    // Both chains stay above the pushup profile's 0.4 confidence floor. That
    // floor is deliberately low — a prone body detects worse — but it still
    // applies to *every* required landmark, so an occluded side that drops
    // below it stops the frame before the side lock ever sees it. The lock's
    // job is choosing between two usable chains, not rescuing an unusable one.
    test('the engine locks the visible side and keeps it for the session', () {
      final machine = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.pushup),
        repTarget: 5,
      )..begin();

      var t = 0;
      while (machine.phase == RepPhase.calibrating && t < 8000) {
        machine.process(pushupFrame(175, left: 0.45, right: 0.95, t: t));
        t += 100;
      }

      expect(
        machine.phase,
        isNot(RepPhase.calibrating),
        reason: 'calibration never completed; the rest asserts nothing',
      );
      expect(machine.lockedSide, BodySide.right);

      // Now flip which chain the camera can see. The lock must not follow.
      for (var i = 0; i < 30; i++) {
        machine.process(pushupFrame(175, left: 0.95, right: 0.6, t: t));
        t += 100;
      }

      expect(
        machine.lockedSide,
        BodySide.right,
        reason: 'the side moved mid-set',
      );
    });

    test('a recalibrate is the one thing that re-opens it', () {
      final machine = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.pushup),
        repTarget: 5,
      )..begin();

      var t = 0;
      while (machine.phase == RepPhase.calibrating && t < 8000) {
        machine.process(pushupFrame(175, left: 0.45, right: 0.95, t: t));
        t += 100;
      }
      expect(machine.lockedSide, BodySide.right);

      machine.recalibrate();
      expect(machine.lockedSide, isNull);

      final until = t + 8000;
      while (machine.phase == RepPhase.calibrating && t < until) {
        machine.process(pushupFrame(175, left: 0.95, right: 0.45, t: t));
        t += 100;
      }

      expect(machine.lockedSide, BodySide.left);
    });
  });
}
