plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The key for uploads to Google Play. Only the release workflow sets these; every
// other build is signed with the debug key and can't be uploaded.
val uploadKeystore: String? = System.getenv("UPLOAD_KEYSTORE")
val uploadPassword: String? = System.getenv("UPLOAD_KEYSTORE_PASSWORD")

android {
    namespace = "app.waves.bible"
    // The notification package needs 37; Flutter's own default is still 36.
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Scheduled notifications use newer Java time classes.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "app.waves.bible"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // The app as AdMob knows it. Without one, Google's own for tests: the ads
        // library stops an app that has none, even when it never asks for an ad.
        manifestPlaceholders["admobApp"] =
            System.getenv("ADMOB_APP")?.ifEmpty { null } ?: "ca-app-pub-3940256099942544~3347511713"
    }

    signingConfigs {
        if (uploadKeystore != null) {
            create("upload") {
                storeFile = file(uploadKeystore)
                storePassword = uploadPassword
                keyAlias = "upload"
                keyPassword = uploadPassword
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = signingConfigs.getByName(if (uploadKeystore != null) "upload" else "debug")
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
