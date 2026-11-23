allprojects {
    repositories {
        google()
        mavenCentral()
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

// ─────────────────────────────────────────────────────────
// FIX: screen_protector 1.5.3 skips `apply plugin: 'kotlin-android'`
// on AGP 9+ without checking the `android.builtInKotlin` flag.
// Apply KGP here (version 2.4.0 from settings.gradle.kts).
//
// Also force Kotlin jvmTarget to 17 for ALL subprojects to match
// the app's Java 17 target, preventing "Inconsistent JVM Target"
// errors with KGP 2.4.0 (which defaults Kotlin to JVM 21).
// ─────────────────────────────────────────────────────────
subprojects {
    if (project.name == "screen_protector") {
        apply(plugin = "org.jetbrains.kotlin.android")
    }

    // Force all Kotlin compile tasks to target JVM 17.
    // configureEach is lazy — no afterEvaluate needed.
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }

    // Force Java compile options to JVM 17 for plugin subprojects like file_picker
    // (which default to JVM 11). We use afterEvaluate so our override runs AFTER the
    // plugin's own build.gradle sets compileOptions. We skip :app because
    // evaluationDependsOn(":app") has already finalized it (and it already targets 17).
    if (project.name != "app") {
        afterEvaluate {
            extensions.findByType<com.android.build.gradle.BaseExtension>()?.apply {
                compileOptions {
                    sourceCompatibility = JavaVersion.VERSION_17
                    targetCompatibility = JavaVersion.VERSION_17
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
