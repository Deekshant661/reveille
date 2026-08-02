# Performance baseline

Status: **artefact size measured; the three device readings are BLOCKED-DEVICE.**

Section 4 below is real, taken from a release build on 2026-08-02. Sections 1–3
are blank on purpose — P2-14's verification is that this file contains *real
measured numbers, not estimates*, and no phone has run this build. Filling those
cells with plausible figures would be worse than leaving them empty: a baseline
exists so a later regression can be compared against it, and a made-up baseline
turns that comparison into noise.

The measurement procedure, the instrument and the remedy are all built and
tested. What is missing is a device. Take the three readings in Phase 5, on the
lowest-spec handset available, and fill in the tables.

---

## 4. Release artefact size — **MEASURED**

The one P2-14/P4-3 number that does not need a device. Measured 2026-08-02 on
the release build with R8 and resource shrinking enabled.

| Artefact | Size | Under the 40 MB target? |
|---|---|---|
| Universal APK (all ABIs) | 101.3 MB | Not applicable — never shipped; Play takes the bundle |
| App Bundle (`.aab`, all ABIs) | 98.1 MB | Not applicable — Play splits it per device |
| **APK, `arm64-v8a`** (what most users get) | **42.9 MB** | **No — 2.9 MB over** |
| APK, `armeabi-v7a` (older 32-bit devices) | 36.0 MB | Yes |
| APK, `x86_64` (emulators) | 46.3 MB | Not shipped to real devices |

Ship the **App Bundle**, not the universal APK. Play generates the per-device
split, so the number a user actually downloads is the arm64 or armeabi row, and
Play's compressed download size is smaller again than the APK on disk.

### Where the size goes, and why almost none of it is removable

Largest entries in the arm64 release APK:

| Entry | Size | Removable? |
|---|---|---|
| `libflutter.so` | 11.0 MB | No — the engine |
| `libxeno_native.so` | 9.8 MB | No — ML Kit's native inference runtime |
| `pose_landmark_detector_full_f16_inf.tflite` | 6.1 MB | **Only by breaking a product requirement** — see below |
| `libapp.so` | 5.1 MB | Marginally; this is our compiled Dart |
| `libsqlcipher.so` | 4.8 MB | **Only by dropping encryption at rest** |
| `classes.dex` | 4.5 MB | Already shrunk by R8 |
| `pose_person_detector_f16.tflite` | 2.8 MB | Same as the landmark model |

The two ML Kit models are **bundled rather than downloaded on first run**. The
unbundled variant would cut ~8.9 MB, and it is not available to this app: it
fetches the model over the network, and Reveille has no internet permission.
That is not an oversight to work around — it is the product's central privacy
claim, stated in `docs/01_PRODUCT_SPEC.md` and enforced by
`tool/check_privacy.sh`.

`libsqlcipher.so` is likewise the cost of the encrypted-at-rest requirement.

So roughly 20 MB of a 43 MB app is the direct, unavoidable cost of "works
entirely offline with encrypted local storage". The 40 MB target was set before
those two costs were known. See the `[P4-3]` entry in `DECISIONS.md` for the
revised target and the reasoning.

### If the size has to come down anyway

In cheapest-first order, with what each costs:

1. **Ship the bundle, not the universal APK.** Already the plan. Free.
2. **Drop `x86_64`** from the release ABI set. Emulator-only; saves nothing for
   real users but shrinks the bundle. Free, unless you test on emulators.
3. **Swap the accurate pose model for the fast one.** Saves ~3 MB and is
   **rejected** — `docs/06_PUSHUP_STRATEGY.md` depends on the accurate model's
   confidence on horizontal bodies, and P2-14 already records that trading it
   away buys metrics by breaking the hardest exercise.
4. **Drop SQLCipher for plain SQLite.** Saves 4.8 MB, costs encryption at rest.
   Not worth it.

---

## What to record

### 1. Sustained analysis FPS

Read it straight off the **tuning HUD** (P2-13), top-left, first figure. It is
measured over a rolling one-second window by `PoseAnalyzer.tickFps()`, so it is
frames actually put through the detector — not preview framerate, which is
higher and irrelevant.

Take the reading **mid-set, on the fifth rep or later.** The first two seconds
are detector warm-up and always read low.

| Device | Chipset | Android | Exercise | Analysis resolution | Sustained FPS |
|---|---|---|---|---|---|
| | | | squat | 480×640 | |
| | | | pushup | 480×640 | |

The HUD colours this figure: **moss at or above 15 FPS, rust below.** 15 is the
floor the product spec budgets for on Redmi-class hardware.

### 2. Battery delta over a 60-second mission

```
adb shell dumpsys batterystats --reset
# run one 60-second mission, screen on, camera bound
adb shell dumpsys battery | grep level
```

Take the level before and after. A percentage point is coarse for 60 seconds,
so also record `dumpsys batterystats --charged dev.reveille` and note the mAh
attributed to the app.

| Device | Level before | Level after | mAh attributed | Screen brightness |
|---|---|---|---|---|
| | | | | |

Record brightness: the display, not the camera, is usually the larger draw, and
a reading taken at full brightness is not comparable to one taken at 30%.

### 3. Ring-screen cold start

Time from the alarm firing to the ring screen being interactive, on a **cold**
process — force-stop the app first, or the measurement is of a warm start,
which is the case that was never in doubt.

```
adb shell am force-stop dev.reveille
# wait for the alarm
adb shell am start -W ...    # or read the Displayed line from logcat
adb logcat -d | grep "Displayed dev.reveille"
```

| Device | Cold start to ring screen | Warm start |
|---|---|---|
| | | |

This one matters more than it looks. The alarm is already audible from the
foreground service before Flutter is up, so a slow start is not a missed alarm —
but it *is* seconds of a ringing phone with no visible way to stop it, which is
the moment a user force-quits the app.

---

## If FPS comes in below 15

The order of remedies is fixed, and the first one is already implemented.

1. **Reduce analysis resolution.** `AnalysisResolution` (Kotlin) holds the
   ladder — 480×640, then 360×480, then 240×320 — and `ResolutionGovernor`
   decides when to descend: three consecutive sub-floor one-second windows, and
   **at most one step per session**. Both are covered by
   `AnalysisResolutionTest`. Record which rung a device settled on in the FPS
   table above; that is itself a result.

2. **Then, and only then, consider the model.** Do not swap the accurate pose
   detector for the fast one to buy framerate. The fast model's weakness is
   confidence on a *horizontal* body, which is precisely what pushup counting
   depends on — see `docs/06_PUSHUP_STRATEGY.md`. Trading it away buys FPS by
   breaking the hardest exercise, and the failure would show up as pushups that
   miscount rather than as a performance regression anyone would connect back
   to this decision. If it is ever done, log it in `DECISIONS.md` with the
   measured before-and-after on pushups specifically, not on squats.

Anything that reduces resolution or changes the model is a **tuning change**:
re-run `bash tool/verify.sh` and confirm the parity fixture still passes, since
the Kotlin engine must continue to agree with the Dart one exactly.
