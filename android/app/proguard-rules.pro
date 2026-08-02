# R8 rules for the release build.
#
# Two libraries in this app resolve types at runtime and so cannot be shrunk
# blind: ML Kit, which loads its pose models through reflection, and Drift's
# SQLCipher-backed sqlite3 binding, which reaches native code through FFI. Both
# fail *at runtime, in release only* if stripped — the worst possible failure
# shape, because the debug build stays green and the alarm dies on a user's
# phone at 6am.
#
# Every rule below states what breaks without it. A rule with no reason is a
# rule nobody can safely delete later.

# ---------------------------------------------------------------------------
# ML Kit pose detection
# ---------------------------------------------------------------------------
# ML Kit loads model implementations by class name at runtime. Without these,
# `PoseDetection.getClient()` throws ClassNotFoundException in release, and the
# mission fails the moment the camera starts.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-dontwarn com.google.mlkit.**

# The bundled accurate pose model is registered through a manifest-declared
# component that R8 cannot see referenced from code.
-keep class com.google.mlkit.vision.pose.** { *; }
-keep class com.google.mlkit.vision.pose.accurate.** { *; }

# ML Kit's internal classes carry annotations R8 will otherwise drop, which
# breaks its own reflective lookups.
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# ---------------------------------------------------------------------------
# Drift / sqlite3 / SQLCipher
# ---------------------------------------------------------------------------
# The sqlite3 package binds to native code through FFI. The Dart side is
# unaffected by R8, but the loader that finds the shared library is Java and
# must survive.
-keep class org.sqlite.** { *; }
-keep class net.zetetic.** { *; }
-dontwarn org.sqlite.**
-dontwarn net.zetetic.**

# ---------------------------------------------------------------------------
# Flutter and plugins
# ---------------------------------------------------------------------------
# The embedding is referenced from the manifest and from generated
# registrants, both of which R8 traces — but plugin channel handlers are
# instantiated reflectively by the registrant, so keep the plugin surface.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugin.** { *; }
-dontwarn io.flutter.embedding.**

# ---------------------------------------------------------------------------
# This app's own native surface
# ---------------------------------------------------------------------------
# Receivers, services and activities are named in AndroidManifest.xml. R8 keeps
# manifest-referenced components automatically, but the alarm chain is the
# highest-consequence code in the project — a stripped receiver is a missed
# alarm with no error anywhere — so it is kept explicitly rather than trusted
# to the default.
-keep class dev.reveille.MainActivity { *; }
-keep class dev.reveille.alarm.** { *; }
-keep class dev.reveille.mission.** { *; }

# ---------------------------------------------------------------------------
# CameraX
# ---------------------------------------------------------------------------
# CameraX resolves camera implementations by name from metadata.
-keep class androidx.camera.** { *; }
-dontwarn androidx.camera.**

# ---------------------------------------------------------------------------
# Kotlin
# ---------------------------------------------------------------------------
-keepclassmembers class ** {
    @kotlin.jvm.JvmStatic *;
}
-dontwarn kotlin.**

# ---------------------------------------------------------------------------
# Deliberately NOT kept
# ---------------------------------------------------------------------------
# No -keep for any analytics, crash-reporting or advertising SDK, because none
# is present. If a rule for one ever appears here, that is the review signal
# that a dependency has been added in violation of the privacy rules in
# CLAUDE.md — `tool/check_privacy.sh` should catch it first.
#
# No -dontobfuscate. Obfuscation is on, which is what makes the "no debug
# logging in release" claim durable: AppLog compiles to nothing in release via
# a const branch, and R8 removes the dead code entirely.
