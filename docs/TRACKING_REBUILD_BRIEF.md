# Tracking rebuild brief

This is a briefing for an engineer (human or model) picking up one job: make
Reveille's exercise tracking count reps reliably. It was written on 2026-11-17
from the code at commit `6eef9e6`. If the tree has moved since, the code wins
over this document; check `git log` first.

Part 1 is context. Part 2 is the task.

---

# Part 1: Context

## What the app is

Reveille is an Android alarm clock (Flutter UI, Kotlin native layer) whose alarm
keeps ringing until the user has done a set number of exercise reps in front of
the phone camera. There is no snooze button. The camera is the only judge.

The user is half asleep, at 5am, often in poor light, with the phone propped
against something on the floor or a shelf. That is the operating condition the
tracker has to work in, and it is harsher than a gym demo.

Five exercises: squat, jumping jack, pushup, knee pushup, incline pushup.

The product makes two promises that constrain every technical choice:

- **Nothing leaves the phone.** The app has no `INTERNET` permission at all, and
  a build check fails if one appears. No analytics, no crash reporting, no
  server. Any model must be bundled in the APK and run on-device.
- **No camera frame is ever written to disk.** Only landmark coordinates may be
  stored, and only in debug builds.

Why counting quality matters so much here: a missed rep means a person doing
extra squats while an alarm screams at them, and they will uninstall. A false
rep means the alarm stops and they go back to bed, which defeats the product.
Both errors are bad. The current code treats false positives as the worse of
the two.

Full detail: `docs/01_PRODUCT_SPEC.md`, `docs/02_ARCHITECTURE.md`.

## How tracking works today

### The pipeline

```
CameraX ImageAnalysis (480x640, keep-only-latest, single analysis thread)
  -> ML Kit Pose Detection, ACCURATE model, STREAM_MODE
       (com.google.mlkit:pose-detection-accurate:18.0.0-beta5)
  -> 33 landmarks, each reduced to (x, y, confidence), normalised 0..1
       confidence = ML Kit's inFrameLikelihood
  -> RepStateMachine (Kotlin), one frame at a time
  -> events over a Flutter EventChannel, throttled to 10 Hz
       (rep and complete events are never throttled)
  -> Flutter UI: skeleton overlay, count, hint text, per-rep sound
```

The counting logic runs natively in Kotlin. Camera frames never cross into
Dart; only events and the 33 landmarks do.

### Two implementations that must agree

The rep engine exists twice:

- **Dart, the reference:** `lib/domain/rep/` (pure Dart, no Flutter imports).
- **Kotlin, what actually runs on the phone:**
  `android/app/src/main/kotlin/dev/reveille/mission/RepStateMachine.kt` (846
  lines, a hand port) plus `RepEngine.kt` and `PoseAnalyzer.kt`.

`test/fixtures/rep_parity.json` is a set of synthetic landmark sequences with
expected rep counts and hints. Both implementations run against it and must
produce identical output. It is regenerated with
`dart run tool/generate_parity_fixture.dart`. Any change to counting behaviour
has to land in both languages and in the fixture, or the suite goes red.

### The state machine

`lib/domain/rep/rep_state_machine.dart`. Phases:
`idle -> calibrating -> ready -> down -> up -> ... -> complete`.

Per frame:

1. **Tracking gate.** Take the minimum confidence across every landmark the
   exercise requires. If it is below the profile's floor (0.5 for squats and
   jacks, 0.4 for pushups), drop the frame, emit `out_of_frame` or `no_person`,
   and if a rep was in progress, cancel it.
2. **Calibration.** Before counting, the user must hold a fully visible, stable
   starting position for 1500 ms (`calibration.dart`). Pushups add placement
   checks: body roughly horizontal, big enough in frame, not viewed head-on.
3. **Depth.** A `SignalProvider` turns the frame into one number, `depth`,
   where 0.0 is the top of the rep and 1.0 is the bottom.
4. **Transitions.** `depth >= 1.0` enters `down`. `depth <= 0.0` after that
   counts a rep, provided the rep took between `minRepMs` and `maxRepMs` and no
   form fault was seen at any point during it.

### How each exercise produces `depth`

All thresholds live in one block in `lib/domain/rep/exercise_profile.dart`.

**Squat.** Knee angle (hip-knee-ankle), left and right averaged. 160 degrees or
more is the top, 100 degrees or less is the bottom, linear in between, clamped.
Form check: shoulder-hip-knee angle on the left side, to catch folding forward.

