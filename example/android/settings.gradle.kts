pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.4.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")

// For developing the Bodyfit SDK itself: set BODYFIT_SDK_ANDROID_PATH to the Gradle build of the Bodyfit
// SDK for Android, and the plugin uses that build instead of kr.bfit:bodyfit-sdk from the Bodyfit
// repository. Both builds must use the same Android Gradle Plugin version.
System.getenv("BODYFIT_SDK_ANDROID_PATH")?.takeIf { it.isNotEmpty() }?.let { path ->
    includeBuild(path) {
        dependencySubstitution {
            substitute(module("kr.bfit:bodyfit-sdk")).using(project(":bodyfit"))
        }
    }
}
