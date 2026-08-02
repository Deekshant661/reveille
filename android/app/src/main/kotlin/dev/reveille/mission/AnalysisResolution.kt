package dev.reveille.mission

/**
 * The analysis-resolution ladder, and the rule for climbing down it.
 *
 * P2-14 is explicit about the order of remedies: **if FPS is below 15, reduce
 * analysis resolution before touching model accuracy.** Dropping from the
 * accurate detector to the fast one is the tempting fix and the wrong one —
 * the fast model's confidence on a horizontal body is exactly what pushup
 * counting depends on, so trading it away buys framerate by breaking the
 * hardest exercise. Pixels are the cheap thing to give up; the accurate model
 * is not.
 *
 * Pure and JVM-testable on purpose. The measurement half of P2-14 needs a
 * device, but the policy that acts on the measurement does not, and a policy
 * only exercised at 5am on a Redmi is a policy nobody has ever seen run.
 */
object AnalysisResolution {

    /**
     * Its own type rather than `android.util.Size`, so the policy is testable
     * on a plain JVM. The framework class is a stub in unit tests and throws
     * on construction; converting at the CameraX call site costs one line and
     * buys the whole policy real coverage.
     */
    data class Rung(val width: Int, val height: Int) {
        val area: Int get() = width * height
    }

    /** Highest first. 480x640 is the default and the ceiling. */
    val ladder: List<Rung> = listOf(
        Rung(480, 640),
        Rung(360, 480),
        Rung(240, 320),
    )

    val default: Rung get() = ladder.first()

    /** The FPS the product spec budgets for on Redmi-class hardware. */
    const val FPS_FLOOR = 15.0

    /**
     * Only step down once a full second of frames agrees. A single slow window
     * is a garbage collection or a notification, not a device that cannot keep
     * up, and reacting to it would drop resolution on hardware that was fine.
     */
    const val SUSTAINED_WINDOWS = 3

    /**
     * The next rung down from [current], or null if already at the bottom.
     *
     * Deliberately one-way. Climbing back up when FPS recovers would oscillate:
     * the higher rung is what caused the drop, so restoring it re-causes it,
     * and the resolution changes under a user mid-set. A session picks a rung
     * and keeps it.
     */
    fun stepDown(current: Rung): Rung? {
        val index = ladder.indexOf(current)
        if (index < 0) return ladder.firstOrNull { it.area < current.area }
        return ladder.getOrNull(index + 1)
    }
}

/**
 * Decides when the ladder should be stepped down.
 *
 * Stateful and single-threaded — fed from the analyzer's own executor.
 */
class ResolutionGovernor(
    private val floor: Double = AnalysisResolution.FPS_FLOOR,
    private val sustained: Int = AnalysisResolution.SUSTAINED_WINDOWS,
) {
    private var slowWindows = 0
    private var steppedDown = false

    /** Windows seen below the floor since the last recovery. Debug only. */
    val consecutiveSlowWindows: Int get() = slowWindows

    /**
     * Feed one FPS measurement. Returns the resolution to switch to, or null
     * to stay put.
     */
    fun observe(
        fps: Double,
        current: AnalysisResolution.Rung,
    ): AnalysisResolution.Rung? {
        if (fps >= floor) {
            slowWindows = 0
            return null
        }

        // Already stepped down once this session. Stepping repeatedly on a
        // genuinely slow device would walk all the way to the bottom rung in
        // three seconds and leave the athlete counting against 240x320.
        if (steppedDown) return null

        slowWindows++
        if (slowWindows < sustained) return null

        val next = AnalysisResolution.stepDown(current) ?: return null
        steppedDown = true
        slowWindows = 0
        return next
    }

    fun reset() {
        slowWindows = 0
        steppedDown = false
    }
}
