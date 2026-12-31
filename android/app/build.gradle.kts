import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Google Play upload key, made by tool/create_upload_key.sh. Not in Git.
val keyPropsFile = rootProject.file("key.properties")
val keyProps = Properties().apply {
    if (keyPropsFile.exists()) keyPropsFile.inputStream().use { load(it) }
}

android {
    namespace = "com.eclinicpro.eclinicpro_patient"
    compileSdk = 37   // flutter_local_notifications 23 needs 37; targetSdk (behaviour) is unchanged
    ndkVersion = flutter.ndkVersion

    // Real-phone debug builds (config/phone.json) use their own network rules,
    // which allow only this PC's Wi-Fi address. Every other debug build keeps
    // the emulator rules in src/debug/res. Release builds use neither.
    val dartDefines = (project.findProperty("dart-defines") as String?).orEmpty()
        .split(",").filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it)) }
    if ("LOCAL_TARGET=phone" in dartDefines) {
        sourceSets.getByName("debug").res.setSrcDirs(listOf("src/debugPhone/res"))
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Needed by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Permanent once the app is on Google Play.
        applicationId = "com.eclinicpro.eclinicpro_patient"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyPropsFile.exists()) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without the upload key, `flutter run --release` still works with
            // the debug key, but a Play bundle is refused (see below).
            signingConfig = signingConfigs.getByName(
                if (keyPropsFile.exists()) "release" else "debug"
            )
        }
    }
}

// Google Play rejects debug-signed bundles, so stop before building one.
gradle.taskGraph.whenReady {
    if (!keyPropsFile.exists() && hasTask(":app:bundleRelease")) {
        throw GradleException(
            "No upload key: run  bash tool/create_upload_key.sh  first (android/key.properties is missing)."
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
