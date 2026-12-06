plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    sourceSets["main"].java.srcDir(rootProject.file("shared/apk-updates/src/main/kotlin"))
    namespace = "dev.nulltogeek.codexremote.web"
    compileSdk = 35
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    defaultConfig {
        applicationId = "dev.nulltogeek.codexremote.web"
        minSdk = 30
        targetSdk = 35
        versionCode = 45
        versionName = "0.11.4"
    }
    System.getenv("CODEX_ANDROID_KEYSTORE")?.let {
        signingConfigs.getByName("debug").storeFile = file(it)
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    implementation("androidx.core:core:1.13.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.1")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.8.0")
}
