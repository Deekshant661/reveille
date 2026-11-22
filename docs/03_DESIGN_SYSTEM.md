# Design System

## Direction

> **Revised 2026-11-22.** The palette was deep indigo with a saturated sodium
> orange. Two problems with it. The owner's own read: it looked like Strava.
> And saturated orange on near-black is one of the commonest defaults in
> generated dark UI — a palette arrived at by habit rather than by choice.
>
> The idea underneath was sound, but pointed the wrong way. A sodium
> streetlamp is the light of the night that is **still going**; this app
> exists to end the night. So the same moment is read differently: the **blue
> hour**, the period before sunrise when the sky is deeply saturated blue and
> the first light is pale. The ground became a colour rather than a dark
> neutral, and the accent became pale dawn gold — warm against a cold ground,
> but far less saturated than any sports brand's orange.
>
> The accent also stopped being decoration. At 104sp the home clock is the
> largest block of colour in the app, and filling it with the accent taught
> the eye that the accent means "large" rather than "act on this" — while
> throwing a lot of bright pixels at someone checking the time in a dark room.
> The clock is chalk now. **The accent is spent only on controls and live
> state: buttons, toggles, the rep count.** The token was renamed `sodium` →
> `dawn`, because a name that describes a lamp the palette no longer contains
> is a name that misleads whoever reads it next.

The app lives in one specific moment: the dark before dawn, seen from inside a
room lit only by a streetlamp through the curtains. Everything derives from that.
Deep desaturated indigo, not black — black is a UI default, pre-dawn indigo is a
place. The single accent is dawn-vapour amber, the colour of a streetlight,
which is the only warm thing awake at that hour.

The counting vocabulary comes from chalk: tally marks on a wall, five-bar gates.
That's where the signature element comes from.

The aesthetic risk, taken deliberately: **the numerals are ultra-wide, not
condensed.** Every clock app reaches for condensed athletic type. Wide numerals
at very large sizes are more legible to a squinting, half-blind user across a
dark room, and they look like nothing else in the category. This is justified by
the use case, not by taste.

## Colour tokens

Define in `lib/ui/theme/colors.dart` as a `ReveilleColors` class. No other hex
values anywhere in the codebase.

| Token | Hex | Use |
|---|---|---|
| `ink` | `#08182A` | App background. The pre-dawn sky. |
| `slate` | `#11283E` | Cards, raised surfaces, list rows |
| `slateHi` | `#1A3650` | Pressed/hover state of slate surfaces |
| `bruise` | `#2B3A63` | Gradient mid-stop, decorative depth only |
| `dawn` | `#F6CB7E` | THE accent. Primary actions, active states, rep count |
| `dawnDim` | `#8A6B3A` | Disabled/pending accent, tally marks not yet earned |
| `chalk` | `#EDE9E1` | Primary text, tally marks |
| `chalkMute` | `#93A2B4` | Secondary text, labels, inactive |
| `moss` | `#6FBF9B` | Success only. Mission complete. Never decorative. |
| `rust` | `#E08C7A` | Destructive: delete alarm, abort mission. Lightened from `#C4573F` in P1-16 — the original failed the 4.5:1 floor on all three surfaces. |

Gold-on-blue carries every screen. Do not introduce a second accent hue. If
something needs emphasis and amber is taken, use weight or scale instead.

There is **no light theme.** This is an app you use in the dark, and a light mode
would be a flashbang at 5am. Settings has no theme toggle. Log this in
`DECISIONS.md` as intentional.

## Typography

Via `google_fonts`. Three roles, no more.

**Display — Archivo, weight 800, stretch 125% (expanded).**
Clock faces, the rep counter, screen titles. Used at large sizes only, never
below 24sp. Tight tracking (-0.02em) because expanded faces at scale need it.

**Body — IBM Plex Sans, weights 400 and 600.**
All prose, list content, buttons, form fields.

**Utility — IBM Plex Mono, weight 500, uppercase, tracking +0.12em.**
Labels, eyebrows, timestamps, metadata, section headers. This is what gives the
interface its instrument-panel feel. Use sparingly and consistently — a label
labels, nothing more.

