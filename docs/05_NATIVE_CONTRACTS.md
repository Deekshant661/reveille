# Native Contracts

Every channel signature here is binding. Kotlin, Swift and Dart must agree
exactly. When in doubt, this file wins.

## Channel names

```
dev.reveille/alarm         MethodChannel
dev.reveille/mission       MethodChannel
dev.reveille/mission/reps  EventChannel
dev.reveille/permissions   MethodChannel
dev.reveille/preview       PlatformView viewType
```

## Alarm channel

### `schedule`

```
args: {
  id: int,                    // stable alarm id, also the PendingIntent request code
  triggerAtMs: int,           // absolute epoch millis, UTC
  label: String,
  soundAsset: String,
  volumePercent: int,         // 0-100
  vibrate: bool,
  exercise: String,           // squat | jumpingJack | pushup | kneePushup | inclinePushup
  repTarget: int,
  repeatDays: List<int>,      // ISO weekdays, Mon=1..Sun=7. Empty = one-off.
}
returns: { scheduled: bool, reason: String? }
```

`reason` is non-null on failure with one of: `exact_alarm_denied`,
`fsi_denied`, `unknown`. Dart surfaces this to the permission wizard.

#### `repeatDays` — added in P1-7, and load-bearing

The native side keeps a lightweight mirror of scheduled alarms so a
`BOOT_COMPLETED` receiver can re-register without starting a Flutter engine.
`repeatDays` is what lets that mirror tell a repeating alarm from a one-off.

Without it, the only correct moment to re-register a repeat is after the mission
completes — which means an abort, a flat battery, or an OEM process kill between
the alarm ringing and the last rep loses the alarm **permanently and silently**.
Nothing surfaces a schedule that has simply stopped existing; the user finds out
by oversleeping. With the field present, `AlarmReceiver` rolls the alarm forward
at *fire* time, before the mission is attempted.

Ordering matters as much as the field does:

```
alarm fires → roll forward to the next occurrence → then run the mission
```

not the reverse.

Numbering is ISO (Monday = 1 … Sunday = 7) so it matches Dart's
`Repeat.isoDays` and `DateTime.weekday` with no translation. `Calendar` on
Android is Sunday = 1 and must be converted — see `NextOccurrence.isoWeekday`.
An off-by-one here fires the alarm on the wrong day.

**iOS (P3-3) must carry this field too.** AlarmKit has no cancel-all and
requires an accurate local record of every scheduled id; the same roll-forward
reasoning applies, so the Swift bridge accepts `repeatDays` and stores it
alongside the id.

### `cancel`

```
args: { id: int }
returns: { cancelled: bool }
```

### `scheduledIds`

```
args: {}
returns: { ids: List<int> }
```

Used on app foreground to reconcile Dart's DB against what the OS actually holds,
and re-register anything missing. This reconciliation is the main defence against
OEM killers silently dropping alarms.

### `dismiss`

Called from Dart when a mission completes. Stops audio, releases the wake lock,
finishes `RingActivity`, cancels the notification.

```
args: { id: int, completed: bool, repsDone: int }
returns: { ok: bool }
```

## Mission channel

### `start`

```
args: { exercise: String, repTarget: int, cameraFacing: String }  // "front" | "back"
returns: { started: bool, reason: String? }
```

### `stop`

```
args: {}
returns: { ok: bool }
```

### `recalibrate`

Resets the state machine to `CALIBRATING` without tearing down the camera.

## Rep event stream — `dev.reveille/mission/reps`

Native emits maps. Throttled to a maximum of 10 events/sec; the rep-completed
event is never throttled away.

```
{
  type: String,        // "phase" | "rep" | "hint" | "complete" | "error"
  phase: String,       // "calibrating" | "ready" | "down" | "up" | "complete"
  reps: int,           // completed
  remaining: int,
  confidence: double,  // 0..1, min confidence across required landmarks
  hint: String?,       // stable enum key, NOT display text — see below
  landmarks: List<double>?,  // flattened [x,y,confidence] * N, normalised 0..1
  angle: double?,      // primary joint angle in degrees — knee for squats,
                       //   elbow for pushups. Ships in RELEASE: P2-20's
                       //   per-user calibration derives a range of motion from
                       //   it, so it is a feature input, not an instrument.
}
```

