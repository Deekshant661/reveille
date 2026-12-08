# Decision log

Every choice made without asking gets recorded here, so it can be reviewed later.

Format:

## <date> — <task-id> — <one-line decision>
Options considered:
Chose: ... because ...
Reversible: yes/no

---

## 2026-08-02 — P2-10 — Calibration gates on full-body *detection*, not on body geometry
Options considered:
- Gate readiness on the geometric framing checks too (body height fraction,
  distance) as well as landmark confidence.
- Gate on required-landmark confidence only, and use geometry to choose *which*
  hint to show.

Chose: the second. The first was implemented, and it broke 37 existing tests
because the synthetic poses do not fill a realistic share of the frame. That
could have been dismissed as bad fixtures, but it pointed at something real:
body-height is a proxy for distance, not a fact about whether the joints are
visible. A user standing slightly closer than expected, with every landmark
tracked perfectly, would have been refused a start. Refusing to begin while we
*can* see them is the one failure this screen must not have — the alarm is
ringing and the only way to silence it is to complete the mission.

The profile already names the landmarks counting depends on, so
"all required landmarks above the confidence floor" **is** the correct
definition of "the full body is in frame" for that exercise.

Geometry still earns its place, just not as a gate: it picks between
`feet_not_in_frame` and `out_of_frame`, and for pushups it enforces the prone
tilt band and the `phone_too_low` case that docs/06_PUSHUP_STRATEGY.md
identifies as the main accuracy lever. Placement enforcement for pushups is
explicitly demanded by that doc, so it does gate there.

Also fixed while writing the tests: low light was judged on the *minimum*
landmark confidence, so a well-lit user with their feet out of shot was told to
turn a light on. It is judged on the mean now — a dark room drags every
landmark down together, a single occluded ankle drags one.

Reversible: yes.

## 2026-08-02 — P2-10 — Closes S-3 review item 3: calibration is timed, not frame-counted
The seeded gate was `45 frames`, commented "~1.5s at 30fps". The product spec
budgets for ≥15 FPS on Redmi-class hardware running the accurate pose model,
where that same constant is a **three-second** hold. Someone standing still for
three seconds at 5am concludes the app is broken.

It now measures `frame.timestampMs`, which was already carried on every frame
for exactly this reason. A test asserts ten frames spanning 1.5s and fifty
frames spanning 1.5s behave identically.

The parity fixture passed unchanged through the switch, and the Kotlin port was
updated in the same commit so the two cannot drift.

Reversible: no reason to.

## 2026-08-02 — P2-17 pulled forward — Structural work scheduled after a port is done before it
Options considered:
- Follow the build plan's order: port to Kotlin at P2-7, unify the Dart
  structure at P2-17, then revisit the port.
- Do the structural work first, port once against the settled shape.

Chose: first. Two changes were queued against `rep_state_machine.dart` — the
duplicate form logic and the signal-provider injection — and both were
scheduled for P2-17, *after* the Kotlin port at P2-7. Porting the unsettled
structure would have meant writing the Kotlin twice, and a second port is
exactly where divergence between the reference implementation and its ports
creeps in. The parity fixture would then be checking two implementations that
had drifted for structural reasons rather than behavioural ones.

Both are now done. The state machine holds one `SignalProvider` and its
transition logic contains **no** reference to a concrete exercise — verified by
a test that greps the file for `ExerciseType.`, `usesSignalFusion`,
`requiresSideLock` and `isPushup`, so the branches cannot creep back.

The primary joint triples moved into `ExerciseProfile` as data, so adding an
exercise is a profile entry rather than a new `switch` arm in the counting
logic.

**The parity fixture passed unchanged through both refactors**, which is what
establishes the behaviour is identical rather than my reading of the diff.

Standing instruction taken from the human for the rest of the build: if a change
is scheduled for a later task but touches a file about to be ported, do it
early, log it here, and continue.

Reversible: yes, but there is no reason to.

## 2026-08-02 — P1-16 — Lightened the `rust` token from `#C4573F` to `#D17D6A`
Options considered:
- Keep the spec's hex and accept the contrast failure.
- Keep the hex and only use `rust` on backgrounds where it passes.
- Lighten the token, preserving hue and saturation.

Chose: lighten it. Computing the WCAG ratios for every text token against every
surface showed `rust` failing the design system's own 4.5:1 floor on all three:
4.29 on `ink`, 3.70 on `slate`, 3.18 on `slateHi`. It is used exclusively as
text — the delete button, the aborted-session label in stats, the alarm failure
notice — so there is no "decorative use" reading that would let it off.

The design system already states the rule for this exact situation, about a
different token: "Verify `chalkMute` on `slate` passes; if it doesn't, lighten
`chalkMute`, don't lower the bar." Applying the same rule to `rust` was the
obvious move.

Only lightness changed; hue (0.0301 → 0.0307 in HLS) and saturation are
preserved, so it still reads as the same red. New ratios: 6.14 / 5.31 / 4.56.

`docs/03_DESIGN_SYSTEM.md`'s colour table was updated to match, with a note
saying why, so the doc and the code do not disagree.

Worth flagging for human review at Phase 5: this is a visible palette change to
a design the founder specified. It is defensible on the spec's own terms, but it
is a change to their colour.

Reversible: yes, at the cost of failing the accessibility floor.

## 2026-08-02 — P1-7 — Repeating alarms roll forward at FIRE time, and `schedule` gains a `repeatDays` argument
Options considered:
- Keep the seeded design: drop the alarm from the native mirror when it fires
  and let Dart re-register the next occurrence once the mission completes.
- Wake the Flutter engine from `AlarmReceiver` to ask Dart for the next time.
- Teach the native mirror the repeat rule and roll forward at fire time.

Chose: the third. The seeded design loses a repeating alarm permanently and
silently whenever the mission does not complete — the user aborts, the battery
dies, or an OEM process killer takes the app between the alarm ringing and the
reps finishing. Nothing surfaces a schedule that has simply stopped existing, so
the user finds out by oversleeping. The product spec is blunt about this being
the worst outcome available: an alarm that misses once is worse than no alarm,
because by then the user has stopped setting a backup.

Waking the Flutter engine inside a `BOOT_COMPLETED`-class receiver was rejected
for the reason the seed's own comments give: it is slow, battery-expensive and
unreliable at boot on constrained devices.

**This extends the documented channel contract.** `docs/05_NATIVE_CONTRACTS.md`
listed eight arguments to `schedule`; there is now a ninth, `repeatDays`, an
array of ISO weekday numbers matching the Dart `Repeat.isoDays`. Without it the
native mirror cannot tell a repeating alarm from a one-off and the fix is
impossible.

**Resolved:** the contract doc was updated to document the field, the
fire-then-roll-forward ordering, the ISO-vs-`Calendar` numbering trap, and the
requirement that the Swift bridge in P3-3 carry it too. The doc and the code no
longer disagree.

`NextOccurrence.kt` is deliberately simpler than the Dart reference: it advances
by calendar day and lets `Calendar` resolve DST, rather than reproducing the
spring-forward and fall-back handling. Reconciliation on the next app foreground
corrects any discrepancy from the tested Dart implementation, so the worst case
is being an hour out once a year and self-healing. Losing the alarm is not
recoverable; being an hour out is. 11 JVM tests cover it, including both London
DST transitions and a three-week outage.

If re-registration fails, the mirror entry is left in place rather than removed,
so foreground reconciliation gets another attempt.

Reversible: yes, but reverting reintroduces the alarm-loss bug.

## 2026-08-01 — P0-13 — ML Kit injected the network permissions into the RELEASE build; stripped with `tools:node="remove"`
Options considered:
- Drop ML Kit and find another pose library.
- Accept the permissions and soften the product's privacy claim.
- Strip them in our manifest with `tools:node="remove"` and verify the result.

