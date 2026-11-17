package dev.reveille.mission

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.core.content.ContextCompat
import android.util.Size
import java.util.concurrent.Executors

/**
 * Foreground service that owns the camera for the duration of a mission.
 *
 * The ordering constraint from docs/05_NATIVE_CONTRACTS.md is the load-bearing
 * part: this is typed `camera`, and Android 14+ refuses to start a
 * camera-typed foreground service from the background. It may **only** be
 * started from the already-visible `RingActivity`. Starting it from
 * `AlarmReceiver` or `BootReceiver` throws `SecurityException` on a modern
 * device.
 *
 * The service is its own [LifecycleOwner] because CameraX binds to a
 * lifecycle, and a service does not have one. Binding to the activity's
 * lifecycle instead would tear the camera down on a configuration change
 * mid-mission.
 *
 * No frame is written anywhere. The analyzer emits landmarks; the images are
 * closed and discarded.
 */
class MissionService : Service(), LifecycleOwner {

    private val lifecycleRegistry = LifecycleRegistry(this)
    override val lifecycle: Lifecycle get() = lifecycleRegistry

    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private var cameraProvider: ProcessCameraProvider? = null
    private var analyzer: PoseAnalyzer? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        lifecycleRegistry.currentState = Lifecycle.State.CREATED
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        startInForeground()

        val exercise = intent?.getStringExtra(EXTRA_EXERCISE) ?: "squat"
        val repTarget = intent?.getIntExtra(EXTRA_REP_TARGET, 10) ?: 10
        val facing = intent?.getStringExtra(EXTRA_CAMERA_FACING) ?: "front"

        lifecycleRegistry.currentState = Lifecycle.State.STARTED
        bindCamera(exercise, repTarget, facing)

        // NOT sticky: if the system kills this, silently restarting a camera
        // with no visible activity is both illegal on 14+ and alarming.
        return START_NOT_STICKY
    }

    private fun bindCamera(exercise: String, repTarget: Int, facing: String) {
        val future = ProcessCameraProvider.getInstance(this)

        future.addListener({
            val provider = try {
                future.get()
            } catch (e: Exception) {
                Log.e(TAG, "Camera provider unavailable", e)
                MissionBus.emitError()
                return@addListener
            }
            cameraProvider = provider

            val poseAnalyzer = PoseAnalyzer(
                exercise = exercise,
                repTarget = repTarget,
                onEvent = MissionBus::emit,
            )
            analyzer = poseAnalyzer

            // 480x640: higher resolution buys nothing for pose and costs
            // framerate, which the product spec budgets at >= 15 FPS on
            // Redmi-class hardware.
            val analysis = ImageAnalysis.Builder()
                .setResolutionSelector(
                    ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(ANALYSIS_WIDTH, ANALYSIS_HEIGHT),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build(),
                )
                // Under load we want the newest frame, not a backlog. A queued
                // frame is a rep counted late.
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                .build()
                .also { it.setAnalyzer(analysisExecutor, poseAnalyzer) }

            val selector = if (facing == "back") {
                CameraSelector.DEFAULT_BACK_CAMERA
            } else {
                CameraSelector.DEFAULT_FRONT_CAMERA
            }

            val bind: () -> Unit = {
                try {
                    provider.unbindAll()
                    val preview = MissionPreviewRegistry.preview()
                    if (preview != null) {
                        provider.bindToLifecycle(this, selector, analysis, preview)
                    } else {
                        provider.bindToLifecycle(this, selector, analysis)
                    }
                    Log.i(TAG, "Camera bound for $exercise x$repTarget preview=${preview != null}")
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to bind camera", e)
                    MissionBus.emitError()
                }
            }
            bind()
            // The preview view is usually created after this point, because
            // Flutter only builds it once `start` has replied. Rebind when it
            // turns up; the analyser and its rep count carry over.
            MissionPreviewRegistry.onRegistered = bind
        }, ContextCompat.getMainExecutor(this))
    }

    fun recalibrate() = analyzer?.recalibrate()

    private fun startInForeground() {
        val notification: Notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentTitle("Mission in progress")
            .setContentText("Counting your reps")
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun ensureChannel() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Mission",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shown while the camera is counting your reps."
                setSound(null, null)
                enableVibration(false)
            },
        )
    }

    override fun onDestroy() {
        // Release order matters: unbind before shutting the executor down, or
        // an in-flight analysis callback runs against a dead executor. A
        // camera left bound keeps the OS privacy indicator lit, which on this
        // app of all apps is the worst possible impression.
        MissionPreviewRegistry.onRegistered = null
        try {
            cameraProvider?.unbindAll()
        } catch (e: Exception) {
            Log.e(TAG, "Error unbinding camera", e)
        }
        analyzer?.close()
        analyzer = null
        cameraProvider = null
        analysisExecutor.shutdown()

        lifecycleRegistry.currentState = Lifecycle.State.DESTROYED
        Log.i(TAG, "MissionService destroyed, camera released")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "MissionService"
        const val CHANNEL_ID = "reveille_mission"
        const val NOTIFICATION_ID = 0x5EED

        const val EXTRA_EXERCISE = "exercise"
        const val EXTRA_REP_TARGET = "repTarget"
        const val EXTRA_CAMERA_FACING = "cameraFacing"

        // The top rung of the P2-14 ladder. Kept as named constants because
        // the probe and the perf baseline doc both refer to them.
        val ANALYSIS_WIDTH = AnalysisResolution.default.width
        val ANALYSIS_HEIGHT = AnalysisResolution.default.height

        fun intent(
            context: Context,
            exercise: String,
            repTarget: Int,
            cameraFacing: String,
        ): Intent = Intent(context, MissionService::class.java).apply {
            putExtra(EXTRA_EXERCISE, exercise)
            putExtra(EXTRA_REP_TARGET, repTarget)
            putExtra(EXTRA_CAMERA_FACING, cameraFacing)
        }
    }
}
