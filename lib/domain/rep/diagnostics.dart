import 'rep_state_machine.dart' show RepPhase;

/// Names of the gates a frame has to pass before a rep is counted.
///
/// Stable keys rather than display text, for the same reason [Hint] uses keys:
/// these cross the platform channel and are read by the Kotlin and Swift ports.
/// A gate that is renamed on one side and not the other is a HUD that lies
/// about which check failed, which is worse than no HUD at all.
abstract final class Gate {
  /// Every required landmark is above the profile's confidence floor.
  static const tracking = 'tracking';

  /// The descent reached full depth on the normalised 0..1 scale.
  static const depth = 'depth';

  /// The rep took between the profile's minimum and maximum durations.
  static const timing = 'timing';

  /// No secondary-joint form fault this rep.
  static const form = 'form';

  /// The fused signals agree with each other. Always true for the
  /// single-angle exercises, which have nothing to disagree with.
  static const agreement = 'agreement';

  static const all = <String>[tracking, depth, timing, form, agreement];
}

/// Everything the Phase 5 tuning HUD needs about one frame.
///
/// Deliberately a snapshot of values the engine has *already* computed rather
/// than a second pass over the frame. A HUD that recalculates is a HUD that can
/// disagree with the counter it is meant to be explaining, and then two hours
/// of tuning go into chasing a discrepancy that only exists on screen.
///
/// Debug-only in the sense that nothing but the HUD reads it, but it is
/// computed unconditionally: branching the engine on build mode would mean the
/// thing being tuned is not the thing that ships.
class RepDiagnostics {
  const RepDiagnostics({
    required this.phase,
    this.depth,
    this.primaryAngle,
    this.gates = const <String, bool>{},
    this.signals = const <String, double>{},
    this.displacement,
    this.lockedSide,
    this.sideMargin,
    this.landmarkConfidence = const <int, double>{},
  });

  final RepPhase phase;

  /// 0.0 at the top of a rep, 1.0 at full depth. Null when unreadable.
  final double? depth;

  /// The exercise's primary joint angle in degrees — knee for squats, elbow
  /// for pushups. Null when the joint could not be measured.
  final double? primaryAngle;

  /// Per-gate pass/fail, keyed by [Gate]. A gate absent from the map is one
  /// that does not apply in the current phase, which is not the same as failing
  /// — the HUD renders those greyed rather than red.
  final Map<String, bool> gates;

  /// Raw signal values and their current fusion weights. Empty for the
  /// single-angle exercises.
  final Map<String, double> signals;

  /// Normalised shoulder displacement, in torso lengths. Pushups only.
  final double? displacement;

  /// `left` or `right`, once committed.
  final String? lockedSide;

  /// Confidence margin between the chosen and rejected limb chain. A small
  /// margin means a near head-on view, which is a placement problem.
  final double? sideMargin;

  /// Confidence per required landmark, keyed by landmark index.
  final Map<int, double> landmarkConfidence;

  static const RepDiagnostics idle = RepDiagnostics(phase: RepPhase.idle);
}
