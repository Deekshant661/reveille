import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/side_lock.dart';
import 'package:reveille/domain/rep/signal_fusion.dart';

/// P2-16's verification, table-driven over the four cases the task names:
/// both signals agreeing, elbow occluded but displacement clean, displacement
/// flat while the elbow claims a rep, and both degraded.
///
/// The asymmetry between those cases is the whole design. A missed rep costs
/// the user one more pushup. A false positive lets them back to bed having
/// done nothing, which is the failure the product cannot afford — so the rule
/// is that agreement is required to count, and either signal alone is enough
/// to *refuse*.
void main() {
  final profile = ExerciseProfile.of(ExerciseType.pushup);

  /// A prone frame on the left side.
  ///
  /// `shoulderY` is what the displacement signal reads; `elbowAngle` is what
  /// the flexion signal reads. They are set independently on purpose — the
  /// point of the tests below is what happens when the two disagree, which a
  /// geometrically consistent fixture could not express.
  PoseFrame frame({
    required double elbowAngle,
    required double shoulderY,
    double elbowConfidence = 0.95,
    double shoulderConfidence = 0.95,
    double hipConfidence = 0.95,
  }) {
    final marks = List<Landmark>.generate(
      Lm.count,
      (_) => const Landmark(x: 0.5, y: 0.5, confidence: 0.95),
    );

    marks[Lm.leftShoulder] = Landmark(
      x: 0.25,
      y: shoulderY,
      confidence: shoulderConfidence,
    );
    // Torso length is the scale reference. 0.2 below the calibrated shoulder.
    marks[Lm.leftHip] = Landmark(
      x: 0.55,
      y: shoulderY + 0.2,
      confidence: hipConfidence,
    );
    marks[Lm.leftKnee] = Landmark(
      x: 0.75,
      y: shoulderY + 0.2,
      confidence: 0.95,
    );

    marks[Lm.leftElbow] = Landmark(
      x: 0.25,
      y: shoulderY + 0.12,
      confidence: elbowConfidence,
    );
    // The upper arm points straight up from the elbow to the shoulder, so the
    // forearm has to be rotated `elbowAngle` away from (0, -1): the y term is
    // MINUS cos. Getting this sign backwards yields `180 - angle`, which reads
    // as a fully-flexed elbow when the arm is straight — the same mistake the
    // seeded squat fixture made, where every downstream failure then pointed
    // at the counter instead of at the fixture.
    final rad = elbowAngle * math.pi / 180.0;
    marks[Lm.leftWrist] = Landmark(
      x: 0.25 + 0.12 * math.sin(rad),
      y: shoulderY + 0.12 - 0.12 * math.cos(rad),
      confidence: elbowConfidence,
    );

    return PoseFrame(landmarks: marks, timestampMs: 0);
  }

  /// A fusion primed with a committed left-side lock and a baseline taken at
  /// the top of the rep.
  SignalFusion calibrated({double topShoulderY = 0.5}) {
    final lock = SideLock()..observe(frame(elbowAngle: 175, shoulderY: 0.5));
    lock.commit();
    final fusion = SignalFusion(profile: profile, sideLock: lock)
      ..calibrateBaseline(frame(elbowAngle: 175, shoulderY: topShoulderY));
    return fusion;
  }

  /// The scale reference is the **Euclidean** shoulder-to-hip distance, not
  /// the vertical drop between them. On a prone body those are very different
  /// numbers — the hip is mostly along the frame from the shoulder, not below
  /// it — and using the vertical component here would make every displacement
  /// figure in this file wrong by a factor of 0.55.
  final torso = math.sqrt(0.3 * 0.3 + 0.2 * 0.2);
  final fullDropY = 0.5 + SignalFusion.fullDisplacementTorsoFraction * torso;

  group('both signals agree', () {
    test('at the top, depth is zero and nothing disagrees', () {
      final fusion = calibrated();

      final r = fusion.read(frame(elbowAngle: 175, shoulderY: 0.5));

      expect(r.normalisedDepth, closeTo(0, 1e-6));
      expect(r.disagree, isFalse);
      expect(r.elbowAngle, closeTo(175, 1));
    });

    test('at the bottom, depth is one and nothing disagrees', () {
      final fusion = calibrated();

      final r = fusion.read(frame(elbowAngle: 95, shoulderY: fullDropY));

      expect(r.normalisedDepth, closeTo(1, 1e-6));
      expect(r.disagree, isFalse);
    });

    test('halfway down, both land in the middle together', () {
      final fusion = calibrated();
      final halfY =
          0.5 + SignalFusion.fullDisplacementTorsoFraction * torso / 2;

      final r = fusion.read(frame(elbowAngle: 127.5, shoulderY: halfY));

      expect(r.normalisedDepth, closeTo(0.5, 0.06));
      expect(r.disagree, isFalse);
    });

    test('depth rises monotonically through a clean descent', () {
      final fusion = calibrated();
      var previous = -1.0;

      for (var i = 0; i <= 10; i++) {
        final t = i / 10;
        final r = fusion.read(
          frame(
            elbowAngle: 155 - 55 * t,
            shoulderY:
                0.5 + SignalFusion.fullDisplacementTorsoFraction * torso * t,
          ),
        );
        expect(r.normalisedDepth, greaterThanOrEqualTo(previous));
        previous = r.normalisedDepth;
      }

      expect(previous, closeTo(1, 1e-6));
    });
  });

  group('the elbow is occluded but displacement is clean', () {
    test('the rep still reads at depth — displacement carries it', () {
      // This is the case the second signal exists for. Elbows vanish behind
      // the torso at a head-on-ish angle far more often than shoulders do.
      final fusion = calibrated();

      final r = fusion.read(
        frame(
          elbowAngle: 175, // the occluded elbow lies about being extended
          shoulderY: fullDropY,
          elbowConfidence: 0.1,
        ),
      );

      expect(r.normalisedDepth, closeTo(1, 1e-6));
    });

    test('and it is not called a disagreement', () {
      // Disagreement means two *trustworthy* signals telling different
      // stories. One signal being unreadable is not a contradiction, and
      // reporting it as one would refuse a rep the user genuinely did.
      final fusion = calibrated();

      final r = fusion.read(
        frame(elbowAngle: 175, shoulderY: fullDropY, elbowConfidence: 0.1),
      );

      expect(r.disagree, isFalse);
    });

    test('the frame is flagged as lower confidence than a clean one', () {
      final fusion = calibrated();

      final clean = fusion.read(frame(elbowAngle: 95, shoulderY: fullDropY));
      final occluded = fusion.read(
        frame(elbowAngle: 95, shoulderY: fullDropY, elbowConfidence: 0.1),
      );

      expect(occluded.confidence, lessThan(clean.confidence));
    });
  });

  group('displacement is flat but the elbow claims a rep', () {
    test('the signals are reported as disagreeing', () {
      // Someone bending their arms while their shoulders stay put is not doing
      // a pushup — most often they are kneeling and folding at the elbow.
      final fusion = calibrated();

      final r = fusion.read(frame(elbowAngle: 95, shoulderY: 0.5));

      expect(r.disagree, isTrue);
    });

    test('and the same in reverse — a body that drops with straight arms', () {
      final fusion = calibrated();

      final r = fusion.read(frame(elbowAngle: 175, shoulderY: fullDropY));

      expect(r.disagree, isTrue);
    });

    test('a small divergence is tolerated, because no two signals match', () {
      // The limit exists so ordinary measurement noise does not stall a set.
      final fusion = calibrated();
      final nearlyHalf =
          0.5 + SignalFusion.fullDisplacementTorsoFraction * torso * 0.45;

      final r = fusion.read(frame(elbowAngle: 127.5, shoulderY: nearlyHalf));

      expect(r.disagree, isFalse);
    });

    test('the limit is the one from the tuning block, not a local copy', () {
      // P2-2 requires every threshold to live in exercise_profile.dart so
      // Phase 5 tuning is a one-file edit. This one had escaped once already.
      expect(
        SignalFusion.fullDisplacementTorsoFraction,
        pushupFullDisplacementTorsoFraction,
      );
      expect(pushupSignalDisagreementLimit, greaterThan(0));
    });
  });

  group('both signals degraded', () {
    test('depth reads zero rather than guessing', () {
      // Guessing in the athlete's favour is the false positive the whole
      // strategy is built to avoid.
      final fusion = calibrated();

      final r = fusion.read(
        frame(
          elbowAngle: 95,
          shoulderY: fullDropY,
          elbowConfidence: 0.1,
          shoulderConfidence: 0.1,
          hipConfidence: 0.1,
        ),
      );

      expect(r.normalisedDepth, 0);
      expect(r.confidence, 0);
    });

    test('and it is not reported as a disagreement either', () {
      final fusion = calibrated();

      final r = fusion.read(
        frame(
          elbowAngle: 95,
          shoulderY: fullDropY,
          elbowConfidence: 0.1,
          shoulderConfidence: 0.1,
          hipConfidence: 0.1,
        ),
      );

      expect(r.disagree, isFalse);
    });
  });

  group('scale invariance', () {
    test('the same rep at twice the distance reads the same depth', () {
      // Displacement is divided by the calibrated torso length precisely so
      // that how far the phone sits from the athlete does not change the
      // count. Without it, everyone would have to prop their phone at the
      // distance the thresholds were tuned at.
      /// The whole body scales together, as it does when the phone moves
      /// further away — scaling only the vertical offset would test nothing.
      PoseFrame scaled(double torsoLength, double dropFraction) {
        final marks = List<Landmark>.generate(
          Lm.count,
          (_) => const Landmark(x: 0.5, y: 0.5, confidence: 0.95),
        );
        final y = 0.3 + torsoLength * dropFraction;
        marks[Lm.leftShoulder] = Landmark(x: 0.2, y: y, confidence: 0.95);
        marks[Lm.leftHip] = Landmark(
          x: 0.2 + torsoLength,
          y: y,
          confidence: 0.95,
        );
        marks[Lm.leftKnee] = Landmark(
          x: 0.2 + torsoLength * 2,
          y: y,
          confidence: 0.95,
        );
        marks[Lm.leftElbow] = Landmark(
          x: 0.2,
          y: y + torsoLength * 0.4,
          confidence: 0.95,
        );
        marks[Lm.leftWrist] = Landmark(
          x: 0.2,
          y: y + torsoLength * 0.8,
          confidence: 0.95,
        );
        return PoseFrame(landmarks: marks, timestampMs: 0);
      }

      double depthAt(double torsoLength) {
        final lock = SideLock()..observe(scaled(torsoLength, 0));
        lock.commit();
        final fusion = SignalFusion(profile: profile, sideLock: lock)
          ..calibrateBaseline(scaled(torsoLength, 0));
        return fusion
            .read(
              scaled(
                torsoLength,
                SignalFusion.fullDisplacementTorsoFraction / 2,
              ),
            )
            .displacement!;
      }

      expect(
        depthAt(0.1),
        closeTo(depthAt(0.3), 1e-6),
        reason: 'displacement is not scale-invariant',
      );
    });

    test('a degenerate torso does not produce a baseline', () {
      // Shoulder and hip on top of each other would divide by ~zero and send
      // displacement to infinity. Better to have no displacement signal and
      // let the elbow carry the rep.
      final marks = List<Landmark>.generate(
        Lm.count,
        (_) => const Landmark(x: 0.5, y: 0.5, confidence: 0.95),
      );
      final degenerate = PoseFrame(landmarks: marks, timestampMs: 0);

      final lock = SideLock()..observe(degenerate);
      lock.commit();
      final fusion = SignalFusion(profile: profile, sideLock: lock)
        ..calibrateBaseline(degenerate);

      expect(fusion.hasBaseline, isFalse);
      expect(fusion.read(degenerate).displacement, isNull);
    });
  });

  group('before anything is locked or calibrated', () {
    test('an uncommitted side lock yields a null reading, not a zero rep', () {
      final fusion = SignalFusion(profile: profile, sideLock: SideLock());

      final r = fusion.read(frame(elbowAngle: 95, shoulderY: fullDropY));

      expect(r.normalisedDepth, 0);
      expect(r.elbowAngle, isNull);
      expect(r.confidence, 0);
      expect(r.disagree, isFalse);
    });

    test('without a baseline the elbow alone drives depth', () {
      // Between the side lock committing and the baseline being taken there is
      // no displacement reference. Refusing to read at all would stall the set.
      final lock = SideLock()..observe(frame(elbowAngle: 175, shoulderY: 0.5));
      lock.commit();
      final fusion = SignalFusion(profile: profile, sideLock: lock);

      final r = fusion.read(frame(elbowAngle: 95, shoulderY: 0.5));

      expect(r.displacement, isNull);
      expect(r.normalisedDepth, closeTo(1, 1e-6));
      expect(r.disagree, isFalse);
    });

    test('a reset clears the baseline so a recalibrate re-takes it', () {
      final fusion = calibrated();
      expect(fusion.hasBaseline, isTrue);

      fusion.reset();

      expect(fusion.hasBaseline, isFalse);
    });
  });

  group('the body line is form only', () {
    test('it is reported but never moves the depth', () {
      // Signal C exists to catch sagging hips. Letting it into the count would
      // mean a sagging pushup is a shallower one, which is not what it is.
      final fusion = calibrated();

      final r = fusion.read(frame(elbowAngle: 95, shoulderY: fullDropY));

      expect(r.bodyLineAngle, isNotNull);
      expect(r.normalisedDepth, closeTo(1, 1e-6));
    });
  });
}
