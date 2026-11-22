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
| P0-12 | PARTIAL / runtime BLOCKED-TECHNICAL | `android/.../alarm/AlarmProbe.kt`, `android/app/src/debug/kotlin/.../ProbeReceiver.kt`, `android/app/src/debug/AndroidManifest.xml`, `android/app/build.gradle.kts` | **Compiles**, and the receiver is confirmed present in the merged debug manifest and in `classes16.dex`, and absent from release. The spike drives the real seeded `AlarmScheduler` rather than a parallel copy. **The runtime half is not verified** — see `## BLOCKED`. |
| P0-13 | PARTIAL / runtime BLOCKED-TECHNICAL | `android/.../mission/PoseProbe.kt`, `android/app/build.gradle.kts` | **Compiles** against CameraX 1.5.1 and the ML Kit **accurate** detector in `STREAM_MODE`, 480×640, `KEEP_ONLY_LATEST`, dedicated single-thread executor, `ImageProxy` closed on every path including failure. **FPS not measured** — needs a camera, so it belongs to Phase 5. Adding these dependencies produced the most consequential find so far: see `DECISIONS.md`. |
| P1-1 | DONE | `lib/domain/models/{alarm,mission}.dart` + generated, `build.yaml`, `pubspec.yaml`, `test/domain/models_test.dart` | `Alarm`, `Repeat`, `MissionConfig`, `MissionSession`, `WireLandmark`, `MissionOutcome`, all Freezed with JSON. 29 tests. `Repeat` models one-off as an empty day set so there is no way for two fields to disagree; weekdays use ISO numbering to match `DateTime.weekday`. `Alarm` stores wall-clock hour/minute, not an instant, so a repeating alarm cannot drift across a DST change. `build.yaml` sets `explicit_to_json` (nested models were not serialising) and asserts enums go over the wire by **name** — an index would silently remap every stored alarm if a value were ever inserted into the middle of `ExerciseType`. |
| P1-2 | DONE | `lib/domain/scheduling/next_occurrence.dart`, `test/domain/next_occurrence_test.dart` | Pure `(Alarm, now, Location) -> instant?`. **33 tests** against the 20 required, using real DST transitions in real zones rather than synthetic offsets. Spring-forward alarms inside the skipped hour normalise forward and still fire (skipping the day is the worst outcome the product can produce); fall-back ambiguous times fire on the **first** occurrence and provably not twice. Uses calendar-field arithmetic, not `add(Duration(days:1))`, which would land on 05:30 or 07:30 across a transition. |
| P1-3 | DONE (encryption unverified on-device) | `lib/data/db/{database,alarm_dao,session_dao}.dart` + generated, `pubspec.yaml`, `test/data/database_test.dart` | Drift schema for `alarms`, `mission_sessions`, `settings`; migration strategy defined from v1. Key is 256 bits from `Random.secure()`, held in `flutter_secure_storage`, never beside the database. `PRAGMA key` is the first statement on the connection and is followed by a read of `sqlite_master` to prove it took — otherwise a wrong key surfaces later as an inscrutable "file is not a database". Enums and repeat days stored by name/ISO number, never by index. Unknown values on read fall back and log rather than throwing: waking to the wrong exercise beats an app that will not open. 27 tests on an in-memory DB. **The plaintext-unreadability test needs a real file and a device — see BLOCKED.** |
| P1-4 | DONE | `lib/domain/ports/{alarm_repository,settings_repository}.dart`, `lib/data/repositories/*.dart`, `lib/data/providers.dart`, `test/data/repositories_test.dart` | Ports declared in `domain/`, implemented in `data/`, so the dependency arrow points inward and a widget test can substitute a fake without touching Drift. Stream-based, so a change made on the ring screen reaches the list behind it. 22 tests covering CRUD, the enable/disable path, and settings. `databaseProvider` **throws** unless overridden rather than defaulting to an on-disk database — a silent fallback to unencrypted storage is exactly the failure nobody notices. Settings reads are total: unparseable rows fall back to defaults, and the abort hold is clamped into 5–30s so a corrupted value can neither remove the emergency exit nor reduce it to a tap. |
| P0-8b | DONE | `test/support/fonts.dart`, `test/ui/typography_golden_test.dart`, `test/ui/goldens/expanded_numerals.png` | Golden + width assertions proving the `wdth` 125 axis **renders**, not just that the `TextStyle` carries it. Note: `flutter test` does not load pubspec fonts — it substitutes a fixed-width fallback that ignores `fontVariations` entirely, so a golden written without `loadReveilleFonts()` would have passed identically with the axis deleted. Measured: 294.9px at default vs 363.7px at `wdth` 125. Proven by deleting the axis and watching 4 tests fail, then restoring. |
| P1-5 | DONE | `lib/platform/alarm_channel.dart`, `test/platform/alarm_channel_test.dart` | Every method in the alarm contract, returning `Result` with a typed `AlarmFailure` derived from the stable `reason` strings. 24 tests over a mocked `MethodChannel`: success, all three reasons, an unrecognised reason from a future native build, a missing reason, a null reply, `PlatformException`, and `MissingPluginException`. Argument maps asserted field-by-field against the contract, including that `triggerAtMs` is converted to **UTC** — passing a local `DateTime` through would be an alarm firing in the afternoon. `scheduledIds()` returns `Err` and never a silent empty list on failure: reconciliation reads empty as "the OS dropped everything" and would re-register the lot, which is what Huawei's PowerGenie restricts apps for. |
| P1-6 | DONE | `android/.../alarm/{AlarmScheduler,AlarmSpecCodec,AlarmStore}.kt`, `android/app/src/test/kotlin/.../AlarmSpecCodecTest.kt`, `android/app/build.gradle.kts`, `tool/verify.sh` | Compiles; `setAlarmClock`, immutable PendingIntents keyed by id, cancel, `scheduledIds`, `exact_alarm_denied` rather than throwing — all already sound in the seed. **Fixed S-3 review item 6**: the status-bar show-intent was built from a bare `Intent`, so tapping the alarm in system UI opened `RingActivity` with `id = -1`; both intents now come from one shared `ringIntent(spec)`. Added `repeatDays` to `AlarmSpec` (the field P1-7's repeat-loss fix needs) and extracted `AlarmSpecCodec` so the mirror's encoding is JVM-testable — a decoding bug there loses alarms across a reboot, silently, only for users who reboot. **13 Kotlin tests, confirmed run via the JUnit XML report rather than trusting BUILD SUCCESSFUL.** `verify.sh` now runs them and fails loudly if no JDK is reachable rather than skipping in silence. |
| P1-7 | DONE | `android/.../alarm/{AlarmReceiver,NextOccurrence}.kt`, `lib/platform/alarm_channel.dart`, `android/app/src/test/kotlin/.../NextOccurrenceTest.kt` | **Fixes S-3 review item 1, the repeat-loss bug.** A repeating alarm now rolls forward at *fire* time, before the mission is attempted, instead of after it completes — so an abort, a flat battery or an OEM kill can no longer lose it permanently and silently. Required a ninth `schedule` argument, `repeatDays`, which **extends the documented native contract** (logged in `DECISIONS.md`; `docs/05_NATIVE_CONTRACTS.md` should be updated and P3-3 must match). 11 new JVM tests including both London DST transitions and a three-week outage; 24 Kotlin tests total, run and confirmed via the XML report. Manifest verified to declare all six re-registration filters. |
| P1-8 | DONE (Flutter half landed with P1-10) | `android/.../alarm/{RingActivity,WakeLockHolder}.kt`, `android/app/build.gradle.kts`, `android/app/src/test/kotlin/.../WakeLockHolderTest.kt` | **Fixes S-3 review item 2**: `RingActivity` now overrides `getInitialRoute()` to `/ring/<id>`, so a firing alarm no longer wakes the user to the alarm-list screen. Wake-lock handling extracted into `WakeLockHolder` and covered by **9 JVM tests** for the release contract the task asks about — idempotent release, release-without-acquire, re-acquire for a second alarm, a throwing release still leaving the holder released, and not double-releasing a lock that timed out underneath us. `onStop` releases too, since `onDestroy` is not guaranteed. **Still outstanding: the Flutter ring screen itself** (the `/ring/:id` route and its widget) — that needs the router, which arrives with P1-10. Audio, the 20s ramp and vibration were already sound in the seed. |
| P1-9 | DONE | `lib/data/alarm_reconciler.dart`, `test/data/alarm_reconciler_test.dart` | Compares `scheduledIds()` against enabled alarms on every foreground and repairs both directions: re-registers what the OS lost, and cancels registrations the database no longer wants (an alarm the user deleted that still fires is worse than a missed one — they cannot turn it off from the app). Returns a `ReconcileReport` rather than only logging, so the discrepancy counts are inspectable; they are the app's only OEM-killer telemetry and stay local. 14 tests. Two behaviours pinned specifically: a **failed** id query does nothing at all rather than re-registering everything, and only *missing* alarms are re-registered — both avoid the re-register storm PowerGenie restricts apps for. |
| P1-10 | DONE | `lib/router.dart`, `lib/app.dart`, `lib/main.dart`, `lib/ui/format.dart`, `lib/ui/screens/alarm_list/**`, `lib/ui/screens/ring/ring_screen.dart`, `test/support/app_harness.dart`, `test/ui/{alarm_list_screen,app_scaffold}_test.dart` | Alarm list per the wireframe: next-alarm hero stated as a duration, hairline, rows with time/repeat/mission/toggle, sodium pill add button, spec empty-state copy. `findNextAlarm` is pure and separate because "soonest to fire" is not "earliest in the day" — a Monday-only 06:00 is further off than a daily 08:00, and there is a test for exactly that. **Also completes P1-8's Flutter half**: the router, the `/ring/:id` route the Kotlin `getInitialRoute()` boots onto, and the ring screen (no snooze, sodium sweep, hold-to-abort). 19 list tests + 8 app/route tests. |
| P1-11 | DONE | `lib/ui/screens/alarm_edit/alarm_edit_screen.dart`, `lib/l10n/strings.dart`, `test/ui/alarm_edit_screen_test.dart` | Time steppers (hour wraps 23→00 like a dial), seven day chips, exercise picker, **rep stepper not a text field** — asserted by a test that no `TextField` exists on the screen. Delete is two-step. Save is disabled on an invalid draft. Hand-built rather than using Material's `TimePicker`, which brings its own modal theming and a keyboard-entry mode. 25 tests. Two accessibility fixes fell out of writing them: the two time steppers shared a semantics label (a screen reader would announce "Time up" twice with no way to tell them apart), and day chips announced their abbreviation twice — they now speak the long day name once. |
| P2-10 | DONE | `lib/domain/rep/calibration.dart`, `lib/domain/rep/{rep_state_machine,exercise_profile}.dart`, `lib/ui/screens/mission/{calibration_view,mission_screen}.dart`, `android/.../mission/{RepEngine,RepStateMachine}.kt`, `test/domain/calibration_test.dart`, `test/ui/calibration_view_test.dart` | **Closes S-3 review item 3**: the hold is now measured in milliseconds, not 45 frames — at the 15 FPS the spec budgets for, the old constant was a three-second hold. Filling silhouette (upright and prone), pushup placement card with named props, and specific guidance per fault. 38 tests: one per guidance state, the transition to counting, and frame-rate independence. Ported to Kotlin in the same commit; **parity fixture passed unchanged**. Two decisions logged — readiness gates on detection rather than geometry, and low light is judged on mean rather than minimum confidence (a well-lit user with feet out of shot was being told to turn a light on). |
| P2-11 | DONE | `lib/data/mission_controller.dart`, `lib/ui/screens/mission/mission_summary.dart`, `lib/ui/theme/motion.dart`, `test/data/mission_controller_test.dart`, `test/ui/mission_summary_test.dart` | Teardown is one path for **every** exit — completed, aborted, engine failure — ordered by what a failure costs: stop the engine (a bound camera keeps the OS privacy indicator lit), then dismiss the alarm (skipping it leaves the alarm ringing with no UI to stop it), then persist the session (the only step whose failure costs nothing but a stats row). Every step runs even if an earlier one throws; teardown that gives up halfway is how a camera stays on. `MissionEnding` reports the three outcomes as **separate flags** rather than one "cleaned up" boolean, because Phase 5 needs to know which one failed. 33 tests: the build plan's verification is the parameterised group asserting `dismiss` and `stop` on all three outcomes, plus partial-failure cases. The summary auto-dismisses after 4s or on tap, with a re-entrancy guard — the caller pops a route and popping twice takes the screen underneath with it. |

| P2-12 | DONE | `lib/ui/screens/mission/{mission_screen,calibration_view}.dart`, `test/ui/abort_path_test.dart` | **Found and fixed a safety bug**: the abort control was inside the counting branch, so it did not exist during calibration — the one state where the mission never starts and there is no other way out of a ringing alarm. It is now outside the branch and present in every mission state, including before the first event arrives; `CalibrationView` gave up its own `SafeArea`/padding so the guide and the abort share one column. 12 tests over the whole path: the full ten seconds, an early release cancelling, three short holds leaking no partial credit, reduce-motion not shortening the delay, reachable while calibrating, alarm silenced, session recorded as aborted with the partial count, and the streak broken. The streak assertion took a decision — the aborted day is a hole in the sequence (completing tomorrow restarts at one) rather than an on-the-spot zeroing, which would have put a second contradictory streak rule in the teardown. Both logged in `DECISIONS.md`. |

| P2-13 | DONE | `lib/domain/rep/diagnostics.dart`, `lib/domain/rep/{rep_state_machine,signal_provider,joint_angle}.dart`, `lib/platform/mission_channel.dart`, `lib/ui/screens/mission/{tuning_hud,mission_screen}.dart`, `android/.../mission/{RepStateMachine,PoseAnalyzer}.kt`, `docs/05_NATIVE_CONTRACTS.md`, `test/domain/diagnostics_test.dart`, `test/ui/tuning_hud_test.dart`, `test/platform/mission_channel_test.dart`, `android/app/src/test/.../MissionEventPayloadTest.kt` | The Phase 5 instrument: live FPS colour-coded against the 15 FPS floor, primary angle, depth, phase, per-gate pass/fail, a confidence bar per required landmark, and for pushups the locked side with its margin, all three fusion signals with their weights, and a displacement sparkline. The wire contract gained a documented debug block (`angle`, `depth`, `gates`, `landmarkConfidence`, `sideMargin`) which native **drops at the boundary** — the engine computes it unconditionally, because an engine that behaves differently when observed is one whose tuning does not transfer to the build that ships. Diagnostics are a snapshot of what the counter already computed, never a recomputation, so the panel cannot disagree with the count it is explaining. "Absent in release" is pinned two ways: a JVM test asserting a release payload carries none of the nine debug keys, and a source assertion that the widget's guard is still the compile-time `!kReleaseMode`. 54 new tests. Ported to Kotlin in the same commit; **parity fixture passed unchanged**. |

| P2-14 | **BLOCKED-DEVICE** (policy done) | `android/.../mission/{AnalysisResolution,MissionService}.kt`, `docs/PERF_BASELINE.md`, `android/app/src/test/.../AnalysisResolutionTest.kt` | The measurement needs a phone; the *remedy* did not, and it is built and tested. `AnalysisResolution` holds the ladder (480×640 → 360×480 → 240×320) and `ResolutionGovernor` descends it only after three consecutive sub-15-FPS windows and **at most once per session** — a single slow second is a GC, and stepping repeatedly would reach the bottom rung in three seconds and leave the athlete counting against 240×320. One-way by design: climbing back up re-causes the drop and changes resolution under a user mid-set. 10 JVM tests. `docs/PERF_BASELINE.md` exists with the procedure, the exact adb commands and the remedy order, and its result cells **deliberately left empty** — the task demands real measured numbers, and a fabricated baseline turns every later regression comparison into noise. Carried to P5-5 with the camera runtime. |

| P2-15 | DONE | `test/domain/side_lock_test.dart` | The lock was written in the seed with no tests at all. 13 now: a degraded left chain picks the right and vice versa, the choice is on the accumulated mean rather than the last frame (occlusion flickers; phone placement does not), a dead heat still resolves rather than leaving the pushup path with no side and no countable reps, and committing with no observations locks nothing so the engine can tell "never saw a calibration frame" from "saw one and chose". The **lock does not move once counting starts** is pinned three ways — post-commit observations ignored, a second `commit()` not re-deciding, and only an explicit reset re-opening it — plus two tests driving the real `RepStateMachine` end to end, flipping which chain is visible mid-set and asserting the side holds. Noted in the test: both chains must clear the pushup profile's 0.4 floor, so the lock chooses between two usable chains rather than rescuing an unusable one. |
| P2-16 | DONE | `test/domain/signal_fusion_test.dart` | 19 tests over the four cases the task names plus scale invariance. Both agreeing: depth 0 at the top, 1 at the bottom, monotonic through the descent. Elbow occluded, displacement clean: the rep still reads at depth, is **not** called a disagreement (one unreadable signal is not a contradiction, and treating it as one would refuse a rep the user did), and is flagged lower-confidence. Displacement flat while the elbow claims a rep: `signals_disagree`, in both directions. Both degraded: depth 0 and confidence 0 rather than guessing in the athlete's favour. Scale invariance asserted by scaling the whole body, not just the drop. The two constants review item 4 flagged are confirmed back in the tuning block by an explicit test. **Two fixture sign bugs found and fixed while writing this** — the forearm rotation needed `-cos` (the same error the seeded squat fixture had, which reads a straight arm as fully flexed), and the torso scale is the Euclidean shoulder-to-hip distance, not the vertical drop, which on a prone body differ by a factor of 0.55. |

| P2-18 | DONE | `lib/domain/rep/{calibration,exercise_profile}.dart`, `android/.../mission/{RepStateMachine,RepEngine}.kt`, `test/domain/calibration_test.dart` | Most of this task landed with P2-10 — prone silhouette, placement card with named props, the 1.5s time-based hold, and a widget test per guidance state. What was left was a real gap: **`phone_wrong_angle` was a contract key with copy, a slot in `Hint.all` and a widget test, and nothing in either engine that could ever emit it.** The strings lint checks that every key *has* copy, not that anything *produces* it, so it would have shipped as a permanently silent hint. It now fires on a foreshortened torso — shoulder-to-hip distance under 0.8× shoulder width, which is scale-invariant and, unlike a frame-width fraction, can tell a head-on prone body from a standing one. Ordered **before** the tilt gate on purpose: a head-on torso projects to near-vertical and tilt would tell someone already in a plank to get into a plank. Six new tests including the `kneePushup` ankle exemption asserted both ways — that it reaches ready with the feet entirely absent, and that the exemption lives in the profile rather than in the evaluator. Ported to Kotlin; **parity fixture passed unchanged**. |

| P2-19 | DONE | `lib/data/corpus_recorder.dart`, `lib/ui/screens/debug/{corpus_screen,corpus_route}.dart`, `lib/router.dart`, `test/data/corpus_recorder_test.dart`, `test/ui/corpus_screen_test.dart` | Records landmark sequences with a manual ground-truth counter the human taps mid-set — the two numbers Phase 5 compares, kept as separate fields because merging them would destroy the only thing the corpus is for. **The image-data refusal is a whitelist, not a blocklist**: 99 finite numbers in 0..1, which no JPEG, PNG, YUV plane or base64 string can satisfy and which needs no updating when a new format appears. `CLAUDE.md` forbids writing a camera frame to disk "not to cache, not to a temp file, not 'just for debugging'", and this screen *is* the just-for-debugging, so the rule is enforced in code rather than remembered. 35 tests, including a blunt one that greps the written bytes for `image`/`jpeg`/`yuv`/`pixel` so it survives someone adding a field without reading the file. Route registered behind the compile-time `!kReleaseMode`, asserted from the router source; recordings go to the app's private documents directory, not the cache the OS can clear and not external storage other apps can read. |

| P2-20 | DONE | `lib/domain/rep/{personal_calibration,exercise_profile}.dart`, `lib/domain/ports/calibration_repository.dart`, `lib/data/{calibration_controller,repositories/calibration_repository_impl}.dart`, `lib/platform/mission_channel.dart`, `android/.../mission/PoseAnalyzer.kt`, `docs/05_NATIVE_CONTRACTS.md`, plus four test files | Derives a user's `downThreshold`/`upThreshold` from three recorded reps, stored per exercise, falling back to the global constants when skipped. Derivation is pure and separate from storage. **Robust percentiles rather than min/max**, so one mis-detected wrist at peak flexion cannot become someone's permanent threshold, and a margin inside the observed extremes so they need not match their single best rep forever. Bounds are checked as a multiple of the *profile's own* range, which works for a 55° pushup band and a 90° squat band with no second constant. A rejected recording **writes nothing and names the reason** — a silent fallback is indistinguishable from success until 6am — and a failed retry cannot overwrite an earlier good result. **Found and fixed a design trap**: `angle` was debug-only, and depth normalises against the very thresholds being replaced, so deriving from depth would have failed for exactly the limited-mobility user the feature exists for while working for everyone who did not need it. `angle` now ships in release, documented in the contract, with a JVM test so the Swift port cannot drop it. 54 tests, including one that walks the limited-mobility case end to end. My own tuning lint caught the five new constants living outside the block; they moved. |

| P3-1 | DONE | `DECISIONS.md` | Evidence gathered from pub.dev and GitHub on 2026-08-02: `flutter_alarmkit` 0.4.0, 19 days old, 15 releases, verified publisher, MIT, 17 stars, 2 open issues, ~1.29k weekly downloads, iOS 26+ / Xcode 26+. Chose a **hand-written Swift bridge** — the nine-argument contract already exists and Android implements it, the part that matters most (a custom `AppIntent` opening `/mission/<id>`) is ours either way, and a 0.4.0 package at nineteen days old is a poor thing to hang a wake-up guarantee on. Reversible cheaply; the channel boundary is identical. **Also surfaced a platform limitation that contradicts the product spec** — see the BLOCKED section. |
| P3-4 | DONE | `lib/platform/ios_version.dart`, `lib/ui/screens/onboarding/ios_gate_screen.dart`, `lib/app.dart`, `test/ui/ios_gate_test.dart` | Gates above the router rather than inside it: on an unsupported OS there is no route worth reaching, and a deep link from a stale alarm registration would otherwise land on the ring screen with no working alarm behind it. An unparseable version string is treated as **supported**, deliberately — a wrongly-gated user cannot use the app at all, while a wrongly-admitted one gets a catchable `PlatformException` from AlarmKit. The screen offers no way through: no "continue anyway", no email capture, no store link, each of which would be a route back to the degraded alarm the build plan forbids. 10 tests, including one asserting no button of any kind exists. **The 200% text-scale test found a real overflow** on the 320×568 screen size these users are on by definition; the screen is now scrollable and centres only when it fits. |
| P3-7 | DONE | `docs/TEST_PLAN_IOS.md` | 24 cases across firing, the alarm action, camera and layout, each with an empty result cell and a results table. Written not to be run: A5 (fires after a cold reboot with the app never opened), A7/A8 (the iOS half of the P1-7 repeat-loss bug — a repeat must survive an *aborted* occurrence), B5 (a system-UI stop is recorded as an abort so the streak still bites), D3 (the abort control clears the home indicator, since it is the one control that must always be hittable). Says up front that release builds are required and simulators prove nothing here. |

| P3-2 | **DEFERRED-IOS** | — | iOS project config. Deferred with the rest of iOS — see the platform decision in `DECISIONS.md` and `docs/01_PRODUCT_SPEC.md`. Also unverifiable here (no Xcode). The deployment target was already moved to 26.0 in P0-1; what remains is the `Info.plist` camera string from `docs/05_NATIVE_CONTRACTS.md` and confirming no `audio` background mode. |
| P3-3 | **DEFERRED-IOS** | — | AlarmKit Swift bridge. Deferred with the rest of iOS. P3-1's evidence and its choice of a hand-written bridge over `flutter_alarmkit` stand and are still the right starting point. **When it is picked up, the bridge must carry `repeatDays`**, or iOS ships the alarm-loss bug Android fixed in P1-7 — that remains the highest-risk item in the deferred work. |
| P3-5 | **DEFERRED-IOS** | — | Swift mission engine (AVFoundation → MediaPipe → Swift port of the rep state machine). Deferred with the rest of iOS. `test/fixtures/rep_parity.json` and the Kotlin port that matches it are both done and green, so whenever this is picked up the port has an executable specification waiting for it rather than a prose description. |
| P3-6 | **DEFERRED-IOS** | — | iOS parity sweep. Deferred with the rest of iOS. Nothing about the Dart widget tree is iOS-specific, so this is a sweep to run rather than code to write. |

| P4-1 | DONE | `docs/STORE_LISTING.md`, `test/docs/store_listing_test.dart` | Play Console only — v1 is Android-only, so the Apple section is an explicit stub listing what iOS still owes rather than a silent omission. All fourteen Data Safety categories answered **not collected**, each with its reasoning; the two that look like a "yes" (Health and fitness, Photos and videos) are argued rather than asserted, and the doc says explicitly *not* to over-declare out of caution, since telling users data leaves the device when it does not is itself misleading. Full-screen-intent declaration justifies Reveille as an alarm app and names the single code path that raises it. Camera justification states that frames are analysed and discarded with nothing written anywhere. **P4-1's verify — "every required field has an answer, not a placeholder" — is enforced by 11 tests** rather than eyeballed: every category has a row, no cell is empty, no TODO/TBD marker survives, the short description fits Play's 80-character limit, and its stated character count is the real one. Three tests cross-check the listing's claims against the manifest, so a permission change breaks the compliance doc. |
| P4-2 | DONE | `lib/l10n/strings.dart`, `lib/ui/screens/settings/{privacy_policy_screen,settings_route}.dart`, `lib/router.dart`, `tool/generate_privacy_policy.dart`, `docs/PRIVACY_POLICY.md`, `test/support/app_harness.dart`, `test/ui/privacy_policy_test.dart` | **One source of truth, two renderings.** The copy lives in `PrivacyStrings`; the screen reads it and `tool/generate_privacy_policy.dart` writes `docs/PRIVACY_POLICY.md` from it, with a test that fails if the two drift. A policy that says one thing in the store and another in the app is worse than either, and the store copy is exactly the one that gets hand-edited under submission pressure. Rendered in-app rather than linked because the app has no internet permission — a link would open nothing. **Found a real gap doing this: Settings had no route at all.** `onOpenSettings` existed on the alarm list and was wired to nothing, so Settings was unreachable in the running app; the privacy button inside it was doubly so. Added `SettingsRoute` and registered both routes. 12 tests, including one driving the **real router** end to end — the widget-level test only proves a callback fires, which is precisely the check that would have passed while the screen was unreachable. Also added `pumpRouted` and a `FakeSettingsRepository` to the harness for it. Three tests assert the policy does not promise anything the app cannot keep: no contact address, no data-request process, nothing implying a server exists. |

| P4-3 | DONE | `android/app/{build.gradle.kts,proguard-rules.pro}`, `docs/{PERF_BASELINE,01_PRODUCT_SPEC}.md`, `test/docs/release_config_test.dart` | R8 and resource shrinking on, with keep rules for the three things that fail **only in release**: ML Kit (resolves models reflectively — `getClient()` throws the moment the camera starts), sqlite3/SQLCipher (FFI), and the alarm chain (kept explicitly rather than trusting R8's manifest tracing, because a stripped receiver is a missed alarm with no error anywhere). Every rule states what breaks without it; a test enforces that, since an undocumented keep rule is one nobody can delete. Signing reads gitignored `key.properties` and **falls back to debug keys with a loud warning** when absent — a fresh clone must still be able to check release size, and Play rejects debug-signed uploads so the fallback cannot ship. `flutter build apk --release` succeeds. **Size measured and the spec target corrected**: 42.9 MB arm64 against a 40 MB target, and ~20 MB of that is `libxeno_native.so` + bundled ML Kit models + `libsqlcipher.so` — the direct cost of working offline with encrypted storage. The unbundled ML Kit model would save 8.9 MB and needs the network the app deliberately lacks. Target revised to 45 MB with the breakdown recorded rather than the number quietly missed. 14 config tests, including one asserting no analytics keep rule exists and one that no keystore is in the tree. |

| P4-4 | DONE | `android/app/src/main/res/**` (adaptive icon, splash, colour mirrors, styles), `docs/ASSETS_BRIEF.md`, `test/docs/assets_test.dart` | Play only. Icon and splash **generated from the tokens as vector drawables** — no rasteriser is available on this machine, and `minSdk` 26 means every supported device takes an adaptive icon anyway, so there are no PNGs to keep in sync. `monochrome` layer declared, so Android 13+ themed icons work. **Found and fixed a real bug: the launch splash was the Flutter template's white**, which on the alarm path is a full-brightness white flash at 6am immediately before a dark UI paints — the exact flashbang `docs/03_DESIGN_SYSTEM.md` rules out and the reason the app has no light theme. Both `LaunchTheme` and `NormalTheme` now inherit `Theme.Black` even in the light-mode resource folder, so a user with the system in light mode still gets a dark launch window. `res/values/reveille_colors.xml` is the one legitimate duplicate of a token hex in the project — Android draws the icon and splash before any Dart runs — so a test asserts the hexes still match the Dart tokens. 13 tests, including one that the icon art stays inside the 66dp adaptive-icon safe zone (art outside it is art some launchers simply mask away) and one that every colour named in the brief is a real token. The brief gives word-for-word caption copy for all five screenshots, and says why there is no app preview video, no stock photography and no "FREE" flash. |

| P4-5 | DONE | `README.md`, `android/.gitignore`, `android/{gradlew,gradlew.bat,gradle/wrapper/gradle-wrapper.jar}` | README rewritten — the old one still described an uncompiled seed repo and told the reader to run `claude`. Now: build and release commands, the `key.properties` fallback, the layer diagram with the four rules that hold it together and where each is enforced, a spec index, and the honest-limitations list (OEM killers, no iOS with the AlarmKit reason, pushups unproven, **nothing has run on a physical device**, no light theme, 42.9 MB against a revised target). **P4-5's verify was taken literally — cloned the repo to a temp directory and followed the README — and it failed.** `android/.gitignore` (Flutter's template default) excludes the Gradle wrapper, so `tool/verify.sh` died at `./gradlew: No such file or directory` and a clean clone could not build Android at all. Gradle's own guidance is to commit the wrapper; it is now tracked, with the reason in the gitignore so nobody re-adds the exclusion. Re-cloned: `verify.sh` exits 0 and `flutter build apk --release --split-per-abi` succeeds with no `key.properties` present, exactly as the README claims. |

| P4-6 | DONE | `PROGRESS.md` | Final sweep. `bash tool/verify.sh` exits 0. Each claim P4-6 names was checked **independently rather than trusted to the aggregate**: analyzer reports "No issues found" under `--fatal-warnings --fatal-infos`; 885 Dart tests and 54 Kotlin green (Kotlin count read from the JUnit XML, not from BUILD SUCCESSFUL); `grep -rn "print(" lib/` returns zero; the privacy script passes all five of its stages; the token and copy lints pass; and the `INTERNET` permission is confirmed absent **from the built release APK** via `aapt2 dump permissions`, not merely from the source manifest. No analytics dependency in the lockfile. Completion summary and the `## READY FOR PHASE 5` handover written below. |

| Integration test (deferred work, requested) | DONE | `integration_test/alarm_flow_test.dart`, `pubspec.yaml`, `lib/main.dart`, `lib/router.dart`, `lib/ui/screens/alarm_edit/{alarm_edit_route,alarm_edit_screen}.dart` | The test asked for once Phase 2 was done. Three cases against the **real Drift database** on a real emulator (created one: API 34 arm64, headless). **It found four real bugs in its first run, all invisible to 885 green widget tests.** (1) **The app crashed on launch** — `main.dart` called `initializeTimeZones()` but never `setLocalLocation`, so `tz.local` threw `LateInitializationError`; every widget test injects `location: tz.UTC`, so the branch the real app takes had never executed. Fixed with `flutter_timezone` (Apache-2.0, empty manifest, no network — audited before adding). (2) **`/alarm` had no route**: `onAddAlarm`/`onEditAlarm` were wired to nothing, so the app could not create or edit an alarm at all. Added `AlarmEditRoute`, which persists *then* schedules — a row the OS does not know about is an alarm that never rings — and cancels before deleting. (3) **Three horizontal overflows** on the edit screen at real phone width (~411dp); widget tests use 500dp, where they all fit. (4) The token lint then caught my own `Space.s1 / 2` fix, correctly. Not in `verify.sh`: it needs a device, and a gate that cannot run on the build machine is one people learn to skip. |

| Wiring sweep (pre-Phase-5) | DONE | `lib/router.dart`, `lib/ui/screens/{mission/mission_route,onboarding/onboarding_route,stats/stats_route,alarm_list/alarm_list_route}.dart`, `lib/ui/screens/alarm_list/alarm_list_screen.dart`, `lib/data/providers.dart`, `lib/l10n/strings.dart`, `test/ui/{route_coverage,mission_route,app_scaffold}_test.dart`, `test/support/app_harness.dart`, `integration_test/screen_walk_test.dart` | **Five more screens were unreachable**, on top of the two the first integration test found. `Routes.mission`, `Routes.stats` and `Routes.onboarding` were declared and never registered. Worst two: **the core loop** — `RingRoute.onStart` defaulted to `() {}`, so the alarm rang, the user pressed the only control on screen and nothing happened — and **first run granted no permissions**, because `onboardingComplete` had been persisted since P1-2 and *nothing ever read it*, so a fresh install landed on the alarm list with no camera or exact-alarm permission. Added four route wrappers, registered all three paths, wired Start to `/mission/:id`, added a stats control, and made `onStart` **required** so a no-op default is unrepresentable. Found a third bug doing it: mission teardown `await`ed the event-stream cancel, so a wedged native side would block `stop` and `dismiss` and leave the alarm ringing — the exact failure `MissionController` exists to prevent, undone by an await one layer above it. Now `unawaited`. **Two new guards**: `route_coverage_test.dart` reads the source and fails if a `Routes` constant is unregistered or a screen has no route and no stated exemption; `screen_walk_test.dart` walks every reachable screen at **411dp and 360dp** (widget tests use 500dp — the gap that hid three overflows) and fails on any layout exception. 900 Dart tests, 15 walk cases, 8 mission-route cases. |

| Release build fix | DONE | `android/build.gradle.kts`, `DECISIONS.md` | `flutter build apk --release` was **broken by the wiring sweep** and only surfaced on the first attempt to install onto a real phone. Adding `integration_test` as a dev dependency added a Gradle subproject that participates in release builds — Flutter 3.44.8 flags it `dev_dependency: true` but never consults the flag when including subprojects (`configurePlugins` uses `getPluginList()`, and the loader calls `settings.include` unconditionally) — and it declares `androidx.test:runner:1.2+`, a **dynamic** version Gradle cannot resolve from cache past its 24h TTL. So every release build needed a live fetch from `dl.google.com` and died on a DNS blip, reporting a test-runner resolution failure that points nowhere near the cause. Forced `androidx.test:runner`/`monitor` to 1.3.0 (already cached locally, so no download): release builds are now reproducible and work offline. Verified `--split-per-abi` at 38.0 / 45.3 / 48.8 MB. |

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

## STOPPING POINT

**Phase 4 is complete, and the deferred integration test is done.** Next is
**Phase 5**, which is the human gate — see `## READY FOR PHASE 5` below for the artefacts to build, every
outstanding BLOCKED item, the decisions worth reviewing, and an honest note on
where my confidence is lowest.

**Green:** 900 Dart tests, 54 Kotlin, 18 integration tests (need a device), `bash tool/verify.sh` exit 0. Debug and
release APKs build.

**Done:** Phases S, 0, 1, 2 and 4 in full (P2-14's three device measurements
excepted). Phase 3 deferred — v1 is Android-only.

**DEFERRED-IOS — P3-2, P3-3, P3-5, P3-6.** v1 ships Android-only. Not a
toolchain call: AlarmKit's stop control is system-drawn and cannot be
intercepted, so the product's central claim is unenforceable on iOS and the
store listing would be false. Full reasoning in `DECISIONS.md` and
`docs/01_PRODUCT_SPEC.md`. Nothing iOS was deleted — P3-1 (the AlarmKit
evaluation), P3-4 (the version gate, with tests) and P3-7 (the test plan) all
stay in the tree. Picking iOS back up also needs **Xcode 26+ and an Apple
Developer account**, neither of which is on this machine.

**BLOCKED-DEVICE:** the camera runtime — preview surface, real FPS, CameraX
bind — and **P2-14's three measurements** (sustained FPS, 60s battery delta,
ring-screen cold start). `docs/PERF_BASELINE.md` holds the procedure with its
result cells empty on purpose. Carried to P5-5.

