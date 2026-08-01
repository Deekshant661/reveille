package dev.reveille

import dev.reveille.mission.MissionPlugin
import dev.reveille.mission.MissionPreviewFactory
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        missionPlugin = registerMission(this, flutterEngine)
    }

    override fun onDestroy() {
        missionPlugin?.detach()
        missionPlugin = null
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
