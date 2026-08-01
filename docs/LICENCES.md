# Dependency licences

Every dependency Reveille ships or builds with, and the licence it carries.

**The rule: permissive only. Reject anything AGPL.** An AGPL dependency — most
relevantly Ultralytics YOLO, which is the obvious-looking choice for pose work —
would oblige us to open-source the entire application. Pose detection therefore
comes from ML Kit on Android and MediaPipe on iOS, both Apache-2.0.

Licences below were read from the `LICENSE` file in each package's pub cache
directory at the resolved version, not from memory or from pub.dev summaries.

## Runtime dependencies

| Package | Version | Licence | Why we need it |
|---|---|---|---|
| `flutter_riverpod` | 3.4.2 | MIT | State management and dependency injection. |
| `go_router` | 17.3.0 | BSD-3-Clause (Flutter Authors) | Routing, including the dedicated ring and mission routes the alarm chain launches into. |
| `drift` | 2.34.3 | MIT | Typed SQLite layer for `alarms`, `mission_sessions`, `settings`. |
| `sqlite3` | 3.5.0 | MIT | The SQLite binding. Built against SQLCipher via the `hooks.user_defines` block in `pubspec.yaml`; see the note below. |
| `path_provider` | 2.1.6 | BSD-3-Clause (Flutter Authors) | Locating the database directory. |
| `flutter_secure_storage` | 10.3.1 | BSD-3-Clause | Holds the SQLCipher key in the platform keystore. |
| `google_fonts` | 8.2.1 | BSD-3-Clause (Flutter Authors) | Archivo and IBM Plex, per the design system. See the bundling note below. |
| `permission_handler` | 13.0.0 | MIT | Camera, notification and battery-exemption permission flows. |
| `device_info_plus` | 13.2.0 | BSD-3-Clause (Chromium Authors) | Resolving `Build.MANUFACTURER` to an OEM profile for the autostart wizard. |
| `timezone` | 0.11.1 | BSD-2-Clause | DST-correct next-occurrence maths in P1-2. |
| `freezed_annotation` | 3.1.0 | MIT | Annotations for the immutable domain models. |
| `json_annotation` | 4.12.0 | BSD-3-Clause (Dart Authors) | Annotations for model serialisation. |

## Build-time and test-only dependencies

Not shipped in the APK or IPA.

| Package | Version | Licence | Why we need it |
|---|---|---|---|
| `build_runner` | 2.15.1 | BSD-3-Clause (Dart Authors) | Code generation driver. |
| `drift_dev` | 2.34.0 | MIT | Drift schema codegen. |
| `freezed` | 3.2.5 | MIT | Immutable model codegen. Pinned below 3.2.6 — see note. |
| `json_serializable` | 6.14.1 | BSD-3-Clause (Dart Authors) | JSON codegen. |
| `mocktail` | 1.0.5 | MIT | Test doubles, including the mocked `MethodChannel` in P1-5. |
| `flutter_lints` | 6.0.0 | BSD-3-Clause (Flutter Authors) | Lint baseline that `analysis_options.yaml` tightens. |

## Native pose and camera libraries

Added in P2-7 and P3-5 rather than through pub, but they are the licence
question that actually matters, so they are recorded here now.

| Library | Platform | Licence | Note |
|---|---|---|---|
| ML Kit Pose Detection | Android | Apache-2.0 | Google Play Services component. |
| CameraX (`androidx.camera`) | Android | Apache-2.0 | |
| `androidx.core` | Android | Apache-2.0 | Already a direct Gradle dependency for `NotificationCompat`. |
| MediaPipe Pose Landmarker | iOS | Apache-2.0 | |
| **Ultralytics YOLO** | — | **AGPL-3.0 — REJECTED** | Would force open-sourcing the whole app. Recorded as a rejected option, per CLAUDE.md. |

## Notes worth reading before changing a dependency

**SQLCipher and OpenSSL.** `package:sqlite3` v3 selects its SQLite build through
a Dart build hook. We select `source: sqlcipher`, which on Android links
OpenSSL (Apache-2.0). This is a compile-time linkage of a crypto library: it
adds no manifest permission and makes no network call. Verified against the
merged release manifest in S-1, which requests no network permission.

**Fonts are bundled, not fetched.** `google_fonts` will download font files over
HTTP at runtime if they are not bundled as assets. Reveille has no network
permission, so that path cannot work and would silently fall back to a system
font. The design system's typography is load-bearing, so P0-8 bundles Archivo
and IBM Plex as local assets and configures `google_fonts` accordingly. Both
families are SIL Open Font License 1.1. **Do not rely on runtime font fetching.**

**`freezed` is pinned below 3.2.6.** The resolver otherwise selects
`3.2.6-dev.1`, a prerelease. Codegen output ends up committed to the repository,
so a prerelease generator is not something to ship on. Revisit when 3.2.6 is
released as stable.
