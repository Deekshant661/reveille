# Reveille — Product Specification

## One line

An alarm that keeps ringing until you've done your squats, and the camera is the
only judge.

## The wedge

Every competitor in this category paywalls the thing that makes it work. Pushy is
a paid app. IronWake, Wayk and Get Up gate missions behind subscriptions. Alarmy
paywalls and shows ads. Across all of them the top review complaint is the
paywall, and the second is unreliability.

Reveille is free, has no ads, no subscription, no accounts, no network permission
at all, and its whole reason to exist is that the alarm actually works. The
privacy story isn't a feature bullet — it's structural. There is no server to
leak anything.

## Who it's for

Someone who snoozes four times and hates themselves for it. They have already
tried moving the phone across the room. They *want* the friction. This matters
because it means we do not need bulletproof anti-cheat — the user is not our
adversary, their 5am self is. Design for the sleepy, not the malicious.

## The core loop

1. Alarm fires. Screen wakes, full-screen, loud, over the lock screen.
2. Only control is `Start`. No snooze button exists.
3. Camera opens. Full-body framing guide appears.
4. User squats. Reps count up with audio confirmation per rep.
5. Target hit. Alarm silences. Brief summary, then out.

The user never types, never solves a puzzle, never scans anything. They stand up
and move. That's the whole product.

## v1 scope — must have

**Alarms**
- Create, edit, delete, enable/disable
- One-off or repeating by weekday
- Per-alarm label, sound, volume ramp, vibration toggle
- Per-alarm mission config: exercise type and rep target

**Reliability**
- Fires when app is closed, killed, and phone is locked
- Survives device reboot
- Survives app update
- Survives timezone change
- Rings at alarm-stream volume regardless of media volume

**Mission**
- Squats, jumping jacks, and pushups (standard, knee, incline)
- On-device pose detection, no frames leave the device
- Live skeleton overlay, live rep count, per-rep audio cue
- Placement calibration before counting starts
- Form feedback when a rep doesn't count and why

**Escape hatch**
- Long-press 10 seconds to abort. Non-negotiable safety requirement — someone
  will have a genuine emergency. It is deliberately unpleasant, not hidden.
  Aborts are logged and shown in the streak view as breaks.

**Onboarding**
- Permission wizard: camera, notifications, exact alarm, full-screen intent,
  battery optimisation exemption
- Manufacturer-aware autostart instructions (see P1-12)
- A test alarm 60 seconds out, so the user proves it works before trusting it

Pushups are in scope and are the hardest part of the build. They need enforced
camera placement, near-side landmark locking, and multi-signal fusion rather than
a single joint angle — see `docs/06_PUSHUP_STRATEGY.md`. They ship marked `beta`
if they don't clear 90% detection in Phase 5 tuning, because an inaccurate counter
is worse than an honest label.

## v1 scope — explicitly out

Sleep tracking, social features, sharing, Wear OS, widgets, any
monetisation, cloud backup, accounts, multiple profiles, custom exercises.

## Non-functional requirements

| Requirement | Target |
|---|---|
| Pose pipeline framerate | ≥ 15 FPS on Redmi Note-class hardware |
| Ring screen cold start | < 2s from alarm fire to visible UI |
| Rep detection latency | < 200ms from movement to count |
| Rep detection, squats & jacks | ≥ 95% on tuning corpus |
| Rep detection, pushups | ≥ 90% at enforced placement |
| False positive rate | < 5% on tuning corpus |
| Battery per 60s mission | < 3% |
| Release APK size | < 45 MB per-device (arm64), measured 42.9 MB. Revised from 40 MB — see below. |
| Min Android | API 26 (8.0) |
| | *(Size target revised 2026-08-02: ~20 MB of the binary is the bundled ML Kit model plus SQLCipher, both of which are the direct cost of working offline with encrypted storage. The original 40 MB was set before that was measured. Full breakdown in `docs/PERF_BASELINE.md`.)* |
| Min iOS | **v1 is Android-only.** See below. |

## Platforms — v1 is Android-only

**iOS is deferred, not cancelled.** The reason is not effort or toolchain; it is
that the central claim of this product cannot be made true on iOS today.

AlarmKit — the only API that lets a third-party app ring like a real alarm — draws
its own alert, and that alert's **stop control is system-drawn**: a button before
iOS 26.1, a slider from 26.1. There is no API to intercept, replace, or condition
it. An app can add a *secondary* button with a custom action, which is how
Reveille would open straight to the mission, but it cannot take the stop control
away.

So on iOS the alarm can always be stopped without doing the reps. "An alarm that
keeps ringing until you've done your squats" would be false on the App Store
listing, and the one-line description at the top of this document would be a
claim the app does not honour. Shipping it would be the same paper promise every
competitor in this category makes.

The alternative — a foreground-audio alarm that bypasses AlarmKit to regain
control of the UI — is rejected. `docs/04_BUILD_PLAN.md` P3-2 already forbids the
`audio` background mode as an alarm workaround; it invites review rejection and
produces a worse alarm than the one it replaces.

What is already built for iOS stays in the tree: the version gate (P3-4), the
AlarmKit approach decision with its evidence (P3-1), and the iOS test plan
(P3-7). When Apple exposes a way to condition the stop control — or when the
product is willing to be described differently on iOS — the remaining tasks
P3-2, P3-3, P3-5 and P3-6 pick up from there.

## Voice and copy

Plain, direct, awake. Never chirpy — nobody wants enthusiasm at 5am. Never
sarcastic about the user's failure either.

- Buttons say what happens: `Start squats`, not `Continue`
- The counter counts down remaining, not up completed: `12 to go`
- Form feedback is specific: `Go lower` beats `Invalid rep`
- Errors state the fix: `Step back so your feet are in frame`
- Empty alarm list: `No alarms yet. Add one and it'll wake you properly.`

## What success looks like at launch

A user sets an alarm, force-kills the app, sleeps, and is woken. That's it.
Everything else is secondary to that single sentence being true.
