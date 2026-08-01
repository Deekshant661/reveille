# Progress ledger

Claude Code appends one row per completed task. Do not edit by hand.

| Task | Status | Files touched | Notes |
|---|---|---|---|
| S-1 | DONE | `pubspec.yaml`, `android/**`, `lib/main.dart`, `lib/app.dart`, `lib/ui/theme/{colors,theme}.dart`, `tool/check_privacy.sh` | Seed compiles. `flutter analyze` clean; `./gradlew assembleDebug` and `flutter build apk --release` both succeed. Five decisions logged in `DECISIONS.md`. |
| S-2 | DONE | `test/domain/rep_state_machine_test.dart` | 19/19 green. All five failures traced to one sign error in the test's `squatFrame()` fixture, not to `RepStateMachine`; `lib/` was not touched. Added two guard tests over the fixture itself. `bash tool/verify.sh` passes end to end. |
| S-3 | DONE | `DECISIONS.md`, `PROGRESS.md` | Seed reviewed. Seven disagreements logged rather than silently changed, each routed to the task that fixes it; two are correctness bugs that would cost a missed alarm (repeat-loss on an incomplete mission, and the ring screen opening the wrong route). Seed-coverage table above. No code changed. |
| P0-1 | DONE | `lib/**` (tree + `.gitkeep`), `ios/Runner.xcodeproj/project.pbxproj`, `test/ui/app_scaffold_test.dart` | Directory tree per architecture doc. iOS deployment target 13.0 → 26.0, bundle id → `dev.reveille`. Counter demo gone. `flutter run` replaced by three widget tests (no emulator/Xcode here) — see `DECISIONS.md`. |
| P0-2 | DONE | `.gitignore` | Signing material, Kotlin/Gradle caches, generated registrants, iOS ephemera added. `*.g.dart`/`*.freezed.dart` deliberately tracked. Verified literally: `git status` is empty after `flutter build apk --debug` + `flutter test`. |
| P0-3 | DONE | `analysis_options.yaml`, `tool/verify.sh` | All six named lints confirmed firing as **errors** by planting deliberate violations and reading them back. Dropped the dead `missing_return` code (removed from Dart in 2.12); added the two inference-failure codes as errors. `verify.sh` now runs `flutter analyze --fatal-warnings --fatal-infos` — plain `flutter analyze` exits 0 while still printing warnings, so "zero issues, not zero errors" was not actually being enforced. |
| P0-4 | DONE | `pubspec.yaml`, `docs/LICENCES.md` | Every dependency's licence read from its `LICENSE` file in the pub cache, not from memory. All permissive (MIT / BSD-2 / BSD-3). Ultralytics YOLO recorded as a rejected AGPL option. Pinned `freezed` below 3.2.6 — the resolver was selecting a `-dev.1` prerelease. **Found: `google_fonts` fetches fonts over the network at runtime, which cannot work without the INTERNET permission — P0-8 must bundle Archivo and IBM Plex as assets.** |
| P0-5 | DONE | — | Verification only. `docs/` holds all six spec files (the plan says five; `06_PUSHUP_STRATEGY.md` postdates that line), `CLAUDE.md` at root, `PROGRESS.md` and `DECISIONS.md` both have their headers. |
| P0-6 | DONE | `lib/core/log.dart`, `test/core/log_test.dart`, `tool/verify.sh` | `AppLog` over `dart:developer`, four levels, no-op in release via `bool.fromEnvironment('dart.vm.product')` — a const, so the dead branch is tree-shaken and no Flutter import is dragged into pure Dart. Added a `captureForTesting` sink because `developer.log` writes to a VM service stream a test cannot read back; without it the only assertable property would be "did not throw". `grep -rn "print(" lib/` returns nothing, and `verify.sh` now enforces that on every run. |
| P0-7 | DONE | `lib/core/result.dart`, `test/core/result_test.dart` | Sealed `Result<T,E>` with `Ok`/`Err`, `map`/`mapErr`/`flatMap`/`fold`/`unwrapOr`/`unwrapOrElse`, value equality. 22 tests covering the task's named operations plus short-circuiting, non-invocation of callbacks on the wrong branch, and a switch with no default clause proving the analyzer enforces exhaustiveness. |
| P0-8 | DONE | `lib/ui/theme/typography.dart`, `lib/ui/theme/theme.dart`, `pubspec.yaml`, `assets/fonts/**`, `test/ui/theme_test.dart` | Full type scale; theme wires it into Material's `TextTheme`. **Dropped `google_fonts`** — it fetches over HTTP, which cannot work without the network permission and would have silently fallen back to Roboto in release only. Archivo + IBM Plex bundled as OFL-licensed variable-font assets; the `wdth` axis is what makes the spec's 125%-expanded numerals reachable at all. 22 theme tests assert every colour, size, line height, radius, duration and curve against the spec tables. Verified the fonts are in the built APK, not just in the pubspec. |
| P0-9 | DONE | `tool/check_tokens.dart`, `tool/verify.sh`, `test/tool/check_tokens_test.dart`, `test/fixtures/token_lint/**`, `analysis_options.yaml` | Token lint catching raw `Color(0x`, `Colors.*`, bare `TextStyle(`, raw `Duration(`, and numeric literals in `EdgeInsets`/`SizedBox`. Strips comments and string literals first, so prose mentioning a token is not a false positive. `/theme/` exempt. Rather than planting a `Colors.red` by hand once, the checker takes a directory argument and six tests run it against clean and dirty fixtures on every `flutter test` — a lint nobody tests is one that rots into a no-op. Wired into `verify.sh`. |
| P0-10 | DONE | `lib/ui/widgets/*.dart` (8 files), `lib/ui/theme/motion.dart`, `test/ui/widgets/*`, `test/support/pump.dart` | `SodiumButton`, `GhostButton`, `AlarmCard` (+ `AlarmToggle`), `Hairline` (+ `Gap`), `UtilityLabel`, `ClockText`, `HoldToConfirm`, `ScrimOverlay`, plus a shared `FocusRing` so the 2px sodium indicator cannot be forgotten on a new control. 35 widget tests. The token lint caught the hardcoded 10s abort duration, which moved into `Motion.abortHold`. |
| P0-11 | DONE | `lib/l10n/strings.dart`, `tool/check_strings.dart`, `tool/verify.sh`, `test/l10n/strings_test.dart` | All copy centralised by screen. Full 16-key hint map from the native contract, with tests asserting completeness both ways (no key missing copy, no copy for a key the contract does not define) — a gap there is a hint that is silent on a device and invisible in review. Bespoke OEM autostart copy for all seven manufacturers, each naming the actual setting. Voice tests: no exclamation marks, hints state the fix not the fault, hints short enough to read mid-rep. `check_strings.dart` proven in both directions. |

