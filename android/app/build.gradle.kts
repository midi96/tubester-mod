import com.android.build.gradle.internal.api.ApkVariantOutputImpl
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Optional release signing. Create android/key.properties (kept out of git — see
// android/.gitignore) to sign your own release builds for direct distribution,
// e.g. GitLab/GitHub releases or IzzyOnDroid:
//
//   storeFile=/absolute/path/to/upload-keystore.jks
//   storePassword=...
//   keyPassword=...
//   keyAlias=upload
//
// The main F-Droid repository ignores this and signs with its own key. When the
// file is absent (contributors, CI, F-Droid), release builds fall back to the
// debug key so `flutter run --release` still works.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "org.codeberg.pako.tubester"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "org.codeberg.pako.tubester"
        // flutter_zxing's native scanner requires API 23+ (Android 6.0).
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    // AGP otherwise embeds an encrypted list of dependencies in the APK signing
    // block for Google Play. F-Droid's scanner rejects that block, and nothing
    // outside Play consumes it.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }
}

// F-Droid publishes one APK per ABI (flutter build apk --split-per-abi) and
// requires a distinct versionCode for each. This maps pubspec's +N onto
// N*10+1/2/3 (armeabi-v7a/arm64-v8a/x86_64), replacing Flutter's default
// abi*1000+N numbering. Must stay in lockstep with the VercodeOperation list
// in the fdroiddata recipe.
val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)
android.applicationVariants.configureEach {
    val variant = this
    variant.outputs.forEach { output ->
        val abiVersionCode = abiCodes[output.filters.find { it.filterType == "ABI" }?.identifier]
        if (abiVersionCode != null) {
            (output as ApkVariantOutputImpl).versionCodeOverride = variant.versionCode * 10 + abiVersionCode
        }
    }
}

// The Flutter embedding pulls in the proprietary Play Core library for deferred
// components — a Play Store feature Tubester never uses. Keeping it out of the
// dependency graph keeps F-Droid's scanner happy; R8 (shrink=true in
// gradle.properties) is what strips the embedding's unused references to it.
configurations.all {
    exclude(group = "com.google.android.play", module = "core")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