Scale, in `lib/ui/theme/typography.dart`:

| Name | Size / line height | Role |
|---|---|---|
| `clockHero` | 104 / 0.9 | Ring screen time |
| `counterHero` | 128 / 0.9 | Mission rep count |
| `display` | 40 / 1.05 | Screen titles |
| `displaySm` | 28 / 1.15 | Card titles, alarm times in list |
| `body` | 16 / 1.5 | Prose |
| `bodySm` | 14 / 1.45 | Secondary prose |
| `label` | 12 / 1.2 | Utility, uppercase, tracked |

## Spacing, radius, motion

4pt base scale: 4, 8, 12, 16, 24, 32, 48, 64. Named `space1`…`space8`.

Radius: `rSm` 8, `rMd` 14, `rLg` 22, `rPill` 999. Cards use `rLg` — generous
radius keeps the dark palette from reading as brutalist.

Motion in `lib/ui/theme/motion.dart`:

| Token | Duration | Curve |
|---|---|---|
| `quick` | 140ms | `Curves.easeOutCubic` |
| `standard` | 260ms | `Curves.easeOutCubic` |
| `slow` | 420ms | `Curves.easeOutQuint` |
| `tallyStroke` | 180ms | `Curves.easeOut` |

Every animation must check `MediaQuery.disableAnimations` and degrade to instant.
Motion is spent in exactly two places: the tally stroke, and the ring screen's
dawn sweep. Everywhere else, transitions are quiet.

## The signature element: the tally

This is the one thing the app is remembered by. Do not dilute it by adding other
flourishes.

Reps are drawn as chalk tally marks in five-bar gates — four verticals and a
diagonal strike through. Earned marks are `chalk`; the remaining target is
pre-drawn in `dawnDim` at 20% opacity so the user sees how far they have to go.

Each mark is a hand-drawn stroke: a `CustomPainter` with a slight random jitter
in start/end points and a subtly variable stroke width, seeded per-session so it
doesn't re-randomise on rebuild. Marks animate on with `tallyStroke` — the stroke
draws from one end to the other, not a fade.

At the moment the last mark lands, the diagonal strike sweeps across the final
gate and the whole tally flashes to `moss` once, briefly. That's the reward. No
confetti, no sound effect beyond the completion tone.

Spec the painter in task P2-8. It sits above the camera preview on the mission
screen and appears again in the stats screen as the streak visualisation.

## Screen layouts

ASCII wireframes are the contract. Follow the hierarchy, not the pixel positions.

### Alarm list — the home screen

The next alarm is not a list row. It's the hero, stated as a duration because
that's what the user actually wants to know at 11pm.

```
┌──────────────────────────────┐
│ REVEILLE            [ ⚙ ]    │  utility label, settings
│                              │
│  NEXT ALARM                  │  label
│  06:30                       │  clockHero, dawn
│  in 7h 12m · 20 squats       │  bodySm, chalkMute
│                              │
│  ─────────────────────────   │  hairline, slateHi
│  ALL ALARMS                  │  label
│  ┌────────────────────────┐  │
│  │ 06:30  Mon–Fri     [●] │  │  displaySm time, switch
│  │ 20 squats              │  │  bodySm chalkMute
│  └────────────────────────┘  │
│  ┌────────────────────────┐  │
│  │ 08:00  Sat Sun     [○] │  │  disabled: chalkMute time
│  └────────────────────────┘  │
│                              │
│              ┌────────────┐  │
│              │ + Add alarm│  │  dawn pill, rPill
└──────────────└────────────┘──┘
```

### Ring screen

Nothing but time and one action. No snooze, because there isn't one. The dawn
sweep is a slow gradient wash moving behind the time, `slow` duration on repeat —
the only ambient motion in the app.

