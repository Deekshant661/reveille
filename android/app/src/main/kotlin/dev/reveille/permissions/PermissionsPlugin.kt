package dev.reveille.permissions

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import dev.reveille.alarm.AlarmScheduler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Native side of `dev.reveille/permissions`, per docs/05_NATIVE_CONTRACTS.md.
 *
 * Until this existed the onboarding wizard's every request hit a channel with
 * no handler: no system dialog ever appeared and the wizard walked on as if
 * the user had answered.
 *
 * Needs an [Activity], not a Context — runtime dialogs and settings screens
 * can only be launched from one. `MainActivity` forwards
 * [onRequestPermissionsResult] and [onResume] here.
 *
 * Anything that sends the user out to a settings screen replies when they
 * come **back**, not when the screen opens. Replying at once would make the
 * wizard re-read the status while the user is still looking at the toggle,
 * and report the permission as denied.
 */
class PermissionsPlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val method = MethodChannel(messenger, CHANNEL)

    /** The reply owed for the runtime dialog currently on screen. */
    private var pendingDialog: MethodChannel.Result? = null

    /** Run on the next resume, i.e. when the user returns from settings. */
    private var onReturn: (() -> Unit)? = null

    fun attach() {
        method.setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "request" -> request(call.argument<String>("permission"), result)
                "openSettings" -> {
                    val opened = open(call.argument<String>("target"))
                    if (opened) {
                        replyOnReturn { result.success(mapOf("opened" to true)) }
                    } else {
                        result.success(mapOf("opened" to false))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun detach() {
        method.setMethodCallHandler(null)
        pendingDialog = null
        onReturn = null
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_CODE) return
        // An empty array means the dialog was interrupted, which is a denial.
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        pendingDialog?.success(mapOf("granted" to granted))
        pendingDialog = null
    }

    fun onResume() {
        onReturn?.invoke()
        onReturn = null
    }

    private fun status(): Map<String, Any> = mapOf(
        "camera" to holds(Manifest.permission.CAMERA),
        "notifications" to notificationsAllowed(),
        "exactAlarm" to AlarmScheduler(activity).canScheduleExact(),
        "fullScreenIntent" to canUseFullScreenIntent(),
        "batteryExempt" to (activity.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .isIgnoringBatteryOptimizations(activity.packageName),
        "manufacturer" to (Build.MANUFACTURER ?: ""),
        "oemProfile" to OemProfiles.resolve(Build.MANUFACTURER),
    )

    private fun request(permission: String?, result: MethodChannel.Result) {
        when (permission) {
            "camera" -> showDialog(Manifest.permission.CAMERA, result)

            "notifications" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    showDialog(Manifest.permission.POST_NOTIFICATIONS, result)
                } else {
                    // No runtime permission before 13; the app-level switch is
                    // the only thing there is to report.
                    result.success(mapOf("granted" to notificationsAllowed()))
                }

            "exactAlarm" -> viaSettings("exact_alarm", result) {
                AlarmScheduler(activity).canScheduleExact()
            }

            "fullScreenIntent" -> viaSettings("fsi", result, ::canUseFullScreenIntent)

            else -> result.success(mapOf("granted" to false))
        }
    }

    private fun showDialog(permission: String, result: MethodChannel.Result) {
        if (holds(permission)) {
            result.success(mapOf("granted" to true))
            return
        }
        // A second request while a dialog is up would orphan the first reply
        // and leave its Dart future pending forever.
        pendingDialog?.success(mapOf("granted" to false))
        pendingDialog = result
        ActivityCompat.requestPermissions(activity, arrayOf(permission), REQUEST_CODE)
    }

    /** For permissions with no dialog: open the screen, answer on return. */
    private fun viaSettings(
        target: String,
        result: MethodChannel.Result,
        isGranted: () -> Boolean,
    ) {
        if (isGranted() || !open(target)) {
            result.success(mapOf("granted" to isGranted()))
            return
        }
        replyOnReturn { result.success(mapOf("granted" to isGranted())) }
    }

    /** Settles any earlier round trip first, so no Dart future is orphaned. */
    private fun replyOnReturn(reply: () -> Unit) {
        onReturn?.invoke()
        onReturn = reply
    }

    private fun holds(permission: String): Boolean =
        ContextCompat.checkSelfPermission(activity, permission) ==
            PackageManager.PERMISSION_GRANTED

    private fun notificationsAllowed(): Boolean {
        val enabled = NotificationManagerCompat.from(activity).areNotificationsEnabled()
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            enabled && holds(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            enabled
        }
    }

    private fun canUseFullScreenIntent(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            (activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .canUseFullScreenIntent()
        } else {
            true
        }

    /** Opens the settings screen for [target]. False if nothing could open. */
    private fun open(target: String?): Boolean {
        val pkg = Uri.parse("package:${activity.packageName}")
        val appDetails = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)

        val candidates: List<Intent> = when (target) {
            "app_settings" -> listOf(appDetails)

            "exact_alarm" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    listOf(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, pkg), appDetails)
                } else {
                    listOf(appDetails)
                }

            "fsi" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    listOf(
                        Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, pkg),
                        appDetails,
                    )
                } else {
                    listOf(appDetails)
                }

            "battery" -> listOf(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg),
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                appDetails,
            )

            // Vendor screens are undocumented and move between OS versions, so
            // every one is a guess that may throw; app details always exists.
            "oem_autostart" ->
                OemProfiles.autostartComponents(OemProfiles.resolve(Build.MANUFACTURER))
                    .map { (p, c) -> Intent().setComponent(ComponentName(p, c)) } + appDetails

            else -> return false
        }

        for (intent in candidates) {
            try {
                activity.startActivity(intent)
                return true
            } catch (e: Exception) {
                // ActivityNotFoundException, or SecurityException for a vendor
                // screen that is no longer exported. Try the next one.
                Log.w(TAG, "Could not open $intent for $target: ${e.message}")
            }
        }
        return false
    }

    companion object {
        private const val TAG = "PermissionsPlugin"
        const val CHANNEL = "dev.reveille/permissions"
        private const val REQUEST_CODE = 7301
    }
}

/**
 * Which vendor's battery manager we are up against.
 *
 * Pure, so it is unit-tested on the JVM. The names must match Dart's
 * `OemProfile` enum exactly — an unknown string falls back to `generic` over
 * there and silently hides the autostart step.
 */
object OemProfiles {
    private val known = listOf(
        "xiaomi", "samsung", "huawei", "oppo", "vivo", "oneplus", "realme",
    )

    fun resolve(manufacturer: String?): String {
        val name = manufacturer?.trim()?.lowercase() ?: return "generic"
        return known.firstOrNull { it == name } ?: "generic"
    }

    /** Autostart / background-launch screens to try, most likely first. */
    fun autostartComponents(profile: String): List<Pair<String, String>> = when (profile) {
        "xiaomi" -> listOf(
            "com.miui.securitycenter" to
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
        )
        "oppo", "realme", "oneplus" -> listOf(
            "com.coloros.safecenter" to
                "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to
                "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.oneplus.security" to
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
        )
        "vivo" -> listOf(
            "com.vivo.permissionmanager" to
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
        )
        "huawei" -> listOf(
            "com.huawei.systemmanager" to
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            "com.huawei.systemmanager" to
                "com.huawei.systemmanager.optimize.process.ProtectActivity",
        )
        "samsung" -> listOf(
            "com.samsung.android.lool" to "com.samsung.android.sm.battery.ui.BatteryActivity",
        )
        else -> emptyList()
    }
}
