package dev.reveille.mission

/**
 * Kotlin port of `lib/domain/rep/landmark_smoother.dart`: a One Euro filter on
 * landmark x/y, run on every tracked frame before anything measures it.
 *
 * Only `+ - * /` and in the Dart's operation order, deliberately: the parity
 * fixture needs the same bits, and reordering a product changes the rounding.
 */
class LandmarkSmoother {
    private val x = Array(Lm.COUNT) { Axis() }
    private val y = Array(Lm.COUNT) { Axis() }
    private var lastMs: Long? = null

    fun reset() {
        lastMs = null
        x.forEach(Axis::reset)
        y.forEach(Axis::reset)
    }

    /** The frame with x and y filtered. Confidence passes through untouched. */
    fun smooth(frame: PoseFrame): PoseFrame {
        val last = lastMs
        val dt = if (last == null) 0.0 else (frame.timestampMs - last) / 1000.0
        lastMs = frame.timestampMs

        return PoseFrame(
            List(Lm.COUNT) { landmark(it, frame[it], dt) },
            frame.timestampMs,
        )
    }

    private fun landmark(i: Int, raw: Landmark, dt: Double): Landmark {
        // An absent landmark starts fresh when it returns rather than sliding
        // in from wherever it was.
        if (raw.confidence < ExerciseProfile.SMOOTHING_RESET_CONFIDENCE) {
            x[i].reset()
            y[i].reset()
            return raw
        }
        return Landmark(x[i].filter(raw.x, dt), y[i].filter(raw.y, dt), raw.confidence)
    }

    private class Axis {
        private var value: Double? = null
        private var speed = 0.0

        fun reset() {
            value = null
            speed = 0.0
        }

        fun filter(raw: Double, dt: Double): Double {
            val previous = value
            if (previous == null || dt <= 0) {
                value = raw
                return raw
            }
            val rawSpeed = (raw - previous) / dt
            speed += alpha(ExerciseProfile.SMOOTHING_DERIVATIVE_CUTOFF_HZ, dt) *
                (rawSpeed - speed)
            val magnitude = if (speed < 0) -speed else speed
            val cutoff = ExerciseProfile.SMOOTHING_MIN_CUTOFF_HZ +
                ExerciseProfile.SMOOTHING_BETA * magnitude
            val next = previous + alpha(cutoff, dt) * (raw - previous)
            value = next
            return next
        }

        /** Blend factor of a first-order low-pass with the given cutoff. */
        private fun alpha(cutoffHz: Double, dt: Double): Double {
            val r = 2 * Math.PI * cutoffHz * dt
            return r / (r + 1)
        }
    }
}
