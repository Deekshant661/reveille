package dev.reveille.mission

import kotlin.math.sqrt

/**
 * How far the hands moved during one rep, in shoulder widths.
 * Port of `lib/domain/rep/planted_hands.dart`.
 *
 * In a pushup the hands are planted, and with the phone flat on the floor too
 * they barely move in the picture. Moving only the hands bends the elbow as
 * much as a pushup, and the elbow is all the flat-phone mode reads. Recorded
 * real reps move the wrists 0.02 to 0.08 shoulder widths; hand-only "reps"
 * 0.60 to 2.04. Measured over the 10th to 90th percentile of positions the
 * model actually returned, so one glitched or absent frame cannot dominate.
 */
class PlantedHands {
    private val lx = ArrayList<Double>()
    private val ly = ArrayList<Double>()
    private val rx = ArrayList<Double>()
    private val ry = ArrayList<Double>()
    private val widths = ArrayList<Double>()

    fun reset() {
        lx.clear(); ly.clear(); rx.clear(); ry.clear(); widths.clear()
    }

    private fun seen(l: Landmark) = l.isReliable && !(l.x == 0.0 && l.y == 0.0)

    fun observe(frame: PoseFrame) {
        val ls = frame[Lm.LEFT_SHOULDER]
        val rs = frame[Lm.RIGHT_SHOULDER]
        if (seen(ls) && seen(rs)) {
            val dx = ls.x - rs.x
            val dy = ls.y - rs.y
            widths.add(sqrt(dx * dx + dy * dy))
        }
        val lw = frame[Lm.LEFT_WRIST]
        if (seen(lw)) { lx.add(lw.x); ly.add(lw.y) }
        val rw = frame[Lm.RIGHT_WRIST]
        if (seen(rw)) { rx.add(rw.x); ry.add(rw.y) }
    }

    private fun span(v: List<Double>): Double {
        val s = v.sorted()
        val n = s.size
        val hi = if ((9 * n) / 10 >= n) n - 1 else (9 * n) / 10
        return s[hi] - s[n / 10]
    }

    private fun hand(xs: List<Double>, ys: List<Double>, width: Double): Double? {
        if (xs.size < 3) return null
        val dx = span(xs)
        val dy = span(ys)
        return sqrt(dx * dx + dy * dy) / width
    }

    /** The further-travelled hand; null when too little was seen to say. */
    val travel: Double?
        get() {
            if (widths.isEmpty()) return null
            val w = widths.sorted()[widths.size / 2]
            if (w < 1e-6) return null
            val l = hand(lx, ly, w)
            val r = hand(rx, ry, w)
            if (l == null) return r
            if (r == null) return l
            return if (l > r) l else r
        }
}
