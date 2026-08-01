# Architecture

## Framework decision

Flutter is the shell. It owns navigation, all UI, the alarm data model, and
persistence. It does **not** own the camera or the pose pipeline.

The camera→pose→rep loop is written natively on each platform: Kotlin with
CameraX + ML Kit Pose Detection on Android, Swift with AVFoundation + MediaPipe
Pose Landmarker on iOS. The preview is rendered by a native `PlatformView`
composited into the Flutter tree. Frames never cross the bridge.

This is the single most important architectural decision in the project. Flutter's
`camera` plugin streaming YUV_420_888 into ML Kit requires a per-frame NV21
conversion in Dart that costs frames and breaks unpredictably across devices.
Doing it natively sidesteps the entire problem and gets us to the platform's own
optimised path.

## Layer map

```
lib/
  main.dart
  app.dart                    router, theme injection

  domain/                     PURE DART — no flutter imports, no plugins
    models/
      alarm.dart              Alarm, Repeat, MissionConfig
      mission.dart            ExerciseType, RepEvent, MissionResult
      pose.dart               Landmark, PoseFrame, Joint
    rep/
      joint_angle.dart        3-point angle math
      rep_state_machine.dart  the counter. heavily unit tested.
      exercise_profile.dart   thresholds per exercise
      form_validator.dart     secondary-joint gates
    scheduling/
      next_occurrence.dart    when does this alarm next fire
    ports/                    abstract interfaces, implemented in data/
      alarm_repository.dart
      alarm_scheduler.dart
      mission_engine.dart

  data/                       implementations. may not import ui/
    db/                       drift + sqlcipher
      database.dart
      alarm_dao.dart
      session_dao.dart
    repositories/
      alarm_repository_impl.dart
      settings_repository_impl.dart

  platform/                   ONLY place MethodChannel/EventChannel appear
    alarm_channel.dart        schedule/cancel/query native alarms
    mission_channel.dart      start/stop engine, listen to rep stream
    permissions_channel.dart  exact-alarm, FSI, battery, OEM autostart
    mission_preview_view.dart the PlatformView widget

  ui/
    theme/                    tokens — see 03_DESIGN_SYSTEM.md
      colors.dart typography.dart spacing.dart motion.dart theme.dart
    screens/
      alarm_list/  alarm_edit/  ring/  mission/  onboarding/  settings/  stats/
    widgets/                  shared components
  l10n/strings.dart

android/app/src/main/kotlin/.../
  alarm/    AlarmScheduler, AlarmReceiver, BootReceiver, RingActivity
  mission/  MissionService, PoseAnalyzer, PreviewViewFactory
  MainActivity.kt

ios/Runner/
  Alarm/    AlarmKitBridge.swift
  Mission/  MissionEngine.swift, PoseAnalyzer.swift, PreviewViewFactory.swift
```

Dependency direction is strictly inward: `ui` → `domain` ← `data`, and `platform`
sits beside `data` implementing `domain/ports`. Nothing imports `ui`.

## The five components

### 1. Scheduler

Owns "this alarm must fire at this instant." Dart computes the next occurrence
from the `Alarm` model (a pure function, fully tested); native code registers it
with the OS.

On Android: `AlarmManager.setAlarmClock()`. Chosen over
`setExactAndAllowWhileIdle` because it surfaces in system UI, is the most
Doze-resistant path, and signals intent to the OS. Declare `USE_EXACT_ALARM` in
the manifest — an alarm clock legitimately qualifies for the auto-granted
permission and avoids a runtime prompt, but also implement the
`SCHEDULE_EXACT_ALARM` request path as a fallback.

Re-registration happens on: boot (`BOOT_COMPLETED`), timezone change, locale
change, app update (`MY_PACKAGE_REPLACED`), and every app foreground. Belt and
braces — cheap to do, catastrophic to miss.

On iOS: AlarmKit. It grants third-party apps the same powers as the system Clock,
including breaking through silent mode and Focus, so we do not need the Critical
Alerts entitlement and should not apply for it.