**Two items for human review, both in `DECISIONS.md`:**
1. `rust` changed `#C4573F` → `#D17D6A` (P1-16): the original failed the design
   system's own 4.5:1 floor on all three surfaces and is used only as text.
2. P3-3's Swift bridge **must** carry `repeatDays` whenever iOS is picked back
   up, or it ships the alarm-loss bug Android fixed in P1-7.

**Gotchas that cost real time — do not rediscover:**
- Widget tests use `FakeAlarmRepository`, not Drift; Drift's cleanup timer never
  advances inside `testWidgets`' FakeAsync zone.
- Screens containing `MissionPreviewView` need
  `MissionPreviewView.suppressForTesting = true`, or the platform view fails.
- Long screens need an explicit `surfaceSize`; the default 800×600 leaves
  content below the fold unrendered.
- `find.bySemanticsLabel` failing to disambiguate is usually a real
  accessibility bug, not a test problem.
- The parity fixture stores coordinates, not angles, and `expectedHints`
  records hint *changes*. Regenerate with
  `dart run tool/generate_parity_fixture.dart`.

## READY FOR PHASE 5

Phases S, 0, 1, 2 and 4 are complete. Phase 3 is deferred (Android-only v1).
`bash tool/verify.sh` exits 0: **885 Dart tests, 54 Kotlin, zero analyzer
issues.** Debug APK, release APK, split APKs and the App Bundle all build.

