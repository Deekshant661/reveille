package dev.reveille.mission

import kotlin.math.acos
import kotlin.math.sqrt

/** Kotlin port of `lib/domain/rep/joint_angle.dart`, moved out of RepEngine.kt unchanged. */

// ---------------------------------------------------------------- landmarks

/** Named indices, matching the 33-point BlazePose / ML Kit topology. */
object Lm {
    const val NOSE = 0
    const val LEFT_EYE = 2
    const val RIGHT_EYE = 5
    const val LEFT_SHOULDER = 11
    const val RIGHT_SHOULDER = 12
    const val LEFT_ELBOW = 13
    const val RIGHT_ELBOW = 14
    const val LEFT_WRIST = 15
    const val RIGHT_WRIST = 16
    const val LEFT_HIP = 23
    const val RIGHT_HIP = 24
    const val LEFT_KNEE = 25
    const val RIGHT_KNEE = 26
    const val LEFT_ANKLE = 27
    const val RIGHT_ANKLE = 28
    const val COUNT = 33
}

data class Landmark(val x: Double, val y: Double, val confidence: Double) {
    val isReliable: Boolean get() = confidence >= 0.5
}

data class PoseFrame(val landmarks: List<Landmark>, val timestampMs: Long) {
    operator fun get(index: Int): Landmark = landmarks[index]

    fun minConfidence(indices: Iterable<Int>): Double {
        var lowest = 1.0
        for (i in indices) {
            val c = landmarks[i].confidence
            if (c < lowest) lowest = c
        }
        return lowest
    }
}

/**
 * Interior angle at [b] in degrees, or null when the points are degenerate.
 *
 * Null rather than NaN, matching the Dart original: an occluded landmark the
 * detector collapses onto its neighbour must force the caller to handle the
 * case rather than silently poisoning arithmetic downstream.
 */
fun angleAt(a: Landmark, b: Landmark, c: Landmark): Double? {
    val v1x = a.x - b.x
    val v1y = a.y - b.y
    val v2x = c.x - b.x
    val v2y = c.y - b.y

    val mag1 = sqrt(v1x * v1x + v1y * v1y)
    val mag2 = sqrt(v2x * v2x + v2y * v2y)

    val epsilon = 1e-6
    if (mag1 < epsilon || mag2 < epsilon) return null

    var cosine = (v1x * v2x + v1y * v2y) / (mag1 * mag2)
    if (cosine > 1.0) cosine = 1.0
    if (cosine < -1.0) cosine = -1.0

    return Math.toDegrees(acos(cosine))
}

fun distance(a: Landmark, b: Landmark): Double {
    val dx = a.x - b.x
    val dy = a.y - b.y
    return sqrt(dx * dx + dy * dy)
}