## Seed coverage against the build plan

What the seeded code already delivers, and what each task still owes. "Partial"
means the seed is a real head start but the task is not closeable on it alone.

| Task | Seed coverage | Still owed |
|---|---|---|
| P0-1 Project scaffold | **Partial** — S-1 generated the platform tree, package `dev.reveille`, minSdk 26, counter demo deleted. | Full directory tree per architecture doc with `.gitkeep`s; iOS deployment target 26.0. |
| P0-2 Git hygiene | **Partial** — root and `android/.gitignore` cover `.dart_tool`, `build/`, keystores, `key.properties`, `.env`, `ios/Pods`. | Confirm `*.g.dart` is *not* ignored once Drift codegen exists. |
| P0-3 Strict analysis | **Done** — `analysis_options.yaml` has every named lint as `error` plus `strict-casts`/`strict-raw-types`/`strict-inference`. Verified: `flutter analyze` reports zero issues. | Nothing. |
| P0-4 Dependencies | **Partial** — all named packages present; the two SQLite ones were replaced (see `DECISIONS.md`), and `freezed`/`json_serializable` were added during S-1. | `docs/LICENCES.md` with a row and licence per dependency. |
| P0-8 Design tokens | **Partial** — `colors.dart`, `spacing.dart`, `motion.dart` complete and matching the spec tables; `theme.dart` added in S-1 exposing `ReveilleColors` as a `ThemeExtension`. | `typography.dart` (the whole type scale) and the token tests. |
| P1-6 Alarm scheduler | **Partial** — `AlarmScheduler.kt` does `setAlarmClock`, immutable PendingIntents keyed by id, `cancel`, `scheduledIds`, `reconcile`, and returns `exact_alarm_denied` rather than throwing. Compiles. | Show-intent carries no alarm id (review item 6); Kotlin unit test for the next-fire glue. |
| P1-7 Receivers | **Partial** — `AlarmReceiver` and `BootReceiver` written, all six intent filters declared, `AlarmStore` is the native-readable mirror the task asks us to choose and justify. | The repeat-loss bug (review item 1) — the mirror needs the weekday set. |
| P1-8 Ring activity and audio | **Partial** — `RingActivity` with `showWhenLocked`/`turnScreenOn`/`singleInstance`, wake lock released on every exit path, back suppressed; `AlarmAudio` on `STREAM_ALARM` with a 20s ramp and vibration. | Renders the wrong Flutter route (review item 2); no Flutter UI yet; wake-lock-release test. |
| P2-1 Joint angle math | **Done** — `joint_angle.dart` with `angleAt`, `distance`, `midpoint`, degenerate inputs returning null instead of NaN, and passing tests. | Nothing. |
| P2-2 Exercise profiles | **Partial** — all five profiles with thresholds in one commented tuning block, `isConsistent` invariant, tests green. | Two constants escaped into `signal_fusion.dart` (review item 4). |
| P2-3 Rep state machine | **Partial** — full machine, five gates, hint keys, hysteresis; 9 behavioural tests green after the S-2 fixture fix. | Task demands ≥25 table-driven cases; there are 9. Frame-counted calibration (review item 3). |
| P2-15 Side lock | **Partial** — `side_lock.dart` accumulates per-chain confidence, commits once, exposes `margin`, resets only on recalibrate. | No tests at all yet. |
| P2-16 Signal fusion | **Partial** — three signals, confidence-weighted fusion, `signals_disagree`, scale-invariant displacement. | No tests at all yet; the two stray constants. |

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
