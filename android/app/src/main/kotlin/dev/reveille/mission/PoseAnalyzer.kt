package dev.reveille.mission

import android.annotation.SuppressLint
import android.util.Log
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.pose.Pose
import com.google.mlkit.vision.pose.PoseDetection
import com.google.mlkit.vision.pose.PoseLandmark
import com.google.mlkit.vision.pose.accurate.AccuratePoseDetectorOptions

/**
 * Camera frames in, [RepEvent]s out.
 *
 * Owns the ML Kit detector and the rep engine, and nothing else — no camera
 * binding (that is [MissionService]) and no channel plumbing (that is
 * [MissionPlugin]). Keeping it that way is what lets the throttling and
 * landmark-conversion logic be reasoned about without a device.
 *
 * Choices carried from docs/05_NATIVE_CONTRACTS.md:
 * - The **accurate** detector, in stream mode. The fast model's confidence is
 *   too low to trust for horizontal bodies, which is central to pushups.
 * - Events throttled to 10Hz, **except rep completions and errors**, which are
 *   never dropped. A swallowed rep is a user doing the same squat twice.
 * - `ImageProxy.close()` on every path including failure; a leaked proxy
 *   stalls the pipeline after a handful of frames.
 *
 * **No frame or image ever leaves this class.** Landmarks only.
 */
