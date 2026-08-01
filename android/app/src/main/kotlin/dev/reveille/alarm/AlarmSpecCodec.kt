package dev.reveille.alarm

import org.json.JSONArray
import org.json.JSONObject

/**
 * Serialises the native alarm mirror to and from a JSON string.
 *
 * Extracted out of [AlarmStore] so it can be unit tested on the JVM.
 * `AlarmStore` itself needs `SharedPreferences`, which means an instrumented
 * test or Robolectric; the part actually worth testing is this one, because a
 * decoding bug here loses alarms across a reboot — silently, and only for users
 * who reboot, which is the hardest kind of bug to catch by hand.
 *
 * Decoding is deliberately total. A malformed or partially-written entry is
 * skipped rather than aborting the whole list: losing one alarm is bad, losing
 * every alarm because one row is corrupt is much worse, and this runs at boot
 * where there is nobody to show an error to.
 */
object AlarmSpecCodec {

    fun encode(specs: List<AlarmSpec>): String {
        val array = JSONArray()
        for (s in specs) {
            array.put(
                JSONObject().apply {
                    put(KEY_ID, s.id)
                    put(KEY_TRIGGER_AT, s.triggerAtMs)
                    put(KEY_LABEL, s.label)
                    put(KEY_SOUND, s.soundAsset)
                    put(KEY_VOLUME, s.volumePercent)
                    put(KEY_VIBRATE, s.vibrate)
                    put(KEY_EXERCISE, s.exercise)
                    put(KEY_REP_TARGET, s.repTarget)
                    // ISO weekday numbers, comma separated, matching the Dart
                    // side's Repeat.isoDays. Empty means a one-off alarm.
                    put(KEY_REPEAT_DAYS, s.repeatDays.joinToString(","))
                },
            )
        }
        return array.toString()
    }

    fun decode(raw: String?): List<AlarmSpec> {
        if (raw.isNullOrBlank()) return emptyList()

        return try {
            val array = JSONArray(raw)
            (0 until array.length()).mapNotNull { i -> decodeOne(array, i) }
        } catch (e: Exception) {
            // The whole blob is unreadable. Returning empty means alarms are
            // lost, but throwing at boot would take the receiver down with it.
            emptyList()
        }
    }

    private fun decodeOne(array: JSONArray, index: Int): AlarmSpec? = try {
        val o = array.getJSONObject(index)
        // id and trigger time are the only genuinely required fields; without
        // either, the entry cannot be scheduled at all.
        AlarmSpec(
            id = o.getInt(KEY_ID),
            triggerAtMs = o.getLong(KEY_TRIGGER_AT),
            label = o.optString(KEY_LABEL, ""),
            soundAsset = o.optString(KEY_SOUND, ""),
            volumePercent = o.optInt(KEY_VOLUME, 100),
            vibrate = o.optBoolean(KEY_VIBRATE, true),
            exercise = o.optString(KEY_EXERCISE, "squat"),
            repTarget = o.optInt(KEY_REP_TARGET, 10),
            repeatDays = parseDays(o.optString(KEY_REPEAT_DAYS, "")),
        )
    } catch (e: Exception) {
        null
    }

    /** Tolerates blanks, junk and out-of-range values; returns them sorted. */
    fun parseDays(csv: String): List<Int> =
        csv.split(",")
            .mapNotNull { it.trim().toIntOrNull() }
            .filter { it in 1..7 }
            .distinct()
            .sorted()

    private const val KEY_ID = "id"
    private const val KEY_TRIGGER_AT = "triggerAtMs"
    private const val KEY_LABEL = "label"
    private const val KEY_SOUND = "soundAsset"
    private const val KEY_VOLUME = "volumePercent"
    private const val KEY_VIBRATE = "vibrate"
    private const val KEY_EXERCISE = "exercise"
    private const val KEY_REP_TARGET = "repTarget"
    private const val KEY_REPEAT_DAYS = "repeatDays"
}