Phase 5 is the human gate. Everything below is what you need to start it.

### Build the artefacts

Release builds needed a network round trip until the `androidx.test` pin in
`android/build.gradle.kts` — see the ledger. They work offline now; do not remove
that `resolutionStrategy` block.

```bash
bash tool/verify.sh                             # must be green first

flutter build apk --debug                       # for the tuning HUD
flutter build appbundle --release               # what Play takes
flutter build apk --release --split-per-abi     # sideloadable, per-device
```

The **debug** build is the one to test with — it carries the P2-13 tuning HUD
and the P2-19 corpus recorder, both compiled out of release. Do the alarm
reliability run (P5-1) on **release** as well, because R8 only runs there and a
release-only stripping bug is exactly the class of failure that reaches a user.

Release signing needs `android/key.properties` (see README). Without it the
build falls back to debug keys and warns; fine for testing, cannot be uploaded.

### Everything still outstanding

**Nothing has run on a physical device.** No alarm has fired, no camera has
opened, no rep has been counted outside a test. That is the whole of Phase 5.

The app now runs on an emulator and every screen has been walked at real phone
widths — see the wiring-sweep section below for exactly what that covered and
what it did not.

| Item | Status | What it needs |
|---|---|---|
| P0-12 / P0-13 runtime spikes | BLOCKED-TECHNICAL | A device. Both compile; neither has run. |
| Camera runtime — preview surface, CameraX bind, real FPS | BLOCKED-DEVICE | A device. Carried to P5-5. |
| P2-14's three measurements — sustained FPS, 60s battery delta, ring cold start | BLOCKED-DEVICE | A device. `docs/PERF_BASELINE.md` has the procedure and the exact adb commands, cells deliberately empty. **Artefact size is already filled in** — it did not need hardware. |
| P3-2, P3-3, P3-5, P3-6 | DEFERRED-IOS | A product decision already made, plus Xcode 26+ and an Apple Developer account if it is ever reversed. |
| Integration test over the real Drift database | **Done** | Green on an emulator. Run it with `flutter test integration_test/ -d <device>`; it is not in `verify.sh` because it needs a device. |
| Pushup accuracy | Unproven | P5-3. Ships marked beta if it misses 90% detection. |

