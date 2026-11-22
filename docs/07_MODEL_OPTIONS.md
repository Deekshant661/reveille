# Do we need our own model?

Written 2026-11-22, after the tracking rebuild on `tracking-v2`. Parked for a
later decision — nothing here has been started.

The question came up as "did we build our own model, or are we using someone
else's?", and it deserves a precise answer because "a model" means two
different things in this app.

---

## What the app uses today

**The pose model is Google's, unchanged.**

```
com.google.mlkit:pose-detection-accurate:18.0.0-beta5
```

It takes a camera frame and returns 33 joint positions. We did not train it,
replace it or modify it. There is no model file in this repo — no `.tflite`,
no `.task` — it arrives with the dependency and runs on-device.

**The rep counter is entirely ours.** `lib/domain/rep/` in Dart, mirrored in
`android/app/src/main/kotlin/dev/reveille/mission/` in Kotlin. It turns those
33 joints into "that was a rep". Nothing off the shelf.

The rebuild in November 2026 replaced the second thing and did not touch the
first. MediaPipe appears nowhere in the app: it is used only by
`tool/corpus/extract_real.py` on a desktop, to turn public exercise video into
landmark files for testing.

## Why no model was trained

`docs/TRACKING_REBUILD_BRIEF.md` permitted it and advised against it first:

> **Fix the signal before reaching for a learned model.** With one to two
> hours and little or no labelled data, training a classifier is unlikely to
> beat good signal processing [...] A small temporal model over landmark
> windows is a legitimate later step **once a labelled corpus exists**.

That is what happened, and it worked — see the results table in `PROGRESS.md`.
Signal processing took squats from 8.9% to 87.9% on public footage and to
97.1% on the phone, with no false reps.

The labelled corpus the brief named as the precondition now exists:
**239 reps, 4,655 frames, 13 sets**, recorded on a CPH2613 by one person.

## The case against training a rep classifier

The two placements that still fail do not fail at counting.

| Failure | Measured cause |
|---|---|
| Pushups, phone upright side-on: **0%** | ML Kit returned no body in 96% of frames |
| Pushups, phone flat with hands raised: **43%** | the arms sit outside the camera's view |

In both, the pose model hands the counter nothing. A classifier trained on
that is learning from empty frames. And where the pose model does see the
athlete, the current counter already reaches 94–97% with zero false reps, so
there is very little left for a learned model to win.

239 reps from one person is also nowhere near enough to train a temporal
model that would generalise; that needs thousands of reps across many people,
body types and lighting.

**Conclusion: training a rep classifier is not the next move.**

## The case for swapping the pose model

The one change that addresses the actual failures is replacing ML Kit with
**MediaPipe Pose Landmarker** (Apache-2.0, on-device, bundled — no network, so
the privacy rules hold).

Two properties matter here:

1. **True per-landmark visibility.** ML Kit reports `inFrameLikelihood`, which
   estimates whether a joint is *inside the frame*, not whether it can be
   *seen*. That cost real time during the rebuild: landmarks carrying
   `confidence 1.00` were badly wrong, and analysis built on them was wrong
   twice over. MediaPipe reports visibility and presence separately.
2. **3D world landmarks**, which survive a change of camera position far
   better than the 2D projection the engine works in today. The known-weak
   list in the brief calls this out: the same squat reads differently from the
   front, the side and a diagonal.

ML Kit is also a **beta artefact** (`18.0.0-beta5`) trained mostly on upright
people, and the brief names prone bodies as out of distribution for it. That
is exactly the side-on pushup case.

This is **integration work, not training.**

### What it would involve

- Swap the detector in `PoseAnalyzer.kt`; the 33-landmark topology is the same
  in both, so `Lm` indices and the whole engine stay as they are.
- Re-tune thresholds against the 239 recorded reps. The replay harness
  measures every change without anyone doing a rep.
- Decide whether to trust MediaPipe's `visibility` in the tracking gate, which
  is what `confidenceFloor` currently reads.
- APK size: there is roughly 2 MB of headroom, and the ML Kit model leaves as
  MediaPipe's arrives, so this may be neutral or a saving. **Check first.**
- Keep the Dart and Kotlin engines in parity and regenerate
  `test/fixtures/rep_parity.json`.

### What it would buy, honestly

Nothing for the placements that already work. The win is coverage: incline
pushups and the side-on placement, both currently unusable.

## If a rep classifier is ever revisited, this is what it needs

The brief asked for this explicitly, so it is recorded here.

- **Data format:** already in place. `test/corpus/device/*.json` — 33
  landmarks per frame as `[x, y, confidence]`, with `truthReps` set by the
  person who did the set. Produced by any debug mission (see `MissionRoute`),
  pulled with `tool/pull_recordings.sh`.
- **Volume:** on the order of 2,000+ labelled reps per exercise, across at
  least 20 people, varied body types, lighting and camera placement. 239 reps
  from one person is a test set, not a training set.
- **Labels:** per-rep boundaries, not just a total. The recorder stores a
  cumulative count per frame; nobody can tap a counter mid-pushup, so this
  needs labelling after the fact against recorded landmarks.
- **Negatives:** deliberate half reps, fidgeting, other exercises, walking in
  and out of frame. One such probe exists (2026-11-19) and was worth more than
  any positive set.
- **The bar to beat:** 97.1% squats, 95.0% jumping jacks, 94.3% flat-phone
  pushups, zero false positives. A model that cannot clear that on recorded
  device data is not worth the APK size.

## Recommendation

Do neither until a placement actually needs it. If incline or side-on
placements must work, swap the pose model — do not train a rep classifier.
Start with a size and licence check before any code.
