import 'exercise_profile.dart';

/// What one frame's depth did to the rep in progress.
enum CycleEvent {
  none,

  /// Left the resting level far enough to be a rep in progress.
  descended,

  /// Came back from a peak deep enough to count.
  completed,

  /// Came back from a peak that was not deep enough.
  shallow,
}

/// Finds reps in a depth signal by their shape rather than by fixed angles.
///
/// The old rule was "depth reaches exactly 1.0, then exactly 0.0". A squat
/// that bottomed two degrees short never started; an athlete who did not lock
/// out never finished. Here a rep is an excursion away from *this athlete's*
/// resting level and most of the way back to it. The fixed figures survive
/// only as floors, so a fidget still cannot count.
class RepCycle {
  double _top = 0;
  double _peak = 0;
  bool _descending = false;
  int _startMs = 0;

  bool get descending => _descending;

  /// When the athlete was last at their resting level — the start of the rep
  /// in progress. Timed from here, not from the moment the descent was
  /// recognised, so "too fast" means the whole rep.
  int get startMs => _startMs;

  /// Start over, treating [depth] as the resting level.
  void reset(double depth, int timestampMs) {
    _top = depth;
    _peak = depth;
    _descending = false;
    _startMs = timestampMs;
  }

  CycleEvent update(double depth, int timestampMs) {
    if (_descending) {
      if (depth > _peak) _peak = depth;
      final returned = _top + cycleReturnFraction * (_peak - _top);
      if (depth > returned || depth > cycleReturnCeiling) {
        return CycleEvent.none;
      }
      final deepEnough = _peak >= cycleMinPeakDepth;
      // The next rep is measured from wherever this one settles, so an
      // athlete who stops locking out halfway through a set keeps counting.
      _top = depth;
      _peak = depth;
      _descending = false;
      return deepEnough ? CycleEvent.completed : CycleEvent.shallow;
    }

    if (depth < _top) {
      // A new low is a new resting level, and nothing above the old one was
      // an excursion from it.
      _top = depth;
      _peak = depth;
    }
    if (depth > _peak) _peak = depth;

    if (depth - _top >= cycleEnterProminence) {
      _descending = true;
      return CycleEvent.descended;
    }

    if (depth <= _top + cycleNearTop) {
      final wentPartWay = _peak - _top >= partialDescentHintFloor;
      _peak = depth;
      _startMs = timestampMs;
      if (wentPartWay) return CycleEvent.shallow;
    }
    return CycleEvent.none;
  }
}
