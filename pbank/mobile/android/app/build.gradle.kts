plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "af.pbank.app"
    compileSdk = 35
    ndkVersion = "27.2.12479018"

    defaultConfig {
        applicationId = "af.pbank.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"

        ndk {
            // Production 64-bit ARMv8 only (eliminates legacy 32-bit surface and halves APK size)
            abiFilters += listOf("arm64-v8a")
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

    buildTypes {
        release {
            // Signing with debug keys by default so `flutter build apk --release` installs directly for mobile testing
            // Replace with production upload keystore (`key.properties`) for Google Play release
            signingConfig = signingConfigs.getByName("debug")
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

val buildRustNativeCore by tasks.registering(Exec::class) {
    description = "Compiles Rust pbank_native_core to arm64-v8a libpbank_native_core.so via cargo-ndk"
    workingDir = file("../../../native_core")
    val jniOutDir = file("src/main/jniLibs")
    val prebuiltSo = file("src/main/jniLibs/arm64-v8a/libpbank_native_core.so")
    onlyIf {
        val hasCargo = System.getenv("PATH")?.split(File.pathSeparator)?.any { dir ->
            File(dir, "cargo").exists() || File(dir, "cargo.exe").exists()
        } == true
        hasCargo && !prebuiltSo.exists()
    }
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
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.security:security-crypto:1.0.0")
}
