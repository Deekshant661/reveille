# Store listing and compliance answers

**Scope: Google Play only.** v1 ships Android-only — see the Platforms section of
`docs/01_PRODUCT_SPEC.md` for why. The Apple section is a stub at the bottom.

Every answer below is a real answer, not a placeholder. Where an answer depends
on something checkable in this repo, the check is named so a reviewer — or a
future maintainer who suspects this file has drifted — can confirm it rather than
trust it.

---

## The claims this listing makes, and where they are enforced

Store compliance for this app is unusually simple, because the privacy posture is
structural rather than promised. Three facts do most of the work:

| Claim | Enforced by | Fails the build if broken? |
|---|---|---|
| The app cannot reach the network | No `INTERNET` permission; it is explicitly removed with `tools:node="remove"` in `android/app/src/main/AndroidManifest.xml` so no library can merge it back in | Yes — `tool/check_privacy.sh`, run by `tool/verify.sh` |
| No analytics, crash reporting or ad SDK | No such dependency in `pubspec.yaml` / `pubspec.lock` | Yes — `tool/check_privacy.sh` scans the lockfile |
| No camera frame is ever written to storage | Frames are analysed in-memory in `PoseAnalyzer` and closed on every path; only landmark coordinates cross the platform channel | Partly — `test/data/corpus_recorder_test.dart` enforces it for the one component that writes files at all |

If a reviewer asks for evidence, `bash tool/verify.sh` is the answer, and its
privacy stage is the specific part.

---

## Play Console — Data Safety

The Data Safety form asks, for each data type, whether it is **collected** (sent
off the device) and whether it is **shared** (sent to a third party). Google's own
definition is explicit that data processed only on-device and never transmitted is
**not** collected.

### Top-level answers

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **No** |
| Is all of the user data collected by your app encrypted in transit? | **N/A** — no data is transmitted. Answer the question as "no data collected"; the transit question then disappears. |
| Do you provide a way for users to request that their data is deleted? | **Yes** — uninstalling the app deletes it. There is no server copy, so there is nothing else to request. |

### Per-category answers, with the reasoning

Answer **"No, this data is not collected"** to every category. The reasoning
differs by category and matters, because several of these look like a "yes" until
you apply the on-device rule.

| Category | Answer | Reasoning |
|---|---|---|
| Location | Not collected | Never requested. The app has no location permission of any kind. |
| Personal info | Not collected | No accounts, no sign-in, no name, no email, no user IDs. There is no identity in this app. |
| Financial info | Not collected | Free, no IAP, no ads, no payment processing. |
| Health and fitness | Not collected | This is the one that looks like a "yes". The app records rep counts, session durations and outcomes — that *is* fitness data. But it is written to an encrypted SQLite database on the device and never transmitted, so under Google's definition it is not collected. Do not tick this box out of caution: over-declaring tells users data leaves the device, which is the opposite of true and is itself misleading. |
| Messages | Not collected | No messaging of any kind. |
| Photos and videos | Not collected | The second one that looks like a "yes". The app uses the camera. It does not retain anything from it: frames are analysed as they arrive and released, never written to disk, cache, or a temp file, and never sent anywhere. The only thing derived from a frame that outlives it is a set of 33 landmark coordinates used to count a rep, and only in memory. |
| Audio files | Not collected | The app plays alarm sounds; it does not record audio and has no microphone permission. |
| Files and docs | Not collected | No file access, no storage permission. |
| Calendar | Not collected | Not requested. |
| Contacts | Not collected | Not requested. |
| App activity | Not collected | Session history exists locally for the stats screen. Not transmitted, so not collected. No analytics SDK exists to transmit it. |
| Web browsing | Not collected | No browser, no WebView, no network. |
| App info and performance | Not collected | Worth stating explicitly because almost every app answers "yes" here via a crash reporter. There is no crash reporting SDK and no diagnostics upload. A crash on a user's device stays on their device. |
| Device or other IDs | Not collected | No advertising ID, no device ID, no install ID. `device_info_plus` is used only to read `Build.MANUFACTURER` so the onboarding wizard can name the right OEM battery setting; the value never leaves the device. |

### Security practices section

| Question | Answer |
|---|---|
| Is data encrypted in transit? | N/A — nothing is transmitted. |
| Can users request data deletion? | Yes — uninstall. State this in the free-text field: *"All data is stored only on the user's device and is removed when the app is uninstalled. There is no server and no account, so there is no other copy to delete."* |
| Have you committed to the Play Families Policy? | No — the app is not directed at children. |
| Has your app been independently security-reviewed? | No. Do not claim otherwise. |

---

## Play Console — Full-screen intent declaration

Required because the app declares `USE_FULL_SCREEN_INTENT`. Android 14+ restricts
this permission to apps whose core function is alarms or calls, and Play requires
a declaration justifying it.

**Declaration text:**

> Reveille is an alarm clock. Its core and only function is to wake the user at a
> time they set.
>
> The full-screen intent is used for exactly one thing: displaying the ringing
> alarm over the lock screen when an alarm fires. This is the same use the
> permission exists for and the same behaviour as the system Clock app — the user
> set an alarm for 6am, and at 6am the alarm needs to appear on a locked, dark
> phone and be dismissible from there.
>
> It is not used for notifications, promotions, re-engagement, or any content the
> user did not explicitly schedule. A full-screen intent is only ever raised in
> response to an alarm the user created, at the time they chose.
>
> The app has no internet permission, so it cannot receive any remotely-triggered
> content to display.

