package dev.reveille.alarm

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.util.Log
import android.view.WindowManager
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The screen the alarm wakes you to.
 *
 * Launched by the full-screen intent in AlarmReceiver. Shows over the lock
 * screen, turns the display on, and cannot be dismissed by back or recents —
 * the only ways out are completing the reps or the ten-second abort hold.
 *
 * Critically, this is where the camera foreground service may legally be
 * started from, because by then we are a visible foreground activity. Starting
 * it any earlier throws SecurityException on Android 14+.
 */
class RingActivity : FlutterActivity() {

    private var wakeLock: WakeLockHolder? = null
    private var alarmId: Int = -1
    private var channel: MethodChannel? = null
    private var missionPlugin: dev.reveille.mission.MissionPlugin? = null
    private var alarmPlugin: AlarmPlugin? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        alarmId = intent.getIntExtra(AlarmScheduler.EXTRA_ID, -1)
        Log.i(TAG, "RingActivity created for id=$alarmId")

        showOverLockScreen()
        acquireWakeLock()
    }

    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            // Does not unlock the device — it dismisses the keyguard only if the
            // device is not secured. On a PIN-locked phone we still draw above it.
            km.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun acquireWakeLock() {
        @Suppress("DEPRECATION")
        val platformLock = (getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "reveille:ring",
            )

        wakeLock = WakeLockHolder(
            object : WakeLockHolder.Lock {
                override fun acquire(timeoutMs: Long) = platformLock.acquire(timeoutMs)
                override fun release() = platformLock.release()
                override val isHeld: Boolean get() = platformLock.isHeld
            },
        ).also { it.acquire(MAX_RING_DURATION_MS) }
    }

    /**
     * Boots Flutter straight onto the ring route.
     *
     * The seed omitted this, so the engine started at "/" and a firing alarm
     * would have woken the user to the alarm-list screen — review item 2 in
     * DECISIONS.md. The alarm id travels in the route so the Dart side can load
     * the right mission without a round trip over the method channel before it
     * can draw anything.
     */
    override fun getInitialRoute(): String = "/ring/" + intent.getIntExtra(
        AlarmScheduler.EXTRA_ID,
        -1,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // The mission is started from HERE, and only from here. Android 14+
        // forbids starting a camera-typed foreground service from the
        // background; this activity is visible by the time Dart calls start.
        missionPlugin = dev.reveille.registerMission(this, flutterEngine)

        // The Dart ring and mission screens dismiss through the alarm channel,
        // so it must exist on this engine too — otherwise completing the reps
        // would leave the alarm ringing with no way to stop it.
        alarmPlugin = AlarmPlugin(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
            onDismiss = ::finishAlarm,
        ).also { it.attach() }

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "ringInfo" -> result.success(
                        mapOf(
                            "id" to alarmId,
                            "exercise" to (intent.getStringExtra(AlarmScheduler.EXTRA_EXERCISE) ?: "squat"),
                            "repTarget" to intent.getIntExtra(AlarmScheduler.EXTRA_REP_TARGET, 10),
                            "label" to (intent.getStringExtra(AlarmScheduler.EXTRA_LABEL) ?: ""),
                        ),
                    )
                    // Called from Dart when the user taps Start. We are visible
                    // by definition at this point, so the camera FGS is legal.
                    "beginMission" -> result.success(mapOf("ok" to true))
                    "dismiss" -> {
                        finishAlarm()
                        result.success(mapOf("ok" to true))
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun finishAlarm() {
        AlarmRingService.stop(this)
        NotificationManagerCompat.from(this).cancel(alarmId)
        releaseWakeLock()
        finishAndRemoveTask()
    }

    /** Back must not dismiss the alarm. That is the entire point of the app. */
    @Deprecated("Intentional: the alarm is not back-dismissible")
    override fun onBackPressed() {
        Log.i(TAG, "Back suppressed during alarm")
    }

    override fun onDestroy() {
        releaseWakeLock()
        missionPlugin?.detach()
        missionPlugin = null
        alarmPlugin?.detach()
        alarmPlugin = null
        super.onDestroy()
    }

    /**
     * Belt and braces. onDestroy is not guaranteed to run if the process is
     * killed, and on an alarm app a leaked SCREEN_BRIGHT lock means a flat
     * battery by the next morning.
     */
    override fun onStop() {
        if (isFinishing) releaseWakeLock()
        super.onStop()
    }

    /**
     * Called from finishAlarm(), onDestroy() and onPause(). [WakeLockHolder]
     * makes repeated calls harmless, so every exit path can release
     * unconditionally rather than each one having to reason about the others.
     */
    private fun releaseWakeLock() {
        wakeLock?.release()
        wakeLock = null
    }

    companion object {
        private const val TAG = "RingActivity"
        private const val CHANNEL = "dev.reveille/ring"
        private const val MAX_RING_DURATION_MS = 15 * 60 * 1000L
    }
}
