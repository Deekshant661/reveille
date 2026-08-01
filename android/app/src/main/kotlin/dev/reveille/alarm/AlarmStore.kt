package dev.reveille.alarm

import android.content.Context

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

    private fun load(): List<AlarmSpec> =
        AlarmSpecCodec.decode(prefs.getString(KEY, null))

    private fun save(specs: List<AlarmSpec>) {
        prefs.edit().putString(KEY, AlarmSpecCodec.encode(specs)).apply()
    }

    private companion object {
        const val KEY = "specs"
    }
}
