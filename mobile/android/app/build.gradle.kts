// Descripción del archivo:
// Configuración Gradle del módulo `:app` para generar el APK universal de
// VeloCut (distribución directa / Uptodown) incluyendo:
// - Arquitecturas 32 bits (`armeabi-v7a`) y 64 bits (`arm64-v8a`)
// - Compilación C++23 vía CMake hacia FFmpeg 9.1 (`libvelocut_ffmpeg.so`)
// - Tarea integrada de Rust (`cargo-ndk`) en `preBuild` para `libvelocut_engine.so`

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.velocut.editor"
    compileSdk = System.getenv("ANDROID_COMPILE_SDK")?.toIntOrNull() ?: 37
    ndkVersion = System.getenv("ANDROID_NDK_VERSION") ?: "30.0.14904198"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.velocut.editor"
        minSdk = 24
        targetSdk = System.getenv("ANDROID_COMPILE_SDK")?.toIntOrNull() ?: 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        ndk {
            // Soporte explícito únicamente para dispositivos ARM de 32 bits y 64 bits
            abiFilters.clear()
            abiFilters.addAll(listOf("armeabi-v7a", "arm64-v8a"))
        }

        externalNativeBuild {
            cmake {
                abiFilters.clear()
                abiFilters.addAll(listOf("armeabi-v7a", "arm64-v8a"))
                cppFlags += listOf("-std=c++23", "-O3")
                arguments += listOf("-DANDROID_STL=c++_shared")
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("../../native_ffmpeg/CMakeLists.txt")
            version = System.getenv("ANDROID_CMAKE_VERSION") ?: "3.22.1"
        }
    }

    buildTypes {
        debug {
            ndk {
                abiFilters.clear()
                abiFilters.addAll(listOf("armeabi-v7a", "arm64-v8a"))
            }
        }
        release {
            // Firma de prueba para instalación directa en teléfono/Uptodown si no
            // se configura un keystore privado mediante variables de entorno.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
            pickFirsts += listOf("**/libc++_shared.so")
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
}

// Integración directa en Gradle para compilar el motor Rust antes de empaquetar el APK
val buildRustNativeEngine by tasks.registering(Exec::class) {
    workingDir = file("../../rust")
    commandLine(
        "cargo", "ndk",
        "-t", "armeabi-v7a",
        "-t", "arm64-v8a",
        "--platform", "24",
        "-o", "../android/app/src/main/jniLibs",
        "build", "--release"
    )
    isIgnoreExitValue = false
}

tasks.named("preBuild").configure {
    dependsOn(buildRustNativeEngine)
}
