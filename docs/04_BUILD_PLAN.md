# Build Plan

Execute in order. Each task: implement, run the verification, log to
`PROGRESS.md`, commit, next.

**There are no human gates before Phase 5.** Build everything — Android, iOS,
all three exercises — then test and tune in one concentrated pass at the end.
Do not stop to ask the human to test anything before Phase 5.

Automated verification still runs on every task. It is not the same thing as
device testing: it is how you check your own work without stopping, and it is
what makes the Phase 5 tuning loop cheap. Never skip it, never weaken a check to
make something pass.

Tasks marked `[SPIKE]` are throwaway proofs. If a spike fails, log it loudly in
`PROGRESS.md` under `## BLOCKED` and continue — but understand that a failed
spike may invalidate later work, so flag it clearly.

---

## Phase S — Integrate the seeded code (do this first)

This repo already contains hand-written code that was **never compiled**. Your
first job is to make it build. Do not discard it and start over — the Kotlin
alarm chain and the Dart rep engine encode decisions that are expensive to
rediscover. Fix what's broken, keep the design.

### S-1 · Make the seed compile
Run `flutter create . --org dev.reveille --platforms=android,ios` over this
directory to generate the platform scaffolding, taking care not to overwrite
`pubspec.yaml`, `analysis_options.yaml`, `lib/`, or `test/`.

Move `seed/android/kotlin/dev/reveille/**` into
`android/app/src/main/kotlin/dev/reveille/`, and merge
`seed/android/manifest/AndroidManifest.xml` into the generated manifest.

Then run `flutter analyze` and `cd android && ./gradlew assembleDebug` and fix
every error. Expect: missing imports, Gradle dependency gaps (androidx core,
CameraX, ML Kit), and a missing `MissionService` class that the manifest
references — stub it for now, P2-7 implements it.
**Verify:** `flutter analyze` is clean and the Android debug build compiles.

### S-2 · Get the seeded tests passing
Run `flutter test`. The rep state machine tests in `test/domain/` were written
alongside the implementation but never executed. Fix whichever side is wrong —
and think about which one that is. If a test encodes the intended behaviour from
`docs/02_ARCHITECTURE.md`, fix the implementation. If the test is wrong, fix the
test and note it in `DECISIONS.md`.
**Verify:** `flutter test` green.

### S-3 · Review and log the seed
Read the seeded Kotlin and Dart. Anywhere you disagree with a decision, log it
in `DECISIONS.md` with your reasoning rather than silently changing it. Then
mark in `PROGRESS.md` which build-plan tasks the seed already satisfies —
S-1 through S-3 should cover parts of P0-1 through P0-4, P0-8, P1-6, P1-7,
P1-8, P2-1, P2-2, P2-3, P2-15, P2-16.
**Verify:** `PROGRESS.md` has a seed-coverage table.

---

## Phase 0 — Foundation

### P0-1 · Project scaffold
Create the Flutter project, package `dev.reveille`, app name `Reveille`. Delete
the counter demo entirely. Set min SDK 26 on Android, deployment target 26.0 on
iOS. Directory tree exactly as `docs/02_ARCHITECTURE.md` specifies, with a
`.gitkeep` in each empty folder.
**Verify:** `flutter analyze` clean, `flutter run -d <any>` shows a blank themed
screen with no counter.

### P0-2 · Git hygiene
`.gitignore` covering `.dart_tool`, `build/`, `*.jks`, `*.keystore`, `key.properties`,
`.env`, `ios/Pods`, `*.g.dart` is **not** ignored (we commit generated Drift code).
**Verify:** `git status` clean after a build.

### P0-3 · Strict analysis
`analysis_options.yaml` with `flutter_lints` plus: `prefer_const_constructors`,
`always_declare_return_types`, `avoid_print`, `require_trailing_commas`,
`prefer_final_locals`, `unawaited_futures`, and `strict-casts`/`strict-raw-types`
in the analyzer language section. Errors on all of them, not warnings.
**Verify:** `flutter analyze` exits 0 with zero issues.

