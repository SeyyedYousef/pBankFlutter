import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        load(FileInputStream(keystorePropertiesFile))
    }
}

android {
    namespace = "af.pbank.app"
    // Google Play 2026 Mandate (effective Aug 31, 2026): Android 16 (API 36)
    compileSdk = 36
    ndkVersion = "27.2.12479018"

    defaultConfig {
        applicationId = "af.pbank.app"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        ndk {
            // Production 64-bit ARMv8 only (eliminates legacy 32-bit surface and halves APK size)
            abiFilters += listOf("arm64-v8a")
        }
    }

    // Google Play 16 KB Memory Page Size Alignment Mandate for Android 15/16 native libraries
    packaging {
        jniLibs {
            useLegacyPackaging = false
        }
        resources {
            excludes += setOf(
                "/META-INF/{AL2.0,LGPL2.1}",
                "META-INF/DEPENDENCIES",
                "META-INF/LICENSE*",
                "META-INF/NOTICE*"
            )
        }
    }

    sourceSets {
        getByName("main") {
            jniLibs.srcDirs("src/main/jniLibs")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Uses production Play Upload Keystore when `key.properties` is present;
            // fails fast if `-PrequireReleaseKeystore=true` is passed without `key.properties`.
            val strictKeystore = (project.findProperty("requireReleaseKeystore") as? String) == "true"
            if (strictKeystore && !keystorePropertiesFile.exists()) {
                throw GradleException(
                    "Missing android/key.properties for production Play release. Copy android/key.properties.example and configure your upload keystore."
                )
            }
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // Binary hardening: R8 Full Mode + resource shrinking + native symbol stripping
            isMinifyEnabled = true
            isShrinkResources = true
            isDebuggable = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

val buildRustNativeCore by tasks.registering(Exec::class) {
    description = "Compiles Rust pbank_native_core to 16KB-aligned arm64-v8a libpbank_native_core.so via cargo-ndk"
    workingDir = file("../../../native_core")
    val jniOutDir = file("src/main/jniLibs")
    val prebuiltSo = file("src/main/jniLibs/arm64-v8a/libpbank_native_core.so")
    onlyIf {
        val hasCargo = System.getenv("PATH")?.split(File.pathSeparator)?.any { dir ->
            File(dir, "cargo").exists() || File(dir, "cargo.exe").exists()
        } == true
        hasCargo && !prebuiltSo.exists()
    }
    // Enforce 16 KB ELF page alignment required by Android 15/16 & Google Play
    environment("RUSTFLAGS", "-C link-arg=-Wl,-z,max-page-size=16384")
    commandLine(
        "cargo",
        "ndk",
        "-t",
        "arm64-v8a",
        "-o",
        jniOutDir.absolutePath,
        "build",
        "--release"
    )
}

tasks.matching { it.name == "preBuild" }.configureEach {
    dependsOn(buildRustNativeCore)
}

dependencies {
    implementation("com.google.android.play:integrity:1.4.0")
    implementation("androidx.activity:activity-ktx:1.10.1")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.security:security-crypto:1.0.0")
}
