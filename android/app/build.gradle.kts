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

    buildTypes {
        release {
            // TODO(P4-3): real signing config read from key.properties.
            // Debug keys for now so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // NotificationCompat / NotificationManagerCompat, used by the alarm chain.
    implementation("androidx.core:core-ktx:1.17.0")
}

flutter {
    source = "../.."
}