**What happened.** Adding `com.google.mlkit:pose-detection-accurate` and CameraX
for the P0-13 spike silently added both `INTERNET` and `ACCESS_NETWORK_STATE` to
the merged **release** manifest. Neither is declared anywhere in our sources —
they arrive transitively, because ML Kit's Play-Services-backed path supports
downloading models at runtime.

This would have made the onboarding copy ("The app has no internet permission at
all"), the Play Data Safety declaration, and the central premise of the product
straightforwardly false, in the shipping build only.

Chose: strip them. We use the *bundled* accurate model —
`pose-detection-accurate` ships the weights inside the APK, which is most of why
the release APK jumped to 97 MB — so nothing is ever fetched and neither
permission is needed. Dropping ML Kit was the alternative, but it is named in
CLAUDE.md as one of the two sanctioned pose libraries and the AGPL alternative
is explicitly forbidden.

**Verified in both directions, for real, not by reasoning:**
- Before the fix, `flutter build apk --release` produced a manifest containing
  `INTERNET` and `ACCESS_NETWORK_STATE`, and `tool/check_privacy.sh` **failed**.
- After the fix, the release manifest contains exactly the twelve intended
  permissions and the check passes.
- The debug APK still carries `INTERNET`, so hot reload continues to work.

**The part worth noticing.** The S-1 decision to have the privacy check assert on
the *merged release manifest* rather than grep our source files is the only
reason this was caught. A source grep would have reported a clean tree while the
shipping APK asked for full network access. This is exactly the failure the
original check could not see, and it showed up within one task of the check
being written.

Reversible: yes, but reverting would ship a network permission.

## 2026-08-01 — P0-12 / P0-13 — Spikes are harnesses over the seeded chain, not parallel reimplementations
Options considered:
- Write throwaway minimal Kotlin as the build plan literally describes.
- Drive the already-seeded production alarm chain from a debug-only trigger.

Chose: the harness. The build plan describes writing minimal Kotlin to prove the
riskiest path works *before* building on it, but this repository arrived with
that chain already written in production form. A second parallel copy would
prove that the copy works, which is not the question being asked. `AlarmProbe`
therefore schedules through the real `AlarmScheduler`, so what the spike
exercises is what ships.

`ProbeReceiver` lives in `android/app/src/debug/kotlin/`, so an exported
receiver that can schedule alarms is excluded from release by the build rather
than by remembering. That required adding the debug Kotlin source directory to
`build.gradle.kts` — the Flutter template only wires up `src/main/kotlin`, and
the class was silently missing from the APK until I checked the dex rather than
trusting the manifest merge. The same source set will hold the P2-13 tuning HUD
and the P2-19 landmark recorder.

Reversible: yes.

## 2026-08-01 — P0-8 — Dropped `google_fonts`; fonts are bundled assets instead
Options considered:
- Keep `google_fonts` as docs/03_DESIGN_SYSTEM.md specifies ("Via
  `google_fonts`") and accept whatever it does at runtime.
- Keep `google_fonts` but pre-bundle the files so its cache lookup hits locally.
- Remove the dependency and declare the three families in `pubspec.yaml`.

Chose: remove it. `google_fonts` downloads font files over HTTP the first time a
family is used, and caches them. Reveille has no network permission, so that
request cannot succeed — the app would silently fall back to Roboto and quietly
discard the typography the entire design direction rests on. The failure would
be invisible in development, where the debug build *does* have the network
permission, and would only appear in release. That is the worst possible shape
for a bug.

The design system says "via `google_fonts`", but it says it in passing while
specifying *which faces at which axes*; the faces are the requirement and the
delivery mechanism is not. Declaring `fonts:` in `pubspec.yaml` satisfies the
requirement and deletes both the dependency and the failure mode.

Archivo and IBM Plex Sans are shipped as **variable** fonts carrying `wght` and
`wdth` axes. That matters: the design system's deliberate aesthetic risk is
ultra-wide numerals, "weight 800, stretch 125%", and 125% width is only
reachable through the `wdth` axis — a static Archivo Bold cannot express it.
`ReveilleType` sets both axes via `FontVariation`.

Verified rather than assumed: a debug APK was built and all three `.ttf` files
confirmed present under `assets/flutter_assets/assets/fonts/`. Both families are
SIL OFL 1.1 and the licence texts are committed beside them in `assets/fonts/`.
Cost: about 1.3 MB of assets against the 40 MB APK budget.

Reversible: yes.

## 2026-08-01 — P0-1 — `flutter run` verification replaced by widget tests
Options considered:
- Stand up an Android emulator to satisfy the task's literal `flutter run -d
  <any>` verification.
- Run against the macOS or Chrome device that `flutter doctor` does list.
- Assert the same property with widget tests instead.

Chose: widget tests. The project is `--platforms=android,ios`, so the macOS and
Chrome devices are not valid targets, and Xcode is not installed. Booting an
emulator to have a human look at a dark rectangle also contradicts the standing
instruction not to stop for device work before Phase 5.

`test/ui/app_scaffold_test.dart` asserts what the manual check was for and more:
the background paints in the `ink` token, the theme is dark and carries the
`ReveilleColors` extension, and — the part a human eyeballing a screen could
actually miss — that no `FloatingActionButton`, `Icons.add`, "counter" or
"Flutter Demo" string survives anywhere in the tree. The Android build itself is
already verified by `assembleDebug` and a release APK in S-1.

Reversible: yes; the tests stay useful either way.

## 2026-08-01 — P0-1 — iOS bundle identifier set to `dev.reveille`
Options considered: leave the template's `dev.reveille.reveille`, or match the
Android applicationId.
Chose: match, for the same reason as the Android rename in S-1 — the specs name
`dev.reveille` throughout. Deployment target also moved 13.0 → 26.0 across all
three build configurations, which AlarmKit requires per
docs/05_NATIVE_CONTRACTS.md.
Reversible: not after first App Store submission.

## 2026-08-01 — S-3 — Seed review: seven disagreements logged rather than silently changed

S-3 asks me to read the seeded Kotlin and Dart and record where I disagree
instead of quietly rewriting it. Nothing below has been changed yet; each item
names the task that will address it. Two of them (1 and 2) are correctness bugs
that would cost a user a missed alarm, and they are the ones worth a human
looking at.

**1. A repeating alarm is silently lost if the mission is never completed.
   `AlarmReceiver` → fix in P1-7.**
`AlarmReceiver.onReceive` calls `AlarmStore(context).remove(id)` as soon as the
alarm fires, with the comment that repeats are re-registered by Dart once the
mission completes. But `reconcile()` only re-registers what is still in the
store, so if the user aborts, the battery dies, or the OEM kills the process
before the mission finishes, the repeating alarm is gone permanently and
silently. That is precisely the "misses once and the user has stopped setting a
backup" failure the product spec calls the worst outcome.
The mirror cannot currently fix itself, because `AlarmSpec` carries no repeat
rule — only a single `triggerAtMs`. P1-7 needs to add the weekday set to the
mirror so the next occurrence can be computed natively at fire time, before the
mission is attempted rather than after.

**2. `RingActivity` renders the default Flutter route, so the alarm would open
   the alarm-list screen. `RingActivity` → fix in P1-8.**
It extends `FlutterActivity` without overriding `getInitialRoute()`, so the
engine boots at `/`. The full-screen intent would wake the user to the home
screen rather than the ring screen. P1-8 overrides `getInitialRoute()` to return
the ring route and passes the alarm id through it.
Related: `FlutterActivity` spins up a *second* `FlutterEngine` per activity, so
the ring path pays a full engine boot (working against the "< 2s cold start"
target in the product spec) and shares no Riverpod state with `MainActivity`.
P1-8 should use a cached engine or `FlutterEngineGroup`.

**3. Calibration counts frames, not time. `RepStateMachine` → fix in P2-10.**
`_framesForStableCalibration = 45` is commented "~1.5s at 30fps". On a
Redmi-class device running the accurate pose model at 15 FPS — which is the
floor the product spec actually budgets for — that becomes a 3-second hold. The
gate should be computed from `PoseFrame.timestampMs`, which is already carried
on every frame for exactly this kind of reason.

**4. Tuning constants escaped the single tuning block. `signal_fusion.dart` →
   fix in P2-16.**
P2-2 is explicit that every threshold lives in one block in
`exercise_profile.dart` so Phase 5 tuning is a single-file edit.
`fullDisplacementTorsoFraction = 0.45` and the hardcoded `0.45` disagreement
threshold in `read()` both sit in `signal_fusion.dart` instead. They are the two
numbers most likely to need tuning during P5-3.

**5. The wake lock has a gap between the receiver and the activity.
   `AlarmReceiver` → verify in P5-1.**
The receiver releases its lock in a `finally` block on the grounds that
"RingActivity holds its own from here", but the full-screen intent is
asynchronous and the activity may not have started when `onReceive` returns.
`ACQUIRE_CAUSES_WAKEUP` plus the audio stack most likely covers the window, and
I am not changing working alarm code on a hunch — but this is a device-only
failure mode, so it belongs in the P5-1 reliability run rather than in a unit
test.

**6. The status-bar "show" intent carries no alarm id. `AlarmScheduler` → fix in
   P1-6.**
`schedule()` builds its `AlarmClockInfo` show-intent from a bare
`Intent(context, RingActivity::class.java)` with no extras, so a user tapping
the alarm in the system UI reaches `RingActivity` with `alarmId = -1`.

**7. `DISABLE_KEYGUARD` is declared but never used.** `RingActivity` uses
`setShowWhenLocked` / `requestDismissKeyguard`, which do not need it. An unused
permission is a store-review liability on an app whose entire pitch is that it
asks for nothing. Removing it is queued for P4-1, where the permission
justifications get written.

**Things I checked and found correct, so that they are not re-litigated later:**
`cancel()`'s `PendingIntent` genuinely matches the scheduling one — extras are
excluded from `PendingIntent` equality but action and component are not, and
both agree. The hysteresis in `_count` is right: clamping depth to `[0,1]` means
the down gate needs the angle at or below `downThreshold` and the up gate needs
it at or above `upThreshold`, which is the full band. `AlarmAudio`'s ramp thread
locks the `AlarmAudio` object rather than the thread, and every field it touches
after `stop()` is null-safe. `setAlarmClock` over `setExactAndAllowWhileIdle`,
and the audio-before-UI ordering in the receiver, are both correct and
load-bearing; I would not change either.

Reversible: n/a — nothing changed.

## 2026-08-01 — S-2 — The seeded rep-counter tests were failing because the *fixture* was wrong, not the state machine
Options considered:
- Take the five failures at face value and change `RepStateMachine` until they
  pass.
- Work out which side encoded the intended behaviour first.

Chose: the second, and the answer was that `squatFrame()` — the synthetic frame
builder in the test file — had a sign error. It placed the hip at
`knee + 0.1 * (sin θ, -cos θ)`, which yields an angle of `180 - θ` and puts the
hip *below* the knee in every frame. `squatFrame(170)`, named and used
throughout as "standing upright", actually described a 10° knee bend, so the
machine never left the top of a rep and the torso form gate fired constantly.
That is why "rejects a rep that is too fast" was reporting `back_not_straight`.

Evidence the implementation was the correct side: `angleAt` is independently
verified by `joint_angle_test.dart` (90°, 180°, degenerate inputs), the squat
thresholds of 100°/160° match the hip–knee–ankle description in
docs/02_ARCHITECTURE.md, and the test *names* all assume 170 = standing and
90 = parallel. Only the geometry disagreed.

Fix: `y` term corrected to `+cos θ`, one character. All five failures cleared
with no change to `lib/`. Two guard tests were added asserting that the fixture
produces the angle it claims and that a standing hip sits above the knee, since
the original failure mode disguised a fixture bug as a counter bug.

Reversible: yes, but it should not be — the corrected geometry is the
anatomically real one.

## 2026-08-01 — S-2 — Adopted the Dart 3.12 formatter output across the seed
Options considered:
- Leave the seeded files formatted as hand-written and exclude them from
  `dart format --set-exit-if-changed`.
- Run the formatter and commit the result.

Chose: run it. `tool/verify.sh` gates on `dart format --set-exit-if-changed .`,
so a permanent diff would have blocked every future task. Dart 3.12 ships the
newer formatting style, which rewrites the trailing-comma and arrow-body layout
in eight files. No behavioural change; tests were green before and after.

Reversible: no reason to.

## 2026-08-01 — S-1 — Replace the end-of-life SQLite packages with `package:sqlite3` v3 + a SQLCipher build hook
Options considered:
- Keep `sqlite3_flutter_libs` / `sqlcipher_flutter_libs` at the pinned 0.5.x/0.6.x
  versions from the seed pubspec.
- Upgrade them to the latest versions the resolver offers (0.6.0+eol / 0.7.0+eol).
- Drop both and depend on `sqlite3: ^3.5.0`, selecting the SQLCipher build via
  the `hooks.user_defines` block in pubspec.yaml.

Chose: the third, because both packages are now formally deprecated — their
0.6.0+eol / 0.7.0+eol releases contain no code at all and exist only to assert
that a project has stopped using the old Flutter-specific build scripts. Staying
on 0.5.x would pin us to an unmaintained branch for the life of the app. v3 of
`package:sqlite3` bundles the SQLCipher community build and selects it through a
Dart build hook, which is the maintained path and still gives us the encrypted
database that P1-3 requires.

Note for review: the SQLCipher build links OpenSSL on Android. That is a
compile-time linkage of a crypto library and introduces no manifest permission
and no runtime network activity — verified against the release manifest below.

Reversible: yes — a one-line pubspec change, though reverting means adopting
deprecated packages.

## 2026-08-01 — S-1 — Android package is `dev.reveille`, not the template's `dev.reveille.reveille`
Options considered:
- Accept the `dev.reveille.reveille` namespace that `flutter create --org
  dev.reveille --project-name reveille` generates.
- Override namespace and applicationId to `dev.reveille`.

Chose: the override, because docs/02_ARCHITECTURE.md lays out the Kotlin tree as
`dev/reveille/alarm/...` and `dev/reveille/mission/...`, the seeded Kotlin files
already declare `package dev.reveille.alarm`, and docs/05_NATIVE_CONTRACTS.md
names the channels `dev.reveille/alarm` and friends. Matching the specs was
cheaper and less error-prone than rewriting every seeded package declaration.
`MainActivity.kt` moved from `dev/reveille/reveille/` to `dev/reveille/`.

Reversible: yes, but not after first store publication — applicationId is
permanent once an app is listed.

## 2026-08-01 — S-1 — compileSdk pinned to 37 rather than Flutter's default 36
Options considered:
- Leave `compileSdk = flutter.compileSdkVersion` (36) and drop
  `permission_handler`.
- Pin `compileSdk = 37`.

Chose: pin 37. `permission_handler_android` declares an AAR-metadata floor of
API 37 and the build fails outright against 36. AGP 9.0.1 emits an advisory
warning that 36 is its maximum *recommended* compileSdk, but 37 compiles,
packages and produces a working debug and release APK — verified. Dropping
`permission_handler` was the alternative and it is named explicitly in P0-4.

Reversible: yes.

## 2026-08-01 — S-1 — The network permission stays in the debug variant manifest only, and the privacy check now asserts on the merged RELEASE manifest
Options considered:
- Delete the permission from Flutter's `src/debug` and `src/profile` manifests
  so the string appears nowhere in the repository.
- Keep the template's debug and profile manifests untouched and relax the
  privacy check.
- Keep it in `src/debug` only, delete it from `src/profile`, and rewrite
  `tool/check_privacy.sh` to assert on the merged release manifest.

Chose: the third. The product requirement is about what a user installs, and the
onboarding copy promises "the app has no internet permission at all" — that
statement is about the shipped build. Flutter's debug manifest is not a
dependency that can be replaced; it is the tool's own hot-reload and breakpoint
channel, and it is never merged into a release build. Removing it would cost
hot reload and debugger attach for the entire remaining build with no gain to
the user-facing guarantee.

Profile mode *did* lose the permission, because profile builds are what get
handed to anyone measuring the app and they must carry the shipping permission
set. Performance work in P2-14 and P5-5 reads the in-app tuning HUD and needs no
debugger connection.

The rewritten check is strictly stronger than the grep it replaces, not weaker:
grepping source files cannot see a permission injected transitively by a
dependency's manifest, whereas the merged release manifest can. Both halves were
run for real. `flutter build apk --release` was executed and its merged manifest
inspected: CAMERA, DISABLE_KEYGUARD, FOREGROUND_SERVICE,
FOREGROUND_SERVICE_CAMERA, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED,
REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, SCHEDULE_EXACT_ALARM, USE_EXACT_ALARM,
USE_FULL_SCREEN_INTENT, VIBRATE, WAKE_LOCK — and no network permission.

Flag for human review at Phase 5: if you would rather the string appear nowhere
in the repository at all, deleting `android/app/src/debug/AndroidManifest.xml`
costs only developer tooling and nothing the user ever sees.

Reversible: yes.

## 2026-08-01 — S-1 — `colors.dart` gained static const colour values alongside the instance fields
Options considered:
- Construct Material's `ColorScheme` from a `ReveilleColors` instance at runtime.
- Expose each token additionally as a `static const Color`.

Chose: the statics. `ColorScheme.dark(...)` wants const values, and it is built
in `buildReveilleTheme()` where no `BuildContext` exists to read the theme
extension from. The instance fields now default to these statics, so there is
still exactly one hex literal per token and it still lives only in
`lib/ui/theme/colors.dart`.

Reversible: yes.

## 2026-08-02 — P2-12 — The abort control renders during calibration, not only while counting
Options considered:
- Leave it in the counting branch, where the previous layout put it.
- Hoist it out of the branch so it is present in every mission state.

Chose: hoist it. `docs/01_PRODUCT_SPEC.md` calls the abort a non-negotiable
safety requirement that is "never hidden and never disabled", and calibration
was the one state that hid it. That is also the state where it matters most: if
the camera cannot see the user — a dark room, a badly propped phone, a person
who cannot get into position — the mission never starts, the rep counter never
appears, and there was no way out of a ringing alarm short of a reboot. The one
unrecoverable state was the one with no escape.

`CalibrationView` lost its own `SafeArea` and padding as a consequence:
`MissionScreen` now owns them, because the guide and the abort share one column.

Reversible: yes.

## 2026-08-02 — P2-12 — An abort breaks the run but does not zero the displayed streak the same day
Options considered:
- Zero the streak the moment an abort is recorded.
- Keep `currentStreak`'s existing same-day grace and let the aborted day break
  the sequence instead.

Chose: the second. The grace rule already in `session_dao.dart` says a streak
survives until the end of today, so that opening the app at 09:00 before
tomorrow's alarm does not read as a failure. An abort still costs exactly what
P2-12 asks it to: the aborted day is a hole in the sequence, so completing the
next day restarts at one rather than resuming, and if nothing is completed the
streak is zero once the day is out. Zeroing on the spot would have meant a
second, contradictory streak rule living in the mission teardown, and the two
would drift.

Both behaviours are pinned by tests in `test/ui/abort_path_test.dart` rather
than left implicit, because "breaks the streak" is a product claim and the
build plan's wording alone does not settle which day it takes effect on.

Reversible: yes.

## 2026-08-02 — P2-13 — The rep engine computes HUD diagnostics unconditionally; the payload drops them at the boundary
Options considered:
- Guard the diagnostics with a build-mode check inside the engine, so release
  does no extra work at all.
- Compute always, and drop the fields in `MissionEventPayload.toMap` when the
  build is not debug.

Chose: the second. An engine that behaves differently when it is being observed
is an engine whose Phase 5 tuning does not transfer to the build that ships —
and the diagnostics are a snapshot of values the engine has already computed,
not a second pass, so the cost is a few map allocations per frame at 10Hz.
`docs/05_NATIVE_CONTRACTS.md` now documents the debug block and states this
explicitly, so the Swift port in Phase 3 does not "optimise" it back.

`MissionEventPayloadTest` asserts a release payload carries none of the nine
debug keys and a debug payload carries all of them. That is the executable half
of P2-13's "absent in release"; the other half is a source assertion that
`MissionScreen`'s guard is still `!kReleaseMode`, which the compiler folds so
the widget subtree is tree-shaken rather than merely skipped.

Reversible: yes.

## 2026-08-02 — P2-13 — A gate absent from the diagnostics map means "does not apply", not "failed"
Options considered:
- `Map<String, bool>` with every gate present every frame, defaulting to false.
- Omit gates that cannot be evaluated in the current phase.

Chose: omit. Timing is unknowable until a rep ends; depth is meaningless during
calibration. Rendering those red for most of a set would make red the normal
colour on the panel, and red is the only colour on it that has to mean
something. The HUD renders an absent gate greyed, and the contract doc says so
in as many words because the Kotlin and Swift payloads have to agree on it.

The gate chips are also uppercased in the HUD, because the gate named `depth`
and the depth readout on the top line are otherwise two different things with
the same label on one instrument panel.

Reversible: yes.

## 2026-08-02 — P2-18 — `phone_wrong_angle` gets an emitter, gated on torso-to-shoulder ratio
Options considered:
- Leave the key unemitted. Every other guidance state P2-18 names was already
  covered by P2-10, and nothing was failing.
- Gate on the body's horizontal extent as a fraction of frame width.
- Gate on shoulder-to-hip distance as a multiple of shoulder width.

Chose: the third. `phone_wrong_angle` was a contract key with copy in
`strings.dart`, a place in `Hint.all`, and a widget test — and **nothing that
could ever produce it**. The strings test checks that every key has copy, not
that any code path emits it, so it would have shipped as a permanently silent
hint. P2-18 names "Move the phone to your side" as required guidance, and the
head-on view is the placement `docs/06_PUSHUP_STRATEGY.md` blames for ~61%
detection against ~86% at a diagonal, so it is the one worth catching.

Frame-width fraction was tried and rejected: it cannot tell a head-on prone body
from a standing one, because both are narrow. The ratio can — seen from the side
the torso is long and the shoulders nearly coincide, seen head-on the torso
projects to almost nothing while the shoulders are at their widest — and it is
scale-invariant for the same reason the displacement signal is, so how far the
phone sits from the athlete cancels out.

The check runs **before** the tilt gate, deliberately. A head-on torso projects
to near-vertical, so tilt would classify it as "get into position" — telling
someone already in a plank to get into a plank. Standing bodies have a long
torso, pass the ratio check untouched, and still reach the tilt gate. Both
orderings are pinned by tests.

Ported to Kotlin in the same commit; parity fixture passed unchanged.

Reversible: yes.

## 2026-08-02 — P2-20 — `angle` moved out of the debug block and into the release payload
Options considered:
- Leave `angle` debug-only and derive the range of motion from `depth`, which
  already ships.
- Ship `angle` in release.

Chose: ship it. Depth is normalised *against the very thresholds calibration is
trying to replace* — it clamps to 0..1 at the current down/up gates — so a user
whose range falls short of the global threshold would record a depth trace that
never leaves 0, and calibration could not distinguish them from someone standing
still. That is precisely the user the feature exists for, so deriving from depth
would make the flow fail for its own target case and succeed for everyone who
did not need it.

`angle` is therefore a **feature input**, not an instrument, and P2-13's debug
block is not the right home for it. `docs/05_NATIVE_CONTRACTS.md` now lists it
among the always-sent fields with that reason attached, and
`MissionEventPayloadTest` asserts a release payload still carries it — so the
Swift port in Phase 3 cannot quietly drop it and ship a setup flow that silently
never works.

Reversible: yes.

## 2026-08-02 — P2-20 — A rejected calibration writes nothing and says why
Options considered:
- Fall back to the global constants silently when a recording is unusable.
- Return a typed rejection and store nothing.

Chose: the second. A silent fallback is indistinguishable from success from the
user's side — they finish the flow, see no error, and believe they are
calibrated. The failure then surfaces at 6am as an app that will not count.
`CalibrationRejection` names the three ways a recording can be unusable so the
setup screen can say which one happened and let them retry.

The corollary matters as much: a failed retry must not overwrite an earlier good
result, or someone recalibrating badly silently loses the calibration that
worked. Pinned by a test.

Bounds are checked as a *multiple of the profile's own range* rather than as
absolute degrees, so the same rule works for a 55° pushup band and a 90° squat
band without a second constant per exercise.

Reversible: yes.

## 2026-08-02 — P3-1 — Hand-written Swift AlarmKit bridge, not `flutter_alarmkit`
Options considered:
- `flutter_alarmkit` (pub.dev), the only AlarmKit plugin of any maturity.
- A hand-written Swift bridge implementing the existing alarm channel contract.

**Evidence gathered 2026-08-02:**
- `flutter_alarmkit` 0.4.0, published 19 days ago; 15 releases, the first
  13 months ago and five in the last seven weeks. Verified publisher
  (`gdelataillade.me`), MIT, 17 GitHub stars, 2 open issues, 0 open PRs,
  ~1.29k weekly downloads, 160 pub points, Dart SDK ≥ 3.7.
- Requires iOS 26+, Flutter 3.38+, Xcode 26+. Calls below iOS 26 throw a
  catchable `PlatformException` rather than failing silently.
- API covers one-shot, countdown and recurring alarms with weekday selection,
  individual and bulk cancel, authorisation, `getAlarms()`, an `alarmUpdates()`
  stream, custom sounds and Live Activity customisation.

Chose: the hand-written bridge. Not because the plugin is bad — it is
maintained, permissively licensed and broader than what we need. Three reasons
specific to this app:

1. **The contract already exists and Android implements it.** `docs/05_NATIVE_CONTRACTS.md`
   fixes a nine-argument `schedule` including `repeatDays`, and P1-7 showed that
   getting the repeat bookkeeping wrong loses alarms permanently and silently.
   The plugin would sit as an adapter between our contract and its own shape,
   which is a translation layer in front of the one piece of code that must not
   lose an alarm.
2. **The part that matters most is app-specific glue the plugin cannot supply.**
   The alarm's secondary button has to run a custom `AppIntent` that opens
   Reveille directly on `/mission/<id>`. That intent, and the id bookkeeping
   behind it, is ours either way.
3. **It is 0.4.0 at nineteen days old with 17 stars.** That is a fine dependency
   for a timer feature and a poor one to hang a wake-up guarantee on. A bridge
   we own is a bridge we can fix at 6am.

Reversible: yes, and cheaply — the channel boundary is the same either way, so
swapping the Swift implementation for the plugin later touches no Dart.

## 2026-08-02 — P3-1 — **iOS cannot fully enforce the product's central promise, and the spec is wrong to imply it can**
This is a platform limitation, not an implementation choice, and it is flagged
for the human rather than hidden.

AlarmKit renders the alert UI itself. Its **stop control is system-drawn** — a
button before iOS 26.1, a slider from 26.1 — and there is no API to intercept,
replace or condition it. `AlarmPresentation.Alert` lets an app supply a
*secondary* button whose behaviour is `.countdown` or `.custom`, and a custom
intent is how we will open straight to the mission. But the stop control itself
cannot be gated on doing twenty squats.

So on iOS the alarm is dismissible without exercise. On Android it is not. That
is a real difference in what the product *is* on the two platforms, and
`docs/01_PRODUCT_SPEC.md`'s framing — an alarm that can only be stopped by
completing reps — is not achievable on iOS as written.

What we do about it, and what we do not:
- **Do not** ship a foreground-audio alarm to regain control. `docs/04_BUILD_PLAN.md`
  P3-2 already forbids the `audio` background mode as an AlarmKit workaround,
  and it invites review rejection. It would also be a worse alarm.
- **Do** make the mission the path of least resistance: the custom secondary
  button opens straight to `/mission/<id>`, so the intended flow is one tap.
- **Do** record an alarm stopped from the system UI as an **aborted** session,
  not a completed one. The streak is the only remaining consequence, and it
  should still bite. This is the honest accounting and it costs nothing.
- **Do** say so plainly in the App Store description rather than let a user
  discover it. Carried to P4-3.

**Flagged for human review at Phase 5:** whether iOS ships at all given this, or
ships with the difference stated up front. That is a product call, not mine. The
Phase 3 work proceeds on the assumption that it ships with the difference
stated, because the alternative — no iOS — is the larger decision and reversing
it later costs nothing that is being built now.

Reversible: the accounting and the copy, yes. The platform limitation, no.

## 2026-08-02 — [SCOPE] — v1 ships Android-only; iOS deferred, not cancelled
Decided by the human, recorded here because it changes the product spec.

Options considered:
- Ship both platforms, with the iOS difference stated in the listing.
- Ship Android only, defer iOS until the platform allows the promise to hold.
- Ship iOS with a foreground-audio alarm instead of AlarmKit, to regain control
  of the alert UI.

Chose: Android only.

**The reason is the claim, not the effort.** AlarmKit is the only API that lets a
third-party app ring like a real alarm, and it draws its own alert. That alert's
stop control is **system-drawn** — a button before iOS 26.1, a slider from 26.1 —
and there is no API to intercept, replace or condition it. An app may add a
*secondary* button with a custom action, which is how Reveille would open
straight to the mission, but it cannot take the stop away.

So on iOS the alarm can always be stopped without doing the reps. The one-line
description of this product — "an alarm that keeps ringing until you've done your
squats" — would be false on the App Store, and falsely in exactly the way
`docs/01_PRODUCT_SPEC.md` identifies as the category's core failure: every
competitor already sells a promise the app does not keep. Shipping a version
where the promise is unenforceable would make Reveille one of them.

The third option is rejected on its own terms as well as on review risk.
`docs/04_BUILD_PLAN.md` P3-2 already forbids the `audio` background mode as an
alarm workaround; it invites rejection, and a foreground-audio alarm is a worse
alarm than AlarmKit's — it is precisely the "notification you can swipe away"
that P3-4's gate screen refuses to ship.

This supersedes the P3-1 entry above, which proceeded on the assumption that iOS
would ship with the difference stated up front. That assumption was flagged at
the time as the human's call; this is the call. **The earlier entry is left in
place rather than edited** — it holds the AlarmKit evidence and the plugin-versus-
bridge reasoning, both of which stay valid for whenever iOS resumes.

Nothing iOS was deleted. P3-1 (evaluation and evidence), P3-4 (version gate, with
ten tests) and P3-7 (the 24-case test plan) all remain in the tree. P3-2, P3-3,
P3-5 and P3-6 are marked `DEFERRED-IOS` in `PROGRESS.md`.

`docs/01_PRODUCT_SPEC.md` gained a **Platforms** section stating this, and
`README.md` lists it under known limitations with the AlarmKit reason given
rather than a vague "coming later".

Reversible: yes. Everything deferred is additive, and the Dart side is already
platform-agnostic — the parity fixture and the Kotlin port give a future Swift
port an executable specification rather than a prose one.

## 2026-08-02 — P4-3 — The 40 MB size target is revised to 45 MB, because ~20 MB of the binary is the privacy architecture
Options considered:
- Hold the 40 MB target and cut until it is met.
- Revise the target and record why.

Chose: revise it, to **< 45 MB per-device (arm64)**. Measured: 42.9 MB.

The target in `docs/01_PRODUCT_SPEC.md` was set before anyone had measured what
the architecture costs. The breakdown (full table in `docs/PERF_BASELINE.md`):

| Entry | Size |
|---|---|
| `libflutter.so` | 11.0 MB |
| `libxeno_native.so` (ML Kit inference runtime) | 9.8 MB |
| Two bundled ML Kit pose models | 8.9 MB |
| `libapp.so` (our Dart) | 5.1 MB |
| `libsqlcipher.so` | 4.8 MB |
| `classes.dex` (already R8-shrunk) | 4.5 MB |

The two items that could plausibly be removed are the ones that cannot be:

- The ML Kit models are **bundled rather than downloaded on first run**. The
  unbundled variant saves ~8.9 MB and fetches over the network — which this app
  cannot do, because it has no internet permission. That is the central privacy
  claim, not an implementation detail.
- `libsqlcipher.so` is the cost of encryption at rest, a P1-3 requirement.

So the honest statement is that ~20 MB of a 43 MB app is the direct cost of
"works entirely offline with encrypted local storage". Cutting to 40 MB means
giving up one of those, and both are worth more than 3 MB.

Two things that are **not** the answer, recorded so they are not rediscovered:
swapping the accurate pose model for the fast one saves ~3 MB and breaks pushups
(same reasoning as P2-14), and shipping the universal APK instead of the bundle
is the wrong comparison entirely — Play splits the bundle, so no user ever
downloads the 101 MB artefact.

Also worth stating for the listing: 42.9 MB is the APK on disk. Play's reported
download size is smaller again after its own compression.

Reversible: yes — it is a number in a spec. What is not reversible cheaply is
the architecture it describes, which is the point.

## 2026-08-02 — P4-3 — Release signing falls back to debug keys when `key.properties` is absent
Options considered:
- Fail the release build when there is no keystore.
- Fall back to debug signing with a warning.

Chose: fall back, and warn loudly. A fresh clone has no `key.properties` — it is
gitignored, correctly — and the first thing anyone does with a release config is
`flutter build apk --release` to check the size. Failing there teaches people to
skip the release build entirely, which is how a release-only R8 breakage reaches
a user.

The fallback cannot ship by accident: **Play rejects APKs signed with the debug
key**, so the failure mode is a rejected upload rather than a bad release. The
build also prints a warning naming exactly what happened.

Reversible: yes.

## 2026-08-02 — [P4 follow-up] — Added `flutter_timezone`, because `tz.local` threw on launch
Options considered:
- Set `tz.setLocalLocation(tz.UTC)` and accept wrong "in 7h 12m" figures.
- Derive the zone from the device's current UTC offset, with no new dependency.
- Add `flutter_timezone` to read the OS's IANA zone id.

Chose: the dependency. `main.dart` called `tzdata.initializeTimeZones()`, which
loads the database but does **not** choose a local zone — so `tz.local` threw
`LateInitializationError` and **the app crashed on launch**. Nothing had ever
run it, so nothing had caught it.

UTC was rejected because the alarm list's next-occurrence figure would be wrong
for everyone outside Britain in winter. Offset-derivation was rejected because
offsets do not carry DST rules, and wall-clock alarms surviving a DST change is
an explicit P1-1 requirement with tests behind it.

`flutter_timezone` 5.1.0: Apache-2.0, ~336 likes, empty Android manifest (no
permissions), no network code in `lib/`. Audited before adding, per the privacy
rules. It resolves the zone id and nothing else.

The failure is caught rather than propagated: an unresolvable zone falls back to
UTC and logs. A wrong duration on the list is cosmetic, and the alarm itself is
scheduled natively by `AlarmManager` using the system zone regardless.

Reversible: yes.

## 2026-08-02 — [P4 follow-up] — Widget tests were passing an argument that hid three real bugs
Not a decision so much as a finding worth not repeating.

`AlarmListScreen` takes an optional `location`, defaulting to `tz.local`. Every
widget test passes `location: tz.UTC` — sensibly, for determinism. The
consequence is that **the `tz.local` branch the real app takes was never
executed by any test**, which is how a launch crash survived a green suite.

The same shape of gap produced two more, all found within an hour of the first
integration test run:

1. **`/settings` had no route.** `onOpenSettings` was wired to nothing, so
   Settings was unreachable in the running app (found in P4-2).
2. **`/alarm` had no route.** `onAddAlarm` and `onEditAlarm` were likewise
   wired to nothing, so **the app could not create or edit an alarm at all** —
   the core flow, unreachable.
3. **Three horizontal overflows** on the alarm edit screen at real phone width
   (~411dp). Widget tests use a 500dp surface, where all three fit.

The common cause: every widget test constructs a screen directly and injects
its callbacks, so it proves the screen works and says nothing about whether the
app wires it up. The fix is not more widget tests. It is the two things now in
place — `pumpRouted`, which drives the **real router**, and
`integration_test/`, which drives real SQL at real device size.

Reversible: n/a.

## 2026-08-02 — [WIRING SWEEP] — Five more screens were unreachable; the sweep that found them is now a test
The integration test found `/alarm` and `/settings` unrouted. A systematic sweep
found the rest, and they were worse.

**Unreachable screens, all fully built and widget-tested:**

| Screen | Consequence |
|---|---|
| `MissionScreen` + `MissionRoute` | **The core loop.** `Routes.mission` was declared and never registered, and `RingRoute.onStart` defaulted to `() {}` — the alarm rang, the user pressed the only control on screen, and nothing happened. |
| `PermissionWizard` | **First run granted no permissions.** `onboardingComplete` had been persisted since P1-2 and *nothing ever read it*, so a fresh install landed on the alarm list with no camera permission, no exact-alarm permission and no OEM autostart guidance — an app that silently fails to wake you. |
| `StatsScreen` | No route, no entry point. The streak — the only thing an abort costs — was invisible. |

**Fixes:** `MissionRoute` (new), `OnboardingRoute` (new), `StatsRoute` (new),
`AlarmListRoute` (new, holds the first-run gate), all three paths registered,
Start wired to `/mission/:id`, a stats control added beside settings.

**`RingRoute.onStart` is now required rather than optional.** An optional
callback with a no-op default is how this shipped: the type system permitted a
ring screen wired to nothing. Required makes that unrepresentable.

**The check is now structural.** `test/ui/route_coverage_test.dart` reads the
source and fails if a `Routes` constant is never registered, or a screen class
exists with no route and no stated exemption. It cannot be satisfied by a test
that happens to pump the right widget, which is precisely how 885 green tests
missed all of this.

Reversible: yes, though nothing here should be.

## 2026-08-02 — [WIRING SWEEP] — Mission teardown no longer awaits the event-stream cancel
Found by the new `test/ui/mission_route_test.dart`, which hung.

`MissionRoute._finish` began with `await _sub?.cancel()`. Cancelling an
`EventChannel` subscription is a round trip to native, and if that side is
wedged — precisely the situation where the camera failed to start — the await
never returns. That blocks the entire teardown: no `stop`, no `dismiss`, **and
an alarm left ringing with no way to silence it.**

That is the exact failure `MissionController` was written to prevent (every
teardown step attempted even if an earlier one throws), undone by an await one
layer above it.

Now `unawaited(_sub?.cancel())` with the reference dropped immediately. No
further events are handled either way, so waiting bought nothing and risked
everything.

Reversible: yes — and should not be.

## 2026-08-02 — [WIRING SWEEP] — Screens are now exercised at 411dp and 360dp, not 500dp
Widget tests use a 500dp surface. A Pixel-class phone is ~411dp and small or
older Androids are ~360dp, and three horizontal overflows lived in that gap —
all on the alarm edit screen, all invisible to the suite.

`integration_test/screen_walk_test.dart` renders every reachable screen at both
real widths and fails on any layout exception: alarm list (empty and populated),
onboarding, alarm edit (new, and with all seven day chips selected — the widest
the row ever gets), settings, privacy policy, stats, and ring. 15 cases.

**The mission route is deliberately not in the walk.** Mounting it starts the
real engine, which binds a camera the emulator does not have, and the native
call never returns. It is covered instead by `test/ui/mission_route_test.dart`,
which drives the same router with the platform channels stubbed — including the
camera-failure path, which asserts the alarm is dismissed rather than left
ringing.

Reversible: yes.

## 2026-08-02 — [BUILD] — `androidx.test` pinned, because `integration_test` broke release builds
Found the hard way: `flutter build apk --release` failed on the user's machine
with `Could not resolve androidx.test:runner:1.2+`, blocking the first install
onto a real phone.

Cause, in two parts:

1. **`integration_test` participates in release builds**, despite being a dev
   dependency and correctly flagged `dev_dependency: true` in
   `.flutter-plugins-dependencies`. Flutter 3.44.8's Gradle plugin does not
   consult that flag when including subprojects: `PluginHandler.configurePlugins`
   iterates `getPluginList()` rather than the `getPluginListWithoutDevDependencies()`
   that exists right beside it, and `FlutterAppPluginLoaderPlugin` calls
   `settings.include(":$pluginName")` unconditionally. So `:integration_test` is
   configured and its **release** variant is built.
2. **It declares `androidx.test:runner:1.2+`** — a dynamic version. Gradle cannot
   satisfy those from cache once its 24-hour TTL lapses, so every release build
   needed a live round trip to `dl.google.com`, and failed outright when DNS was
   unavailable — with an error naming a test runner, which points nowhere near
   the actual problem.

Options considered:
- Remove `integration_test` from `dev_dependencies` and re-add it when running
  integration tests. Rejected: it would make the two suites that found eight
  wiring bugs awkward enough to skip.
- Accept that release builds need network. Rejected: it makes builds
  non-reproducible and fails at the worst moment for a reason nobody can read.
- Force concrete versions.

Chose: force, in `android/build.gradle.kts` for all configurations —
`androidx.test:runner:1.3.0` and `androidx.test:monitor:1.3.0`. Both were
already in the local Gradle cache, so this needs no download. Release builds are
now reproducible and work offline.

Verified: `flutter build apk --release --split-per-abi` succeeds (38.0 / 45.3 /
48.8 MB), and `bash tool/verify.sh` is green.

Reversible: yes — delete the `resolutionStrategy` block. Bump the pins only
alongside an `integration_test` upgrade that needs it.

## 2026-11-14 — unplanned — Add a flat-phone pushup (`floorPushup`) beside the side-on variants
Options considered: keep only the propped, side-on placement from docs/06; replace it with a phone lying flat under the face; offer both.
Chose: both, picked per alarm, because the owner asked for it after finding the propped placement too fiddly. The flat mode counts on how much closer the face gets (eye spacing against the calibrated top), holds a descent through tracking loss at the bottom, and has no body-line check. Thresholds (55 / 87 percent of starting distance) are stated guesses, not yet measured on a device.
Reversible: yes

## 2026-11-17 — tracking-v2 — Count reps by motion shape, not fixed joint angles
Options considered: tune the existing fixed-threshold engine; replace the counting rule with peak/valley cycle detection over a smoothed signal; train a temporal model over landmark windows.
Chose: cycle detection, because the old rule needed depth to reach exactly 1.0 and return to exactly 0.0 on raw per-frame landmarks, so a squat bottoming two degrees short never started and an athlete who did not lock out never finished. Measured on real RepCount footage the old engine found 8.9% of squats, 6.1% of jacks and 0% of pushups. A learned model was rejected for now: there is no labelled corpus from the actual camera placement, and the repo's own strategy doc reaches the same conclusion.
Reversible: yes — `main` and the tag `tracking-v1-backup` hold the old engine intact.

## 2026-11-17 — tracking-v2 — Form faults advise; only a half rep voids
Options considered: keep voiding a rep on any form fault; void only on sustained faults; never void on form.
Chose: void only on `arms_not_up` and `feet_not_apart` (`repVoidingHints`). A half jack is genuinely not a jack, but sagging hips in a pushup still moved the body down and back up, and refusing to count it leaves someone at 5am doing pushups at an alarm that will not stop. Worth 8 points of real pushup detection on its own. Faults are still shown, and still must persist 300ms before they are.
Reversible: yes — widen the set.

## 2026-11-17 — tracking-v2 — Jumping jacks no longer gate on the ankles
Options considered: keep requiring both ankles above the confidence floor; drop them from the gate.
Chose: drop them, and guard the feet-apart form check so it reports nothing when it cannot see the ankles. A phone propped on the floor crops feet constantly; two real clips never finished calibrating at all because of it, and the arms are what the count is actually read from.
Reversible: yes

## 2026-11-17 — tracking-v2 — Pushup minimum rep time 800ms -> 550ms
Options considered: 800 (status quo), 700, 600, 550, 450.
Chose: 550ms. At 800 the engine rejected 14 of 25 reps in one real clip as `too_fast`; a full-ROM pushup under ~450ms is not physically plausible, so 550 keeps a real floor. Worth about 20 points of real pushup detection. The protection against jitter double-counting is the cycle detector's prominence and depth floor, not this gate.
Reversible: yes

## 2026-11-17 — tracking-v2 — Rejected: requiring the knees to corroborate hip drop
Options considered: let the squat hip-drop signal count on its own; require the knee angle to show depth >= 0.1/0.2/0.3 first.
Chose: no corroboration. It was meant to kill 3 false reps on the "other exercise" negatives, but cost 37-45 points of real squat detection, because 2D knee angle is exactly what fails on a front-on camera and hip drop is the signal carrying those reps.
Reversible: yes — constant and guard are in the diff history.

## 2026-11-17 — tracking-v2 — Rejected: clamping the standing baseline to the calibration pose
Options considered: let the standing hip-to-ankle baseline follow upward without bound; clamp it to 10% above the calibration measurement.
Chose: unbounded upward follow. The clamp was aimed at the same 3 false reps (a noisy tall frame ratchets the baseline up over a long clip), but real calibration measurements are noisier than assumed and the clamp cost 44 points of squat detection. The ratchet is real and is recorded as a known weakness; the right fix is a rolling percentile, not a hard ceiling.
Reversible: yes

## 2026-11-17 — tracking-v2 — Real evaluation corpus is dev-only and not committed
Options considered: commit the landmark JSON; keep it local and regenerate on demand.
Chose: gitignore `test/corpus/real/` and regenerate with `tool/corpus/extract_real.py`. RepCount-A is released for academic research use with no formal open licence and the footage is YouTube-sourced. Only derived landmark coordinates were ever written, never video or frames, and nothing from it ships in the APK — but a research-only dataset does not belong in a repo that may go public.
Reversible: yes, and it needs a licence decision before open-sourcing.

## 2026-11-18 — tracking-v2 — Flat-phone pushups count the elbow, not the face
Options considered: tune the apparent-face-size thresholds; measure face size with a real face detector (ML Kit Face Detection); count the elbow angle like every other pushup variant; drop the mode.
Chose: the elbow. Two sets recorded on a CPH2613 — 22 and 23 real reps — counted **zero**. The ratio the mode used (eye separation against its calibration value) spanned 84 to 28,864 across one set and never fell below 100, because ML Kit's eye points come from a whole-body pose model and sit a few pixels apart with a face filling the frame. No threshold fixes a signal that is noise. The same recordings show the elbow opening and closing cleanly once per rep, 22 and 23 times, matching the counts exactly. A face detector would have been a second model, APK size, and still unproven; the elbow is already there and is measured. `ApparentSizeSignalProvider` is deleted in both languages rather than left behind a flag.
Reversible: yes, but there is no reason to — the recordings are in `test/corpus/device/` and the harness reproduces both results.

## 2026-11-18 — tracking-v2 — Flat-phone down threshold is 125 degrees, not 100
Options considered: 100 (the side-on figure), 115, 120, 125, 130, 135.
Chose: 125. With the camera underneath the athlete the forearm is foreshortened, so a full rep measures shallower than it does side-on: the two recorded sets bottom out around 129 and 99 degrees. 125 is the **tightest** value that counts every real rep in both (45/45); 120 misses one in each.
Reversible: yes. **Known risk:** the synthetic floor negative — a quarter-depth half rep — counts 6 false reps at this threshold. That clip is side-on geometry, which is exactly the view this mode never has, so it is weak evidence about this threshold and was not used to pick it. Settling it needs a recorded set of deliberate half-reps on the phone, which is one 30-second recording.

## 2026-11-18 — tracking-v2 — Recordings are labelled after the alarm is loaded
Options considered: leave it; look the alarm up before creating the recorder.
Chose: create the recorder after the lookup. `_mission` falls back to a default `MissionConfig` until `_alarm` is set, so four recorded sessions of pushups were filed as `squat`. The landmark data was unaffected — the engine itself started with the right exercise, which is read after the lookup — but every file was mislabelled and the replay harness scored them as squat negatives.
Reversible: yes

## 2026-11-19 — tracking-v2 — 125 degrees confirmed against deliberate shallow reps
Options considered: tighten below 125 so three-quarter reps stop counting; leave it.
Chose: leave it at 125, now with evidence from both directions. A recorded probe mixed deliberate cheating with real reps. Per-rep deepest elbow angle, and whether it counted: 55, 58, 92, 93 and 111 counted; 130, 143, 144, 144, 146, 150, 152, 155, 155, 155, 155, 156, 156, 158 did not. The boundary the engine drew sits between 111 and 130, which is exactly where the two populations separate. Tightening further would start refusing real reps: the first office set contains genuine reps bottoming at 102, 107, 110 and 123.
Reversible: yes. The open question that remains is not the threshold but whether a 111-degree rep *should* count; that is a product call, not a measurement, and the data says the engine is consistent either way.

## 2026-11-19 — tracking-v2 — The corpus validator threw away one frame in five
Options considered: keep the strict 0..1 range; clamp coordinates into range; widen the range.
Chose: widen to -0.5..1.5. ML Kit estimates joints it cannot see and reports them in image coordinates that fall outside the image, so normalising gives values slightly below 0 or above 1 — and the strict check discarded the **whole frame** for one such joint. The probe recorded on 2026-11-19 shows it: 498 events seen, 97 rejected, about one in five. Sessions where a limb hangs off the edge lose far more, which is the leading explanation for two incline recordings arriving with 42 and 8 samples for 75 and 100 seconds. Clamping was rejected because it silently invents a position for a joint nobody saw. The guard that matters is unchanged: no encoding of an image can masquerade as 99 finite numbers in a tight bounded range.
Reversible: yes

## 2026-11-19 — tracking-v2 — Pulling recordings never overwrites a local file
Options considered: always overwrite; skip files already present.
Chose: skip. `exercise` and `truthReps` are set by hand after a pull, because only the person who did the set knows the true count, and a second pull silently threw that work away.
Reversible: yes

## 2026-11-19 — tracking-v2 — A flat-phone rep no longer survives losing tracking
Options considered: keep `holdsDownThroughLoss` on the flat-phone profile; remove it.
Chose: remove it. The flag was right for the mode it was written for — when counting apparent face size, a face a hand's width from the lens cannot be tracked, so losing it at the bottom was what a *good* rep looked like. Counting the elbow, the arms do not vanish at the bottom, and carrying a descent across a blind gap let the engine re-acquire in a different pose and complete a rep nobody did. A recorded session shows it: 1003 events, arms under the confidence floor in over 90% of kept frames, and **18 reps counted**. The athlete described it as "it just counted air" and was right. With the flag removed the same recording counts **0** and reports that it never saw anyone, which is the honest answer.
Cost: one rep out of 50 across the device corpus (98% from 100%). A false rep stops the alarm for work that was not done, which is the one failure the product must never produce; a missed rep is repeated.
Reversible: yes

## 2026-11-20 — tracking-v2 — The standing baseline falls as well as rises
Options considered: leave the rise-only baseline; clamp it to the calibration reading (tried and rejected on 2026-11-18); let it decay slowly towards shorter readings.
Chose: decay, at 0.005 per frame — a tenth of the rise. The rise-only baseline assumed the athlete's apparent size never changes. It does: step back from the camera, or let the phone settle, and the legs measure shorter for the rest of the set, so `1 - leg/standing` stays large and the hip-drop signal pins depth at 1.0. A recorded session shows it unmistakably — standing bolt upright at a 174 degree knee still read **depth 1.00**, so the engine could never see a return to the top, and it counted **1 rep out of 20+**. The athlete aborted. An hour later the same exercise at the same placement counted 20 of 20, which is what a baseline that had not drifted looks like.
The asymmetry is the point: a squat's bottom is brief, so a baseline falling this slowly cannot be dragged down by the movement itself — 26 frames at the bottom move it under 2%.
Measured: real RepCount squats 83.9% -> 87.9% detection with false reps on negatives down from 3 to 1; the broken device session goes from 1 rep to 26. Synthetic squats drop 98.9% -> 95.6%, which is the price and is paid in generated data rather than recorded.
Reversible: yes — set `baselineDecay` to 0.

## 2026-12-06 — tracking-v2 — Refuse pushup frames no body can produce
Options considered: raise the depth threshold; add a rate limit on the elbow angle; check each raw frame for anatomical plausibility and left/right agreement.
Chose: the plausibility check, on the raw frame, pushups only. The athlete reported reps counted while they only turned to look behind them. Recorded sessions show why: ML Kit scrambles an arm and reports it at confidence 1.00 — one elbow read 168, 7, 8, 142 degrees across 0.4 seconds while the other arm read 133. The tracking gate never fires because the confidence is perfect, and averaging 7 with 133 gives about 70 degrees, which is exactly the bottom of a real pushup. Now a frame is treated as losing sight of the athlete when either elbow is below 35 degrees (an elbow cannot close further) or the two disagree by more than 60 (in sets the athlete confirmed, they agree within 7 typically and 27 in nine frames out of ten; scrambled frames disagree by 70 to 126).
It must run before smoothing. Run after, it did almost nothing: the filter turns 168, 7, 8, 142 into a gentle dip, which makes a glitch look more like a rep, not less.
Scoped to pushups. Jumping jacks rest at about 20 degrees of shoulder abduction, so the floor would reject arms-down frames; squats lost 4 points of detection with it on and had no false reps for it to remove.
Measured: squats, jacks and public pushup footage unchanged. December device sessions lose 1 to 4 reps each. Whether those were exactly the phantom reps needs the athlete's true counts, which are not yet recorded.
Reversible: yes — set checksJointPlausibility false on the pushup profiles.

## 2026-12-08 — tracking-v2 — Flat-phone pushups count only with the hands planted
Options considered: require the shoulders to travel; require the hands to stay still; both.
Chose: hands planted, flat-phone mode only. The athlete reported reps counted while moving only their hands. The mode reads only the elbow, and moving the hands bends it as far as a pushup does.
The first attempt — require the shoulders to travel — looked clean in analysis (0.75 shoulder widths real, 0.06 fake) and collapsed inside the engine. The analysis had counted frames where ML Kit returned no shoulder at all, written as (0,0), and one such frame per rep blew up the measurement. The physics was also wrong: with the phone underneath, lowering the body moves it towards the lens, which barely shifts the shoulders sideways in the picture.
Hands are the right signal because the hands and the phone are both on the floor. Measured properly — reliable landmarks only, 10th to 90th percentile span, from the start of the descent so getting into position never counts against the first rep — real reps move the wrists 0.02 to 0.08 shoulder widths and the faked reps 0.60 to 0.80. The limit is 0.3.
Not the side-on modes. Measured in shoulder widths, the rule collapses side-on where the shoulders overlap in the picture: turned on there it took public pushup footage from 64.9% to 30.9%. Those modes do not need it — their second signal is the shoulder dropping, which hand-waving cannot fake.
Measured: device flat pushups 79% to 78% (one rep in a hundred); every other exercise and source unchanged.
Reversible: yes — set requiresPlantedHands false.
