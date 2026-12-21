// The Android side of the bodyfit_sdk plugin. It calls the Bodyfit SDK for Android.
group = "kr.bfit.bodyfit_sdk"
version = "1.5.0"

buildscript {
    val kotlinVersion = "2.4.0"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.1.0")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
        // The Bodyfit SDK for Android. Apps that use this plugin add the same repository; see the README.
        maven("https://bfitappcoach.github.io/bodyfit-sdk-android")
    }
}

plugins {
    id("com.android.library")
}

android {
    namespace = "kr.bfit.bodyfit_sdk"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
    }

    defaultConfig {
        // The same as the Bodyfit SDK for Android.
        minSdk = 24
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // The version this plugin was built and tested with. While developing the SDK, the example app
    // replaces it with the SDK in the same repository; see example/android/settings.gradle.kts.
    implementation("kr.bfit:bodyfit-sdk:1.5.0")
    // Collects the SDK's flows on the main thread.
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}
