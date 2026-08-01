# Alarm reliability test plan

**Run this in Phase 5, on a physical device. Do not run it on an emulator.**

The whole point of this plan is manufacturer battery managers, Doze, and
process death — none of which exist on an emulator. An emulator pass tells you
almost nothing; a Xiaomi or Samsung pass tells you nearly everything.

## Why this is the highest-stakes test in the project

An alarm that misses once is worse than no alarm, because by then the user has
stopped setting a backup. Every other defect in this app is recoverable. This
one is not.

Reveille has automated coverage for the parts that can be automated — the
next-occurrence maths across DST, the roll-forward at fire time, reconciliation
against the OS, the wake-lock release contract. What it cannot automate is
whether a specific manufacturer's firmware decides to kill the process at 3am.
That is what this plan is for.

## Devices

Run the full grid on **at least one** of Xiaomi / Redmi / POCO (MIUI or
HyperOS) or Samsung (One UI). Those two account for most of the field reports
in this category. A Pixel is useful as a control — if something fails on a
Pixel it is our bug, not the OEM's.

| Slot | Device | Android version | OEM skin |
|---|---|---|---|
| Primary | | | |
| Secondary | | | |
| Control (Pixel or AOSP) | | | |

## Before you start

1. Install the **release** build, not debug. Debug builds carry the network
   permission for hot reload and behave differently under Doze.
   ```
   flutter build apk --release
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```
2. Complete onboarding fully, including the 60-second test alarm. Grant
   everything, including the OEM autostart step.
3. Note the exact time of each step. "It didn't go off" is not a bug report;
   "scheduled 06:30, fired 07:48" is.
4. For anything involving idle time, do not touch the phone. Picking it up
   resets the very state being tested.

## Scenarios

Fill in the results table at the bottom as you go.

### 1. Baseline — app in foreground
Set an alarm 2 minutes out. Leave the app open.
**Pass:** rings on time, ring screen appears, three squats silence it.

### 2. App backgrounded
Set an alarm 5 minutes out. Press home. Leave the screen on.
**Pass:** rings within 5 seconds of the set time.

### 3. Screen off, phone locked
Set an alarm 5 minutes out. Lock the phone. Put it face down.
**Pass:** screen wakes by itself, ring screen appears **over** the lock screen
without unlocking, audio plays on the alarm stream.

### 4. App swiped from recents
Set an alarm 5 minutes out. Open recents, swipe Reveille away. Lock the phone.
**Pass:** rings anyway. This is the single most common real-world case — users
clear recents habitually.

### 5. Force-stopped from system settings
Set an alarm 5 minutes out. Settings → Apps → Reveille → Force stop. Lock.
**Pass:** *Android intentionally cancels alarms for force-stopped apps, so a
miss here is expected behaviour and not a bug.* Record what actually happens.
What matters is what the app does on next launch: reconciliation must notice
the alarm is gone and re-register it. Open the app and confirm.

### 6. After reboot
Set an alarm 10 minutes out. Reboot the phone. Do not open Reveille.
**Pass:** rings on time. This exercises `BootReceiver` and the native alarm
mirror, which is the only path that works without a Flutter engine.

### 7. After app update
Set an alarm 10 minutes out. Reinstall over the top (`adb install -r`).
**Pass:** rings on time. Exercises `MY_PACKAGE_REPLACED`.

### 8. Battery saver on
Enable battery saver. Set an alarm 15 minutes out. Lock, leave alone.
**Pass:** rings on time.

### 9. Doze — one hour idle
Set an alarm 60+ minutes out. Lock the phone, leave it face down and
**genuinely untouched** on a table. Do not charge it — charging prevents Doze.
**Pass:** rings on time.

Optional, to force it faster:
```
adb shell dumpsys deviceidle force-idle
```

### 10. Three days idle — the Samsung case
Set a repeating daily alarm. Leave the phone unused for **three days**, charging
overnight only. This is the window in which One UI moves an unused app into
"Sleeping apps" or "Deep sleeping apps".
**Pass:** rings on all three mornings.

This is the slowest scenario and the most likely to fail. Start it first and run
the others while it is in progress.

### 11. Timezone change
Set an alarm for 07:00. Change the phone's timezone by several hours.
**Pass:** still fires at 07:00 **local** time in the new zone, not at the
original absolute instant.

### 12. DST transition
If a transition is not close, set the phone's date to the day before one.
Europe/London: 2026-03-29 (spring forward) and 2026-10-25 (fall back).
**Pass:** a 06:30 alarm fires at 06:30 the next morning in both directions.
Additionally set an alarm for 01:30 on 2026-03-29 — a wall-clock time that does
not exist — and confirm it fires rather than being skipped.

### 13. Repeating alarm survives an abort
Set a repeating daily alarm. When it fires, hold the abort for the full ten
seconds rather than completing the reps.
**Pass:** the alarm is still scheduled for tomorrow. **This is the regression
test for the bug fixed in P1-7** — the seeded code lost the alarm permanently in
exactly this situation.

### 14. Reconciliation notices a dropped alarm
Set several alarms. Force-stop the app. Reopen it.
**Pass:** every enabled alarm is registered again. Check the log for the
reconciliation warning line, which reports what it repaired.

### 15. Silent mode and Do Not Disturb
Set an alarm 3 minutes out. Enable Do Not Disturb and silence the ringer.
**Pass:** still audible. Audio plays on `STREAM_ALARM`, which is exempt.

## Results

| # | Scenario | Device | Set for | Actually fired | Pass/Fail | Notes |
|---|---|---|---|---|---|---|
| 1 | Foreground | | | | | |
| 2 | Backgrounded | | | | | |
| 3 | Screen off, locked | | | | | |
| 4 | Swiped from recents | | | | | |
| 5 | Force-stopped | | | | | |
| 6 | After reboot | | | | | |
| 7 | After app update | | | | | |
| 8 | Battery saver | | | | | |
| 9 | Doze, 1 hour | | | | | |
| 10 | Three days idle | | | | | |
| 11 | Timezone change | | | | | |
| 12 | DST transition | | | | | |
| 13 | Repeat survives abort | | | | | |
| 14 | Reconciliation | | | | | |
| 15 | DND / silent | | | | | |

## What to do with a failure

Every failure becomes an entry in a new `## PHASE 5 FIXES` section of
`PROGRESS.md`, with the device, the scenario number, and the observed timing.

Distinguish two kinds, because they need different responses:

- **Our bug** — reproduces on the Pixel control, or on more than one OEM. Fix it.
- **OEM behaviour** — reproduces only on one manufacturer. Usually the answer is
  better onboarding copy for that vendor's autostart setting rather than code,
  and sometimes there is no fix at all. Say so honestly in the README's known
  limitations rather than pretending it is handled.

Useful while running:
```
adb logcat -s AlarmScheduler AlarmReceiver BootReceiver RingActivity reveille
adb shell dumpsys alarm | grep -A5 reveille
```
