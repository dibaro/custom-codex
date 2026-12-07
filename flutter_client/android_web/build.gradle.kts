import dev.nulltogeek.codexremote.config.ServerOrigin

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val codexServerOrigin = ServerOrigin.parse(
    providers.gradleProperty("codexServerOrigin").getOrElse(ServerOrigin.DEFAULT_ORIGIN)
)

android {
    buildFeatures { buildConfig = true }
    sourceSets["main"].java.srcDir(rootProject.file("shared/server-origin/src/main/java"))
    sourceSets["test"].java.srcDir(rootProject.file("shared/server-origin/src/test/java"))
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
        buildConfigField("String", "CODEX_SERVER_ORIGIN", "\"${codexServerOrigin.value()}\"")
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
    testImplementation("junit:junit:4.13.2")
    implementation("androidx.core:core:1.13.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.1")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.8.0")
}
