package dev.reveille.alarm

import android.content.Context
import android.util.Log

/**
 * P0-12 `[SPIKE]` — alarm proof of life.
 *
 * Schedules an alarm [SECONDS_OUT] seconds from now through the real
 * [AlarmScheduler], so that the riskiest path in the project can be exercised
 * on demand: `setAlarmClock` fires, `AlarmReceiver` starts audio on
 * `STREAM_ALARM`, posts a full-screen-intent notification, and `RingActivity`
 * launches over the lock screen with `showWhenLocked` and `turnScreenOn`.
 *
 * **This spike is deliberately a harness rather than a reimplementation.** The
 * build plan describes writing minimal throwaway Kotlin to prove the chain
 * works before building on it — but this repository was seeded with that chain
 * already written in production form. Writing a second, parallel copy would
 * prove that the copy works, which is not the question. Driving the real one is
 * strictly the better test, and the code under it is what ships.
 *
 * Trigger it from a debug build with:
 * ```
 * adb shell am broadcast -a dev.reveille.PROBE_ALARM
 * ```
 * then turn the screen off and watch logcat for `RingActivity created`.
 *
 * Emulator success is **not** device success. OEM battery managers, which are
 * the actual risk, do not exist on an emulator. Real verification is the P5-1
 * reliability run on a physical Xiaomi or Samsung.
 */
object AlarmProbe {

    private const val TAG = "AlarmProbe"

    /** 60s out, matching the onboarding test alarm in P1-13. */
    const val SECONDS_OUT = 60

    /** Reserved id, far from anything the user's alarms will use. */
    const val PROBE_ALARM_ID = 99_001

    /**
     * @return null on success, or the scheduler's failure reason.
     */
    fun fire(context: Context): String? {
        val spec = AlarmSpec(
            id = PROBE_ALARM_ID,
            triggerAtMs = System.currentTimeMillis() + SECONDS_OUT * 1_000L,
            label = "Proof of life",
            soundAsset = "",
            volumePercent = 100,
            vibrate = true,
            exercise = "squat",
            repTarget = 3,
        )

        val reason = AlarmScheduler(context).schedule(spec)
        if (reason == null) {
            Log.i(
                TAG,
                "Probe alarm scheduled for +${SECONDS_OUT}s. Turn the screen " +
                    "off and expect RingActivity plus a tone on STREAM_ALARM.",
            )
        } else {
            Log.e(TAG, "Probe alarm could NOT be scheduled: $reason")
        }
        return reason
    }

    fun cancel(context: Context): Boolean =
        AlarmScheduler(context).cancel(PROBE_ALARM_ID)
}
