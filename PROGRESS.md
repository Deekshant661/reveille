# Progress ledger

Claude Code appends one row per completed task. Do not edit by hand.

| Task | Status | Files touched | Notes |
|---|---|---|---|
| S-1 | DONE | `pubspec.yaml`, `android/**`, `lib/main.dart`, `lib/app.dart`, `lib/ui/theme/{colors,theme}.dart`, `tool/check_privacy.sh` | Seed compiles. `flutter analyze` clean; `./gradlew assembleDebug` and `flutter build apk --release` both succeed. Five decisions logged in `DECISIONS.md`. |
| S-2 | DONE | `test/domain/rep_state_machine_test.dart` | 19/19 green. All five failures traced to one sign error in the test's `squatFrame()` fixture, not to `RepStateMachine`; `lib/` was not touched. Added two guard tests over the fixture itself. `bash tool/verify.sh` passes end to end. |

## Environment notes

- `./gradlew` needs `JAVA_HOME` exported; the JDK is the one bundled with
  Android Studio:
  `export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"`.
  `flutter build` sets this itself, plain `gradlew` does not.
- Toolchain in use: Flutter 3.44.8, Dart 3.12.2, AGP 9.0.1, Kotlin 2.3.20,
  Gradle 9.1.0, JDK 25, compileSdk 37, minSdk 26. This combination builds both
  debug and release cleanly.
- **Xcode is not installed on this machine.** `flutter doctor` reports the iOS
  toolchain and CocoaPods as missing. Phase 3 Swift sources can still be written
  and reviewed, but any task whose verification is an iOS *build* or *simulator
  run* cannot be verified here. Those tasks are recorded under `## BLOCKED`
  as they are reached.

## Seed defects found and fixed

| Where | Defect | Fix |
|---|---|---|
| `lib/ui/theme/colors.dart` | Imported `package:flutter/widgets.dart`, but `ThemeExtension` and `Theme` live in `material.dart`. Seven analyzer errors. | Switched the import to `material.dart`. |
| `android/.../alarm/AlarmAudio.kt` | `Vibrator.vibrate(VibrationEffect, AudioAttributes)` is deprecated as of API 33. | Uses `VibrationAttributes.createForUsage(USAGE_ALARM)` on API 33+, keeps the old call behind a version check for 26–32. |
| `seed/android/manifest/AndroidManifest.xml` | A comment spelled out the network permission name in full, which tripped `tool/check_privacy.sh`'s own grep. | Reworded the comment so it describes the rule without containing the literal. |
| Seed manifest | Omitted the `<queries>` block for `PROCESS_TEXT` that the Flutter engine's text plugin needs. | Merged the generated block back in alongside the seed's own declarations. |

## BLOCKED

Nothing yet.
