package dev.reveille

import io.flutter.embedding.android.FlutterActivity

/**
 * The normal launcher entry point.
 *
 * Deliberately thin: the alarm path does not come through here. An alarm firing
 * launches [dev.reveille.alarm.RingActivity] directly via a full-screen intent,
 * so nothing about waking the user depends on this activity being alive.
 */
class MainActivity : FlutterActivity()