```
┌──────────────────────────────┐
│                              │
│                              │
│  06:30                       │  clockHero, chalk
│  TIME TO MOVE                │  label, dawn
│                              │
│  ┌────────────────────────┐  │
│  │  ▌▌▌▌ 20 SQUATS        │  │  the pre-drawn tally, dim
│  └────────────────────────┘  │
│                              │
│  ┌────────────────────────┐  │
│  │     Start squats       │  │  dawn, full width, 64h
│  └────────────────────────┘  │
│  hold 10s to skip            │  bodySm chalkMute, low
└──────────────────────────────┘
```

### Mission screen

Camera fills the frame. Everything else floats over it with a scrim so text stays
legible against any background. The count is the largest thing on screen because
it must be readable from three metres away, mid-squat, without glasses.

```
┌──────────────────────────────┐
│ [camera preview, full bleed] │
│                              │
│              12              │  counterHero, dawn, centred
│           TO GO              │  label, chalk
│                              │
│  ▌▌▌▌̸ ▌▌▌                    │  tally, bottom third
│                              │
│  Go lower                    │  body, dawn — form hint
│                              │
│  hold to abort               │  bodySm chalkMute
└──────────────────────────────┘
```

Skeleton overlay draws in `dawn` at 60% opacity, 3px joints, 2px bones. The
tracked-and-valid state is amber; when a required landmark drops below the
confidence floor, that limb greys to `chalkMute` so the user can *see* that
they're out of frame rather than being told in words. For pushups, the limbs on
the non-locked side draw at 20% opacity — an honest signal that we aren't
trusting them.

### The placement guide — pushups only

This is the highest-leverage screen in the app for accuracy, because pushup
detection is dominated by where the phone sits. Give it real design attention;
a dotted rectangle will not do the job.

Shown during calibration, before counting starts:

```
┌──────────────────────────────┐
│ [dim camera preview]         │
│                              │
│  GET IN POSITION             │  label, dawn
│                              │
│      ╭──────────────╮        │  prone silhouette in dawn
│      │   ⌐≡≡≡≡≡≡    │        │  at 30% opacity, filling
│      ╰──────────────╯        │  when the body aligns
│                              │
│  ┌────────────────────────┐  │
│  │  📱 Prop your phone    │  │  slate card, the placement
│  │  at knee height, off   │  │  diagram — a small isometric
│  │  your shoulder, about  │  │  sketch of phone-to-body
│  │  an arm's length away  │  │  geometry, not a photo
│  │                        │  │
│  │  A water bottle or     │  │  bodySm chalkMute — concrete
│  │  shoe works.           │  │  props, because "prop it up"
│  └────────────────────────┘  │  is useless advice at 5am
│                              │
│  Prop your phone higher      │  live guidance, dawn
└──────────────────────────────┘
```

The silhouette fills with `dawn` proportionally as alignment improves, so the
user gets continuous feedback rather than a binary pass/fail. When alignment
holds, it flashes `moss` once and counting begins. No button — holding position
*is* the confirmation, because you cannot tap a screen from a plank.

### Onboarding

One permission per screen. Each screen says plainly what it's for and — because
this is the whole brand — what we don't do with it.

```
┌──────────────────────────────┐
│ STEP 2 OF 6                  │  label
│                              │
│  Camera                      │  display
│                              │
│  Reveille watches you squat  │  body
│  so it knows when to stop    │
│  ringing.                    │
│                              │
│  Nothing is recorded.        │  body, dawn
│  Nothing leaves your phone.  │
│  The app has no internet     │
│  permission at all.          │
│                              │
│  ┌────────────────────────┐  │
│  │    Allow camera        │  │
│  └────────────────────────┘  │
│  Why this is required        │  text button, chalkMute
└──────────────────────────────┘
```

## Quality floor — non-negotiable

- Every tap target ≥ 48×48dp
- Visible focus indicators: 2px `dawn` ring, 2px offset
- Text contrast ≥ 4.5:1 against its background. Verify `chalkMute` on `slate`
  passes; if it doesn't, lighten `chalkMute`, don't lower the bar.
- `disableAnimations` respected everywhere
- Semantic labels on every icon-only control
- Layout survives 200% text scale without clipping — test it in P1-16
- The ring and mission screens must be usable one-handed and half-asleep. If a
  control needs precision, it's wrong.
