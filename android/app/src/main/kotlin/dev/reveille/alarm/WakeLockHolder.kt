package dev.reveille.alarm

import android.util.Log

/**
 * Owns a wake lock and guarantees it is released exactly once.
 *
 * Extracted from [RingActivity] so the release contract can be unit tested on
 * the JVM. A leaked `SCREEN_BRIGHT_WAKE_LOCK` holds the display on until the
 * process dies, which on an alarm app means the user's battery is flat by the
 * time they next need to be woken — a failure that only shows up hours later
 * and never in a stack trace.
 *
 * The rules this enforces, each of which the tests pin:
 * - release is idempotent, so `onDestroy` after an explicit dismiss is safe
 * - release on a lock that was never acquired is a no-op, not a crash
 * - re-acquiring after release works, for a second alarm in the same process
 * - a throwing underlying lock still leaves us in the released state, so a
 *   platform error cannot strand the holder thinking it still owns a lock
 */
class WakeLockHolder(private val lock: Lock) {

    /** The bit of `PowerManager.WakeLock` this class actually needs. */
    interface Lock {
        fun acquire(timeoutMs: Long)
        fun release()
        val isHeld: Boolean
    }

    private var acquired = false

    val isHolding: Boolean get() = acquired

    fun acquire(timeoutMs: Long) {
        if (acquired) return
        try {
            lock.acquire(timeoutMs)
            acquired = true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to acquire wake lock", e)
        }
    }

    /** Safe to call any number of times, from any exit path. */
    fun release() {
        if (!acquired) return
        // Cleared before the call, not after: if release() throws we must not
        // be left believing we still hold a lock we cannot let go of.
        acquired = false
        try {
            if (lock.isHeld) lock.release()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to release wake lock", e)
        }
    }

    private companion object {
        const val TAG = "WakeLockHolder"
    }
}