**Jumping jack.** Shoulder abduction (hip-shoulder-wrist), left and right
averaged. 30 degrees is arms down, 140 is arms up. Form check catches half
jacks: both wrists above the nose but ankles not at least 1.3 shoulder-widths
apart, or the reverse.

**Pushups (all three variants).** Different approach, described in
`docs/06_PUSHUP_STRATEGY.md`, which is required reading:

- *Side lock* (`side_lock.dart`): during calibration, pick whichever arm/leg
  chain has higher mean confidence and use only that side for the session.
- *Signal fusion* (`signal_fusion.dart`): two depth estimates, combined with
  confidence weighting.
  - A. Elbow angle (shoulder-elbow-wrist): 155 degrees top, 100 bottom.
  - B. Shoulder drop: how far the shoulder has moved down in the image since
    calibration, divided by shoulder-to-hip distance. 0.45 torso lengths is
    treated as a full rep.
  - If A and B differ by more than 0.45, the frame is refused with
    `signals_disagree`.
- Form check: shoulder-hip-knee body line within 25 to 35 degrees of straight,
  reported as `hips_sagging` or `hips_piking`.

### Supporting pieces already built

- **Tuning HUD** (debug builds): shows fps, depth, every gate's pass/fail,
  per-landmark confidence, locked side, both pushup signals.
- **Corpus recorder** (`lib/data/corpus_recorder.dart`, debug builds): saves
  landmark sequences as JSON with a human-tapped ground-truth rep count per
  frame. Format per frame: `{t, lm: [x,y,conf]*33, truth, engine}`.
- **Personal calibration** (`personal_calibration.dart`): derives per-user
  thresholds from a few recorded reps.
- **Resolution governor** (`AnalysisResolution.kt`): steps analysis resolution
  down if fps stays under 15.

## What is known to be weak

These are read directly off the code. None of them is a guess about behaviour
on a device; each is a property of the implementation.

1. **Every threshold is an untested guess.** The profile file says so in its own
   header. At the time of writing, no value had been tuned against a real
   recording, because the engine had never run on a physical phone.
2. **No temporal smoothing anywhere.** Raw per-frame landmarks go straight into
   angle maths and threshold comparisons. ML Kit landmarks jitter by several
   degrees frame to frame, more in low light.
3. **Depth must hit both ends exactly.** A rep needs `depth >= 1.0` and then
   `depth <= 0.0` on clamped values. A squat that bottoms at 102 degrees instead
   of 100 never enters `down`. A user who does not fully lock out never
   completes the rep.
4. **One bad frame cancels a rep.** If any required landmark dips under the
   confidence floor for a single frame while in `down`, the rep is discarded.
   There is no grace window.
5. **One bad frame voids a rep on form.** A form hint on any single frame
   between descent and return marks the whole rep as broken.
6. **The tracking gate contradicts the side lock.** Pushup profiles require
   landmarks on *both* sides, and the gate takes the minimum across all of
   them. The far side, which the side lock exists to ignore, can still fail
   the frame.
7. **Left/right averaging for squats and jacks.** From any view that is not
   square-on, one side is partly hidden and its angle is unreliable, and it is
   averaged in at full weight. The squat form check reads the left side only,
   whichever way the user faces.
8. **Angles are 2D projections.** A knee angle measured in the image plane
   depends on where the camera is. The same squat reads differently from the
   front, the side and a diagonal. ML Kit also returns a z coordinate; the
   engine discards it.
9. **`inFrameLikelihood` is not visibility.** It estimates whether a landmark is
   inside the frame, not whether it is occluded. An occluded joint can score
   high and be wrong.
10. **The pushup baseline is a single frame.** Shoulder height at the instant
    calibration completes becomes the reference for the whole set. If the user
    shifts or the phone settles, signal B drifts and starts disagreeing with A.
11. **Timestamps are taken when the result arrives**, with
    `System.currentTimeMillis()`, not when the frame was captured. Inference
    latency varies, so rep timing is noisier than it needs to be.
12. **The pose model is a beta artefact** (`18.0.0-beta5`) and is trained mostly
    on upright people. Prone bodies are out of distribution for it.

## What is not known

- How the tracker actually fails on a real phone, exercise by exercise. See
  "Reported symptoms" below, which the product owner fills in.
- Real fps on the target hardware (Redmi Note class). The budget is 15 fps.
- Whether a different pose model would do better in this app's conditions.

## Reported symptoms

