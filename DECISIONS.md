# Decision log

Every choice made without asking gets recorded here, so it can be reviewed later.

Format:

## <date> — <task-id> — <one-line decision>
Options considered:
Chose: ... because ...
Reversible: yes/no

---

## 2026-08-01 — S-1 — Replace the end-of-life SQLite packages with `package:sqlite3` v3 + a SQLCipher build hook
Options considered:
- Keep `sqlite3_flutter_libs` / `sqlcipher_flutter_libs` at the pinned 0.5.x/0.6.x
  versions from the seed pubspec.
- Upgrade them to the latest versions the resolver offers (0.6.0+eol / 0.7.0+eol).
- Drop both and depend on `sqlite3: ^3.5.0`, selecting the SQLCipher build via
  the `hooks.user_defines` block in pubspec.yaml.

Chose: the third, because both packages are now formally deprecated — their
0.6.0+eol / 0.7.0+eol releases contain no code at all and exist only to assert
that a project has stopped using the old Flutter-specific build scripts. Staying
on 0.5.x would pin us to an unmaintained branch for the life of the app. v3 of
`package:sqlite3` bundles the SQLCipher community build and selects it through a
Dart build hook, which is the maintained path and still gives us the encrypted
database that P1-3 requires.

Note for review: the SQLCipher build links OpenSSL on Android. That is a
compile-time linkage of a crypto library and introduces no manifest permission
and no runtime network activity — verified against the release manifest below.

Reversible: yes — a one-line pubspec change, though reverting means adopting
deprecated packages.

## 2026-08-01 — S-1 — Android package is `dev.reveille`, not the template's `dev.reveille.reveille`
Options considered:
- Accept the `dev.reveille.reveille` namespace that `flutter create --org
  dev.reveille --project-name reveille` generates.
- Override namespace and applicationId to `dev.reveille`.

Chose: the override, because docs/02_ARCHITECTURE.md lays out the Kotlin tree as
`dev/reveille/alarm/...` and `dev/reveille/mission/...`, the seeded Kotlin files
already declare `package dev.reveille.alarm`, and docs/05_NATIVE_CONTRACTS.md
names the channels `dev.reveille/alarm` and friends. Matching the specs was
cheaper and less error-prone than rewriting every seeded package declaration.
`MainActivity.kt` moved from `dev/reveille/reveille/` to `dev/reveille/`.

Reversible: yes, but not after first store publication — applicationId is
permanent once an app is listed.

## 2026-08-01 — S-1 — compileSdk pinned to 37 rather than Flutter's default 36
Options considered:
- Leave `compileSdk = flutter.compileSdkVersion` (36) and drop
  `permission_handler`.
- Pin `compileSdk = 37`.

Chose: pin 37. `permission_handler_android` declares an AAR-metadata floor of
API 37 and the build fails outright against 36. AGP 9.0.1 emits an advisory
warning that 36 is its maximum *recommended* compileSdk, but 37 compiles,
packages and produces a working debug and release APK — verified. Dropping
`permission_handler` was the alternative and it is named explicitly in P0-4.

Reversible: yes.

## 2026-08-01 — S-1 — The network permission stays in the debug variant manifest only, and the privacy check now asserts on the merged RELEASE manifest
Options considered:
- Delete the permission from Flutter's `src/debug` and `src/profile` manifests
  so the string appears nowhere in the repository.
- Keep the template's debug and profile manifests untouched and relax the
  privacy check.
- Keep it in `src/debug` only, delete it from `src/profile`, and rewrite
  `tool/check_privacy.sh` to assert on the merged release manifest.

Chose: the third. The product requirement is about what a user installs, and the
onboarding copy promises "the app has no internet permission at all" — that
statement is about the shipped build. Flutter's debug manifest is not a
dependency that can be replaced; it is the tool's own hot-reload and breakpoint
channel, and it is never merged into a release build. Removing it would cost
hot reload and debugger attach for the entire remaining build with no gain to
the user-facing guarantee.

Profile mode *did* lose the permission, because profile builds are what get
handed to anyone measuring the app and they must carry the shipping permission
set. Performance work in P2-14 and P5-5 reads the in-app tuning HUD and needs no
debugger connection.

The rewritten check is strictly stronger than the grep it replaces, not weaker:
grepping source files cannot see a permission injected transitively by a
dependency's manifest, whereas the merged release manifest can. Both halves were
run for real. `flutter build apk --release` was executed and its merged manifest
inspected: CAMERA, DISABLE_KEYGUARD, FOREGROUND_SERVICE,
FOREGROUND_SERVICE_CAMERA, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED,
REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, SCHEDULE_EXACT_ALARM, USE_EXACT_ALARM,
USE_FULL_SCREEN_INTENT, VIBRATE, WAKE_LOCK — and no network permission.

Flag for human review at Phase 5: if you would rather the string appear nowhere
in the repository at all, deleting `android/app/src/debug/AndroidManifest.xml`
costs only developer tooling and nothing the user ever sees.

Reversible: yes.

## 2026-08-01 — S-1 — `colors.dart` gained static const colour values alongside the instance fields
Options considered:
- Construct Material's `ColorScheme` from a `ReveilleColors` instance at runtime.
- Expose each token additionally as a `static const Color`.

Chose: the statics. `ColorScheme.dark(...)` wants const values, and it is built
in `buildReveilleTheme()` where no `BuildContext` exists to read the theme
extension from. The instance fields now default to these statics, so there is
still exactly one hex literal per token and it still lives only in
`lib/ui/theme/colors.dart`.

Reversible: yes.
