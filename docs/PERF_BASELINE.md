# Performance baseline

Status: **NOT YET MEASURED — BLOCKED-DEVICE.**

Every number below is blank on purpose. P2-14's verification is that this file
contains *real measured numbers, not estimates*, and no phone has run this build.
Filling these cells with plausible figures would be worse than leaving them
empty: the whole point of a baseline is that a later regression can be compared
against it, and a made-up baseline turns that comparison into noise.

The measurement procedure, the instrument, and the remedy are all built and
tested. What is missing is a device. Take these three readings in Phase 5, on
the lowest-spec handset available, and replace the tables.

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