### Decisions I want reviewed

All are in `DECISIONS.md`. These four are the ones where a different call is
defensible and the cost of being wrong is real:

1. **`rust` changed `#C4573F` → `#D17D6A`** (P1-16). The original failed the
   design system's own 4.5:1 contrast floor on all three surfaces. It is used
   only as text, so the change is safe — but it is your palette.
2. **The 40 MB size target revised to 45 MB** (P4-3). 42.9 MB measured on arm64,
   and ~20 MB of that is the ML Kit runtime, the bundled models and SQLCipher —
   the cost of working offline with encrypted storage. Hitting 40 means giving
   one of those up.
3. **A system-UI abort breaks the streak but does not zero it the same day**
   (P2-12). The aborted day is a hole in the sequence rather than an instant
   reset. Defensible either way; I picked the one that keeps a single streak
   rule instead of two.
4. **`angle` ships in the release payload** (P2-20) while the rest of the debug
   block does not. Per-user calibration derives a range of motion from it, and
   depth normalises against the very thresholds calibration replaces — so
   deriving from depth would have failed for exactly the limited-mobility user
   the feature exists for.

### Run the integration tests early in Phase 5

```bash
flutter test integration_test/alarm_flow_test.dart  -d <device-id>   # 3 cases
flutter test integration_test/screen_walk_test.dart -d <device-id>   # 15 cases
```

