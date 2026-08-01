package dev.reveille.mission

import android.annotation.SuppressLint
import android.content.Context
import android.util.Log
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.pose.PoseDetection
import com.google.mlkit.vision.pose.PoseLandmark
import com.google.mlkit.vision.pose.accurate.AccuratePoseDetectorOptions
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.atan2

/**
 * P0-13 `[SPIKE]` — pose proof of life.
 *
 * Binds CameraX to the ML Kit **accurate** pose detector and logs the
 * hip–knee–ankle angle plus measured FPS to logcat. No rep counting, no
 * Flutter, no UI. It exists to prove the pipeline runs at a usable framerate
 * before P2-7 builds the real engine on top of it.
 *
 * Deliberate choices carried over from docs/05_NATIVE_CONTRACTS.md, because
 * getting them wrong here would make the spike measure the wrong thing:
 *
 * - **Accurate detector, not fast.** The fast model has been observed to
 *   produce confidence too low to trust for horizontal bodies, which is
 *   central to the pushup problem. Measuring FPS on the fast model would
 *   flatter us.
 * - **480x640 analysis resolution.** Higher buys nothing for pose and costs
 *   framerate.
 * - **KEEP_ONLY_LATEST.** Under load we want the newest frame, not a backlog.
 *   A queued frame is a rep counted late.
 * - **A dedicated single-thread executor.** Never the main thread.
 *
 * Nothing here writes a frame anywhere. `ImageProxy.close()` is called on every
 * path, including the failure path — a leaked proxy stalls the pipeline after a
 * handful of frames.
 */
class PoseProbe(private val context: Context) {

    private val analysisExecutor = Executors.newSingleThreadExecutor()

    private val detector = PoseDetection.getClient(
        AccuratePoseDetectorOptions.Builder()
            .setDetectorMode(AccuratePoseDetectorOptions.STREAM_MODE)
            .build(),
    )

    private var frameCount = 0
    private var windowStartMs = 0L
    private var lastReportedFps = 0.0

    /** Frames per second measured over the most recent one-second window. */
    val fps: Double get() = lastReportedFps

    @SuppressLint("UnsafeOptInUsageError")
    fun start(lifecycleOwner: LifecycleOwner) {
        val providerFuture = ProcessCameraProvider.getInstance(context)

        providerFuture.addListener({
            val provider = providerFuture.get()

            val analysis = ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                .build()

            analysis.setAnalyzer(analysisExecutor, ::analyse)

            try {
                provider.unbindAll()
                provider.bindToLifecycle(
                    lifecycleOwner,
                    CameraSelector.DEFAULT_FRONT_CAMERA,
                    analysis,
                )
                Log.i(TAG, "CameraX bound; accurate pose detector in STREAM_MODE")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to bind camera", e)
            }
        }, ContextCompat.getMainExecutor(context))
    }

    @SuppressLint("UnsafeOptInUsageError")
    private fun analyse(proxy: ImageProxy) {
        val mediaImage = proxy.image
        if (mediaImage == null) {
            proxy.close()
            return
        }

        val input = InputImage.fromMediaImage(
            mediaImage,
            proxy.imageInfo.rotationDegrees,
        )

        detector.process(input)
            .addOnSuccessListener { pose ->
                tickFps()

                val hip = pose.getPoseLandmark(PoseLandmark.LEFT_HIP)
                val knee = pose.getPoseLandmark(PoseLandmark.LEFT_KNEE)
                val ankle = pose.getPoseLandmark(PoseLandmark.LEFT_ANKLE)

                if (hip != null && knee != null && ankle != null) {
                    val angle = angleAt(hip, knee, ankle)
                    Log.i(
                        TAG,
                        "kneeAngle=%.1f conf=%.2f fps=%.1f".format(
                            angle,
                            minOf(
                                hip.inFrameLikelihood,
                                knee.inFrameLikelihood,
                                ankle.inFrameLikelihood,
                            ),
                            lastReportedFps,
                        ),
                    )
                } else {
                    Log.i(TAG, "no full leg chain detected fps=%.1f".format(lastReportedFps))
                }
            }
            .addOnFailureListener { e -> Log.e(TAG, "Pose detection failed", e) }
            // Closing in a completion listener rather than in either branch is
            // what guarantees the proxy is released on the failure path too.
            .addOnCompleteListener { proxy.close() }
    }

    private fun tickFps() {
        val now = System.currentTimeMillis()
        if (windowStartMs == 0L) {
            windowStartMs = now
            frameCount = 0
        }
        frameCount++
        val elapsed = now - windowStartMs
        if (elapsed >= 1_000) {
            lastReportedFps = frameCount * 1_000.0 / elapsed
            windowStartMs = now
            frameCount = 0
        }
    }

    fun stop() {
        detector.close()
        analysisExecutor.shutdown()
    }

    companion object {
        private const val TAG = "PoseProbe"

        /**
         * Interior angle at [b] in degrees. Mirrors `angleAt` in
         * lib/domain/rep/joint_angle.dart — the Dart version is the reference
         * implementation and P2-7 ports it properly against the shared
         * fixture. This copy exists only so the spike can log something.
         */
        fun angleAt(a: PoseLandmark, b: PoseLandmark, c: PoseLandmark): Double {
            val radians = atan2(
                (c.position.y - b.position.y).toDouble(),
                (c.position.x - b.position.x).toDouble(),
            ) - atan2(
                (a.position.y - b.position.y).toDouble(),
                (a.position.x - b.position.x).toDouble(),
            )
            var degrees = abs(Math.toDegrees(radians))
            if (degrees > 180.0) degrees = 360.0 - degrees
            return degrees
        }
    }
}
