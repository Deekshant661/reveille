import 'exercise_profile.dart';
import 'joint_angle.dart';
import 'side_lock.dart';

/// Outcome of reading the pushup signals for a single frame.
class FusedReading {
  const FusedReading({
    required this.normalisedDepth,
    required this.elbowAngle,
    required this.displacement,
    required this.bodyLineAngle,
    required this.confidence,
    required this.disagree,
  });

  /// 0.0 = fully extended (top), 1.0 = fully flexed (bottom). This is what the
  /// state machine compares against thresholds, so both signals are mapped onto
  /// a common scale before fusion rather than being compared in native units.
  final double normalisedDepth;

  final double? elbowAngle;
  final double? displacement;
  final double? bodyLineAngle;
  final double confidence;

  /// True when the two counting signals tell contradictory stories. We refuse
  /// to count on disagreement — a false positive is far more damaging than a
  /// missed rep, because it lets the user back to bed having done nothing.
  final bool disagree;
}

/// Fuses elbow flexion with normalised vertical shoulder displacement.
///
/// Why two signals: elbow angle is the intuitive measure but degrades badly
/// under occlusion and at head-on camera angles. Shoulder height is coarser but
/// far more robust, because shoulders and hips are the most reliably detected
/// points on a prone body. Requiring agreement between a precise-but-fragile
/// signal and a coarse-but-sturdy one beats trusting either alone.
class SignalFusion {
  SignalFusion({required this.profile, required this.sideLock});

  final ExerciseProfile profile;
  final SideLock sideLock;

  double? _topShoulderY;
  double? _torsoScale;

  /// Establish the top-of-rep baseline. Called when the athlete first holds a
  /// stable extended position, and again on recalibrate.
  void calibrateBaseline(PoseFrame frame) {
    final side = sideLock.lockedSide;
    if (side == null) return;
    final sh = frame[sideLock.shoulder(side)];
    final hp = frame[sideLock.hip(side)];
    _topShoulderY = sh.y;
    // Torso length is our scale reference, so displacement is invariant to how
    // far the phone sits from the athlete.
    final scale = distance(sh, hp);
    _torsoScale = scale > 1e-4 ? scale : null;
  }

  bool get hasBaseline => _topShoulderY != null && _torsoScale != null;

  void reset() {
    _topShoulderY = null;
    _torsoScale = null;
  }

  /// Re-exported from the single tuning block in `exercise_profile.dart`.
  /// P2-2 requires every threshold to live there so Phase 5 tuning is a
  /// one-file edit; these two had escaped into this file.
  static const double fullDisplacementTorsoFraction =
      pushupFullDisplacementTorsoFraction;

  FusedReading read(PoseFrame frame) {
    final side = sideLock.lockedSide;
    if (side == null) {
      return const FusedReading(
        normalisedDepth: 0,
        elbowAngle: null,
        displacement: null,
        bodyLineAngle: null,
        confidence: 0,
        disagree: false,
      );
    }

    final sh = frame[sideLock.shoulder(side)];
    final el = frame[sideLock.elbow(side)];
    final wr = frame[sideLock.wrist(side)];
    final hp = frame[sideLock.hip(side)];
    final kn = frame[sideLock.knee(side)];

    // --- Signal A: elbow flexion, mapped to 0..1 depth
    final elbow = angleAt(sh, el, wr);
    double? depthFromElbow;
    if (elbow != null) {
      final span = profile.upThreshold - profile.downThreshold;
      depthFromElbow = ((profile.upThreshold - elbow) / span).clamp(0.0, 1.0);
    }
    final elbowConf = (sh.confidence + el.confidence + wr.confidence) / 3;

    // --- Signal B: normalised shoulder displacement, mapped to 0..1 depth
    double? displacement;
    double? depthFromDisplacement;
    if (hasBaseline) {
      // The baseline was one frame; if the athlete has since pressed higher
      // than that, drift towards the higher position. (A baseline that is
      // too high instead is caught by the stall rebaseline.)
      final top = _topShoulderY!;
      if (sh.y < top) _topShoulderY = top + baselineFollow * (sh.y - top);
      // y grows downward in image coordinates, so descending increases y.
      displacement = (sh.y - _topShoulderY!) / _torsoScale!;
      depthFromDisplacement = (displacement / fullDisplacementTorsoFraction)
          .clamp(0.0, 1.0);
    }
    final dispConf = (sh.confidence + hp.confidence) / 2;

    // --- Signal C: body line, form only, never counting
    final bodyLine = angleAt(sh, hp, kn);

    // --- Fuse, weighting by measured confidence so the system degrades
    // gracefully instead of falling off a cliff when one signal deteriorates.
    final wElbow = profile.elbowWeight * elbowConf;
    final wDisp = profile.displacementWeight * dispConf;

    var depth = 0.0;
    var totalWeight = 0.0;
    if (depthFromElbow != null && elbowConf >= profile.confidenceFloor) {
      depth += depthFromElbow * wElbow;
      totalWeight += wElbow;
    }
    if (depthFromDisplacement != null && dispConf >= profile.confidenceFloor) {
      depth += depthFromDisplacement * wDisp;
      totalWeight += wDisp;
    }
    var fused = totalWeight > 0 ? depth / totalWeight : 0.0;

    final bothUsable =
        depthFromElbow != null &&
        depthFromDisplacement != null &&
        elbowConf >= profile.confidenceFloor &&
        dispConf >= profile.confidenceFloor;
    if (bothUsable) {
      final weaker = depthFromElbow < depthFromDisplacement
          ? depthFromElbow
          : depthFromDisplacement;
      if (fused > weaker + pushupCorroborationSlack) {
        fused = weaker + pushupCorroborationSlack;
      }
    }

    // Disagreement: both signals are usable but describe different worlds.
    var disagree = false;
    if (bothUsable) {
      disagree =
          (depthFromElbow - depthFromDisplacement).abs() >
          pushupSignalDisagreementLimit;
    }

    return FusedReading(
      normalisedDepth: fused,
      elbowAngle: elbow,
      displacement: displacement,
      bodyLineAngle: bodyLine,
      confidence: totalWeight > 0 ? (elbowConf + dispConf) / 2 : 0.0,
      disagree: disagree,
    );
  }
}