*(Product owner: replace this paragraph with what you actually saw. Which
exercise, what you did, what the app did. For example: "squats: counts about 6
of every 10", "pushups: stuck on 'get into position' forever", "jumping jacks:
double counts". Two or three plain sentences per exercise is enough, and it is
the single most useful input in this whole document.)*

If the paragraph above is still the placeholder, the only report is the
owner's summary: tracking across the exercises is "really bad". Proceed on
that and on the weaknesses listed above; do not wait for more detail.

## Hard constraints

These are product requirements. A solution that breaks one is not a solution.

- No `INTERNET` permission, no network calls, no SDK that phones home.
  `tool/check_privacy.sh` enforces this.
- No image, frame or video written to disk, ever. Landmarks only.
- No AGPL or other copyleft dependency. That rules out Ultralytics YOLO. ML Kit
  and MediaPipe (Apache-2.0) are approved. Anything else needs its licence
  checked and logged in `DECISIONS.md` and `docs/LICENCES.md`.
- Frames and image bytes never cross the platform channel.
- At least 15 fps on mid-range hardware, under 200 ms from movement to count,
  under 3% battery per 60-second mission.
- Release APK is 42.9 MB against a 45 MB target for arm64. There are about 2 MB
  of headroom unless something else is removed.
- `bash tool/verify.sh` must exit 0: zero analyzer issues, formatted, all Dart
  and Kotlin tests green.
- Repo rules in `CLAUDE.md` apply: `lib/domain/` stays pure Dart, files under
  300 lines, no hardcoded strings or tokens in widgets, decisions logged in
  `DECISIONS.md`.

## Accuracy targets

From the product spec, measured on recorded sequences:

| Exercise | Reps detected | False positives |
|---|---|---|
| Squat, jumping jack | 95% or more | under 5% |
| Pushups, at the enforced placement | 90% or more | under 5% |

---

# Part 2: The task

You have a limited window, roughly one to two hours, to replace the weakest
part of this app with something that works. Spend it on the counting, and
nowhere else.

## What I want

A rep tracker for all five exercises that a sleepy person can rely on: it counts
the reps they do, does not count reps they did not do, and tells them
specifically what is wrong when a rep does not count.

You are free to change anything about how reps are detected. The current design
(fixed angle thresholds on raw per-frame landmarks) is a first draft written
without a device, and you should not feel bound to it. Keep what is sound,
replace what is not. Rewriting the engine is in scope. So is changing the pose
model, if you can show it is worth the size and the risk.

Use the internet freely for research: papers, public pose and exercise datasets,
how production rep counters handle this, MediaPipe and ML Kit documentation,
signal-processing references. The constraint is on the app, which must stay
offline. Your development process has no such limit.

## You have full control

The owner has handed this over completely and does not want to be consulted.
Do not ask for permission, confirmation or a choice between options. Decide,
log the decision in `DECISIONS.md`, and keep going until the work is done. You
may install tools and packages on this machine, download datasets, write and
run training or evaluation scripts, build and train a model if the evidence
says one is warranted, and restructure the tracking code however you see fit.

The only things you may not do are the ones under "Hard constraints" in Part 1.
Those are promises the product makes to its users, and full control over the
build does not extend to breaking them.

If something would normally need the owner (a phone to record on, a login), do
not stop and wait. Check whether you can do it yourself, for example a device
on `adb devices` or an emulator; if you cannot, take the best path that needs
no one, note in the final report what the missing input would have bought, and
carry on.

## Use every tool you have

This machine has a large set of skills, subagents and browser tools installed.
Use them wherever they make the result better; the owner explicitly wants the
full toolkit brought to bear, not a single-threaded effort. The list of skills
in your own session is the source of truth for what is installed here, so read
it before you start. The ones most likely to matter:

- **Research.** Browse with the gstack `/browse` skill or the `playwright-cli`
  skill to read papers, dataset pages, documentation and reference
  implementations. Run several research threads in parallel with subagents
  (pose-model options, public datasets and their licences, rep-counting
  methods) and bring back conclusions, not page dumps.
- **Building.** `superpowers:test-driven-development` or `mattpocock-skills:tdd`
  for the engine changes, since the replay harness and the parity fixture make
  this work naturally test-first. `superpowers:dispatching-parallel-agents` or
  a workflow when pieces are independent, such as the harness, the Dart engine
  and the Kotlin port.
- **Debugging.** `superpowers:systematic-debugging` or gstack `/investigate`
  when a number moves the wrong way. Find the cause before changing a
  threshold.
- **Checking your own work.** gstack `/review` or the `code-review` skill on
  the diff before you call it done, `superpowers:verification-before-completion`
  before any claim that something passes, and gstack `/health` for an overall
  read.
