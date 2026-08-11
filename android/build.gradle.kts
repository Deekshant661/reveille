allprojects {
    repositories {
        google()
        mavenCentral()
    }

    // Pin androidx.test to concrete versions.
    //
    // The `integration_test` package is a dev dependency, but Flutter's Gradle
    // plugin includes EVERY plugin as a subproject regardless — `configurePlugins`
    // uses `getPluginList()`, not `getPluginListWithoutDevDependencies()`, and
    // `FlutterAppPluginLoaderPlugin` calls `settings.include` unconditionally. So
    // `:integration_test` is configured and built even for `--release`.
    //
    // It declares `androidx.test:runner:1.2+`. A dynamic version cannot be
    // resolved from the cache once Gradle's 24-hour TTL lapses, so every release
    // build needed a live network round trip to dl.google.com — and failed
    // outright when DNS was unavailable, with an error naming the test runner
    // rather than the real cause. Forcing concrete versions makes release builds
    // reproducible and buildable offline.
    //
    // Bump these only alongside an `integration_test` upgrade that needs it.
    configurations.all {
        resolutionStrategy {
            force("androidx.test:runner:1.3.0")
            force("androidx.test:monitor:1.3.0")
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