### P0-4 · Dependencies
Add: `flutter_riverpod`, `go_router`, `drift`, `sqlite3_flutter_libs`,
`sqlcipher_flutter_libs`, `path_provider`, `flutter_secure_storage`,
`google_fonts`, `permission_handler`, `device_info_plus`, `timezone`,
`freezed_annotation`, `json_annotation`. Dev: `build_runner`, `drift_dev`,
`freezed`, `json_serializable`, `flutter_test`, `mocktail`.
For each dependency, confirm the licence is permissive and record it in
`docs/LICENCES.md`. **Reject anything AGPL.**
**Verify:** `flutter pub get` succeeds, `docs/LICENCES.md` exists with a row per
dependency.

### P0-5 · Copy the specs into the repo record
Nothing to build. Confirm `docs/` contains all five spec files and `CLAUDE.md` is
at root. Create `PROGRESS.md` with a header table and `DECISIONS.md` with a header.
**Verify:** files exist.

### P0-6 · Logging
`lib/core/log.dart` — an `AppLog` wrapper over `dart:developer`, with levels, that
compiles to no-op in release. No `print` anywhere in the codebase, ever.
**Verify:** `grep -rn "print(" lib/` returns nothing.

### P0-7 · Result type
`lib/core/result.dart` — a sealed `Result<T, E>` with `Ok`/`Err`. Platform channel
calls and DB operations return this rather than throwing.
**Verify:** unit tests for map/flatMap/unwrapOr pass.

### P0-8 · Design tokens
Implement `lib/ui/theme/` exactly per `docs/03_DESIGN_SYSTEM.md`: `colors.dart`,
`typography.dart`, `spacing.dart`, `motion.dart`, `theme.dart`. Dark only — no
light theme. Expose via a `ThemeExtension` so widgets read tokens from context.
**Verify:** a widget test asserting `ReveilleColors.of(context).sodium` resolves,
and a test asserting every named token in the spec table exists.

### P0-9 · Token lint
A `dart run tool/check_tokens.dart` script that fails if any file under `lib/ui/`
contains a raw `Color(0x`, `Colors.`, a bare `TextStyle(`, or a numeric literal
passed to `EdgeInsets`/`SizedBox` that isn't a spacing token. Wire it into a
`tool/verify.sh` that runs format + analyze + this + tests.
**Verify:** `bash tool/verify.sh` passes and the script genuinely catches a
deliberately-inserted `Colors.red` (test it, then remove).

### P0-10 · Component library
Build and screenshot-test the shared widgets against the design system:
`SodiumButton` (primary), `GhostButton`, `AlarmCard`, `Hairline`, `UtilityLabel`,
`ClockText`, `HoldToConfirm` (the 10-second abort control), `ScrimOverlay`.
Every one: 48dp minimum targets, visible focus ring, `disableAnimations` respected.
**Verify:** widget tests for each; `HoldToConfirm` test asserts it fires only after
the full duration and cancels on early release.

### P0-11 · Strings
`lib/l10n/strings.dart` — every user-facing string as a static const, organised by
screen. Include the full `hint` key → copy map from `docs/05_NATIVE_CONTRACTS.md`.
Voice per `docs/01_PRODUCT_SPEC.md`: plain, direct, awake.
**Verify:** `grep` for string literals in `lib/ui/screens/` finds none outside
`strings.dart` imports.

### P0-12 `[SPIKE]` · Alarm proof of life
Minimal Kotlin: schedule `setAlarmClock()` 60s out, fire a full-screen-intent
notification, launch a bare `RingActivity` with `showWhenLocked` + `turnScreenOn`
playing a tone on `STREAM_ALARM`. No Flutter integration yet, no UI polish.
This exists to prove the riskiest part of the project works before we build on it.
**Verify:** compiles and, on an emulator with the screen off, the activity appears
and the tone plays. Note in `PROGRESS.md` that emulator success is not device
success and real verification happens at `P1-GATE`.

