# Store assets brief

**Google Play only.** v1 ships Android-only — see the Platforms section of
`docs/01_PRODUCT_SPEC.md`.

Every colour below is a token from `docs/03_DESIGN_SYSTEM.md`. Nothing here
introduces a colour the app does not already use; if a value appears here that
is not in the table below, it is a mistake.

| Token | Hex | Where it is used in these assets |
|---|---|---|
| `ink` | `#0B1120` | Every background, without exception |
| `sodium` | `#FF9130` | The one accent. Counters, the icon chevron, one word per caption |
| `chalk` | `#EFE9DC` | Primary text |
| `chalkMute` | `#8D93A1` | Secondary text |
| `moss` | `#5FA987` | Success only — the completed state |
| `rust` | `#D17D6A` | Warning only — appears in no store asset |

Typeface: **Archivo** for headings and numerals, **IBM Plex Sans** for body,
**IBM Plex Mono** for utility labels. All three are bundled in `assets/fonts/`
and are OFL-licensed, so they may be used in store artwork.

---

## Already generated — do not commission these

Two of the three P4-4 deliverables are built and in the repo, as vectors:

| Asset | File | Notes |
|---|---|---|
| Adaptive launcher icon | `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` + `drawable/ic_launcher_foreground.xml` | Vector, so it is crisp at every density and there are no PNGs to keep in sync. `minSdk` is 26, so every supported device gets the adaptive icon. A `monochrome` layer is declared, so Android 13+ themed icons work. |
| Launch splash | `android/app/src/main/res/drawable/launch_background.xml` (+ `drawable-night/`) | Flat `ink`. **The Flutter template shipped white here**, which on the alarm path meant a full-brightness white flash at 6am immediately before a dark UI — the "flashbang at 5am" the design system rules out. Both `LaunchTheme` and `NormalTheme` now inherit `Theme.Black` in the light-mode resource folder too, so a user with the system in light mode still gets a dark launch window. |

Colour mirrors live in `res/values/reveille_colors.xml`. That file is the one
legitimate place a token hex is duplicated — the launcher and splash are drawn
by Android before any Dart runs, so they cannot read the Dart tokens.
`test/docs/assets_test.dart` asserts the hex values still match, so the two
cannot drift.

### The icon mark

A `sodium` chevron pointing up, over a `chalk` baseline, on `ink`. It reads as
"get up" and it survives being 48px on a cluttered home screen, which is the
only test a launcher icon has to pass. Art stays inside the centre ~60dp of the
108dp canvas, so no launcher mask — circle, squircle, teardrop — can clip it.

**Play also requires a 512×512 PNG icon** for the store listing itself, which
cannot be a vector. Export it from the same vector at 512×512 with the `ink`
background baked in (not transparent — Play rejects alpha in the store icon).

---

## Feature graphic

**1024 × 500 PNG. No alpha. No rounded corners** — Play applies its own.

Play crops this differently across surfaces and overlays the app title on some
of them, so nothing important goes in the outer 15% on any edge.

- Background: flat `ink`.
- Left 55%: the wordmark **REVEILLE** in Archivo, `chalk`, uppercase, tracked
  +0.04em. Beneath it, in IBM Plex Sans `chalkMute` at roughly a third the
  size: *An alarm you have to earn.*
- Right 45%: the rep counter mid-mission — a large `sodium` numeral `12` in
  Archivo at the display weight, with `TO GO` beneath it in IBM Plex Mono
  `chalkMute`, uppercase. This is the actual counter from the mission screen at
  the actual proportions; it should look like a screenshot, not an illustration.
- Nothing else. No phone mockup, no photograph of a person, no gradient.

The reason for the restraint: the listing's whole claim is that the app is
plain and it works. A feature graphic with a stock photo of someone smiling
mid-jumping-jack undercuts that before the description is read.

---

## Screenshots — five, phone, portrait

**1080 × 1920 minimum, PNG, no alpha.** Take them from a real release build on
a real device, not from a mockup generator — Play's own guidance discourages
mockups, and a fabricated screenshot of an app that promises honesty is a bad
first move.

Each screenshot gets a caption band: the **top 18%** of the image, flat `ink`,
with the caption in Archivo `chalk` at roughly 64px, and **exactly one word or
figure in `sodium`** — the emphasised term, marked in bold below. Body copy in
IBM Plex Sans `chalkMute` where a second line is used.

Captions are final copy. Do not paraphrase them when producing the assets.

### 1 — The alarm list

**Caption:** Set it. There is no **snooze**.

**Second line:** Repeating alarms, your exercise, your rep count.

**Content:** The alarm list with three alarms — 06:30 weekdays / 20 squats
enabled, 07:15 weekends / 15 jumping jacks enabled, one disabled. The
next-alarm hero at the top showing a real duration (`in 7h 12m`). Not an empty
state.

### 2 — The alarm ringing

**Caption:** 6am. The only way out is **up**.

**Content:** The ring screen over a lock screen, sodium sweep visible, the
single `Start` control. The hold-to-abort control must be visible — it is in
the product and hiding it from the store would be the kind of small dishonesty
this listing is built to avoid.

### 3 — Counting reps

**Caption:** The camera counts. **Nothing** is recorded.

**Second line:** No frame is saved or sent. There is no internet permission.

**Content:** The mission screen mid-set: the large `sodium` remaining count,
the tally, the skeleton overlay on a real person. **Use a person who has
consented to a store screenshot**, and prefer a wide-ish framing where the
subject is not identifiable close-up — the app's whole pitch is that it does
not keep images of you, so the store page should not lead with a portrait.

### 4 — Done

**Caption:** Alarm off. You are **awake**.

**Content:** The mission summary at completion: `20 reps` in `moss`, the
duration, the completed tally, the streak line. This is the payoff shot and the
only one where `moss` appears.

### 5 — Privacy

**Caption:** No accounts. No ads. **No internet permission.**

**Second line:** Not a promise — a permission the app does not have.

**Content:** The Settings privacy section showing the real on-screen privacy
statement, with the `Privacy policy` control visible. Real text from the app,
not retyped marketing copy.

### Ordering

Play shows the first two screenshots in search results, so 1 and 2 carry the
proposition on their own: *it's an alarm* and *it will not let you go back to
bed*. 3 and 4 explain the mechanism and the reward. 5 is the differentiator
against every competitor in the category, and it goes last because it converts
someone already interested rather than catching someone scrolling.

---

## What is deliberately absent

- **No app preview video.** Optional, and a video of someone doing squats at
  6am is not going to sell better than the screenshots.
- **No tablet or Wear screenshots.** The app is phone-portrait only.
- **No promotional badges** ("Editor's Choice", "#1 in…"). Play forbids
  fabricated ones and there are no real ones.
- **No pricing or "FREE" flash.** Play already shows the price, and a free app
  shouting about being free reads like the paid ones that shout about a trial.

---

## Checklist

- [ ] 512×512 store icon PNG, no alpha, `ink` background baked in
- [ ] 1024×500 feature graphic PNG, no alpha
- [ ] Five phone screenshots, ≥1080×1920, PNG, from a real release build
- [ ] Captions match this document word for word
- [ ] Every colour used appears in the token table at the top
- [ ] Consent obtained for anyone visible in screenshot 3
