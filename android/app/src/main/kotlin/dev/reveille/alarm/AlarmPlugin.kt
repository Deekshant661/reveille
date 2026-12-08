package dev.reveille.alarm

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Native side of `dev.reveille/alarm`, per docs/05_NATIVE_CONTRACTS.md.
 *
 * Until this existed, [AlarmScheduler] was reachable only from [AlarmProbe]:
 * every `schedule` from Dart hit a channel with no handler, so alarms were
 * saved to the database and never registered with the OS.
 *
 * Registered from both activities. `MainActivity` needs schedule / cancel /
 * scheduledIds; `RingActivity` needs dismiss, and passes [onDismiss] so the
 * ring screen is finished as well as silenced.
 */
class AlarmPlugin(
    private val context: Context,
    messenger: BinaryMessenger,
    private val onDismiss: (() -> Unit)? = null,
) {
    private val method = MethodChannel(messenger, CHANNEL)

    fun attach() {
        method.setMethodCallHandler { call, result ->
            val scheduler = AlarmScheduler(context)
            when (call.method) {
                "schedule" -> {
                    val spec = AlarmArgs.toSpec(call.arguments as? Map<*, *>)
                    val reason = if (spec == null) {
                        AlarmScheduler.REASON_UNKNOWN
                    } else {
                        scheduler.schedule(spec)
                    }
                    result.success(
                        mapOf("scheduled" to (reason == null), "reason" to reason),
                    )
                }

                "cancel" -> {
                    val id = call.argument<Int>("id")
                    result.success(
                        mapOf("cancelled" to (id != null && scheduler.cancel(id))),
                    )
                }

                "scheduledIds" -> result.success(mapOf("ids" to scheduler.scheduledIds()))

                // Silence first, then tear down UI. If finishing the activity
                // throws, the alarm has still stopped making noise.
                "dismiss" -> {
                    AlarmRingService.stop(context)
                    call.argument<Int>("id")?.let {
                        NotificationManagerCompat.from(context).cancel(it)
                    }
                    onDismiss?.invoke()
                    result.success(mapOf("ok" to true))
                }

                else -> result.notImplemented()
            }
        }
    }

    fun detach() = method.setMethodCallHandler(null)

    companion object {
        const val CHANNEL = "dev.reveille/alarm"
    }
}

/**
 * Turns the `schedule` argument map into an [AlarmSpec].
 *
 * Separate from the plugin so it runs on the JVM: the one subtle thing here is
 * that the channel codec delivers an integer as `Int` when it fits 32 bits and
 * `Long` otherwise, so `triggerAtMs` (always a Long in practice) and `id` must
 * both be read as [Number]. A cast to the wrong one is a ClassCastException at
 * the moment the user saves an alarm.
 */
object AlarmArgs {
    fun toSpec(args: Map<*, *>?): AlarmSpec? {
        if (args == null) return null
        val id = (args["id"] as? Number)?.toInt() ?: return null
        val triggerAtMs = (args["triggerAtMs"] as? Number)?.toLong() ?: return null

        return AlarmSpec(
            id = id,
            triggerAtMs = triggerAtMs,
            label = args["label"] as? String ?: "",
            soundAsset = args["soundAsset"] as? String ?: "",
            volumePercent = (args["volumePercent"] as? Number)?.toInt() ?: 100,
            vibrate = args["vibrate"] as? Boolean ?: true,
            exercise = args["exercise"] as? String ?: "squat",
            repTarget = (args["repTarget"] as? Number)?.toInt() ?: 10,
            repeatDays = (args["repeatDays"] as? List<*>)
                ?.mapNotNull { (it as? Number)?.toInt() }
                ?: emptyList(),
        )
    }
}
