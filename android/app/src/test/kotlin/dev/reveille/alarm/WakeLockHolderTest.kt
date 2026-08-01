package dev.reveille.alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * P1-8 asks for a test confirming the wake lock is released on every exit path.
 *
 * `RingActivity` has three: an explicit dismiss when the mission ends,
 * `onDestroy`, and `onStop` while finishing. All three call `release()`
 * unconditionally, so what actually has to hold is that repeated and
 * out-of-order releases are safe — otherwise each exit path would need to
 * reason about the others, which is how a leak gets reintroduced.
 *
 * A leaked SCREEN_BRIGHT lock keeps the display on until the process dies. On
 * an alarm app that means a flat battery by the next morning: a failure that
 * appears hours later, in no stack trace, and looks like a hardware problem.
 */
class WakeLockHolderTest {

    private class FakeLock : WakeLockHolder.Lock {
        var acquireCount = 0
        var releaseCount = 0
        var held = false
        var throwOnRelease = false
        var throwOnAcquire = false

        override fun acquire(timeoutMs: Long) {
            if (throwOnAcquire) throw IllegalStateException("acquire failed")
            acquireCount++
            held = true
        }

        override fun release() {
            releaseCount++
            if (throwOnRelease) throw RuntimeException("release failed")
            held = false
        }

        override val isHeld: Boolean get() = held
    }

    @Test
    fun `acquire takes the lock`() {
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)

        holder.acquire(1000)

        assertEquals(1, lock.acquireCount)
        assertTrue(lock.isHeld)
        assertTrue(holder.isHolding)
    }

    @Test
    fun `release lets it go`() {
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)
        holder.acquire(1000)

        holder.release()

        assertEquals(1, lock.releaseCount)
        assertFalse(lock.isHeld)
        assertFalse(holder.isHolding)
    }

    @Test
    fun `releasing repeatedly is safe`() {
        // finishAlarm() then onStop() then onDestroy() is the normal sequence.
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)
        holder.acquire(1000)

        holder.release()
        holder.release()
        holder.release()

        assertEquals(1, lock.releaseCount)
        assertFalse(lock.isHeld)
    }

    @Test
    fun `releasing without acquiring does nothing and does not throw`() {
        // The path where acquire failed, or the activity was destroyed before
        // it ever got a lock.
        val lock = FakeLock()

        WakeLockHolder(lock).release()

        assertEquals(0, lock.releaseCount)
    }

    @Test
    fun `acquiring twice does not stack a second lock`() {
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)

        holder.acquire(1000)
        holder.acquire(1000)

        assertEquals(1, lock.acquireCount)
    }

    @Test
    fun `a second alarm in the same process can re-acquire after release`() {
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)

        holder.acquire(1000)
        holder.release()
        holder.acquire(1000)

        assertEquals(2, lock.acquireCount)
        assertTrue(holder.isHolding)
    }

    @Test
    fun `a throwing release still leaves the holder released`() {
        // If a platform error left us believing we still held a lock, every
        // later release would short-circuit and the lock would leak for good.
        val lock = FakeLock().apply { throwOnRelease = true }
        val holder = WakeLockHolder(lock)
        holder.acquire(1000)

        holder.release()

        assertFalse(holder.isHolding)
    }

    @Test
    fun `a failed acquire leaves the holder empty rather than half-held`() {
        val lock = FakeLock().apply { throwOnAcquire = true }
        val holder = WakeLockHolder(lock)

        holder.acquire(1000)

        assertFalse(holder.isHolding)
        // And a subsequent release must not try to free a lock we never took.
        holder.release()
        assertEquals(0, lock.releaseCount)
    }

    @Test
    fun `does not double-release a lock the platform already dropped`() {
        // Wake locks acquired with a timeout expire on their own.
        val lock = FakeLock()
        val holder = WakeLockHolder(lock)
        holder.acquire(1000)

        lock.held = false // timed out underneath us

        holder.release()

        assertEquals(0, lock.releaseCount)
        assertFalse(holder.isHolding)
    }
}
