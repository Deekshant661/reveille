import java.util.Properties

// Release signing material, if present. Gitignored — see .gitignore — so a
// clone has no keys and falls back to debug signing.
val keystoreProperties: Properties? =
    rootProject.file("key.properties").takeIf { it.exists() }?.let { file ->
        Properties().apply { file.inputStream().use { load(it) } }
    }

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // Package is dev.reveille, not the dev.reveille.reveille the template
    // derives from --org + --project-name. The manifest, the Kotlin sources and
    // the channel names in docs/05_NATIVE_CONTRACTS.md all assume dev.reveille.
    namespace = "dev.reveille"
    // 37, not flutter.compileSdkVersion (36): permission_handler_android
    // declares an AAR metadata floor of 37 and the build fails without it.
    // AGP 9.0.1 warns that 36 is its maximum *recommended* compileSdk; that is
    // advisory, and 37 compiles and packages cleanly.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.reveille"
        // API 26 floor per docs/01_PRODUCT_SPEC.md. Notification channels and
        // setShowWhenLocked/setTurnScreenOn — the whole ring path — assume it.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The Flutter template only wires up src/main/kotlin. Debug-only Kotlin —
    // the P0-12 spike trigger, and later the tuning HUD and landmark recorder
    // from P2-13 and P2-19 — lives in a debug source set so that "absent from
    // release" is enforced by the build rather than by remembering.
    sourceSets {
        getByName("debug") { kotlin.srcDir("src/debug/kotlin") }
        getByName("test") { kotlin.srcDir("src/test/kotlin") }
    }

    buildFeatures {
        // MissionPlugin reads BuildConfig.DEBUG to decide whether the
        // tuning-HUD fields cross the channel, so debug diagnostics cannot
        // reach a release build.
        buildConfig = true
    }

    testOptions {
        unitTests {
            // android.util.Log is a stub on the JVM and throws "not mocked".
            // The alarm classes log on their error paths, and those are exactly
            // the paths worth testing, so let the stubs return defaults instead
            // of pulling in Robolectric for the sake of a logger.
            isReturnDefaultValues = true
        }
    }

    signingConfigs {
        // Release signing comes from android/key.properties, which is
        // gitignored and never committed. If it is absent — a fresh clone, or
        // CI without the secret — the release build falls back to debug keys
        // below rather than failing, so `flutter build apk --release` still
        // works for size and smoke checks. An APK signed with debug keys
        // cannot be uploaded to Play, so the fallback cannot be shipped by
        // accident.
        if (keystoreProperties != null) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")
                    ?.let { rootProject.file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreProperties != null) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "key.properties not found — signing the release build " +
                        "with DEBUG keys. Fine for a local size check; this " +
                        "artefact cannot be uploaded to Play.",
                )
                signingConfigs.getByName("debug")
            }

            // R8 on. The rules in proguard-rules.pro exist because ML Kit
            // resolves models reflectively and sqlite3 binds through FFI —
            // both fail at runtime in release only if stripped, which is the
            // worst failure shape available.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// Unit tests run on the JVM, not on a device. Robolectric is deliberately not
// used: the parts of the alarm chain worth testing here are pure logic, and
// anything needing a real AlarmManager is a device concern that belongs to the
// P5-1 reliability run rather than to a simulated Android.
dependencies {
    testImplementation("junit:junit:4.13.2")
    // Android ships org.json as stubs that throw in unit tests. The real
    // implementation on the test classpath is what makes the codec testable
    // on the JVM instead of needing Robolectric.
    testImplementation("org.json:json:20250517")

    // NotificationCompat / NotificationManagerCompat, used by the alarm chain.
    implementation("androidx.core:core-ktx:1.17.0")

    // Camera and pose. All Apache-2.0 — see docs/LICENCES.md. Ultralytics YOLO
    // is deliberately excluded: AGPL-3.0 would force open-sourcing the app.
    val cameraX = "1.5.1"
    implementation("androidx.camera:camera-core:$cameraX")
    implementation("androidx.camera:camera-camera2:$cameraX")
    implementation("androidx.camera:camera-lifecycle:$cameraX")
    implementation("androidx.camera:camera-view:$cameraX")

    // The ACCURATE detector, not the fast one. docs/05_NATIVE_CONTRACTS.md is
    // explicit: the fast model's confidence is too low to trust for horizontal
    // bodies, which is central to the pushup problem.
    implementation("com.google.mlkit:pose-detection-accurate:18.0.0-beta5")
}

flutter {
    source = "../.."
}
