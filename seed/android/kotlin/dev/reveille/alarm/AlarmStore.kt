package dev.reveille.alarm

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * A minimal native-readable mirror of scheduled alarms.
 *
 * Why this exists: the source of truth is the encrypted Drift database in Dart,
 * but a BOOT_COMPLETED receiver must re-register alarms without spinning up the
 * Flutter engine — that would be slow, battery-expensive, and unreliable at boot
 * on constrained devices. So we keep a deliberately thin mirror here containing
 * only what scheduling needs.
 *
 * This file holds no personal data: an id, a time, a label, and a rep target.
 * It is intentionally not encrypted, because nothing in it is sensitive and
 * requiring the Keystore at boot would introduce a failure mode worse than the
 * exposure it prevents.
 */
class AlarmStore(context: Context) {

    private val prefs = context.getSharedPreferences("reveille_alarms", Context.MODE_PRIVATE)

    fun put(spec: AlarmSpec) {
        val map = load().associateBy { it.id }.toMutableMap()
        map[spec.id] = spec
        save(map.values.toList())
    }

    fun remove(id: Int) = save(load().filterNot { it.id == id })

    fun all(): List<AlarmSpec> = load()

    fun clear() = prefs.edit().remove(KEY).apply()

    private fun load(): List<AlarmSpec> {
        val raw = prefs.getString(KEY, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { i ->
                val o = arr.getJSONObject(i)
                AlarmSpec(
                    id = o.getInt("id"),
                    triggerAtMs = o.getLong("triggerAtMs"),
                    label = o.optString("label", ""),
                    soundAsset = o.optString("soundAsset", ""),
                    volumePercent = o.optInt("volumePercent", 100),
                    vibrate = o.optBoolean("vibrate", true),
                    exercise = o.optString("exercise", "squat"),
                    repTarget = o.optInt("repTarget", 10),
                )
            }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun save(specs: List<AlarmSpec>) {
        val arr = JSONArray()
        for (s in specs) {
            arr.put(
                JSONObject().apply {
                    put("id", s.id)
                    put("triggerAtMs", s.triggerAtMs)
                    put("label", s.label)
                    put("soundAsset", s.soundAsset)
                    put("volumePercent", s.volumePercent)
                    put("vibrate", s.vibrate)
                    put("exercise", s.exercise)
                    put("repTarget", s.repTarget)
                },
            )
        }
        prefs.edit().putString(KEY, arr.toString()).apply()
    }

    private companion object {
        const val KEY = "specs"
    }
}