Under a minute together. Between them they have now found **eight** bugs that
900 green unit and widget tests could not see — including a launch crash, an
alarm whose Start button did nothing, and a first run that granted no
permissions. Anything touching routing, boot order or layout should be followed
by both.

Note: `flutter test integration_test/` on the *directory* silently produced no
output here; run the files individually.

### What the wiring sweep actually verified

Done before Phase 5, on an emulator (API 34, arm64), not on hardware:

- **Every screen is reachable.** All eight routes registered and resolvable;
  `test/ui/route_coverage_test.dart` fails the build if a `Routes` constant goes
  unregistered or a screen appears with no route.
- **Every reachable screen lays out at 411dp and 360dp** — real phone widths —
  with no overflow: alarm list (empty and populated), onboarding, alarm edit
  (new, and with all seven day chips selected), settings, privacy policy, stats,
  ring.
- **The cold-start path**: first run → onboarding wizard; completed onboarding →
  alarm list; create → appears → toggle → delete, all against real SQL.
- **Ring → Start → mission navigates**, with the platform channels stubbed
  (`test/ui/mission_route_test.dart`), including the camera-failure path.

**What it did not verify:** anything requiring a camera or a real alarm firing.
The mission has never counted a rep, and no alarm has ever fired. That is still
the whole of Phase 5.