class PoseAnalyzer(
    exercise: String,
    repTarget: Int,
    private val onEvent: (MissionEventPayload) -> Unit,
) : ImageAnalysis.Analyzer {

    private val profile = ExerciseProfile.of(exercise)
    private val machine = RepStateMachine(profile, repTarget).also { it.begin() }

    private val detector = PoseDetection.getClient(
        AccuratePoseDetectorOptions.Builder()
            .setDetectorMode(AccuratePoseDetectorOptions.STREAM_MODE)
            .build(),
    )

    private var lastEmitMs = 0L
    private var lastLogMs = 0L
    private var frameCount = 0
    private var fpsWindowStartMs = 0L
    private var measuredFps = 0.0

    /** Frames per second over the most recent one-second window. */
    val fps: Double get() = measuredFps

    @SuppressLint("UnsafeOptInUsageError")
    override fun analyze(proxy: ImageProxy) {
        val mediaImage = proxy.image
        if (mediaImage == null) {
            proxy.close()
            return
        }

        val rotation = proxy.imageInfo.rotationDegrees
        val input = InputImage.fromMediaImage(mediaImage, rotation)
        val (width, height) = UprightSize.of(proxy.width, proxy.height, rotation)
        // Capture time, not result-arrival time: inference latency varies per
        // frame and would otherwise distort every rep-duration and smoothing dt.
        val capturedMs = proxy.imageInfo.timestamp / 1_000_000

        detector.process(input)
            .addOnSuccessListener { pose -> onPose(pose, width, height, capturedMs) }
            .addOnFailureListener { e ->
                Log.e(TAG, "Pose detection failed", e)
                emit(
                    MissionEventPayload(
                        type = "error",
                        phase = machine.phase.wire,
                        reps = machine.reps,
                        remaining = 0,
                        confidence = 0.0,
                    ),
                    force = true,
                )
            }
            // A completion listener rather than a branch in each callback: the
            // proxy must be released on the failure path too.
            .addOnCompleteListener { proxy.close() }
    }

    private fun onPose(pose: Pose, width: Int, height: Int, capturedMs: Long) {
        tickFps()

        // Consumed between frames rather than mid-frame, so a recalibrate
        // cannot land halfway through a rep and corrupt the descent baseline.
        if (MissionCommands.consumeRecalibrate()) machine.recalibrate()

        val landmarks = toLandmarks(pose, width, height)
        val frame = PoseFrame(landmarks, capturedMs)
        val event = machine.process(frame) ?: return
        val diag = machine.diagnostics

        // Debug builds only, once a second: what the engine sees, readable
        // over adb while someone is exercising in front of the phone.
        if (MissionBus.includeDebugFields && frame.timestampMs - lastLogMs >= 1_000) {
            lastLogMs = frame.timestampMs
            Log.d(
                TAG,
                "phase=${event.phase.wire} reps=${event.reps} hint=${event.hint} " +
                    "conf=${"%.2f".format(event.confidence)} angle=${diag.primaryAngle} " +
                    "depth=${diag.depth} gates=${diag.gates} fps=${"%.1f".format(measuredFps)}",
            )
        }

        val type = when {
            event.repCounted && machine.phase == RepPhase.COMPLETE -> "complete"
            event.repCounted -> "rep"
            event.hint != null -> "hint"
            else -> "phase"
        }

        emit(
            MissionEventPayload(
                type = type,
                phase = event.phase.wire,
                reps = event.reps,
                remaining = event.remaining,
                confidence = event.confidence,
                hint = event.hint,
                landmarks = flatten(landmarks),
                fps = measuredFps,
                angle = diag.primaryAngle,
                depth = diag.depth,
                gates = diag.gates,
                // Landmark indices are stringified here rather than at the
                // codec: the standard message codec has no integer-keyed map,
                // and letting it stringify silently on one side only is how a
                // HUD shows an empty confidence table on device while looking
                // fine in tests.
                landmarkConfidence = diag.landmarkConfidence
                    .mapKeys { (index, _) -> index.toString() },
                lockedSide = machine.lockedSide?.name?.lowercase(),
                sideMargin = diag.sideMargin,
                signals = diag.signals,
                displacement = diag.displacement,
            ),
            // Rep completions and terminal states are never throttled away.
            force = type == "rep" || type == "complete",
        )
    }

    /**
     * Converts ML Kit's pixel coordinates to the normalised 0..1 space the rep
     * engine and the parity fixture use.
     *
     * Every one of the 33 indices is populated, in topology order, so an
     * absent landmark reads as zero confidence rather than shifting every
     * later index — which would silently make the engine measure the wrong
     * joints.
     */
    private fun toLandmarks(pose: Pose, width: Int, height: Int): List<Landmark> {
        val w = if (width > 0) width.toDouble() else 1.0
        val h = if (height > 0) height.toDouble() else 1.0

        return (0 until Lm.COUNT).map { index ->
            val lm: PoseLandmark? = pose.getPoseLandmark(index)
            if (lm == null) {
                Landmark(0.0, 0.0, 0.0)
            } else {
                Landmark(
                    x = lm.position.x / w,
                    y = lm.position.y / h,
                    confidence = lm.inFrameLikelihood.toDouble(),
                )
            }
        }
    }

    private fun flatten(landmarks: List<Landmark>): DoubleArray {
        val out = DoubleArray(landmarks.size * 3)
        for ((i, l) in landmarks.withIndex()) {
            out[i * 3] = l.x
            out[i * 3 + 1] = l.y
            out[i * 3 + 2] = l.confidence
        }
        return out
    }

    private fun emit(payload: MissionEventPayload, force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && now - lastEmitMs < MIN_EMIT_INTERVAL_MS) return
        lastEmitMs = now
        onEvent(payload)
    }

    private fun tickFps() {
        val now = System.currentTimeMillis()
        if (fpsWindowStartMs == 0L) {
            fpsWindowStartMs = now
            frameCount = 0
        }
        frameCount++
        val elapsed = now - fpsWindowStartMs
        if (elapsed >= 1_000) {
            measuredFps = frameCount * 1_000.0 / elapsed
            fpsWindowStartMs = now
            frameCount = 0
        }
    }

    fun recalibrate() = machine.recalibrate()

    fun close() = detector.close()

    private companion object {
        const val TAG = "PoseAnalyzer"

        /** 10Hz, per the native contract. */
        const val MIN_EMIT_INTERVAL_MS = 100L
    }
}

