package dev.reveille.permissions

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The profile string must match Dart's `OemProfile` names exactly. Anything
 * else falls back to `generic` on the Dart side and hides the autostart step
 * from exactly the users whose phones kill alarms.
 */
class OemProfilesTest {

    @Test
    fun `resolves known vendors whatever the casing`() {
        assertEquals("oneplus", OemProfiles.resolve("OnePlus"))
        assertEquals("xiaomi", OemProfiles.resolve("Xiaomi"))
        assertEquals("samsung", OemProfiles.resolve(" samsung "))
        assertEquals("oppo", OemProfiles.resolve("OPPO"))
    }

    @Test
    fun `anything else is generic`() {
        assertEquals("generic", OemProfiles.resolve("Google"))
        assertEquals("generic", OemProfiles.resolve(""))
        assertEquals("generic", OemProfiles.resolve(null))
    }

    @Test
    fun `every vendor with an autostart step has a screen to try`() {
        val vendors = listOf("xiaomi", "samsung", "huawei", "oppo", "vivo", "oneplus", "realme")
        for (vendor in vendors) {
            assertTrue(vendor, OemProfiles.autostartComponents(vendor).isNotEmpty())
        }
        assertTrue(OemProfiles.autostartComponents("generic").isEmpty())
    }
}