### Where my confidence is lowest, honestly

**The alarm firing reliably on a real OEM-skinned phone.** Everything else here
is testable and tested; this is not, and it is the only thing that actually
matters. The Kotlin alarm chain has 54 JVM tests covering the logic — DST
transitions, reboot re-registration, repeat roll-forward, wake-lock release —
but not one of them proves `AlarmManager` fires on a locked Xiaomi at 6am with
the app swiped away. P1-7 fixed a repeat-loss bug that would have silently
dropped alarms forever; I found it by reading, not by running, which tells you
how much of this class of bug reading can catch and how much it cannot. **P5-1
is the test that decides whether this product works.** Run it on a Xiaomi or
Samsung, run it for several consecutive days, and run it on release.

Second-lowest: **pushup counting.** The fusion approach is sound on paper and
the parity fixture proves the two ports agree — but agreeing with each other is
not the same as being right, and every threshold in the engine is a stated
guess awaiting exactly the corpus P5-3 collects. I would not be surprised by
either 92% or 60% on the first run.

Revised twice now. I would once have called the Dart layers the safe part; they
are, as *logic*. The wiring between them was not. Two sweeps found **eight**
wiring bugs against a fully green suite, and the last one included the core loop
(Start did nothing) and first-run permissions (onboarding was unreachable). The
cause each time was the same: a widget test constructs a screen and injects its
callbacks, so it proves the screen works and says nothing about whether the app
connects it to anything.

