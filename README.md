# Reveille

An alarm that stops when you've done the reps. Free, no ads, no accounts,
no network permission.

**v1 is Android-only.** iOS is deferred, not cancelled — see the limitations
below for why.

## What's in this repo

This is a **seeded specification repo**, not a finished app. It contains:

- Complete specs in `docs/` — product, architecture, design system, native
  contracts, pushup strategy, and a ~55-task build plan
- Hand-written **Kotlin alarm chain** in `seed/android/` — scheduler, receivers,
  audio, ring activity, manifest. This is the highest-risk code in the project
  and was written by hand rather than generated.
- Hand-written **Dart rep engine** in `lib/domain/rep/` — joint angle math,
  exercise profiles, side lock, signal fusion, and the rep state machine, with
  unit tests
- Design tokens in `lib/ui/theme/`
- Verification scripts in `tool/`

**None of it has been compiled.** It was written in an environment without a
Flutter SDK. Expect the first `flutter analyze` to surface import paths, minor
type issues, and missing wiring. That is normal and expected — task S-1 in the
build plan exists specifically to fix it.

## Getting started

```bash
flutter doctor -v          # must be green for Flutter + Android toolchain
git init && git add -A && git commit -m "Seeded specification"
claude                     # then paste the prompt from 00_START_HERE.md
```

## Known limitations, stated honestly

- **Android OEM battery killers** (Xiaomi, Samsung, Huawei, Oppo, Vivo) can kill
  background apps and drop alarms. There is no programmatic fix. We mitigate
  with an onboarding wizard and reconciliation on every foreground.
- **No iOS in v1.** Not a toolchain problem — a product one. AlarmKit is the
  only API that lets a third-party app ring like a real alarm, and it draws its
  own alert whose **stop control is system-drawn** (a button before iOS 26.1, a
  slider from 26.1) with no way to intercept or condition it. An app can add a
  secondary button that opens the mission, but it cannot take the stop away. So
  on iOS the alarm can always be stopped without doing the reps, which makes the
  one-line description of this app false. We would rather ship one platform
  where the promise holds than two where it does not. The version gate, the
  AlarmKit evaluation and the iOS test plan are all in the tree for when this
  changes.
- **Pushup accuracy is the hard problem.** See `docs/06_PUSHUP_STRATEGY.md`.
  Ships marked beta if it doesn't clear 90% detection in Phase 5.
- **No light theme.** Deliberate — a light mode is a flashbang at 5am.

## Licence note

ML Kit and MediaPipe are used under permissive licences. Ultralytics YOLO is
deliberately excluded: its AGPL-3.0 terms would require open-sourcing the entire
application.