`hint` is a key, not prose. Dart maps it to copy from `l10n/strings.dart` so all
user-facing text stays in one place. Valid keys:

```
out_of_frame  too_fast  too_slow  not_deep_enough  back_not_straight
low_light  no_person  arms_not_up  feet_not_apart
hips_sagging  hips_piking  signals_disagree  phone_too_low  phone_wrong_angle
get_into_position  feet_not_in_frame
```

The stream carries a block of debug-only fields, present in debug builds only
and absent from the release payload entirely. These drive the P2-13 tuning HUD:

```
fps: double?,               // measured over a 1s window
depth: double?,             // 0..1, 1.0 = full depth
gates: Map<String, bool>?,  // "tracking" "depth" "timing" "form" "agreement"
                            //   a key ABSENT means the gate does not apply in
                            //   this phase, which is not the same as failing
landmarkConfidence: Map<String, double>?,  // keyed by landmark index as a
                            //   string, because the channel codec has no
                            //   integer-keyed map
```

and for pushups additionally:

```
lockedSide: String?,        // "left" | "right"
sideMargin: double?,        // confidence margin over the rejected chain
signals: Map<String, double>?,  // "elbow" "displacement" "bodyLine",
                            //   plus "elbowWeight" and "displacementWeight"
displacement: double?,      // normalised shoulder displacement, torso lengths
```

The engine computes these unconditionally on both platforms and the payload
drops them at the boundary. Branching the engine itself on build mode would
mean the thing being tuned in Phase 5 is not the thing that ships.

Landmarks are sent for the skeleton overlay only. This is the one exception to
"no pixel data across the bridge" and it is fine — 33 landmarks × 3 floats is
under 400 bytes. **Never send image bytes.** If you find yourself base64-encoding
anything, stop.

## Permissions channel

```
status()  → { camera, notifications, exactAlarm, fullScreenIntent,
              batteryExempt, manufacturer: String, oemProfile: String }
request(permission: String) → { granted: bool }
openSettings(target: String) → { opened: bool }
```

`target` values: `app_settings`, `exact_alarm`, `fsi`, `battery`, `oem_autostart`.

`oemProfile` is one of `xiaomi`, `samsung`, `huawei`, `oppo`, `vivo`, `oneplus`,
`realme`, `generic`, resolved from `Build.MANUFACTURER` lowercased.

---

# Android specifics

## Manifest requirements

```xml
<uses-permission android:name="android.permission.USE_EXACT_ALARM" />
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" />
<uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.VIBRATE" />
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_CAMERA" />
<uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" />
```

**There must be no `INTERNET` permission.** Verified by task P1-14, which greps
the merged manifest and fails the build if it appears.

`RingActivity`:

```xml
<activity android:name=".alarm.RingActivity"
  android:showWhenLocked="true"
  android:turnScreenOn="true"
  android:excludeFromRecents="true"
  android:launchMode="singleInstance"
  android:taskAffinity=""
  android:exported="false" />
```

`MissionService`:

```xml
<service android:name=".mission.MissionService"
  android:foregroundServiceType="camera"
  android:exported="false" />
```

## The mandatory startup order

This is the thing that will break if you get it wrong. Android 14+ forbids
starting a `camera`-type foreground service from the background or from a
`BOOT_COMPLETED` receiver. It is a while-in-use permission.

```
AlarmManager.setAlarmClock() fires
  ↓
AlarmReceiver.onReceive()
  ↓  acquire wake lock, start alarm audio on STREAM_ALARM
  ↓  build notification with setFullScreenIntent(ringPendingIntent, true)
  ↓  NotificationManager.notify()
  ↓
RingActivity becomes VISIBLE          ← service cannot start before this point
  ↓
user taps "Start squats"
  ↓
MissionService started FROM the visible activity → startForeground(type=camera)
  ↓
CameraX binds, ML Kit analyses, events flow to Flutter
```