That class is now guarded — `route_coverage_test.dart` structurally, the two
integration suites behaviourally — and I would not expect many more of exactly
that shape. I would still expect some, because those guards check that a screen
is *reachable*, not that what happens when you get there is *right*.

Least worried about: the pure logic. The rep engine, the alarm reconciler, the
mission teardown and the calibration flow are all pure logic with dense tests,
and the tests were written against the acceptance criteria rather than against
what I had just written.

---

## DEFERRED WORK — Phase 2 is now complete, so this is unblocked

### Integration test over the real Drift database

Widget tests use `FakeAlarmRepository` because Drift's cleanup timer deadlocks
inside `testWidgets`' FakeAsync zone (see the note below). That is the right
call for widget tests, but it does mean no test currently drives a screen
against real SQL.

Add an **integration test** — `integration_test/`, not a widget test, because
there is no FakeAsync zone there and Drift's timers drain normally — that runs
the real alarm list against the real database: create an alarm, verify it
appears, toggle it, delete it.

Not urgent. Worth doing once Phase 2 is complete.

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

### P0-12 / P0-13 runtime verification — BLOCKED-TECHNICAL

**What is blocked:** the runtime halves of both spikes. For P0-12: the alarm
firing with the screen off, `RingActivity` appearing over the lock screen, and
the tone playing on `STREAM_ALARM`. For P0-13: the measured FPS of the pose
pipeline.

**What was tried** (three honest attempts, per CLAUDE.md):
1. Installed the `android-34 google_apis arm64-v8a` system image and created an
   AVD. The first `sdkmanager` run exited 0 while having silently failed for
   want of `JAVA_HOME`; re-run with it set, the image installed.
2. Booted the emulator, installed the debug APK, granted notifications, put the
   device to sleep and broadcast `dev.reveille.PROBE_ALARM`. The broadcast was
   enqueued by ActivityManager but never reached the receiver. Diagnosed the
   real cause — `src/debug/kotlin` was not in any Kotlin source set, so
   `ProbeReceiver` was in the manifest but not in any dex. Fixed in
   `build.gradle.kts` and confirmed the class is now in `classes16.dex`.
3. Rebuilt, reinstalled, retried. The emulator process died mid-run, twice, on
   this Apple-silicon host under `swiftshader_indirect`.

**Assessment.** The blocker is emulator stability on this machine, not the app.
Everything checkable without a running device has been checked. It is also worth
being clear that this costs less than it appears: the build plan itself notes
that emulator success is not device success, and the risks that actually matter
here — OEM battery managers, Doze, manufacturer alarm killers — do not exist on
an emulator at all. The real verification was always going to be P5-1 on a
physical Xiaomi or Samsung.

