package dev.reveille.mission

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import androidx.camera.core.Preview
import androidx.camera.view.PreviewView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Carries analyzer output to whoever is listening on the event channel.
 *
 * A process-scoped object rather than a reference held by the service,
 * because the analyzer runs on a background executor inside the service while
 * the Flutter engine lives in the activity. Threading them together directly
 * would mean the analyzer holding an engine reference across a lifecycle it
 * does not control.
 *
 * Emission hops to the main thread: Flutter's `EventSink` must not be touched
 * from a background thread, and the analysis executor is very much one.
 */
object MissionBus {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    /** Debug builds carry the tuning-HUD fields; release builds do not. */
    @Volatile
    var includeDebugFields: Boolean = false

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    fun emit(payload: MissionEventPayload) {
        val target = sink ?: return
        val map = payload.toMap(includeDebugFields)
        mainHandler.post {
            try {
                target.success(map)
            } catch (e: Exception) {
                // The engine may have gone away mid-mission. Dropping an event
                // is survivable; throwing on the main thread is not.
                Log.w(TAG, "Dropped a mission event", e)
            }
        }
    }

    fun emitError() = emit(
        MissionEventPayload(
            type = "error",
            phase = RepPhase.IDLE.wire,
            reps = 0,
            remaining = 0,
            confidence = 0.0,
        ),
    )

    private const val TAG = "MissionBus"
}

/**
 * Holds the CameraX [Preview] use case created by the platform view, so
 * [MissionService] can bind it alongside the analyser.
 *
 * The service owns the camera but the view owns the surface, and they are
 * created in either order depending on how fast Flutter builds the widget.
 * A registry decouples them; whichever arrives second finds the other.
 */
object MissionPreviewRegistry {
    @Volatile
    private var previewUseCase: Preview? = null

    /**
     * Told when a preview arrives. Without it, "whichever arrives second finds
     * the other" was only true in one direction: a service that bound the
     * camera before the view existed never learned about the view, and the
     * mission ran against a black screen.
     */
    @Volatile
    var onRegistered: (() -> Unit)? = null

    fun register(preview: Preview) {
        previewUseCase = preview
        onRegistered?.invoke()
    }

    fun clear() {
        previewUseCase = null
    }

    fun preview(): Preview? = previewUseCase
}

/**
 * The native camera preview, composited into the Flutter tree.
 *
 * Registered as `dev.reveille/preview`, per the native contract. Rendering the
 * preview natively rather than streaming frames to Dart is the central
 * architectural decision of the project — see docs/02_ARCHITECTURE.md.
 */
class MissionPreviewFactory :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        MissionPreviewView(context)

    companion object {
        const val VIEW_TYPE = "dev.reveille/preview"
    }
}

class MissionPreviewView(context: Context) : PlatformView {
    private val previewView = PreviewView(context).apply {
        // COMPATIBLE, not PERFORMANCE, and this is not a preference.
        //
        // PERFORMANCE backs the preview with a SurfaceView, which gets its own
        // window layer. Inside a Flutter AndroidView that layer composites
        // ABOVE the Flutter surface, so the entire mission UI — the placement
        // card, the framing silhouette, the rep counter, the abort control —
        // was drawn underneath the camera feed and invisible on a device. The
        // screen looked like a bare camera with no controls at all.
        //
        // COMPATIBLE uses a TextureView, which draws inside the normal view
        // hierarchy and composites correctly with the Flutter overlays. It
        // costs a little more per preview frame; rep detection is unaffected,
        // because counting runs off the separate ImageAnalysis stream, not
        // off the preview.
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        scaleType = PreviewView.ScaleType.FILL_CENTER
    }

    init {
        val preview = Preview.Builder().build().also {
            it.surfaceProvider = previewView.surfaceProvider
        }
        MissionPreviewRegistry.register(preview)
    }

    override fun getView(): View = previewView

    override fun dispose() {
        MissionPreviewRegistry.clear()
    }
}

/**
 * Wires `dev.reveille/mission` and its event channel to the service.
 *
 * Registered from `MainActivity` and `RingActivity`, since the mission can be
 * reached from either.
 */
class MissionPlugin(
    private val context: Context,
    messenger: BinaryMessenger,
    private val isDebugBuild: Boolean,
) {
    private val method = MethodChannel(messenger, METHOD_CHANNEL)
    private val events = EventChannel(messenger, EVENT_CHANNEL)

    fun attach() {
        MissionBus.includeDebugFields = isDebugBuild

        events.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    MissionBus.attach(sink)
                }

                override fun onCancel(arguments: Any?) {
                    MissionBus.attach(null)
                }
            },
        )

        method.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val exercise = call.argument<String>("exercise") ?: "squat"
                    val repTarget = call.argument<Int>("repTarget") ?: 10
                    val facing = call.argument<String>("cameraFacing") ?: "front"

                    try {
                        // Started from a visible activity by construction:
                        // Dart only calls this from the ring screen, which is
                        // on top when it does. Anywhere else throws on 14+.
                        context.startForegroundService(
                            MissionService.intent(
                                context,
                                exercise,
                                repTarget,
                                facing,
                            ),
                        )
                        result.success(mapOf("started" to true))
                    } catch (e: Exception) {
                        Log.e(TAG, "Could not start MissionService", e)
                        result.success(
                            mapOf(
                                "started" to false,
                                "reason" to "camera_unavailable",
                            ),
                        )
                    }
                }

                "stop" -> {
                    context.stopService(
                        MissionService.intent(context, "squat", 0, "front"),
                    )
                    MissionPreviewRegistry.clear()
                    result.success(mapOf("ok" to true))
                }

                // Recalibration goes through the bus rather than a binder: the
                // service is started, not bound, and adding a binding purely
                // for one call would complicate the lifecycle for nothing.
                "recalibrate" -> {
                    MissionCommands.requestRecalibrate()
                    result.success(mapOf("ok" to true))
                }

                else -> result.notImplemented()
            }
        }
    }

    fun detach() {
        method.setMethodCallHandler(null)
        events.setStreamHandler(null)
        MissionBus.attach(null)
    }

    companion object {
        private const val TAG = "MissionPlugin"
        const val METHOD_CHANNEL = "dev.reveille/mission"
        const val EVENT_CHANNEL = "dev.reveille/mission/reps"
    }
}

/** One-shot commands from the plugin to a running service. */
object MissionCommands {
    @Volatile
    private var recalibrateRequested = false

    fun requestRecalibrate() {
        recalibrateRequested = true
    }

    /** Consumed by the analyzer between frames. */
    fun consumeRecalibrate(): Boolean {
        if (!recalibrateRequested) return false
        recalibrateRequested = false
        return true
    }
}
