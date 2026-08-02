# Reveille

An alarm that stops when you've done the reps. Free, no ads, no accounts, no
network permission.

Set an alarm. When it rings there is no snooze — only a camera and a rep
counter. Do your squats, jumping jacks or pushups, and the alarm stops. Get back
into bed, and it doesn't.

**Android only in v1.** iOS is deferred, not cancelled — see
[Known limitations](#known-limitations-stated-honestly).

---

## Build it

Requires **Flutter 3.44+** and the Android toolchain. There is no backend to
run, no API key to obtain and no `.env` to fill in — a clone builds as-is.

```bash
flutter pub get
flutter run                                  # debug, on a connected device
```

Release:

```bash
flutter build appbundle --release            # this is what Play takes
flutter build apk --release --split-per-abi  # per-device APKs, for sideloading
```

Release signing reads `android/key.properties`, which is gitignored. **Without
it the build still succeeds using debug keys** and prints a warning — that keeps
`--release` usable in a fresh clone for size and smoke checks. A debug-signed
artefact cannot be uploaded to Play, so the fallback can't ship by accident. To
sign for real, create `android/key.properties`:

```properties
storeFile=../reveille-release.jks
storePassword=...
keyAlias=reveille
keyPassword=...
```

### Run the checks

```bash
bash tool/verify.sh
```

That is the whole gate, and it is the command to run before any commit. It
chains: `dart format --set-exit-if-changed`, `flutter analyze --fatal-warnings
--fatal-infos`, a no-`print` grep, the design-token lint, the copy lint, the
privacy check, `flutter test`, and the Kotlin JVM tests. It needs a JDK; if
`JAVA_HOME` is unset it looks for Android Studio's bundled one and fails loudly
rather than skipping the Kotlin half in silence.

Individual pieces, when you want a faster loop:

```bash
flutter test                                        # ~885 Dart tests
flutter test test/domain/                           # the rep engine only
(cd android && ./gradlew :app:testDebugUnitTest)    # 54 Kotlin tests
```

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│  lib/ui/          screens, widgets, theme tokens            │
│                   depends inward only                       │
└────────────────────────────┬────────────────────────────────┘
                             │
┌────────────────────────────┴────────────────────────────────┐
│  lib/data/        repositories, controllers, Drift database │
│  lib/platform/    MethodChannel / EventChannel wrappers     │
│                   the ONLY place channels are touched       │
└────────────────────────────┬────────────────────────────────┘
                             │
┌────────────────────────────┴────────────────────────────────┐
│  lib/domain/      models, ports, the rep engine             │
│                   pure Dart — zero Flutter imports          │
└─────────────────────────────────────────────────────────────┘
                             ▲
                             │  structured rep events only
                             │  (never frames, never images)
┌────────────────────────────┴────────────────────────────────┐
│  android/…/alarm/     AlarmManager, receivers, RingActivity │
│  android/…/mission/   CameraX → ML Kit → Kotlin rep engine  │
└─────────────────────────────────────────────────────────────┘
```

Four rules hold this together, and each is enforced by a test or a lint rather
than by convention:

- **`lib/domain/` has no Flutter imports.** It is unit-testable with no widget
  tree, which is why the rep engine has hundreds of tests and no golden files.
- **`lib/data/` never imports `lib/ui/`.**
- **Platform channels live only in `lib/platform/`.** No `MethodChannel`
  anywhere else in the tree.
- **No camera frame crosses the channel.** Native runs pose detection and emits
  structured rep events plus 33 landmark coordinates — under 400 bytes. This is
  a performance requirement and a privacy one.

### The rep engine, and why it exists twice

`lib/domain/rep/` is the single source of truth for counting behaviour. It is
ported to Kotlin in `android/…/mission/RepStateMachine.kt`, line for line and
deliberately without cleverness.

Two implementations of the same logic will drift, so they don't get to:
`test/fixtures/rep_parity.json` holds raw landmark sequences with expected rep
counts and hint transitions, and **both** implementations run it. A divergence
is a port bug, never a reason to edit the fixture. That fixture is what makes it
safe to change a threshold in Phase 5 and know within seconds whether another
exercise broke.

Every tuning constant lives in one block in
`lib/domain/rep/exercise_profile.dart`, and a test fails the build if a bare
numeric threshold appears anywhere else in the engine — so Phase 5 tuning is a
single-file edit.

---

## Where the specs live

`docs/` is the source of truth for intent. When code and spec disagree, one of
them is wrong and the commit should fix both.

| File | What it settles |
|---|---|
| `01_PRODUCT_SPEC.md` | What the product is, who it is for, v1 scope, platform decisions |
| `02_ARCHITECTURE.md` | Layering and the rules above |
| `03_DESIGN_SYSTEM.md` | Colour, type, spacing, motion — the tokens everything else references |
| `04_BUILD_PLAN.md` | The ~55-task plan this repo was built against |
| `05_NATIVE_CONTRACTS.md` | Channel signatures. Binding — Kotlin, Swift and Dart must agree exactly |
| `06_PUSHUP_STRATEGY.md` | Why pushups need a different approach from squats. **Read before touching pushup code** |
| `PRIVACY_POLICY.md` | Generated from the in-app copy; do not hand-edit |
| `STORE_LISTING.md` | Play Data Safety answers and permission declarations |
| `ASSETS_BRIEF.md` | Icon, feature graphic, screenshot captions |
| `PERF_BASELINE.md` | Measured artefact size; FPS and battery await a device |
| `TEST_PLAN_ALARM.md` | The Phase 5 reliability run — the highest-stakes test here |
| `TEST_PLAN_IOS.md` | Written for whenever iOS resumes |

`PROGRESS.md` is the ledger — one row per completed task, what it touched and
what was learned. `DECISIONS.md` records every choice that could reasonably have
gone the other way, with the reasoning. Between them they hold most of the "why
didn't they just…" answers, and both are worth reading before changing anything
non-obvious.

---

## Known limitations, stated honestly

- **Android OEM battery killers.** Xiaomi, Samsung, Huawei, Oppo and Vivo
  aggressively kill background apps, which can stop *any* third-party alarm from
  firing. There is no programmatic fix. Reveille mitigates it with a
  manufacturer-specific onboarding wizard naming the actual setting to change,
  and by reconciling its alarms against the OS on every foreground. It cannot
  fully solve it, and the store listing says so rather than letting users find
  out at 9am.

- **No iOS in v1.** Not a toolchain problem — a product one. AlarmKit is the
  only API that lets a third-party app ring like a real alarm, and it draws its
  own alert whose **stop control is system-drawn** (a button before iOS 26.1, a
  slider from 26.1) with no way to intercept or condition it. An app can add a
  secondary button that opens the mission; it cannot take the stop away. So on
  iOS the alarm can always be stopped without doing the reps, which makes this
  app's one-line description false. We would rather ship one platform where the
  promise holds than two where it doesn't. The version gate, the AlarmKit
  evaluation and a 24-case iOS test plan are all in the tree for when this
  changes.

- **Pushup accuracy is unproven.** It is the hard problem in this project —
  prone bodies detect poorly and the far limbs are occluded by the near ones.
  The approach is elbow flexion fused with normalised shoulder displacement,
  read from a locked side, with placement enforced during calibration. It has
  tests and a parity fixture; it has not been run against real bodies. If it
  doesn't clear 90% detection in Phase 5 it ships marked beta. See
  `docs/06_PUSHUP_STRATEGY.md`.

- **Nothing has been run on a physical device.** No alarm has fired, no camera
  has opened, no rep has been counted outside a test. Everything compiles, the
  suite is green and both APK and App Bundle build — but Phase 5 exists because
  none of that is the same as working at 6am.

- **No light theme.** Deliberate. A light mode is a flashbang at 5am, and it is
  why the launch splash is dark even when the system is not.

- **Release size is 42.9 MB on arm64**, against an original 40 MB target that
  has been revised. About 20 MB of that is the ML Kit runtime, the bundled pose
  models and SQLCipher — the direct cost of working offline with encrypted
  storage. Breakdown in `docs/PERF_BASELINE.md`.

---

## Privacy, structurally

The privacy story here is not a policy — it is an absence of capability.

- **No `INTERNET` permission.** It is explicitly removed in the manifest with
  `tools:node="remove"`, so a dependency can't merge it back in unnoticed.
  `tool/check_privacy.sh` fails the build if it reappears.
- **No analytics, crash reporting or advertising SDK.** The lockfile is scanned
  for them on every `verify.sh` run.
- **No camera frame is written anywhere** — not to disk, not to the cache, not
  to a temp file. The one component that writes files at all (the debug corpus
  recorder) accepts only 99 finite numbers in 0..1, which no image encoding can
  satisfy.
- **Local data is encrypted at rest** via SQLCipher, keyed from the platform
  keystore.

`google_fonts` was dropped early for fetching fonts over HTTP at runtime;
Archivo and IBM Plex are bundled instead.

---

## Licences

All dependencies are permissive — MIT, BSD-2 or BSD-3. Every licence was read
from the package's own `LICENSE` file rather than assumed; see
`docs/LICENCES.md`.

Ultralytics YOLO is **deliberately excluded**: its AGPL-3.0 terms would require
open-sourcing the entire application. ML Kit and MediaPipe only.