### P0-13 `[SPIKE]` · Pose proof of life
Minimal Kotlin: CameraX + ML Kit accurate pose detector, log the hip–knee–ankle
angle and measured FPS to logcat. No rep counting, no Flutter.
**Verify:** compiles, and logcat shows a plausible angle stream at ≥15 FPS.

---

## Phase 1 — Android app

### P1-1 · Domain models
`domain/models/` — `Alarm`, `Repeat` (weekday set), `MissionConfig`,
`ExerciseType`, `MissionSession`. Freezed, immutable, `copyWith`, JSON.
**Verify:** unit tests for serialisation round-trips and equality.

### P1-2 · Next-occurrence logic
`domain/scheduling/next_occurrence.dart` — pure function from `(Alarm, DateTime now,
Location tz)` to the next fire instant. Must handle: one-off in the past,
repeating with today already passed, DST transitions in both directions, an alarm
set for a time that doesn't exist on a spring-forward day.
**Verify:** table-driven tests, minimum 20 cases including the DST edges. This
function is where alarm bugs hide; over-test it.

### P1-3 · Database
Drift schema for `alarms`, `mission_sessions`, `settings`, encrypted via
SQLCipher with a key generated once and held in `flutter_secure_storage`.
Migration strategy defined from v1.
**Verify:** integration test opens the DB, writes and reads an alarm, and a
second test confirms the raw file is not readable as plaintext SQLite.

### P1-4 · Repositories
`AlarmRepository` and `SettingsRepository` implementing the `domain/ports`
interfaces. Riverpod providers. Stream-based so the UI reacts to DB changes.
**Verify:** tests with an in-memory DB covering CRUD and the enable/disable path.

### P1-5 · Alarm channel — Dart side
`platform/alarm_channel.dart` implementing every method in
`docs/05_NATIVE_CONTRACTS.md`, returning `Result`. Typed failure enum from the
`reason` strings.
**Verify:** tests using a mocked `MethodChannel` for success and each failure
reason.

### P1-6 · Alarm scheduler — Kotlin
`android/.../alarm/AlarmScheduler.kt`. `setAlarmClock`, immutable PendingIntents
keyed by alarm id, cancel, and `scheduledIds` enumeration. Handle
`SCHEDULE_EXACT_ALARM` denial by returning `exact_alarm_denied` rather than
throwing.
**Verify:** `./gradlew assembleDebug` compiles; add a Kotlin unit test for the
next-fire calculation glue.

