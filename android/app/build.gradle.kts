import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing is configured via android/key.properties (gitignored).
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}

android {
    namespace = "com.bryanmills.parolejo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs java.time on older Android.
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.bryanmills.parolejo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Parolejo"
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        // Local debug and profile builds get their own id and name, so they
        // install next to the store build (signed with a different key)
        // instead of failing or forcing it off the phone.
        debug {
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appLabel"] = "Parolejo dev"
        }
        getByName("profile") {
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appLabel"] = "Parolejo dev"
        }
        release {
            // Sign with the upload keystore when key.properties exists;
            // fall back to debug keys so `flutter run --release` still works
            // on machines without the keystore.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

// The bundle is what goes to Play, so it is not packaged while the tree is unfit
// to ship (tool/check_store_build.dart says why). APKs, debug, profile and tests
// are not checked.
val checkStoreBuild = tasks.register<Exec>("checkStoreBuild") {
    val properties = Properties()
    rootProject.file("local.properties").inputStream().use { properties.load(it) }
    workingDir = rootProject.file("..")
    commandLine(
        "${properties.getProperty("flutter.sdk")}/bin/cache/dart-sdk/bin/dart",
        "tool/check_store_build.dart",
    )
}

tasks.matching { it.name == "packageReleaseBundle" }.configureEach {
    dependsOn(checkStoreBuild)
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Google Play's age range, for the check some places require (AgeCheck.kt).
    implementation("com.google.android.play:age-signals:0.0.6")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.16.1")
}