Before posting, check `NotificationManager.canUseFullScreenIntent()`. If false,
route the user to `ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT` and fall back to a
high-priority heads-up notification with `setOngoing(true)` and full alarm audio,
so the alarm still rings even if it can't take over the screen.

## Scheduling details

Use `setAlarmClock(AlarmClockInfo, PendingIntent)`. Do not use `setRepeating` —
it's inexact. Repeating alarms are modelled as a single next occurrence,
re-registered after each fire.

`PendingIntent` flags: `FLAG_UPDATE_CURRENT or FLAG_IMMUTABLE`. Request code is
the alarm id so cancel is exact.

Receivers to register for re-registration:

```
BOOT_COMPLETED  QUICKBOOT_POWERON  MY_PACKAGE_REPLACED
TIMEZONE_CHANGED  TIME_SET  LOCALE_CHANGED
```

Do not call `setAlarmClock()` more than a handful of times per day per alarm.
Huawei's PowerGenie flags apps that schedule frequently as "frequently wakes
system" and will restrict them. Batch reconciliation, don't re-register in a loop.

## Pose pipeline

CameraX `ImageAnalysis`, `STRATEGY_KEEP_ONLY_LATEST`, target resolution 480×640 —
higher resolution buys nothing for pose and costs framerate.

ML Kit `PoseDetection` with `AccuratePoseDetectorOptions` in `STREAM_MODE`.
`PoseDetectorOptions` (the fast model) has been observed to produce confidence
too low to be reliable for horizontal bodies, which is one of the reasons pushups
are deferred; use the accurate model even for squats.

Run analysis on a dedicated single-thread executor. Never on the main thread.

Preview via `PreviewView` wrapped in a `PlatformViewFactory` registered as
`dev.reveille/preview`.

---

# iOS specifics

## AlarmKit

Requires iOS 26.0. Set the deployment target accordingly; there is no fallback
worth shipping, because a notification-based iOS alarm is exactly the
unreliability the product exists to fix. Devices below iOS 26 see a clear
"requires iOS 26" screen rather than a broken alarm.

Use `flutter_alarmkit` if it is healthy at build time; otherwise write a thin
Swift bridge directly against AlarmKit. Evaluate in task P3-1 and log the choice
in `DECISIONS.md`.

Known rough edges to code around, verified at implementation time against current
Apple docs:

- There is no "cancel all alarms" API. Cancel individually, so keep an accurate
  local record of every scheduled id.
- Some properties were deprecated in 26.1. Check the current API surface rather
  than trusting any example you find.
- Request authorisation once, early, in onboarding — it is a one-time prompt like
  Critical Alerts.

**Do not apply for the Critical Alerts entitlement.** Approval is discretionary
and reserved for health/safety/security cases; an exercise alarm is a weak
applicant, and AlarmKit makes it unnecessary.

## Pose pipeline

AVFoundation capture session → `MediaPipe Pose Landmarker` (Apache-2.0) in live
stream mode. Apple's `VNDetectHumanBodyPoseRequest` is the fallback if MediaPipe
integration proves painful, at the cost of fewer landmarks (19 vs 33) and a
divergent implementation — prefer MediaPipe for parity with Android.

Preview via `FlutterPlatformView` wrapping an `AVCaptureVideoPreviewLayer`.

`Info.plist`:

```
NSCameraUsageDescription:
  Reveille uses the camera to count your exercise reps so it knows when to stop
  the alarm. Video is processed entirely on your device, is never recorded, and
  never leaves your phone.
```

Be explicit like this. Camera use draws review scrutiny and a vague string
invites rejection.

## Parity requirement

The Kotlin and Swift rep state machines must produce byte-identical output to the
Dart reference implementation given the same landmark sequence. Task P2-5 creates
a shared JSON fixture of synthetic landmark frames with expected rep counts;
all three implementations run against it. Divergence is a bug in the port, not a
platform difference.
