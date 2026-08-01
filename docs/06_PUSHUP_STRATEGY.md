# Pushup Detection Strategy

Pushups are a first-class exercise in v1. This document exists because they are
substantially harder than squats and need a different approach, not just different
threshold numbers.

## Why pushups are hard

Three compounding problems, none of which are model-quality problems:

**Self-occlusion.** From a side view, the near arm and leg hide the far arm and
leg. A detector asked for 33 landmarks will confidently hallucinate the occluded
ones. From a front view, the arms fold toward the camera and the elbow angle
becomes a depth measurement, which 2D landmarks cannot see.

**Horizontal body.** Pose models are trained overwhelmingly on upright humans.
A prone body is out of distribution, and confidence drops across the board.

**Phone placement.** A phone on the floor sees a foreshortened body edge-on. The
published detection rate of roughly 61% for pushups reflects arbitrary placement.
At a diagonal view around 90cm the same measurement rises to about 86% with a mean
error under a third of a rep. **Placement is the single biggest lever, and it costs
us nothing but UX work.**

So the strategy is: fix placement, stop trusting occluded landmarks, and stop
relying on a single joint angle.

## Layer 1 — Enforced placement

We do not hope the user places the phone well. We refuse to start until they do.

Target setup, communicated with an on-screen silhouette during calibration:

- Phone in **portrait**, propped against something at roughly **30–40cm height**
  (a water bottle, a shoe, a book stack — suggest these explicitly)
- **Diagonal to the body, roughly 45°**, positioned off the shoulder rather than
  straight to the side or straight ahead
- Distance roughly **90cm** — close enough for landmark resolution, far enough for
  the whole body
- The frame must contain wrists, shoulders, hips and ankles simultaneously

Calibration gates entry into counting. It measures: all required landmarks present
above the confidence floor, the shoulder–hip vector within an expected angular
band for a prone body (this catches "you're standing up" and "the phone is
sideways"), and a stable hold for 1.5 seconds. Failures produce specific guidance:
`Prop your phone higher`, `Move the phone to your side`, `Step back — feet aren't
in frame`, `Turn on a light`.

The framing silhouette is the highest-value UI in the entire app for pushup
accuracy. Treat it as a real design problem, not a dotted rectangle.

## Layer 2 — Near-side landmark selection

Do not average left and right. Occlusion makes one side garbage.

At calibration, compute mean `inFrameLikelihood` (Android) or landmark presence
(iOS) over the first 1.5 seconds for the left and right limb chains separately.
Pick the higher-confidence side and **lock it for the session**. Report the choice
in the debug HUD. All primary joint angles come from that side only.

Re-evaluate the side lock only on an explicit recalibrate, never mid-set —
switching sides mid-rep would corrupt the state machine.

## Layer 3 — Signal fusion

The core insight: an elbow angle is fragile under occlusion, but a pushup also
translates the whole torso vertically. That second signal is far more robust
because shoulder and hip landmarks are the most reliably detected points on a
prone body.

Fuse three signals rather than gating on one:

**A. Elbow flexion** — shoulder–elbow–wrist on the locked side. Primary when
confidence is high.

**B. Normalised shoulder displacement** — vertical position of the shoulder
midpoint, normalised by the calibrated shoulder-to-hip distance so it is
scale-invariant to how far away the phone sits. Establish the baseline at the top
of the first rep. A pushup produces a clean oscillation here.

**C. Body-line angle** — shoulder–hip–knee. This is the *form* signal, not the
counting signal. It catches the two universal pushup failures: sagging hips and
piking upward.

Counting rule: a rep requires agreement between A and B. If either is
individually below its confidence threshold but the other shows a clean full
excursion, count it and emit a low-confidence marker for the debug HUD. If they
disagree — one shows a rep, the other doesn't — do not count, and emit
`signals_disagree`. This is strictly better than trusting the elbow alone.

Weight the fusion by measured landmark confidence rather than using fixed
weights, so the system degrades gracefully as conditions worsen instead of
falling off a cliff.

## Layer 4 — Variants

Ship three, because "pushups" means different things to different bodies and
forcing a strict standard will just make people abort:

- **Standard pushup** — full body line, knees off the ground
- **Knee pushup** — body-line check runs shoulder–hip–knee only, ankle landmarks
  not required in frame
- **Incline pushup** — hands elevated; relaxes the body-line tolerance band

Variant selection happens in alarm setup, not at 5am. Each variant is a separate
`ExerciseProfile` with its own thresholds and required landmark set.

## Layer 5 — If accuracy is still not enough

Only reach for this after Layers 1–4 are measured, because it is expensive and
the layers above are likely sufficient.

The legitimate "improve the model" path is **not** retraining a pose detector —
that needs enormous data and buys little. It is training a small **temporal
classifier over landmark sequences**: take a sliding window of the 33 landmarks
(or a derived feature vector of angles and normalised distances) and train a small
1D-CNN or GRU to classify rep phase. Roughly a few hundred KB as TFLite, runs
on-device, and it learns the temporal shape of a rep instead of relying on
hand-tuned thresholds.

This is genuinely free to build — Keras or PyTorch, exported to TFLite/LiteRT,
loaded through the existing native pipeline. The cost is **data**, and this is
where it collides with our privacy stance:

Training data cannot come from users' cameras. That would break the central
promise of the product, and it isn't negotiable. Options that don't:

1. **Self-recorded corpus.** You record yourself and willing volunteers with
   explicit written consent, in varied lighting, clothing, body types, and
   placements. Store landmark sequences, not video — the landmarks are what the
   classifier consumes, and they aren't identifiable. A few hundred labelled sets
   is a workable start.
2. **Public exercise datasets.** Check licences carefully; several fitness pose
   datasets exist under permissive terms.
3. **Opt-in local-only tuning.** A per-user calibration that adjusts thresholds
   from a few reps at setup time, computed and stored entirely on-device. This is
   the highest-value option and doesn't need a trained model at all — it fixes the
   underlying problem, which is that one set of constants can't fit every body.

Recommendation: do option 3 first regardless. Per-user calibration probably beats
a globally-trained classifier for this use case, at a fraction of the effort.

## Acceptance target

Pushups ship when the tuning corpus in Phase 5 shows **≥90% rep detection and
<5% false positives across at least five body types and three lighting
conditions, at the enforced placement.** If Layers 1–4 don't reach that, pushups
ship marked `beta` in the exercise picker rather than being silently inaccurate,
and Layer 5 opens as follow-up work.

Being honest in the UI about a beta exercise is better than a user doing 30 reps
because the counter missed 10.