/**
 * The size of the frame as ML Kit sees it.
 *
 * A phone's sensor is mounted sideways, so a portrait frame arrives as 640x480
 * with a rotation of 90 or 270. ML Kit rotates it upright before detecting and
 * reports landmarks in that upright 480x640 space. Normalising those by the
 * unrotated size squashes x to 0..0.75 and stretches y to 0..1.33 — every
 * joint angle comes out wrong and a standing person reads as out of frame.
 */
object UprightSize {
    fun of(width: Int, height: Int, rotationDegrees: Int): Pair<Int, Int> =
        if (rotationDegrees % 180 == 0) width to height else height to width
}

/**
 * One event as it crosses the channel.
 *
 * A data class rather than a raw map so the field names are checked at compile
 * time against docs/05_NATIVE_CONTRACTS.md rather than being string literals
 * scattered through the analyzer.
 */
data class MissionEventPayload(
    val type: String,
    val phase: String,
    val reps: Int,
    val remaining: Int,
    val confidence: Double,
    val hint: String? = null,
    val landmarks: DoubleArray? = null,
    val fps: Double? = null,
    val angle: Double? = null,
    val depth: Double? = null,
    val gates: Map<String, Boolean> = emptyMap(),
    val landmarkConfidence: Map<String, Double> = emptyMap(),
    val lockedSide: String? = null,
    val sideMargin: Double? = null,
    val signals: Map<String, Double> = emptyMap(),
    val displacement: Double? = null,
) {
    /**
     * The debug block is dropped **here**, at the boundary, rather than in the
     * engine. The engine computes it unconditionally so that what Phase 5 tunes
     * is what ships; what a release build must not do is send it.
     */
    fun toMap(includeDebugFields: Boolean): Map<String, Any?> = buildMap {
        put("type", type)
        put("phase", phase)
        put("reps", reps)
        put("remaining", remaining)
        put("confidence", confidence)
        put("hint", hint)
        put("landmarks", landmarks?.toList())
        // Ships in release, unlike the rest of the block below. P2-20's
        // per-user calibration derives a person's range of motion from this
        // number, and that is a real feature rather than an instrument — a
        // release build that omitted it would offer a setup flow that silently
        // never worked.
        put("angle", angle)
        if (includeDebugFields) {
            put("fps", fps)
            put("depth", depth)
            put("gates", gates)
            put("landmarkConfidence", landmarkConfidence)
            put("lockedSide", lockedSide)
            put("sideMargin", sideMargin)
            put("signals", signals)
            put("displacement", displacement)
        }
    }

    // Generated equals/hashCode would compare the DoubleArray by identity.
    // Overridden so the analyzer's tests can compare payloads by value.
    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is MissionEventPayload) return false
        return type == other.type &&
            phase == other.phase &&
            reps == other.reps &&
            remaining == other.remaining &&
            confidence == other.confidence &&
            hint == other.hint &&
            landmarks.contentEqualsOrNull(other.landmarks) &&
            fps == other.fps &&
            angle == other.angle &&
            depth == other.depth &&
            gates == other.gates &&
            landmarkConfidence == other.landmarkConfidence &&
            lockedSide == other.lockedSide &&
            sideMargin == other.sideMargin &&
            signals == other.signals &&
            displacement == other.displacement
    }

    override fun hashCode(): Int {
        var result = type.hashCode()
        result = 31 * result + phase.hashCode()
        result = 31 * result + reps
        result = 31 * result + remaining
        result = 31 * result + confidence.hashCode()
        result = 31 * result + (hint?.hashCode() ?: 0)
        result = 31 * result + (landmarks?.contentHashCode() ?: 0)
        return result
    }
}

private fun DoubleArray?.contentEqualsOrNull(other: DoubleArray?): Boolean =
    if (this == null || other == null) this == null && other == null
    else this.contentEquals(other)
