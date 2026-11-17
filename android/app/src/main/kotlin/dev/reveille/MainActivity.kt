package dev.reveille

import dev.reveille.alarm.AlarmPlugin
import dev.reveille.mission.MissionPlugin
import dev.reveille.mission.MissionPreviewFactory
import dev.reveille.permissions.PermissionsPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * The normal launcher entry point.
 *
 * Deliberately thin: the alarm path does not come through here. An alarm
 * firing launches [dev.reveille.alarm.RingActivity] directly via a full-screen
 * intent, so nothing about waking the user depends on this activity.
 *
 * It still registers the mission plugin, because onboarding's test alarm and
 * any future practice mode reach the camera from here.
 */
class MainActivity : FlutterActivity() {

    private var missionPlugin: MissionPlugin? = null
    private var alarmPlugin: AlarmPlugin? = null
    private var permissionsPlugin: PermissionsPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        missionPlugin = registerMission(this, flutterEngine)
        // Without these two, saving an alarm never reaches AlarmManager and
        // onboarding never shows a permission dialog.
        alarmPlugin = AlarmPlugin(applicationContext, messenger).also { it.attach() }
        permissionsPlugin = PermissionsPlugin(this, messenger).also { it.attach() }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        permissionsPlugin?.onRequestPermissionsResult(requestCode, grantResults)
    }

    override fun onResume() {
        super.onResume()
        permissionsPlugin?.onResume()
    }

    override fun onDestroy() {
        missionPlugin?.detach()
        missionPlugin = null
        alarmPlugin?.detach()
        alarmPlugin = null
        permissionsPlugin?.detach()
        permissionsPlugin = null
        super.onDestroy()
    }
}

/**
 * Shared registration for both activities.
 *
 * The mission is reachable from the launcher and from the ring screen, and
 * duplicating this would be the obvious place for the two to drift.
 */
internal fun registerMission(
    activity: android.app.Activity,
    engine: FlutterEngine,
): MissionPlugin {
    engine.platformViewsController.registry.registerViewFactory(
        MissionPreviewFactory.VIEW_TYPE,
        MissionPreviewFactory(),
    )

    return MissionPlugin(
        context = activity.applicationContext,
        messenger = engine.dartExecutor.binaryMessenger,
        isDebugBuild = BuildConfig.DEBUG,
    ).also { it.attach() }
}
