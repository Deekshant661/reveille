# Operating rules for this repo

These override your defaults. Read them once, follow them for the whole build.

## Autonomy

Work continuously through `docs/04_BUILD_PLAN.md`. Do not ask for permission
between tasks. Do not summarise and wait. The human has explicitly asked not to
be prompted repeatedly.

The only human gate is Phase 5. Build the entire app — Android, iOS, all five
exercises — before asking the human to test anything. Do not stop mid-build to
request device testing.

Automated verification is not device testing and is never optional. It is how you
verify your own work without interrupting the human, and it is what makes Phase 5
tuning fast. Keeping the test suite green is a hard requirement.

When you face a choice the specs don't settle, decide it yourself, log it in
`DECISIONS.md` (create it if absent) as:

```
## <date> — <task-id> — <one-line decision>
Options considered: ...
Chose: ... because ...
Reversible: yes/no
```

## Verification is not optional

Every task names a verification command. Run it. A task is not done until it
passes. If you cannot make it pass after three honest attempts, log the failure
in `PROGRESS.md`, mark the task `BLOCKED-TECHNICAL`, and move on to the next
task that does not depend on it.

Baseline commands you will use constantly:

```bash
flutter analyze              # must be zero issues, not "zero errors"
dart format --set-exit-if-changed .
flutter test
cd android && ./gradlew assembleDebug   # must compile
```

Treat analyzer warnings as errors. `analysis_options.yaml` is configured strictly
in task P0-3; do not weaken it later to make something pass.

## Code standards

- Null safety throughout. No `!` bang operator except where you've just checked.
- No `print`. Use the `AppLog` wrapper from task P0-6.
- Every public class and method in `lib/domain/` and `lib/data/` gets a doc
  comment explaining *why*, not what.
- Files under 300 lines. If one grows past that, split it.
- No hardcoded strings in widgets — all copy goes in `lib/l10n/strings.dart`.
- No hardcoded colors, sizes, durations, or text styles in widgets. Everything
  comes from the token files built in task P0-8. This is enforced by a custom
  lint in task P0-9; do not disable it.

## Architecture rules

- `lib/domain/` has zero Flutter imports. Pure Dart. It must be unit-testable
  with no widget tree.
- `lib/data/` may not import from `lib/ui/`. Ever.
- Platform channels are only ever touched from `lib/platform/`. No `MethodChannel`
  anywhere else in the tree.
- Never pass camera frames or image bytes across the platform channel. Native
  code emits structured rep events only. This is a hard performance requirement,
  see `docs/05_NATIVE_CONTRACTS.md`.

## Privacy rules — these are product requirements, not nice-to-haves

- The Android manifest must **not** contain `android.permission.INTERNET`.
  Verify this in task P1-14. If a dependency needs it, replace the dependency.
- No analytics SDK. No crash reporting SDK. No Firebase. No network calls.
- No camera frame, image, or video is ever written to disk. Not to cache, not to
  a temp file, not "just for debugging."
- If you find yourself adding a dependency that phones home, stop and log it in
  `DECISIONS.md` as a rejected option.

## Testing

- Every state machine and pure function in `lib/domain/` gets unit tests.
  The rep counter in particular needs table-driven tests over synthetic
  landmark sequences — see task P2-3.
- Widget tests for each screen's core interaction, not pixel snapshots.
- Do not write tests that assert on implementation details you just wrote.
  Test the behaviour described in the task's acceptance criteria.

## Git

One commit per task. Message format `[P1-7] Add alarm scheduler repository`.
Never commit generated files, `.dart_tool`, build outputs, or keystores.
`.gitignore` is set up in P0-2.

## Things you must not do

- Do not scaffold with `flutter create` defaults and leave the counter app.
- Do not use `Material` default theming. The design system in
  `docs/03_DESIGN_SYSTEM.md` is the theme.
- Do not add Ultralytics YOLO or any AGPL-licensed dependency. It would force
  open-sourcing the entire app. ML Kit and MediaPipe only.
- Do not use a single joint angle to count pushups. Read
  `docs/06_PUSHUP_STRATEGY.md` before writing any pushup code — the approach is
  deliberately different from squats and getting it wrong wastes the whole phase.
- Do not build a backend. There is no server. This is intentional.