- **Planning.** gstack `/plan-eng-review` if you want the design challenged
  before you commit an hour to it.

Skills that would stop to interview the owner (brainstorming, office-hours)
are the exception: skip their question steps and answer from this brief.
Do not let process eat the window. A skill earns its place when it finds a
bug or saves you time, and the measure of this job is the before and after
table, not the number of skills invoked.

## How I would approach it

This is my reasoning, offered so you can disagree with it where you know better.

**Measure before you change anything.** Today there is no way to tell whether a
change made tracking better or worse except by doing squats in front of a
phone. Build a replay harness first: a command that feeds recorded landmark
sequences (the corpus recorder's JSON format) through the engine and reports,
per exercise, reps detected, reps missed, false reps and count latency. Then
every later change is a number going up or down. Without this, the rest is
guesswork with better vocabulary.

**Get real data if you can.** Look for recordings already on this machine
first (the corpus recorder's JSON files), then check `adb devices`: a phone
that is attached may hold recorded sets you can pull. Do not wait for anyone
to record new ones. Where real recordings are missing, build the evaluation
set from public exercise video and pose-sequence datasets with licences that
permit it (you can run a pose model over public video on this PC to get
landmark sequences), plus synthetic sequences with realistic noise, dropout
and camera-angle variation added. Include negatives: half reps, slow reps,
walking in and out of frame, a person just standing there. Be
explicit in your report about which kind of data each number came from. Numbers
from synthetic data alone are weak evidence and should be labelled that way.

**Fix the signal before reaching for a learned model.** With one to two hours
and little or no labelled data, training a classifier is unlikely to beat good
signal processing, and the repo's own strategy document reaches the same
conclusion. The list of weaknesses in Part 1 points at the likely wins:

- Smooth landmarks or derived signals with a low-latency filter (the One Euro
  filter is the usual choice for pose) before any threshold sees them.
- Count from the shape of the motion rather than fixed absolute angles: track
  each user's own top and bottom during the set, and detect a cycle by
  peak and valley with a minimum prominence and hysteresis. Fixed angles should
  become a sanity floor, not the trigger.
- Make the gates tolerant of brief dropouts: a short grace window instead of
  cancelling a rep on one bad frame, and form faults that must persist for
  several frames before they void a rep.
- Gate on the landmarks the exercise actually reads on the side it actually
  reads them from, and weight left and right by confidence instead of
  averaging blindly.
- Use quantities that survive a change of camera position: ratios against torso
  or limb length, and ML Kit's z where it proves trustworthy.
- Use capture timestamps.

If, after that, you have evidence that the pose model itself is the ceiling
(for pushups especially), evaluate MediaPipe Pose Landmarker, which reports
per-landmark visibility and 3D world landmarks. Weigh it against the APK size
headroom and the time left. A small temporal model over landmark windows is a
legitimate later step once a labelled corpus exists; if you conclude it is the
right next move, leave the harness and data format ready for it and say what
data it needs.

**Keep the false-positive bias.** Where a trade-off exists, lean toward not
counting a rep that did not happen. But a tracker that refuses real reps is
also a failure, and the owner's verdict on the current one is that it is
really bad, so move the balance point deliberately and show the numbers.

## What has to stay true

Everything under "Hard constraints" in Part 1. In particular the Dart and
Kotlin engines must still agree and the parity fixture must be regenerated to
match; if you conclude that maintaining two hand-written copies is itself a
source of bugs, say so and propose what to do about it, but do not leave them
diverged.

Do not weaken a test or a lint to get a pass. If a test asserts old behaviour
you have deliberately changed, update it and say which ones and why.

## What I want back

1. Working code, with `bash tool/verify.sh` green and a debug APK that builds.
2. The replay harness, with a one-line command to run it.
3. A before and after table from the harness, per exercise: detection rate,
   false-positive rate, and what data each row was measured on.
4. A short account of what you changed and why, and what you tried that did
   not help.
5. A plain statement of what is still unverified on a real device, and the
   three things you would do next with more time.
6. Entries in `DECISIONS.md` for each significant choice, and `PROGRESS.md`
   updated.

Work on a branch named `tracking-v2`, one commit per logical change, and push
that branch to `origin` as you go so the work is backed up. Leave `main`
untouched: it is the last known-good build, and the owner will want to try
`tracking-v2` on a phone before it replaces anything.

If you hit a decision that the brief does not settle, make it, log it in
`DECISIONS.md` and carry on. Do not stop to ask.