### 2. Ring layer

The thing the OS wakes.

**Android** is the tricky one, and the order is mandatory:

```
AlarmReceiver fires
  → post notification with setFullScreenIntent()
  → RingActivity launches (showWhenLocked, turnScreenOn)
  → user taps Start
  → NOW start MissionService (foregroundServiceType="camera")
```

You cannot start a camera foreground service from the background or from a boot
receiver on Android 14+. The camera service must be started from an already-visible
activity. Getting this order wrong produces a `SecurityException` on modern
devices. See `docs/05_NATIVE_CONTRACTS.md`.

Audio plays on `STREAM_ALARM` so it ignores media volume. Wake lock held for the
duration.

**iOS**: AlarmKit presents its own alarm UI. Its action opens the app directly to
the mission screen.

### 3. Mission engine

Native, per platform, identical contract.

```
frames → pose landmarks → RepStateMachine → RepEvent stream → Flutter
```

Runs at camera framerate internally, emits events to Flutter at 10Hz maximum.
Emits `{phase, repsCompleted, repsRemaining, confidence, formHint}`.

The rep state machine itself is specified in Dart in `domain/rep/` as the
reference implementation with full unit tests, then ported to Kotlin and Swift.
The Dart version is the source of truth for thresholds and is what the tests run
against; the ported versions must produce identical output on the same input
sequence, verified by a shared fixture file in task P2-5.

### 4. Data layer

Drift over SQLite, encrypted with SQLCipher. Tables: `alarms`, `mission_sessions`,
`settings`. Nothing else. No user table — there are no users.

Session records store rep count, duration, aborted flag, timestamp. Never any
image data.

### 5. Permissions and OEM wizard

Underrated and load-bearing. The store rating depends on it more than on the CV.

Sequential, explained, skippable-with-consequences flow covering camera,
notifications, exact alarm, full-screen intent, battery optimisation exemption,
and manufacturer-specific autostart. Detect `Build.MANUFACTURER` and deep-link
into the correct settings screen with per-OEM copy. Xiaomi, Samsung, Huawei,
Oppo, Vivo, OnePlus, Realme get bespoke instructions; everything else gets the
generic path.

Ends with a live 60-second test alarm. The user must see it work.

## Rep state machine

```
IDLE → CALIBRATING → READY → (DOWN ⇄ UP)* → COMPLETE
                                ↓
                             ABORTED
```

A rep counts on a full `DOWN → UP` transition where all of the following hold:

- every required landmark exceeded the confidence floor throughout
- the primary joint angle crossed below `downThreshold` and back above
  `upThreshold` (hysteresis gap prevents jitter double-counting)
- elapsed time for the rep ≥ `minRepMs` (rejects hand-waving; ~700ms for squats)
- elapsed time ≤ `maxRepMs` (a 30-second "rep" is the user standing still)
- the secondary form joint stayed within tolerance for the whole rep

Failing any gate emits a `formHint` instead of a count. The user is told what
went wrong: `Go lower`, `Slow down`, `Keep your back straight`, `Step into frame`.

Squats: primary joint is hip–knee–ankle, secondary is shoulder–hip–knee for
torso angle. Jumping jacks: primary is the shoulder abduction angle, with wrist
height above head as the up gate and ankle separation as a cross-check.

Pushups do not follow this single-signal pattern. They lock to one body side,
fuse elbow flexion with normalised shoulder displacement, and use the body-line
angle purely as a form gate. The state machine takes an injected signal provider
per exercise profile rather than branching internally, so the squat path stays
simple. Read `docs/06_PUSHUP_STRATEGY.md` before implementing.

    rep/
      side_lock.dart        which body side is visible; locked per session
      signal_fusion.dart    pushup multi-signal counting

## Deliberate non-decisions

No backend. No accounts. No network permission. No analytics. No crash reporting
SDK — Play Console vitals and Xcode Organizer are free and require no SDK that
phones home.
