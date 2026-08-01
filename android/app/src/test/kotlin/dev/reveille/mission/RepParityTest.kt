package dev.reveille.mission

import java.io.File
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Runs the shared parity fixture against the Kotlin port.
 *
 * This is the test that makes the port trustworthy. The Dart implementation is
 * the reference; if this disagrees with `test/fixtures/rep_parity.json`, the
 * bug is here. The build plan is explicit: fix the port, never the fixture.
 *
 * The fixture deliberately carries landmark COORDINATES rather than joint
 * angles, so a mistake in this file's `angleAt` cannot hide — it would have
 * to be reproduced exactly, which is not something a typo does.
 */
class RepParityTest {

    private fun fixture(): JSONObject {
        // Unit tests run with the module directory as the working directory.
        val candidates = listOf(
            File("../test/fixtures/rep_parity.json"),
            File("../../test/fixtures/rep_parity.json"),
            File("test/fixtures/rep_parity.json"),
        )
        val file = candidates.firstOrNull { it.exists() }
            ?: error(
                "rep_parity.json not found from ${File(".").absolutePath}; " +
                    "run: dart run tool/generate_parity_fixture.dart",
            )
        return JSONObject(file.readText())
    }

    /** Expands a fixture frame into the samples it stands for. */
    private fun expand(raw: JSONObject): List<PoseFrame> {
        val t = raw.getLong("t")
        val repeat = raw.optInt("repeat", 1)
        val stepMs = raw.optInt("stepMs", 33)

        val array = raw.getJSONArray("landmarks")
        val landmarks = (0 until array.length()).map { i ->
            val l = array.getJSONArray(i)
            Landmark(l.getDouble(0), l.getDouble(1), l.getDouble(2))
        }

        return (0 until repeat).map { i ->
            PoseFrame(landmarks, t + i.toLong() * stepMs)
        }
    }

    @Test
    fun `the fixture is present and well formed`() {
        val json = fixture()

        assertEquals(1, json.getInt("version"))
        assertEquals(Lm.COUNT, json.getInt("landmarkCount"))
        assertTrue(
            "a thin fixture lets a broken port pass",
            json.getJSONArray("cases").length() >= 15,
        )
    }

    @Test
    fun `the Kotlin port matches the Dart reference on every case`() {
        val cases = fixture().getJSONArray("cases")
        val failures = mutableListOf<String>()

        for (i in 0 until cases.length()) {
            val raw = cases.getJSONObject(i)
            val name = raw.getString("name")

            val machine = RepStateMachine(
                profile = ExerciseProfile.of(raw.getString("exercise")),
                repTarget = raw.getInt("repTarget"),
            )
            machine.begin()

            // expectedHints records hint CHANGES, so consecutive duplicates
            // collapse. That keeps the contract independent of frame rate,
            // which differs between platforms.
            val hints = mutableListOf<String>()
            val frames = raw.getJSONArray("frames")
            for (f in 0 until frames.length()) {
                for (frame in expand(frames.getJSONObject(f))) {
                    val hint = machine.process(frame)?.hint
                    if (hint != null && (hints.isEmpty() || hints.last() != hint)) {
                        hints.add(hint)
                    }
                }
            }

            val expectedReps = raw.getInt("expectedReps")
            if (machine.reps != expectedReps) {
                failures.add("$name: expected $expectedReps reps, got ${machine.reps}")
            }

            val expectedHints = raw.getJSONArray("expectedHints").toStringList()
            if (hints != expectedHints) {
                failures.add("$name: expected hints $expectedHints, got $hints")
            }
        }

        assertTrue(
            "the Kotlin port diverges from the Dart reference — fix the " +
                "port, not the fixture:\n" + failures.joinToString("\n"),
            failures.isEmpty(),
        )
    }

    @Test
    fun `angleAt agrees with the Dart reference on known geometry`() {
        // The same three assertions joint_angle_test.dart makes. If these
        // disagree, every case above is measuring the wrong thing.
        val a = Landmark(0.0, 1.0, 1.0)
        val b = Landmark(0.0, 0.0, 1.0)
        val c = Landmark(1.0, 0.0, 1.0)

        assertEquals(90.0, angleAt(a, b, c)!!, 0.01)
        assertEquals(
            180.0,
            angleAt(
                Landmark(0.0, 0.0, 1.0),
                Landmark(1.0, 0.0, 1.0),
                Landmark(2.0, 0.0, 1.0),
            )!!,
            0.01,
        )
        assertEquals(
            null,
            angleAt(
                Landmark(0.0, 0.0, 1.0),
                Landmark(0.0, 0.0, 1.0),
                Landmark(1.0, 0.0, 1.0),
            ),
        )
    }

    @Test
    fun `the profile constants match the Dart tuning block`() {
        // Duplicated numbers are the port's weakest point: Phase 5 will edit
        // the Dart block and these must follow. Named here so a drift is a
        // named failure rather than a mysterious count mismatch.
        val squat = ExerciseProfile.of("squat")
        assertEquals(100.0, squat.downThreshold, 0.0)
        assertEquals(160.0, squat.upThreshold, 0.0)
        assertEquals(700L, squat.minRepMs)
        assertEquals(8000L, squat.maxRepMs)
        assertEquals(0.5, squat.confidenceFloor, 0.0)

        val jack = ExerciseProfile.of("jumpingJack")
        assertEquals(30.0, jack.downThreshold, 0.0)
        assertEquals(140.0, jack.upThreshold, 0.0)
        assertEquals(400L, jack.minRepMs)

        val pushup = ExerciseProfile.of("pushup")
        assertEquals(100.0, pushup.downThreshold, 0.0)
        assertEquals(155.0, pushup.upThreshold, 0.0)
        assertTrue(pushup.usesSignalFusion)
        assertTrue(pushup.requiresSideLock)
    }

    @Test
    fun `an unknown exercise falls back rather than crashing`() {
        // Matches the Dart side: a mission started with a name this build does
        // not know must not take the app down while an alarm is ringing.
        assertEquals("squat", ExerciseProfile.of("burpee").type)
    }

    @Test
    fun `every profile either fuses signals or names a joint triple`() {
        for (p in ExerciseProfile.all) {
            assertEquals(
                "${p.type}: exactly one counting strategy",
                p.usesSignalFusion,
                p.primaryJoints.isEmpty(),
            )
        }
    }

    private fun JSONArray.toStringList(): List<String> =
        (0 until length()).map { getString(it) }
}
