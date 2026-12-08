// Descripción del archivo:
// Script de compilación de Cargo (`build.rs`).
// Cuando se compila para Android (`CARGO_CFG_TARGET_OS == "android"`), indica a
// Cargo dónde localizar `libvelocut_ffmpeg.so` compilado por CMake + NDK r30
// según la arquitectura ABI (armeabi-v7a de 32 bits o arm64-v8a de 64 bits).

use std::env;
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-env-changed=VELOCUT_FFMPEG_BRIDGE_DIR");

    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    if target_os != "android" {
        return;
    }

    let target_arch = env::var("CARGO_CFG_TARGET_ARCH").unwrap_or_default();
    let abi = match target_arch.as_str() {
        "aarch64" => "arm64-v8a",
        "arm" => "armeabi-v7a",
        "x86_64" => "x86_64",
        other => other,
    };

    if let Ok(custom_dir) = env::var("VELOCUT_FFMPEG_BRIDGE_DIR") {
        println!("cargo:rustc-link-search=native={custom_dir}");
    } else {
        let manifest_dir =
            PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap_or_else(|_| ".".into()));
        let mobile_root = manifest_dir.parent().unwrap_or(&manifest_dir);
        let cmake_dir = mobile_root.join(".cmake-build").join(abi);
        let jni_dir = mobile_root
            .join("android/app/src/main/jniLibs")
            .join(abi);
        println!("cargo:rustc-link-search=native={}", cmake_dir.display());
        println!("cargo:rustc-link-search=native={}", jni_dir.display());
    }

    println!("cargo:rustc-link-lib=dylib=velocut_ffmpeg");
}
