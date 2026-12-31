import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.eclinicpro.eclinicpro_patient"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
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
