plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    sourceSets["main"].java.srcDir(rootProject.file("shared/apk-updates/src/main/kotlin"))
    sourceSets["main"].java.srcDir(rootProject.file("flutter_client/android_web/src/main/java"))
    sourceSets["main"].res.srcDir(rootProject.file("flutter_client/android_web/src/main/res"))
    sourceSets["main"].assets.srcDir(file("../build/android"))
    packaging.jniLibs.pickFirsts.add("**/libc++_shared.so")
    namespace = "dev.nulltogeek.codexremote.web"
    compileSdk = 35
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    defaultConfig {
        applicationId = "dev.nulltogeek.codexremote.web"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        minSdk = 30
        targetSdk = 35
        versionCode = 73
        versionName = "0.13.25"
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
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    androidTestImplementation("androidx.test.espresso:espresso-core:3.6.1")
    implementation("com.facebook.react:react-android:0.79.7")
    implementation("com.facebook.react:hermes-android:0.79.7")
    implementation("androidx.core:core:1.13.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.1")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.8.0")
}
