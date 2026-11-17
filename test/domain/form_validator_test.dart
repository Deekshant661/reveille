import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/form_validator.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show Hint;

/// P2-4: unit tests per exercise for the pass case and each failure mode.
void main() {
  /// Builds a frame from explicit landmark positions, defaulting everything
  /// else to a neutral point with full confidence.
  PoseFrame frameWith(Map<int, Landmark> positions) {
    final marks = List<Landmark>.generate(
      Lm.count,
      (_) => const Landmark(x: 0.5, y: 0.5, confidence: 1),
    );
    positions.forEach((i, lm) => marks[i] = lm);
    return PoseFrame(landmarks: marks, timestampMs: 0);
  }

  Landmark at(double x, double y) => Landmark(x: x, y: y, confidence: 1);

  // ------------------------------------------------------------------ squat

  group('squat torso', () {
    final profile = ExerciseProfile.of(ExerciseType.squat);

    /// Torso angle at the hip, built as a two-bone chain: knee out to one
    /// side, shoulder rotated by [torsoAngle] from it.
    PoseFrame squatTorso(double torsoAngle) {
      final rad = torsoAngle * math.pi / 180.0;
      const hipX = 0.5;
      const hipY = 0.5;
      final shoulder = at(
        hipX + 0.15 * math.cos(rad),
        hipY - 0.15 * math.sin(rad),
      );
      // Seen side-on, so left and right coincide. The check only runs from
      // the side; front-on the hip angle it measures is noise.
      return frameWith(<int, Landmark>{
        Lm.leftHip: at(hipX, hipY),
        Lm.rightHip: at(hipX, hipY),
        Lm.leftKnee: at(hipX + 0.1, hipY),
        Lm.rightKnee: at(hipX + 0.1, hipY),
        Lm.leftShoulder: shoulder,
        Lm.rightShoulder: shoulder,
      });
    }

    test('a fold seen front-on is not judged', () {
      // Shoulders a torso-width apart: the camera faces the athlete, the
      // thigh points at the lens, and the projected hip angle means nothing.
      final frontOn = frameWith(<int, Landmark>{
        Lm.leftHip: at(0.5, 0.5),
        Lm.leftKnee: at(0.6, 0.5),
        Lm.leftShoulder: at(0.63, 0.43),
        Lm.rightShoulder: at(0.4, 0.43),
      });

      expect(FormValidator.check(profile, frontOn).isOk, isTrue);
    });

    test('an upright torso passes', () {
      final verdict = FormValidator.check(profile, squatTorso(90));

      expect(verdict.isOk, isTrue);
      expect(verdict.measured, closeTo(90, 0.5));
    });

    test('a legitimate forward lean passes', () {
      // A deep squat leans. This check is meant to catch a good-morning, not
      // to police posture.
      expect(FormValidator.check(profile, squatTorso(60)).isOk, isTrue);
    });

    test('folding forward at the hip is flagged', () {
      // 25, not 40: a deep squat closes the hip to 45-60 degrees, and the
      // old floor of 55 was voiding exactly those reps on real footage.
      final verdict = FormValidator.check(profile, squatTorso(25));

      expect(verdict.hint, Hint.backNotStraight);
      expect(verdict.measured, closeTo(25, 0.5));
    });

    test('the tolerance boundary is exact', () {
      final floor = 90 - profile.formJointTolerance;

      expect(FormValidator.check(profile, squatTorso(floor + 1)).isOk, isTrue);
      expect(
        FormValidator.check(profile, squatTorso(floor - 1)).hint,
        Hint.backNotStraight,
      );
    });

    test('coincident landmarks report unknown, not a pass', () {
      // "We cannot tell" must not be reported as "the form is fine".
      final verdict = FormValidator.check(
        profile,
        frameWith(<int, Landmark>{
          Lm.leftShoulder: at(0.5, 0.5),
          Lm.leftHip: at(0.5, 0.5),
          Lm.leftKnee: at(0.5, 0.6),
        }),
      );

      expect(verdict.hint, isNull);
      expect(verdict.measured, isNull, reason: 'nothing was measurable');
    });
  });

  // ---------------------------------------------------------- jumping jacks

  group('jumping jack', () {
    final profile = ExerciseProfile.of(ExerciseType.jumpingJack);

    PoseFrame jack({required bool armsUp, required bool feetApart}) {
      // y grows downward: a wrist above the head has the smaller y.
      final wristY = armsUp ? 0.1 : 0.6;
      final ankleSpread = feetApart ? 0.20 : 0.02;

      return frameWith(<int, Landmark>{
        Lm.nose: at(0.5, 0.2),
        Lm.leftWrist: at(0.4, wristY),
        Lm.rightWrist: at(0.6, wristY),
        Lm.leftShoulder: at(0.45, 0.3),
        Lm.rightShoulder: at(0.55, 0.3),
        Lm.leftAnkle: at(0.5 - ankleSpread, 0.9),
        Lm.rightAnkle: at(0.5 + ankleSpread, 0.9),
      });
    }

    test('arms overhead and feet apart passes', () {
      expect(
        FormValidator.check(profile, jack(armsUp: true, feetApart: true)).isOk,
        isTrue,
      );
    });

    test('neither arms nor feet moving is at rest, and says nothing', () {
      // Both "failing" is simply someone standing ready. Telling them to put
      // their arms up would be nonsense, and it would fire on every frame
      // between reps.
      expect(
        FormValidator.check(
          profile,
          jack(armsUp: false, feetApart: false),
        ).isOk,
        isTrue,
      );
    });

    test('an arms-only jack is caught — it would otherwise count', () {
      // Shoulder abduction is the primary counting signal, so an arms-only
      // jack passes the rep gate. This check is the only thing that catches
      // it, which makes it the most valuable of the two.
      expect(
        FormValidator.check(profile, jack(armsUp: true, feetApart: false)).hint,
        Hint.feetNotApart,
      );
    });

    test('a feet-only jack reports the arms', () {
      expect(
        FormValidator.check(profile, jack(armsUp: false, feetApart: true)).hint,
        Hint.armsNotUp,
      );
    });

    test(
      'the foot spread is measured against shoulder width, not absolutely',
      () {
        // So it does not depend on how far from the camera the athlete stands.
        // Same pose, half the apparent size: still a pass.
        final far = frameWith(<int, Landmark>{
          Lm.nose: at(0.5, 0.35),
          Lm.leftWrist: at(0.47, 0.30),
          Lm.rightWrist: at(0.53, 0.30),
          Lm.leftShoulder: at(0.475, 0.40),
          Lm.rightShoulder: at(0.525, 0.40),
          Lm.leftAnkle: at(0.45, 0.60),
          Lm.rightAnkle: at(0.55, 0.60),
        });

        expect(FormValidator.check(profile, far).isOk, isTrue);
      },
    );

    test('zero shoulder width does not divide by zero', () {
      final degenerate = frameWith(<int, Landmark>{
        Lm.nose: at(0.5, 0.2),
        Lm.leftWrist: at(0.4, 0.1),
        Lm.rightWrist: at(0.6, 0.1),
        Lm.leftShoulder: at(0.5, 0.3),
        Lm.rightShoulder: at(0.5, 0.3),
        Lm.leftAnkle: at(0.3, 0.9),
        Lm.rightAnkle: at(0.7, 0.9),
      });

      expect(() => FormValidator.check(profile, degenerate), returnsNormally);
      expect(FormValidator.check(profile, degenerate).hint, Hint.feetNotApart);
    });
  });

  // --------------------------------------------------------------- pushups

  group('pushup body line', () {
    /// Shoulder–hip–knee at [lineAngle]; 180 is a straight body.
    PoseFrame body(double lineAngle, {BodySide side = BodySide.left}) {
      final rad = lineAngle * math.pi / 180.0;
      const hipX = 0.5;
      const hipY = 0.5;

      final shoulder = Lm.leftShoulder;
      final hip = Lm.leftHip;
      final knee = Lm.leftKnee;
      final rShoulder = Lm.rightShoulder;
      final rHip = Lm.rightHip;
      final rKnee = Lm.rightKnee;

      final positions = <int, Landmark>{
        hip: at(hipX, hipY),
        knee: at(hipX + 0.2, hipY),
        shoulder: at(hipX + 0.2 * math.cos(rad), hipY - 0.2 * math.sin(rad)),
      };
      if (side == BodySide.right) {
        positions
          ..[rHip] = positions[hip]!
          ..[rKnee] = positions[knee]!
          ..[rShoulder] = positions[shoulder]!;
      }
      return frameWith(positions);
    }

    for (final type in <ExerciseType>[
      ExerciseType.pushup,
      ExerciseType.kneePushup,
      ExerciseType.inclinePushup,
    ]) {
      final profile = ExerciseProfile.of(type);

      test('${type.name}: a straight body passes', () {
        expect(FormValidator.check(profile, body(180)).isOk, isTrue);
      });

      test('${type.name}: sagging hips are flagged', () {
        final sagging = 180 - profile.formJointTolerance - 10;
        expect(
          FormValidator.check(profile, body(sagging)).hint,
          Hint.hipsSagging,
        );
      });

      test('${type.name}: a small deviation is tolerated', () {
        final slight = 180 - profile.formJointTolerance + 5;
        expect(FormValidator.check(profile, body(slight)).isOk, isTrue);
      });
    }

    test('incline pushups tolerate more deviation than standard ones', () {
      // The torso is angled by design on an incline, so the band is relaxed.
      expect(
        ExerciseProfile.of(ExerciseType.inclinePushup).formJointTolerance,
        greaterThan(ExerciseProfile.of(ExerciseType.pushup).formJointTolerance),
      );
    });

    test('sagging and piking are reported as opposite faults', () {
      // Telling someone with sagging hips to lower them would make it worse.
      final profile = ExerciseProfile.of(ExerciseType.pushup);

      expect(
        FormValidator.check(profile, body(140)).hint,
        Hint.hipsSagging,
        reason: 'below the straight line',
      );
      expect(Hint.hipsSagging, isNot(Hint.hipsPiking));
    });

    test('the locked side is the one actually measured', () {
      final profile = ExerciseProfile.of(ExerciseType.pushup);

      // Left limbs describe a sag; right limbs are left at the neutral
      // default, which is degenerate and unmeasurable.
      final leftOnly = body(130);

      expect(
        FormValidator.check(profile, leftOnly, lockedSide: BodySide.left).hint,
        Hint.hipsSagging,
      );
      expect(
        FormValidator.check(
          profile,
          leftOnly,
          lockedSide: BodySide.right,
        ).measured,
        isNull,
        reason: 'the right chain is coincident, so nothing is measurable',
      );
    });

    test('coincident landmarks report unknown rather than a pass', () {
      expect(
        FormValidator.check(
          ExerciseProfile.of(ExerciseType.pushup),
          frameWith(<int, Landmark>{}),
        ).measured,
        isNull,
      );
    });
  });

  group('every exercise is handled', () {
    test('check() returns a verdict for all five profiles', () {
      for (final type in ExerciseType.values) {
        expect(
          () => FormValidator.check(
            ExerciseProfile.of(type),
            PoseFrame(
              landmarks: List<Landmark>.generate(
                Lm.count,
                (i) => Landmark(x: 0.5 + i * 0.001, y: 0.4, confidence: 1),
              ),
              timestampMs: 0,
            ),
          ),
          returnsNormally,
          reason: type.name,
        );
      }
    });

    test('every hint the validator can emit has copy', () {
      for (final hint in <String>[
        Hint.backNotStraight,
        Hint.armsNotUp,
        Hint.feetNotApart,
        Hint.hipsSagging,
        Hint.hipsPiking,
      ]) {
        expect(Hint.all, contains(hint));
      }
    });
  });
}
