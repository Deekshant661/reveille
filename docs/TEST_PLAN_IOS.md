# iOS test plan

For Phase 5, on a real iOS 26+ device. **Do not run these on a simulator** —
every case below is about the OS deciding whether to wake a phone, and a
simulator never makes that decision honestly.

Written during Phase 3 and deliberately not executed then: there was no Xcode on
the build machine, let alone a device. See `PROGRESS.md` for what that blocked.

## Before you start

- A physical iPhone on **iOS 26.0 or later**. AlarmKit does not exist below it
  and the app shows the gate screen instead (P3-4).
- Install a **release** build, not debug. Debug builds are exempt from some
  background-execution limits, so a debug pass proves less than it appears to.
- Grant the AlarmKit authorisation prompt when it first appears. Note which
  launch it appeared on — if it appears at alarm-set time rather than at first
  launch, that is worth recording even though it is not a failure.
- Set each test alarm **at least three minutes out**. A one-minute alarm can
  pass by keeping the app warm, which is the case that was never in doubt.

## The one thing to know before reading the results

AlarmKit draws its own alert, and its **stop control is system-drawn** — a
button before iOS 26.1, a slider from 26.1 — with no API to intercept it. So on
iOS the alarm *can* be stopped without doing the reps. That is a platform
limitation, logged in `DECISIONS.md` under P3-1, not a bug to be filed against
these results.

What the tests below therefore check is narrower than on Android, and where it
matters the case is written to distinguish the two:

- that the alarm **rings** in every condition it must, and
- that stopping it from the system UI is recorded as an **abort**, so the streak
  still bites.

## Cases

Fill in `Result` with pass / fail / n/a, and `Notes` with anything surprising.
An empty cell means the case has not been run — leave it empty rather than
guessing.

### A — Firing

| # | Case | Steps | Expected | Result | Notes |
|---|---|---|---|---|---|
| A1 | App killed | Set an alarm 3 min out. Swipe the app out of the app switcher. Lock the phone. Wait. | Alarm rings. Alert appears on the Lock Screen. | | |
| A2 | Silent mode | Physical mute switch on (or Silent Mode in Control Centre). Set an alarm 3 min out. | Alarm rings **audibly**. Silent mode does not apply to alarms. | | |
| A3 | Focus / Do Not Disturb | Enable Do Not Disturb. Set an alarm 3 min out. Lock the phone. | Alarm rings and breaks through. | | |
| A4 | Sleep Focus specifically | Enable the Sleep Focus, which is stricter than DND and is what the target user actually has on. | Alarm rings. | | |
| A5 | After reboot | Set an alarm 10 min out. Power the phone off completely and back on. Do **not** open the app. | Alarm still fires. AlarmKit's registration survived the reboot without the app running. | | |
| A6 | Low Power Mode | Enable Low Power Mode. Set an alarm 5 min out. Lock the phone. | Alarm rings on time, not late. | | |
| A7 | Repeating alarm, second occurrence | Set a daily alarm. Let it fire once and complete the mission. Confirm it fires again the next day. | Fires both days. **This is the iOS half of the P1-7 repeat-loss bug** — Android rolls the alarm forward at fire time; confirm the Swift bridge's id bookkeeping does the same. | | |
| A8 | Repeating alarm, aborted first occurrence | Same as A7, but stop the first occurrence from the system UI instead of completing it. | Still fires the next day. An abort must not lose the repeat. | | |
| A9 | Two alarms close together | Set alarms 3 and 4 minutes out. | Both fire, in order, each with its own id. | | |

### B — The alarm action

| # | Case | Steps | Expected | Result | Notes |
|---|---|---|---|---|---|
| B1 | Secondary button opens the mission | Let an alarm fire. Tap the app's secondary button on the alert. | App opens **directly on the mission screen** for that alarm, not the alarm list. | | |
| B2 | From a cold start | Kill the app first, then let the alarm fire, then tap the secondary button. | Same as B1. Note how long it takes to become interactive. | | |
| B3 | Correct alarm id | Have two alarms. Fire one. Tap through. | The mission is for the alarm that fired, with the right exercise and rep target. | | |
| B4 | Dynamic Island | On a Dynamic Island device, let the alarm fire while the phone is unlocked and in another app. | Alarm appears in the Dynamic Island with the app's icon and label. | | |
| B5 | System stop is recorded as an abort | Let an alarm fire. Stop it from the system UI without opening the app. Open the app afterwards and check Stats. | The session appears as **aborted**, and the streak is broken. Not "completed", not absent. | | |
| B6 | Mission completion dismisses the alert | Open the mission from B1 and complete the reps. | The Live Activity / alert clears. No orphaned alarm UI on the Lock Screen. | | |
| B7 | Abort from inside the app | Open the mission and hold the in-app abort for the full ten seconds. | Alert clears, session recorded as aborted. | | |

### C — Camera and mission

| # | Case | Steps | Expected | Result | Notes |
|---|---|---|---|---|---|
| C1 | Camera permission first run | Fresh install. Start a mission. | Permission prompt uses the `Info.plist` string from `docs/05_NATIVE_CONTRACTS.md`, which says frames never leave the device. | | |
| C2 | Permission denied mid-mission | Start a mission, then revoke camera access from Settings. | The app fails honestly — no crash, no silently-uncounted reps. | | |
| C3 | Sustained FPS | Run a 20-rep squat mission. Read the tuning HUD's FPS figure mid-set. | ≥ 15 FPS. Record the actual number in `docs/PERF_BASELINE.md`. | | |
| C4 | Rep parity with Android | Run the same exercise on both platforms with the same movement. | Counts agree. Divergence is a Swift port bug, never a fixture change. | | |

### D — Layout

| # | Case | Steps | Expected | Result | Notes |
|---|---|---|---|---|---|
| D1 | Notch | On a notched device, check the ring and mission screens. | Nothing under the notch. | | |
| D2 | Dynamic Island | Same on a Dynamic Island device. | Nothing under the island. | | |
| D3 | Home indicator | On the mission screen, check the bottom-third tally and the abort control. | Both clear the home indicator. The abort in particular must not sit under it — that is the one control that must always be hittable. | | |
| D4 | Largest accessibility text | Settings → Accessibility → Display & Text Size → Larger Text, at maximum. Walk every screen. | No overflow, no clipped copy. | | |

## Results

| Field | Value |
|---|---|
| Date run | |
| Device | |
| iOS version | |
| Build (release/debug) | |
| App version | |
| Run by | |

**Summary:** _cases passed / cases run / cases failed_

| Failing case | What happened | Filed as |
|---|---|---|
| | | |