**Supporting facts if Play asks for more:**

- The permission is declared alongside `USE_EXACT_ALARM` and
  `SCHEDULE_EXACT_ALARM`, which is the permission set of an alarm app.
- The only code path that raises it is `AlarmReceiver` → `RingActivity`, reached
  only from an `AlarmManager.setAlarmClock` callback for a user-created alarm.
- `setAlarmClock` (rather than `setExactAndAllowWhileIdle`) is used deliberately:
  it surfaces the alarm in the system status bar and Clock UI, which is the
  behaviour users expect from an alarm and which further evidences the use.

---

## Play Console — Camera permission justification

Required in the app content section for sensitive permissions.

**Justification text:**

> Reveille counts exercise repetitions to decide when to stop the alarm. The
> camera is how it counts them.
>
> When an alarm rings, the user chooses an exercise — squats, jumping jacks, or
> pushups — and performs the number of reps they configured. On-device pose
> detection (Google ML Kit Pose Detection, running fully offline with a bundled
> model) reads body landmark positions from the camera preview and counts
> completed reps. When the target is reached, the alarm stops.
>
> The camera is used only during an active alarm mission, never in the background,
> and the preview is visible to the user the entire time it is on.
>
> No image, video, or frame is ever stored or transmitted. Frames are analysed as
> they arrive and immediately released; nothing is written to disk, to the cache,
> or to a temporary file. Only numeric joint coordinates are derived from a frame,
> and only in memory. The app declares no internet permission, so transmission is
> not possible even in principle.

**Foreground service type:** `camera`, declared in the manifest and required
because the mission must survive the user's phone being at arm's length on the
floor while they exercise. The service is started from a visible activity, never
from the background.

---

## Store listing copy

**App name:** Reveille

**Short description** (80 char limit):

> An alarm that only stops when you've done the reps. No ads, no accounts.

*(72 characters.)*

**Full description:**

> Reveille is an alarm clock that will not turn off until you have physically got
> up and moved.
>
> Set an alarm. When it rings, there is no snooze button — only a camera and a
> rep counter. Do your squats, jumping jacks or pushups, and the alarm stops. Get
> back into bed, and it doesn't.
>
> **Free. Actually free.**
> No subscription, no ads, no "premium" tier holding the useful part hostage. No
> accounts to make. Nothing to pay for later.
>
> **It cannot leak your data, because it cannot talk to the internet.**
> Reveille does not request the internet permission. Not "we promise not to use
> it" — the permission is not there, so there is no network access to misuse.
> There is no server, no analytics, no crash reporting, and no third parties. Your
> alarms and your history are stored encrypted on your phone and disappear when
> you uninstall.
>
> **The camera never records anything.**
> It watches you exercise in the moment and counts reps from the position of your
> joints. No photo, no video, no frame is ever saved or sent. There is nowhere for
> it to go.
>
> **Exercises**
> • Squats
> • Jumping jacks
> • Pushups, including knee and incline variants
>
> **Also**
> • Repeating alarms for any days of the week
> • Set your own rep target
> • Personal calibration — do three reps and it learns your range of movement
> • A ten-second hold to abort, for the morning you genuinely need to
> • Streaks, so aborting costs you something
>
> **Honest about the hard part:** some phones — particularly Xiaomi, Samsung,
> Huawei, Oppo and Vivo — aggressively kill background apps, which can stop any
> alarm app from firing. Reveille includes a setup guide for your specific phone
> and re-checks its alarms every time you open it. No third-party app can fully
> solve this, and we would rather say so than let you find out at 9am.

**Category:** Tools
**Tags:** alarm clock, wake up, fitness
**Content rating:** Everyone

---

## Pre-submission checklist

- [ ] `bash tool/verify.sh` exits 0
- [ ] `flutter build appbundle --release` succeeds
- [ ] Release AAB/APK size recorded in `docs/PERF_BASELINE.md`, under 40 MB
- [ ] `docs/PRIVACY_POLICY.md` reachable in-app under Settings (P4-2)
- [ ] Assets produced per `docs/ASSETS_BRIEF.md` (P4-4)
- [ ] Data Safety form filled per the table above
- [ ] Full-screen intent declaration submitted
- [ ] Camera justification submitted
- [ ] Internal testing track before any wider release — `docs/04_BUILD_PLAN.md`
      P5-7 is explicit that the beta cohort is not skippable, because OEM alarm
      failures only appear across a spread of real devices

---

## Apple — stub

Not required for v1. **iOS is deferred** — see the Platforms section of
`docs/01_PRODUCT_SPEC.md` and the `[SCOPE]` entry in `DECISIONS.md`.

When iOS ships, this section needs:

- **Privacy Nutrition Label.** Expect "Data Not Collected" across every category,
  on the same reasoning as the Play table above. Apple's definitions differ in
  wording but not in substance for an app with no network access.
- **`NSCameraUsageDescription`**, which is already specified verbatim in
  `docs/05_NATIVE_CONTRACTS.md` — use that string, not a new one.
- **App Review notes** explaining that the app is an alarm and that AlarmKit is
  used as intended, plus a demo account statement (there are no accounts).
- **A decision about how to describe the product on iOS**, given that AlarmKit's
  stop control cannot be conditioned on completing reps. The current listing copy
  above would be false on the App Store as written. This is the reason iOS is
  deferred and it has to be resolved before any of the rest of this matters.
