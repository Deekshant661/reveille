package dev.reveille.mission

/** What one frame's depth did to the rep in progress. */
enum class CycleEvent { NONE, DESCENDED, COMPLETED, SHALLOW }

/**
 * Kotlin port of `lib/domain/rep/rep_cycle.dart`.
 *
 * A rep is an excursion away from this athlete's resting level and most of
 * the way back, not "depth 1.0 then 0.0". The fixed figures survive only as
 * floors, so a fidget still cannot count.
 */
class RepCycle {
    private var top = 0.0
    private var peak = 0.0

    var descending = false
        private set

    /** When the athlete was last at rest: the start of the rep in progress. */
    var startMs = 0L
        private set

    /** Start over, treating [depth] as the resting level. */
    fun reset(depth: Double, timestampMs: Long) {
        top = depth
        peak = depth
        descending = false
        startMs = timestampMs
    }

    fun update(depth: Double, timestampMs: Long): CycleEvent {
        if (descending) {
            if (depth > peak) peak = depth
            val returned = top + ExerciseProfile.CYCLE_RETURN_FRACTION * (peak - top)
            if (depth > returned || depth > ExerciseProfile.CYCLE_RETURN_CEILING) {
                return CycleEvent.NONE
            }
            val deepEnough = peak >= ExerciseProfile.CYCLE_MIN_PEAK_DEPTH
            // The next rep is measured from wherever this one settles.
            top = depth
            peak = depth
            descending = false
            return if (deepEnough) CycleEvent.COMPLETED else CycleEvent.SHALLOW
        }

        if (depth < top) {
            // A new low is a new resting level.
            top = depth
            peak = depth
        }
        if (depth > peak) peak = depth

        if (depth - top >= ExerciseProfile.CYCLE_ENTER_PROMINENCE) {
            descending = true
            return CycleEvent.DESCENDED
        }

        if (depth <= top + ExerciseProfile.CYCLE_NEAR_TOP) {
            val wentPartWay =
                peak - top >= ExerciseProfile.PARTIAL_DESCENT_HINT_FLOOR
            peak = depth
            startMs = timestampMs
            if (wentPartWay) return CycleEvent.SHALLOW
        }
        return CycleEvent.NONE
    }
}
