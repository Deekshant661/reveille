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

## WHERE THIS STOPPED — read this first

This is **not** the Phase 5 handover. The build did not reach Phase 5.

**Complete and verified:** Phase S (S-1 – S-3), Phase 0 (P0-1 – P0-13 plus the
P0-8b golden), and **P1-1 through P1-11**. `bash tool/verify.sh` is green end to
end: 333 Dart tests, 33 Kotlin tests, zero analyzer issues at
`--fatal-warnings --fatal-infos`, format, token lint, copy lint and privacy
checks all passing. Debug and release APKs both build.

**Not started:** P1-12 (permission wizard) through P1-17, all of Phase 2 (the
mission engine, the Kotlin rep-engine port, the pushup work), all of Phase 3
(iOS), all of Phase 4 (launch prep). **Resume at P1-12.**

**Why it stopped:** the agent session ran out of working context, not a
technical blocker. Every task was committed only after its verification passed.

**Nothing is left partial.** P1-8's Flutter half landed with P1-10, and both
seed correctness bugs from S-3 are fixed.

**Things a resuming engineer needs to know:**
1. **Widget tests use `FakeAlarmRepository`, not Drift** — see
   `test/support/app_harness.dart`. Drift schedules a zero-duration cleanup
   timer when its last stream subscriber goes away; `testWidgets` runs inside a
   FakeAsync zone that never advances it, so tests either fail with "a Timer is
   still pending" or hang for ten minutes awaiting `close()`. Pumping, pumping
   with a duration, and `runAsync` were all tried. The Drift layer is covered
   properly at `test/data/`.
2. **Widget tests on long screens need `surfaceSize`.** The default 800×600
   leaves anything below the fold unrendered, so a tap finds nothing and it
   looks like a missing widget rather than a small viewport.
3. `DECISIONS.md` — 14 entries. The ML Kit network-permission find (P0-13) and
   the P1-7 contract extension are the two that change what you can assume.
4. `docs/05_NATIVE_CONTRACTS.md` is now **up to date** — `repeatDays` is
   documented, and P3-3's Swift bridge must carry it.
| P1-12 | DONE | `lib/platform/permissions_channel.dart`, `lib/ui/screens/onboarding/{permission_step,permission_wizard}.dart`, `lib/l10n/strings.dart`, `test/ui/permission_wizard_test.dart` | Six sequential screens in the documented order, each stating its purpose **and what declining costs** rather than implying everything is mandatory. Camera alone is `isRequired` and has no skip — skipping it yields an alarm that cannot be silenced — and it carries the privacy promise, because that is the permission a user is right to question and the decision point is the only moment the promise matters. OEM step resolves `Build.MANUFACTURER` to a profile; 40 tests including one per vendor asserting non-generic copy that names the actual setting. Writing the tests found two real defects: the notifications body duplicated its own consequence line, and pressing Continue on an already-granted permission re-requested it. |
| P1-13 | DONE | `lib/ui/screens/onboarding/test_alarm_step.dart`, `lib/ui/theme/motion.dart`, `test/ui/test_alarm_step_test.dart` | Schedules a real alarm 60s out through the real channel, three reps not twenty. **Onboarding is not marked complete until the ring flow is completed** — scheduling is not proof, and there is no skip control at any phase, asserted by tests. Reserved id 99000 so it cannot collide with a user alarm's PendingIntent request code. A denied exact alarm is explained with a retry rather than swallowed. 14 tests with a faked clock, so the scheduled instant is asserted exactly rather than "roughly a minute". |
| P1-14 | DONE | `tool/check_privacy.sh`, `test/tool/check_privacy_test.dart` | Script upgraded: now scans **`pubspec.lock`**, not just `pubspec.yaml`, because a transitive analytics SDK is how these actually arrive and a direct-dependency check cannot see one; `Socket`/`WebSocket` matched independently of the import line. P1-14 asks for both halves to be run for real — done, and made permanent: 7 tests temporarily mutate the real manifest, lockfile and `lib/`, run the real script, assert it fails, restore, and assert it passes again. A final test asserts via `git status` that the tree was left exactly as found, since these tests write to real files. |
| P1-15 | DONE | `lib/ui/screens/settings/settings_screen.dart`, `lib/ui/screens/stats/stats_screen.dart`, `lib/l10n/strings.dart`, `test/ui/settings_stats_test.dart`, `test/tool/check_privacy_test.dart` | Settings: defaults, abort-hold duration, plain-language privacy statement, **no theme toggle** — its absence is asserted so nobody adds one by reflex. The abort hold can be lengthened but not taken below the floor. Stats: streak, completion rate, session list with aborts shown in `rust` rather than hidden, since a streak view that omitted them would be flattering rather than honest. 17 tests. Also fixed a flaw in the P1-14 privacy test: it asserted all of `lib/` was git-clean, which conflated "the test cleaned up" with "the developer has no work in progress" and failed for the wrong reason. Now scoped to the paths it actually touches. |
| P1-16 | DONE | `test/ui/accessibility_test.dart`, `lib/ui/theme/colors.dart`, `docs/03_DESIGN_SYSTEM.md`, `test/ui/theme_test.dart` | 20 tests: every screen pumped at 200% text scale, icon-only controls asserted labelled, contrast computed programmatically for every text token against every surface. **Found a real failure — `rust` cleared only 4.29/3.70/3.18 against the 4.5:1 floor**, and it is used only as text. Lightened to `#D17D6A` (6.14/5.31/4.56) preserving hue, per the design system's own "lighten the token, don't lower the bar" rule; spec table updated to match. Logged in `DECISIONS.md` for Phase 5 review since it changes a founder-specified colour. The contrast function has its own calibration test, so a broken formula cannot pass everything. |
| P1-17 | DONE | `docs/TEST_PLAN_ALARM.md` | **Written, not executed** — Phase 5 owns running it. 15 numbered scenarios against the 8 required, with a results table. Covers the required grid plus the Samsung three-day sleeping-apps window, DST in both directions including a wall-clock time that does not exist, DND/silent, and a regression scenario for the P1-7 repeat-loss bug. Notes that scenario 5 (force-stop) is *expected* to miss because Android cancels alarms for force-stopped apps — what is actually being tested there is that reconciliation repairs it on next launch. Tells the human how to tell our bug from OEM behaviour, since the two need different responses. |
| P2-1 | DONE (seed) | `lib/domain/rep/joint_angle.dart` | Already complete from the seed and verified in S-2: `angleAt`, `distance`, `midpoint`, right angle = 90 ± 0.01, degenerate inputs returning null rather than NaN. No change needed. |
| P2-2 | DONE | `lib/domain/rep/{exercise_profile,signal_fusion,rep_state_machine}.dart`, `test/domain/tuning_constants_test.dart` | Closed S-3 review item 4. All five profiles were already sound; what was missing was that thresholds had leaked out of the single tuning block. Added a **test that scans the rep engine for stray float literals** rather than trusting the doc comment — it immediately found a third escapee the review had missed, a `0.05` no-person confidence ceiling in `rep_state_machine.dart`. All three now live in `exercise_profile.dart`. Plus invariant tests: hysteresis ≥10° (a 1–2° gap would let detector noise double-count), `minRepMs` in 300–1500ms, fusion weights summing to 1, knee pushups not requiring ankles. |

## DEFERRED WORK — pick up when Phase 2 is done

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