### P1-7 · Receivers
`AlarmReceiver` (fires the alarm), `BootReceiver` (re-registers everything on
`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `TIMEZONE_CHANGED`, `TIME_SET`,
`LOCALE_CHANGED`). Registration reads from the encrypted DB via a lightweight
native-accessible mirror — decide the mechanism and log it in `DECISIONS.md`.
**Verify:** compiles; manifest declares all intent filters.

### P1-8 · Ring activity and audio
Full `RingActivity` per the design system wireframe, rendered by Flutter via a
dedicated route, launched with `showWhenLocked`/`turnScreenOn`. Audio on
`STREAM_ALARM` with a 20-second volume ramp, vibration pattern, wake lock held
and released reliably in `onDestroy`.
**Verify:** compiles; a test confirms the wake lock is released on every exit path.

### P1-9 · Alarm reconciliation
On every app foreground, compare `scheduledIds()` against enabled alarms in the DB
and re-register any missing. Log discrepancies — this is our telemetry for OEM
killers, and it's local-only.
**Verify:** test with a mocked channel reporting a missing id asserts a
re-register call.

### P1-10 · Alarm list screen
Per the wireframe. Next-alarm hero stating a duration (`in 7h 12m`), hairline
divider, alarm rows with time / repeat / mission summary / toggle, sodium pill
add button. Empty state copy from the spec.
**Verify:** widget tests for empty state, single alarm, next-alarm duration
formatting, and toggle behaviour.

### P1-11 · Alarm edit screen
Time picker, weekday repeat selector, label, exercise type, rep target (a stepper,
not a text field — nobody types at 5am), sound, volume, vibration. Delete with
confirmation.
**Verify:** widget tests for create, edit, delete; a test that saving triggers a
schedule call.

### P1-12 · Permission wizard
Six sequential screens per the onboarding wireframe: camera, notifications, exact
alarm, full-screen intent, battery exemption, OEM autostart. Each states purpose
and the privacy guarantee. OEM screen resolves `Build.MANUFACTURER` to a profile
and shows bespoke instructions plus a deep link for xiaomi, samsung, huawei, oppo,
vivo, oneplus, realme; generic otherwise.
Copy for each OEM must name the actual setting the user is looking for — "Autostart"
on Xiaomi, "Sleeping apps" on Samsung, and so on.
**Verify:** widget test per screen; a test that each OEM profile resolves to
non-generic copy.

### P1-13 · Test alarm
Final onboarding step schedules a real alarm 60 seconds out and requires the user
to complete the ring flow (with a 3-rep mission) before onboarding is marked done.
**Verify:** widget test drives the flow with a faked clock.

### P1-14 · Privacy assertions in CI
A script `tool/check_privacy.sh` that fails if: the merged Android manifest
contains `INTERNET`; any dependency in `pubspec.lock` is on a denylist of
analytics/crash SDKs; any file under `lib/` contains `http://`, `https://`,
`HttpClient`, or `Socket`. Add it to `tool/verify.sh`.
**Verify:** the script fails when `INTERNET` is temporarily added, then passes
once removed. Actually run both halves.

### P1-15 · Settings and stats screens
Settings: default rep target, default exercise, sound, vibration, abort-hold
duration, and a plain-language privacy statement. No theme toggle — dark only.
Stats: current streak, completion rate, sessions list, and the tally rendered as
the streak visualisation.
**Verify:** widget tests; stats test uses seeded session data.

### P1-16 · Accessibility pass
Semantic labels on every icon control, 200% text scale without clipping on every
screen, contrast verified programmatically against the spec's 4.5:1 floor,
`disableAnimations` honoured, focus order sensible.
**Verify:** a test that pumps every screen at `textScaleFactor: 2.0` and asserts no
overflow; a test computing contrast ratios for every token pair used on text.

### P1-17 · Alarm test plan (write only, do not execute)
Write `docs/TEST_PLAN_ALARM.md` — the numbered script the human will run in
Phase 5. Cover: release build install, permissions granted, alarm 5 minutes out,
app force-stopped from system settings, phone locked. Then the same after reboot,
after 3 days idle (Samsung's sleeping-apps window), with battery saver on, and
with the app swiped from recents. Include an empty results table.
Do not ask the human to run it now. Continue to Phase 2.
**Verify:** file exists with a results table and at least 8 numbered scenarios.

---

## Phase 2 — Mission engine

### P2-1 · Joint angle math
`domain/rep/joint_angle.dart` — angle at joint B from three landmarks A,B,C, in
degrees, plus a normalised-coordinate distance helper. Handle degenerate cases
(coincident points) without NaN.
**Verify:** unit tests including known geometry (a right angle returns 90 ± 0.01)
and degenerate inputs.

### P2-2 · Exercise profiles
`domain/rep/exercise_profile.dart` — per-exercise config: primary joint triple,
`downThreshold`, `upThreshold`, secondary form joint and tolerance, `minRepMs`,
`maxRepMs`, confidence floor, required landmark set, and the placement spec used
by calibration.

Five profiles: `squat`, `jumpingJack`, `pushup`, `kneePushup`, `inclinePushup`.
Pushup profiles additionally carry: `sideLockRequired: true`, the fusion signal
weights, and the body-line tolerance band. See `docs/06_PUSHUP_STRATEGY.md` for
the joint sets and why they differ.

All threshold values are stated guesses to be tuned in Phase 5. Declare them as
named constants in one block with a comment saying exactly that, so tuning is a
single-file edit.
**Verify:** tests asserting every profile is internally consistent — hysteresis
gap positive, min < max duration, angles within 0–180, required landmarks
non-empty, fusion weights summing to 1.

### P2-3 · Rep state machine
`domain/rep/rep_state_machine.dart` implementing the state machine in
`docs/02_ARCHITECTURE.md`. Consumes `PoseFrame`s with timestamps, emits
`RepEvent`s. All five gates enforced. Emits a specific `hint` key on each gate
failure.
**Verify:** table-driven tests over synthetic landmark sequences covering: a clean
rep, a too-shallow rep, a too-fast rep, a rep with a landmark dropping below
confidence mid-way, jitter at the threshold boundary that must not double count,
a 30-second stall, and a full 20-rep set. Minimum 25 cases.

### P2-4 · Form validator
`domain/rep/form_validator.dart` — secondary joint checks, separated so it's
testable and tunable independently.
**Verify:** unit tests per exercise for pass and each failure mode.

### P2-5 · Parity fixture
Generate `test/fixtures/rep_parity.json`: synthetic landmark frame sequences with
expected rep counts and hint sequences. The Dart tests consume it. Kotlin and
Swift ports will consume the same file.
**Verify:** Dart tests read the fixture and pass; the file is committed.

### P2-6 · Mission channel — Dart side
`platform/mission_channel.dart` and `platform/mission_preview_view.dart`.
Method calls plus the `EventChannel` stream parsed into typed `RepEvent`s.
Robust against malformed events — drop and log, never crash mid-mission.
**Verify:** tests with a mocked event channel including a malformed payload.

### P2-7 · Kotlin mission engine
`MissionService` (foreground, type `camera`, started only from the visible
`RingActivity`), `PoseAnalyzer` (CameraX + ML Kit accurate detector, dedicated
executor, 480×640, `KEEP_ONLY_LATEST`), the Kotlin port of the rep state machine,
and the `PreviewView` `PlatformViewFactory`. Throttle events to 10Hz except rep
completions.
**Verify:** compiles; Kotlin unit test runs `rep_parity.json` and matches the Dart
expectations exactly. Any divergence is a port bug — fix it, don't adjust the
fixture.

### P2-8 · The tally painter
`ui/widgets/tally.dart` — the signature element. `CustomPainter` drawing five-bar
gates with seeded per-session jitter, stroke-on animation over `tallyStroke`,
earned marks in `chalk`, remaining pre-drawn in `sodiumDim` at 20%, the final
diagonal sweep plus a single `moss` flash on completion. Respects
`disableAnimations`.
**Verify:** widget tests for 0, 1, 4, 5, 6, 20 reps; a golden test for the
completed state; a test that the seed produces identical output across rebuilds.

### P2-9 · Mission screen
Per the wireframe: full-bleed native preview, `counterHero` remaining count,
`TO GO` label, tally in the lower third, form hint in sodium, hold-to-abort.
Skeleton overlay drawing landmarks in sodium at 60%, greying limbs whose landmarks
fall below the confidence floor so the user can see they're out of frame.
**Verify:** widget tests with a faked event stream: count updates, hint display,
abort flow, completion transition.

### P2-10 · Calibration flow
Before counting: detect whether the full body is in frame, prompt with specific
guidance (`Step back`, `Prop your phone higher`, `Turn on a light`), and only
enter `READY` when a stable full-body detection holds for 1.5 seconds. Show a
framing guide silhouette.
**Verify:** widget tests for each guidance state and the transition to ready.

### P2-11 · Mission completion
Silence the alarm, release resources, persist the session, show a brief summary
(reps, duration, streak), auto-dismiss after 4 seconds or on tap. Verify the
camera is fully released and the foreground service stopped.
**Verify:** test asserting `dismiss` is called on the alarm channel and the
service stop path runs on every exit including abort.

### P2-12 · Abort path
10-second `HoldToConfirm`, logged as an aborted session, breaks the streak, alarm
silenced. Deliberately unpleasant but never hidden or disabled.
**Verify:** tests for the hold duration, early release cancelling, and the session
being recorded as aborted.

### P2-13 · Tuning HUD
A debug-only overlay (compiled out of release) showing live FPS, current angle,
state, per-gate pass/fail, and confidence per required landmark. For pushups also
show: which side is locked and its confidence margin, all three fusion signals
with their current weights, and the normalised shoulder displacement trace. This
is the primary instrument for Phase 5 tuning, so make it legible at a glance from
a metre away — the human will be reading it mid-pushup.
**Verify:** present in debug, absent in release — assert via a build-mode test.

### P2-14 · Battery and performance
Measure and record: FPS on the lowest-spec device available, battery delta over a
60-second mission, ring-screen cold start time. Write results to
`docs/PERF_BASELINE.md`. If FPS is below 15, reduce analysis resolution before
touching model accuracy, and log the tradeoff.
**Verify:** `docs/PERF_BASELINE.md` exists with real measured numbers, not
estimates.

### P2-15 · Side lock
`domain/rep/side_lock.dart` — during calibration, accumulate mean landmark
confidence for the left and right limb chains separately, pick the higher, lock it
for the session. Exposed in the debug HUD. Re-evaluated only on explicit
recalibrate, never mid-set.
**Verify:** tests where left landmarks are synthetically degraded assert the right
side is chosen, and that the lock does not change once counting starts.

### P2-16 · Signal fusion
`domain/rep/signal_fusion.dart` implementing the three-signal scheme in
`docs/06_PUSHUP_STRATEGY.md`: elbow flexion, normalised shoulder displacement
(scale-invariant via the calibrated shoulder-to-hip distance), and body-line angle
as the form signal. Confidence-weighted rather than fixed weights. Emits
`signals_disagree` when A and B conflict.
**Verify:** table-driven tests for: both signals agreeing on a clean rep, elbow
occluded but displacement clean (counts, flagged low-confidence), displacement
flat but elbow showing a rep (does not count, emits disagree), and both degraded
(does not count).

### P2-17 · Pushup state machine integration
Wire side lock and signal fusion into `RepStateMachine` behind the profile flags,
so squats and jumping jacks keep the simple single-signal path and pushups take
the fused path. No branching inside the state machine's transition logic — inject
a signal provider per profile.
**Verify:** the full parity fixture passes for all five exercises; squat and
jumping jack behaviour is byte-identical to before this task.

### P2-18 · Pushup calibration and framing guide
Extend P2-10 for prone bodies. Validate: all of wrists, shoulders, hips and
ankles in frame (ankles exempt for `kneePushup`), shoulder–hip vector within the
prone angular band, stable 1.5s hold. Draw a prone silhouette framing guide with
the diagonal-45°, ~90cm, 30–40cm-height placement communicated visually plus the
concrete prop suggestions from the strategy doc.
Guidance strings: `Prop your phone higher`, `Move the phone to your side`,
`Step back — feet aren't in frame`, `Turn on a light`, `Get into position`.
**Verify:** widget tests for each guidance state; a test that `kneePushup` does
not require ankle landmarks.

### P2-19 · Landmark corpus recorder
A debug-only screen that records **landmark sequences only** (never frames, never
video) to a local JSON file, with a manual ground-truth rep counter the human taps
during the set. This is the Phase 5 tuning instrument and the seed of a training
corpus if Layer 5 is ever needed.
Must be absent from release builds. Must write landmarks only — assert this in the
test.
**Verify:** compiled out of release; a test confirms the writer rejects any payload
containing image data.

### P2-20 · Per-user calibration
Per `docs/06_PUSHUP_STRATEGY.md` Layer 5 option 3, which is the highest-value
accuracy work in the project: an optional setup flow where the user performs three
reps of an exercise, and the app derives their personal `downThreshold` and
`upThreshold` from their actual range of motion, stored locally per exercise.
Falls back to the global constants if skipped.
**Verify:** tests that derived thresholds fall within sane bounds, that a
degenerate input (no movement) is rejected rather than stored, and that the
fallback path works.

---

## Phase 3 — iOS

### P3-1 · AlarmKit approach decision
Evaluate `flutter_alarmkit`'s current health (last publish, open issues,
null-safety, iOS 26.1 API compatibility). Choose plugin vs a hand-written Swift
bridge. Log the decision and reasoning in `DECISIONS.md`.
**Verify:** decision recorded with evidence.

### P3-2 · iOS project config
Deployment target 26.0. `Info.plist` camera string exactly as specified in
`docs/05_NATIVE_CONTRACTS.md`. Background modes: only what is genuinely needed —
do **not** add `audio` as an alarm workaround; AlarmKit makes it unnecessary and
it invites review rejection.
**Verify:** `flutter build ios --no-codesign` succeeds.

### P3-3 · AlarmKit bridge
Implement the alarm channel contract in Swift. Authorisation request, schedule,
cancel individually (no cancel-all exists — keep an accurate local id record),
enumerate. Alarm action opens the app directly to the mission route.
**Verify:** compiles; unit tests for the id bookkeeping.

### P3-4 · iOS version gate
Below iOS 26, show a clear, honest screen explaining the app needs iOS 26 because
that's the first version that lets a third-party app ring like a real alarm. Do
not ship a degraded notification alarm — it is precisely the failure mode the
product exists to fix.
**Verify:** widget test for the gate screen.

### P3-5 · Swift mission engine
AVFoundation capture → MediaPipe Pose Landmarker live stream → Swift port of the
rep state machine → event channel. `PlatformView` wrapping
`AVCaptureVideoPreviewLayer`.
**Verify:** compiles; Swift test runs `rep_parity.json` and matches Dart exactly.

### P3-6 · iOS parity sweep
Run every widget test on an iOS simulator. Fix layout divergences. Verify safe
areas on notched and Dynamic Island devices, and that the mission screen's
bottom-third tally clears the home indicator.
**Verify:** full test suite green on an iOS simulator.

### P3-7 · iOS test plan (write only, do not execute)
Write `docs/TEST_PLAN_IOS.md` for Phase 5: alarm fires with the app killed, in
silent mode, with Focus/Do Not Disturb active, after reboot, and the alarm action
opens straight to the mission screen. Include an empty results table.
Do not ask the human for a device now. Continue to Phase 4.
**Verify:** file exists with a results table.

---

## Phase 4 — Launch preparation

### P4-1 · Store compliance artefacts
`docs/STORE_LISTING.md` containing: Play Data Safety answers (all "no data
collected", with the reasoning for each question), Apple Privacy Nutrition Label
answers, the Play Console full-screen-intent declaration text justifying Reveille
as an alarm app, and camera permission justifications for both stores.
**Verify:** every required field has an answer, not a placeholder.

### P4-2 · Privacy policy
`docs/PRIVACY_POLICY.md`. Short, plain, truthful: no collection, no transmission,
no third parties, all data local and deleted on uninstall. Also render it in-app
under Settings so it doesn't need hosting.
**Verify:** reachable from Settings in a widget test.

### P4-3 · Release hardening
R8/ProGuard enabled with rules that don't break ML Kit or Drift reflection.
Verify no debug logging in release. Confirm the tuning HUD is absent. Signing
config reading from `key.properties`, which is gitignored.
**Verify:** `flutter build apk --release` succeeds; `docs/PERF_BASELINE.md` gets a
release-build APK size row under the 40MB target.

### P4-4 · Store assets brief
`docs/ASSETS_BRIEF.md` specifying icon, feature graphic, and five screenshots
with exact copy for each caption, all derived from the design system palette.
Generate the adaptive icon and splash from the tokens.
**Verify:** icon and splash render correctly on both platforms.

### P4-5 · README and handover
Root `README.md`: what it is, how to build, how to run tests, the architecture in
one diagram, where the specs live, and an explicit list of every known limitation
(OEM killers, iOS 26 requirement, pushups deferred, no light theme).
**Verify:** a clean clone can be built by following the README alone.

### P4-6 · Final sweep
Run `bash tool/verify.sh`. Confirm: zero analyzer issues, all tests green, privacy
script passes, no `INTERNET` permission, no analytics dependency, no `print`, no
raw colours in `lib/ui/`. Write a completion summary in `PROGRESS.md` listing
every `BLOCKED` item still outstanding.
**Verify:** all checks pass.

---

## Phase 5 — Test and tune `[GATE: HUMAN]`

Everything is built. This is the one phase that needs the human, their phone, and
their body. Do not begin any of it autonomously — instead, when you reach this
point, write a `## READY FOR PHASE 5` section in `PROGRESS.md` that lists:

- every outstanding `BLOCKED` item
- every decision logged in `DECISIONS.md` that you want reviewed
- the exact commands to build the debug and release artefacts
- a one-paragraph honest assessment of which parts you have the least confidence in

Then stop and hand over.

### P5-1 · Alarm reliability run
Human executes `docs/TEST_PLAN_ALARM.md` on a physical Xiaomi or Samsung device.
Fill in the results table. Every failure becomes a task in a new `## PHASE 5 FIXES`
section of `PROGRESS.md`.
This is the highest-stakes test in the project. An alarm that misses once is worse
than no alarm, because the user has stopped setting a backup.

### P5-2 · Squat and jumping jack tuning
Run the tuning HUD. 20 reps of each in: good light, dim light, phone at floor
level, phone at knee height, phone at 1m, loose clothing, and a deliberate set of
half-reps that must *not* count.
Record observed vs actual and which gate misfired. Adjust the constants in P2-2.
Re-run `flutter test` after every change — the parity fixture will tell you
immediately if a threshold change broke another exercise. That feedback loop is
the entire reason the tests exist.

### P5-3 · Pushup tuning
The hard one. Run `docs/06_PUSHUP_STRATEGY.md`'s acceptance protocol: use the
landmark corpus recorder from P2-19 to capture sets across at least five body
types and three lighting conditions, at the enforced placement, for all three
pushup variants.
Target: ≥90% detection, <5% false positives.

Tune in this order, measuring after each step, because the order is cheapest-first:
1. Placement guidance copy and silhouette — verify people actually place the phone
   where you think they do. This is usually where the biggest gain hides.
2. Side lock confidence margin
3. Fusion weights and the disagree threshold
4. Per-exercise thresholds
5. Per-user calibration (P2-20) — expect this to outperform global tuning

If the target still isn't met, mark pushups `beta` in the picker and open Layer 5
of the strategy doc as follow-up work. Do not ship silently inaccurate counting.

### P5-4 · iOS verification
Requires Mac, Xcode, iOS 26 device, Apple Developer account. Execute
`docs/TEST_PLAN_IOS.md`. Then re-run P5-2 and P5-3 abbreviated on iOS to confirm
the Swift port matches Kotlin in the real world, not just on the fixture.

### P5-5 · Performance and battery
Fill in `docs/PERF_BASELINE.md` with real measurements on the lowest-spec device
available: FPS per exercise, battery delta per 60s mission, ring-screen cold start,
release APK size. If FPS is under 15, reduce analysis resolution before touching
model accuracy, and log the tradeoff.

### P5-6 · Fix pass
Work through `## PHASE 5 FIXES`. After each fix, `bash tool/verify.sh` must pass.
This is where the automated tests pay for themselves — you can change thresholds
and native code freely, and know within seconds whether you broke something built
four weeks earlier.

### P5-7 · Ship
Store listings from P4-1, assets from P4-4, release build from P4-3. Internal
testing track first, a small beta cohort second, public third. Do not skip the
beta — OEM alarm failures only show up across a spread of real devices.
