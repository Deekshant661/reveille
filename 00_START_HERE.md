# START HERE

## What this folder is

A complete build specification for **Reveille** — a free, privacy-first alarm clock
that only stops once you complete a set number of squats, verified by on-device
computer vision.

You do not read these files. Claude Code does.

## How to use it (3 steps)

**1.** Create an empty folder and copy this entire `reveille-plan` folder into it:

```
mkdir ~/reveille && cd ~/reveille
cp -r /path/to/reveille-plan/* .
git init && git add -A && git commit -m "spec"
```

**2.** Open Claude Code in that folder:

```
cd ~/reveille && claude
```

**3.** Paste the prompt below. Once. Then walk away.

---

## THE PROMPT — copy everything between the lines

---

You are the sole engineer building Reveille, a Flutter alarm app. The complete
specification is in this repo. Read these files in full before writing any code:

- `CLAUDE.md` — your operating rules. These override your defaults.
- `docs/01_PRODUCT_SPEC.md` — what we're building and why
- `docs/02_ARCHITECTURE.md` — system design, module boundaries
- `docs/03_DESIGN_SYSTEM.md` — visual identity, tokens, component specs
- `docs/04_BUILD_PLAN.md` — the numbered task list you will execute
- `docs/05_NATIVE_CONTRACTS.md` — platform channel contracts, Kotlin/Swift specs
- `docs/06_PUSHUP_STRATEGY.md` — why pushups need a different approach, and what it is

This repo is SEEDED: it already contains hand-written Kotlin (the alarm chain)
and Dart (the rep engine) that has never been compiled, because it was written
in an environment with no Flutter SDK. Do not throw it away. Your first job is
Phase S — make it compile and make its tests pass.

Then execute `docs/04_BUILD_PLAN.md` starting at task S-1 and continue
sequentially through every task without stopping to ask permission.

Your working loop for each task, without exception:

1. Read the task's acceptance criteria.
2. Implement it.
3. Run the verification command the task specifies. If it fails, fix and rerun.
   Do not move on with a failing verification.
4. Append a row to `PROGRESS.md`: task id, status, files touched, notes.
5. `git add -A && git commit` with message `[<task-id>] <summary>`.
6. Move immediately to the next task.

Build the entire app before asking me to test anything. The only human gate is
Phase 5. Do not stop mid-build to request a device, a screenshot, or a decision.

When you reach Phase 5, write the `## READY FOR PHASE 5` handover section that
task specifies, then stop.

If you hit ambiguity that is not a `[GATE: HUMAN]`, do not stop. Choose the
option most consistent with the specs, implement it, and log the decision in
`DECISIONS.md` with your reasoning. I will review those later.

Begin with task S-1 now.

---

## What you'll need to have ready

Nothing for phases P0 and P1 beyond the Flutter SDK and Android Studio. It will
get through the whole Android app before it needs you.

For Phase 5 you'll need: a physical Android phone, ideally Xiaomi or Samsung
since they're the hostile ones. For iOS, a Mac with Xcode, an iOS 26 device, and
a $99/yr Apple Developer account. A few willing volunteers of different builds
for pushup tuning.

## What to expect

Phases 0 through 4 run without you: the Android app, the iOS app, all five
exercises, the tuning instruments, and the store paperwork. It writes the test
plans as it goes but does not execute them.

It stops at Phase 5, which is you and your phone and your body. Budget a real
weekend for it — Phase 5 is where the app actually becomes accurate, and it is
not a formality.

Expect to spend most of that time on pushups. That is the correct place for the
time to go.
