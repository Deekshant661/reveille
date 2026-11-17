import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/calibration.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show Hint;

void main() {
  PoseFrame frame(
    int t, {
    double confidence = 1.0,
    Map<int, Landmark> overrides = const <int, Landmark>{},
    bool prone = false,
  }) {
    final marks = List<Landmark>.generate(
      Lm.count,
      (_) => Landmark(x: 0.5, y: 0.5, confidence: confidence),
    );

    if (prone) {
      // A horizontal body: shoulder and hip at roughly the same height.
      marks[Lm.leftShoulder] = Landmark(x: 0.3, y: 0.5, confidence: confidence);
      marks[Lm.rightShoulder] = Landmark(
        x: 0.3,
        y: 0.52,
        confidence: confidence,
      );
      marks[Lm.leftHip] = Landmark(x: 0.6, y: 0.53, confidence: confidence);
      marks[Lm.rightHip] = Landmark(x: 0.6, y: 0.55, confidence: confidence);
      marks[Lm.leftKnee] = Landmark(x: 0.75, y: 0.56, confidence: confidence);
      marks[Lm.rightKnee] = Landmark(x: 0.75, y: 0.58, confidence: confidence);
      marks[Lm.leftAnkle] = Landmark(x: 0.9, y: 0.60, confidence: confidence);
      marks[Lm.rightAnkle] = Landmark(x: 0.9, y: 0.62, confidence: confidence);
      marks[Lm.leftWrist] = Landmark(x: 0.3, y: 0.75, confidence: confidence);
      marks[Lm.rightWrist] = Landmark(x: 0.3, y: 0.76, confidence: confidence);
      marks[Lm.leftElbow] = Landmark(x: 0.3, y: 0.63, confidence: confidence);
      marks[Lm.rightElbow] = Landmark(x: 0.3, y: 0.64, confidence: confidence);
    } else {
      marks[Lm.leftShoulder] = Landmark(
        x: 0.45,
        y: 0.2,
        confidence: confidence,
      );
      marks[Lm.rightShoulder] = Landmark(
        x: 0.55,
        y: 0.2,
        confidence: confidence,
      );
      marks[Lm.leftHip] = Landmark(x: 0.46, y: 0.5, confidence: confidence);
      marks[Lm.rightHip] = Landmark(x: 0.54, y: 0.5, confidence: confidence);
      marks[Lm.leftKnee] = Landmark(x: 0.46, y: 0.7, confidence: confidence);
      marks[Lm.rightKnee] = Landmark(x: 0.54, y: 0.7, confidence: confidence);
      marks[Lm.leftAnkle] = Landmark(x: 0.46, y: 0.9, confidence: confidence);
      marks[Lm.rightAnkle] = Landmark(x: 0.54, y: 0.9, confidence: confidence);
      marks[Lm.leftWrist] = Landmark(x: 0.4, y: 0.5, confidence: confidence);
      marks[Lm.rightWrist] = Landmark(x: 0.6, y: 0.5, confidence: confidence);
      marks[Lm.leftElbow] = Landmark(x: 0.42, y: 0.35, confidence: confidence);
      marks[Lm.rightElbow] = Landmark(x: 0.58, y: 0.35, confidence: confidence);
    }

    overrides.forEach((i, lm) => marks[i] = lm);
    return PoseFrame(landmarks: marks, timestampMs: t);
  }

  final squat = ExerciseProfile.of(ExerciseType.squat);
  final pushup = ExerciseProfile.of(ExerciseType.pushup);

  group('the hold is measured in time, not frames', () {
    test('a well-framed body becomes ready after exactly the hold', () {
      // The S-3 bug: 45 frames assumed 30fps, so at the 15fps this app budgets
      // for it silently became a three-second hold.
      final c = CalibrationEvaluator(squat);

      expect(c.evaluate(frame(0)).ready, isFalse);
      expect(c.evaluate(frame(1499)).ready, isFalse);
      expect(c.evaluate(frame(1500)).ready, isTrue);
    });

    test('the hold is the same duration at any frame rate', () {
      // Ten frames spanning 1.5s (a slow device) must behave exactly like
      // fifty frames spanning 1.5s (a fast one).
      final slow = CalibrationEvaluator(squat);
      for (var i = 0; i < 10; i++) {
        slow.evaluate(frame(i * 150));
      }
      expect(slow.evaluate(frame(1500)).ready, isTrue);

      final fast = CalibrationEvaluator(squat);
      for (var i = 0; i < 50; i++) {
        fast.evaluate(frame(i * 30));
      }
      expect(fast.evaluate(frame(1500)).ready, isTrue);
    });

    test('progress rises towards the hold for the silhouette to fill', () {
      final c = CalibrationEvaluator(squat)..evaluate(frame(0));

      expect(c.evaluate(frame(375)).holdProgress, closeTo(0.25, 0.01));
      expect(c.evaluate(frame(750)).holdProgress, closeTo(0.5, 0.01));
      expect(c.evaluate(frame(1500)).holdProgress, 1);
    });

    test('a fault mid-hold restarts the clock', () {
      // Drifting out and back is not a stable hold.
      final c = CalibrationEvaluator(squat)..evaluate(frame(0));
      expect(c.evaluate(frame(1000)).holdProgress, greaterThan(0));

      c.evaluate(frame(1100, confidence: 0.1));

      expect(c.evaluate(frame(1200)).holdProgress, 0);
      expect(c.evaluate(frame(2000)).ready, isFalse);
      expect(c.evaluate(frame(2700)).ready, isTrue);
    });

    test('reset clears the hold', () {
      final c = CalibrationEvaluator(squat)..evaluate(frame(0));
      c.reset();

      expect(c.evaluate(frame(1500)).ready, isFalse);
    });
  });

  group('guidance for upright exercises', () {
    test('an empty frame says nobody is there', () {
      final c = CalibrationEvaluator(squat);

      expect(c.evaluate(frame(0, confidence: 0.01)).hint, Hint.noPerson);
    });

    test('a dark room is distinguished from an absent person', () {
      // Different fix. "Step into frame" is useless advice when the problem is
      // that the light is off.
      final c = CalibrationEvaluator(squat);

      expect(c.evaluate(frame(0, confidence: 0.15)).hint, Hint.lowLight);
    });

    test('missing feet says step back, not step into frame', () {
      // The most common framing error for a phone propped on the floor.
      final c = CalibrationEvaluator(squat);

      final status = c.evaluate(
        frame(
          0,
          overrides: <int, Landmark>{
            Lm.leftAnkle: const Landmark(x: 0.46, y: 0.9, confidence: 0.2),
            Lm.rightAnkle: const Landmark(x: 0.54, y: 0.9, confidence: 0.2),
          },
        ),
      );

      expect(status.hint, Hint.feetNotInFrame);
    });

    test('a missing upper body says out of frame', () {
      final c = CalibrationEvaluator(squat);

      final status = c.evaluate(
        frame(
          0,
          overrides: <int, Landmark>{
            Lm.leftShoulder: const Landmark(x: 0.45, y: 0.2, confidence: 0.2),
            Lm.rightShoulder: const Landmark(x: 0.55, y: 0.2, confidence: 0.2),
          },
        ),
      );

      expect(status.hint, Hint.outOfFrame);
    });

    test('one hidden side does not block a squat', () {
      // Side-on, the far shoulder is behind the near one. Demanding both was
      // demanding something no side-on camera can provide.
      final c = CalibrationEvaluator(squat);

      final status = c.evaluate(
        frame(
          0,
          overrides: <int, Landmark>{
            Lm.leftShoulder: const Landmark(x: 0.45, y: 0.2, confidence: 0.2),
          },
        ),
      );

      expect(status.hint, Hint.getIntoPosition);
    });

    test('a well-framed body reports getIntoPosition while holding', () {
      // Not silence: the user needs to know the app has seen them and is
      // waiting, or they will move and restart the hold.
      final c = CalibrationEvaluator(squat);

      expect(c.evaluate(frame(0)).hint, Hint.getIntoPosition);
      expect(c.evaluate(frame(1500)).hint, isNull);
    });

    test('body height alone does not block a fully-tracked body', () {
      // Rejected deliberately: height is a proxy for distance, not a fact
      // about whether the joints are visible. Refusing to start while every
      // landmark is tracked is the one failure this screen must not have.
      final c = CalibrationEvaluator(squat);

      final close = frame(
        0,
        overrides: <int, Landmark>{
          for (final i in squat.requiredLandmarks)
            i: const Landmark(x: 0.5, y: 0.5, confidence: 0.9),
        },
      );

      expect(c.evaluate(close).hint, Hint.getIntoPosition);
      expect(c.evaluate(frame(1500)).ready, isTrue);
    });
  });

  group('guidance for pushups', () {
    test('a prone body at a sensible placement calibrates', () {
      final c = CalibrationEvaluator(pushup);

      expect(c.evaluate(frame(0, prone: true)).hint, Hint.getIntoPosition);
      expect(c.evaluate(frame(1500, prone: true)).ready, isTrue);
    });

    test('a standing body is refused — they have not got down yet', () {
      final c = CalibrationEvaluator(pushup);

      expect(c.evaluate(frame(0)).hint, Hint.getIntoPosition);
      expect(
        c.evaluate(frame(1500)).ready,
        isFalse,
        reason: 'an upright shoulder-hip line is not a plank',
      );
    });

    test('missing ankles says step back for standard pushups', () {
      final c = CalibrationEvaluator(pushup);

      final status = c.evaluate(
        frame(
          0,
          prone: true,
          overrides: <int, Landmark>{
            Lm.leftAnkle: const Landmark(x: 0.9, y: 0.6, confidence: 0.1),
            Lm.rightAnkle: const Landmark(x: 0.9, y: 0.62, confidence: 0.1),
          },
        ),
      );

      expect(status.hint, Hint.feetNotInFrame);
    });

    test('knee pushups do not demand ankles', () {
      // The feet are usually out of shot for this variant, and demanding them
      // would block a legitimate exercise.
      final c = CalibrationEvaluator(
        ExerciseProfile.of(ExerciseType.kneePushup),
      );

      final status = c.evaluate(
        frame(
          0,
          prone: true,
          overrides: <int, Landmark>{
            Lm.leftAnkle: const Landmark(x: 0.9, y: 0.6, confidence: 0.0),
            Lm.rightAnkle: const Landmark(x: 0.9, y: 0.62, confidence: 0.0),
          },
        ),
      );

      expect(status.hint, Hint.getIntoPosition);
    });

    test('a foreshortened body says the phone is too low', () {
      // A phone flat on the floor sees the body edge-on, which is the
      // placement the strategy doc blames for ~61% detection.
      final c = CalibrationEvaluator(pushup);

      // Wide across the frame but with almost no vertical extent: the body is
      // fully in view from the side, and the camera is level with it. Width
      // has to stay large here or this becomes the head-on case instead, and
      // the two have opposite fixes.
      final flat = frame(
        0,
        prone: true,
        overrides: <int, Landmark>{
          for (final (n, i) in pushup.requiredLandmarks.indexed)
            i: Landmark(
              x: 0.08 + n * 0.07,
              y: 0.50 + (n.isEven ? 0.002 : 0),
              confidence: 0.9,
            ),
        },
      );

      expect(c.evaluate(flat).hint, Hint.phoneTooLow);
    });

    test('a head-on view says to move the phone to the side', () {
      // Looking down the body's own axis is the placement the strategy doc
      // blames for ~61% detection against ~86% at a diagonal: the near limbs
      // occlude the far ones completely and the side lock becomes a coin toss.
      // Until this task `phone_wrong_angle` was a contract key with copy and
      // nothing that could ever emit it.
      final c = CalibrationEvaluator(pushup);

      final headOn = frame(
        0,
        prone: true,
        overrides: <int, Landmark>{
          // Shoulders at their widest, torso projecting to almost nothing:
          // the body recedes away from the camera rather than lying across
          // the view.
          Lm.leftShoulder: const Landmark(x: 0.40, y: 0.50, confidence: 0.9),
          Lm.rightShoulder: const Landmark(x: 0.60, y: 0.50, confidence: 0.9),
          Lm.leftHip: const Landmark(x: 0.45, y: 0.55, confidence: 0.9),
          Lm.rightHip: const Landmark(x: 0.55, y: 0.55, confidence: 0.9),
        },
      );

      expect(c.evaluate(headOn).hint, Hint.phoneWrongAngle);
    });

    test('the side view is not mistaken for the head-on one', () {
      // The two faults have opposite corrections, so a false positive here
      // would send someone with good placement off to the side and make it
      // worse. The default prone fixture is a proper diagonal view.
      final c = CalibrationEvaluator(pushup);

      expect(
        c.evaluate(frame(0, prone: true)).hint,
        isNot(Hint.phoneWrongAngle),
      );
      expect(c.evaluate(frame(1500, prone: true)).ready, isTrue);
    });

    test('knee pushups reach ready with the feet entirely absent', () {
      // Not just "no ankle complaint" — the variant has to actually be
      // startable, which is the thing a user would notice.
      final c = CalibrationEvaluator(
        ExerciseProfile.of(ExerciseType.kneePushup),
      );

      PoseFrame noFeet(int t) => frame(
        t,
        prone: true,
        overrides: <int, Landmark>{
          Lm.leftAnkle: const Landmark(x: 0, y: 0, confidence: 0),
          Lm.rightAnkle: const Landmark(x: 0, y: 0, confidence: 0),
        },
      );

      expect(c.evaluate(noFeet(0)).ready, isFalse);
      expect(c.evaluate(noFeet(1500)).ready, isTrue);
    });

    test('the ankle exemption is in the profile, not in the evaluator', () {
      // The evaluator asks the profile what it requires. Hard-coding the
      // variant here would put the same knowledge in two places, and the
      // Kotlin port would have to reproduce whichever one happened to be live.
      final knee = ExerciseProfile.of(ExerciseType.kneePushup);

      expect(knee.requiredLandmarks, isNot(contains(Lm.leftAnkle)));
      expect(knee.requiredLandmarks, isNot(contains(Lm.rightAnkle)));
      expect(pushup.requiredLandmarks, contains(Lm.leftAnkle));
      expect(pushup.requiredLandmarks, contains(Lm.rightAnkle));
    });

    test('wrists are required, because the elbow signal needs them', () {
      // The elbow angle is shoulder-elbow-wrist. A missing wrist is a missing
      // counting signal, not a cosmetic gap.
      for (final type in <ExerciseType>[
        ExerciseType.pushup,
        ExerciseType.kneePushup,
      ]) {
        final p = ExerciseProfile.of(type);
        expect(p.requiredLandmarks, contains(Lm.leftWrist), reason: type.name);
        expect(p.requiredLandmarks, contains(Lm.rightWrist), reason: type.name);
        expect(p.requiredLandmarks, contains(Lm.leftHip), reason: type.name);
        expect(p.requiredLandmarks, contains(Lm.rightHip), reason: type.name);
      }
    });
  });

  group('every hint the evaluator emits is a real contract key', () {
    test('all of them are in Hint.all', () {
      for (final hint in <String>[
        Hint.noPerson,
        Hint.lowLight,
        Hint.outOfFrame,
        Hint.feetNotInFrame,
        Hint.getIntoPosition,
        Hint.phoneTooLow,
        Hint.phoneWrongAngle,
      ]) {
        expect(Hint.all, contains(hint));
      }
    });
  });
}