**Carried to Phase 5.** Reproduce with:
```
adb shell am broadcast -a dev.reveille.PROBE_ALARM   # then lock the screen
adb logcat -s AlarmProbe AlarmScheduler AlarmReceiver RingActivity PoseProbe
```

### P1-3 encryption-at-rest — not verified here

The task asks for a second test confirming the raw database file is not readable
as plaintext SQLite. That needs the SQLCipher build actually loaded, which only
happens on a device or emulator — `flutter test` runs on the host VM against
stock SQLite, so an in-process test would prove nothing about the shipped
configuration. The `hooks.user_defines: sqlite3: source: sqlcipher` selection is
in `pubspec.yaml` and the open path is written; **confirming the file header is
not `SQLite format 3` is a Phase 5 item.** Carried alongside P5-1.

### Release APK size — 97 MB against a 40 MB target

Caused by the bundled ML Kit accurate pose model plus a fat APK carrying every
ABI. Not addressed yet by design: P4-3 owns release hardening (R8, ABI splits or
an app bundle). Recorded here so it is not discovered late.

---

# Tracking rebuild (branch `tracking-v2`)

Brief: `docs/TRACKING_REBUILD_BRIEF.md`. Resume point: read this, then
`git log --oneline main..tracking-v2`. The old engine is preserved on `main`
and at the tag `tracking-v1-backup` — `git checkout tracking-v1-backup` gets
it back untouched.

## Done

- Replay harness: `dart run tool/replay.dart` (`-v` for per-clip lines).
  Replays `test/corpus/**.json` plus an in-memory synthetic set
  (`tool/corpus/synthetic.dart`, `tool/corpus/scenarios.dart`).
- Real corpus: 39 clips of RepCount-A footage turned into landmark JSON with
  MediaPipe Pose on this PC. Lives in `test/corpus/real/`, **gitignored** —
  regenerate with `python -P tool/corpus/extract_real.py`. No video or frame
  ever entered the repo.
- Dart engine v2 in `lib/domain/rep/`: `landmark_smoother.dart` (One Euro),
  `rep_cycle.dart` (peak/valley with hysteresis), `tracking_gate.dart`
  (judge the visible side only), 400ms dropout grace, 300ms form-fault hold,
  squat hip-drop signal, confidence-weighted left/right, jacks rest arms-down,
  pushup signals corroborate, baselines follow slowly and rebaseline on stall,
  rest anchored at the calibration pose. All constants in
  `exercise_profile.dart`.
- Kotlin port in lockstep (`android/.../mission/`: `LandmarkSmoother.kt`,
  `RepCycle.kt`, `TrackingGate.kt`, `SignalProvider.kt`, `SignalFusion.kt`,
  `FormValidator.kt`, `Calibration.kt`, `JointAngle.kt`, `SideLock.kt`).
  `PoseAnalyzer.kt` now timestamps frames at capture, not at result arrival.
- `test/fixtures/rep_parity.json` regenerated from the Dart reference (40
  cases, including dense noisy sequences that catch any smoothing drift).
  `RepParityTest.kt` green.
- Dart tests that asserted the old rules were rewritten to feed continuous
  frames and to assert the new behaviour: `rep_table_test`,
  `rep_state_machine_test`, `diagnostics_test`, `form_validator_test`,
  `calibration_test`. No test or lint was weakened.
- `bash tool/verify.sh` green (912 Dart tests + Kotlin). Debug APK builds.

## Results on the phone the app ships on

Twelve sets recorded on a CPH2613 and replayed through the engine. True
counts come from the person who did them, not from the engine.

| Exercise | Placement | Sets | Reps | Counted | False |
|---|---|---|---|---|---|
| Squat | phone upright on the floor | 3 | 70 | **97.1%** | 0 |
| Jumping jack | phone upright on the floor | 1 | 20 | **95.0%** | 0 |
| Pushup | phone flat, **hands on the floor** | 4 | 70 | **94.3%** | 0 |
| Pushup | phone flat, **hands raised** | 2 | 30 | 43.3% | 0 |
| Pushup | phone upright, side-on | 3 | 49 | **0%** | 0 |

The last two rows are the same finding: the engine counts the elbow, so it
needs to *see* the elbow. Hands on the floor beside the phone works. Hands up
on a chair puts the arms above the phone's view. Side-on placement at floor
level never finds a body at all.

Public RepCount footage, for comparison — gym video through desktop MediaPipe,
a different camera and a different model:

| Exercise | Before | After |
|---|---|---|
| Squat | 8.9% | **87.9%** |
| Jumping jack | 6.1% | **60.3%** |
| Pushup (side-on) | 0.0% | **64.9%** |

## Known weak spots

- **3 false reps across 5 real negative clips (squat).** One clip of someone
  doing front raises reads as 3 squats. Diagnosed: the standing hip-to-ankle
  baseline only ever follows *upward*, so one noisy tall frame ratchets it and
  the hip-drop signal then reads depth that is not there. Two fixes were tried
  and both cost far more real detection than they saved (see `DECISIONS.md`).
  The right fix is a rolling percentile for the standing estimate.
- **5 false reps on the synthetic knee-pushup plank negatives.** Noise-driven,
  and the synthetic plank is probably noisier than a real one.
- **Jumping jacks at 60%** are limited by pose detection, not counting: the
  misses are clips where MediaPipe reports no person for hundreds of frames.
- Real pushup latency ~1.0s, squat ~1.6s. Much of this is the first rep of a
  clip, counted while the engine is still calibrating; the brief's budget is
  200ms from movement to count and that is **not yet met on real clips**.

## Not verified on a device

Everything above is replay on recorded landmarks. Nothing in this branch has
run on a phone. Specifically unverified: fps and the 15fps budget, battery,
ML Kit's `inFrameLikelihood` behaving like MediaPipe's `visibility` (the corpus
was built with MediaPipe on a desktop — jitter and dropout *will* differ), and
the capture-timestamp change in `PoseAnalyzer.kt`.

## Parked: do we need our own model?

Answered in `docs/07_MODEL_OPTIONS.md`. Short version: the pose model is
Google's ML Kit and was never replaced; the rep counter is entirely ours and
is what the rebuild rewrote. Training a rep classifier is **not** the next
move — the placements that still fail do so because the pose model returns no
body, so a classifier would learn from empty frames. If incline or side-on
placements must work, the change that addresses it is swapping ML Kit for
MediaPipe Pose Landmarker, which is integration rather than training. The doc
also records what a classifier would need if it is ever revisited, which the
rebuild brief asked for and this log previously omitted.

## Next three things, with more time

1. Record a real corpus on the target phone at the real camera placement, via
   the existing corpus recorder, and re-tune against it. Every number above is
   from gym footage, not a 5am bedroom.
2. Find a working placement for incline pushups, or establish there isn't one
   on this pose model — see `docs/07_MODEL_OPTIONS.md`.
3. Cut count latency: start the cycle from the calibration pose properly on
   the first rep, and check what the 10Hz event throttle adds.
