#!/usr/bin/env bash
# Descripción del archivo:
# Script de compilación cruzada de FFmpeg 9.1 ("Gauss") para Android
# en arquitecturas de 32 bits (`armeabi-v7a`) y 64 bits (`arm64-v8a`).
# Se compila estrictamente SIN `--enable-gpl` ni `--enable-nonfree` (modo LGPL
# dinámico), habilitando `libavfilter` (`xfade`, `acrossfade`, `overlay`),
# codificador MJPEG para capturas de fotogramas y MediaCodec por hardware.

set -euo pipefail

FFMPEG_VERSION="${FFMPEG_VERSION:-9.1}"
ANDROID_NDK_HOME="${ANDROID_NDK_HOME:?Define ANDROID_NDK_HOME}"
API_LEVEL="${ANDROID_API_LEVEL:-24}"
HOST_TAG="linux-x86_64"
TOOLCHAIN="${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/${HOST_TAG}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_WORK="${ROOT_DIR}/.ffmpeg-build"
PREBUILT_OUT="${ROOT_DIR}/native_ffmpeg/prebuilt"
JNILIBS_OUT="${ROOT_DIR}/android/app/src/main/jniLibs"

mkdir -p "${BUILD_WORK}" "${PREBUILT_OUT}" "${JNILIBS_OUT}"

if [ ! -d "${BUILD_WORK}/ffmpeg-${FFMPEG_VERSION}" ]; then
  echo "Descargando FFmpeg ${FFMPEG_VERSION}..."
  curl -fsSL "https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz" -o "${BUILD_WORK}/ffmpeg.tar.xz"
  tar -xf "${BUILD_WORK}/ffmpeg.tar.xz" -C "${BUILD_WORK}"
fi

build_abi() {
  local ABI="$1"
  local ARCH="$2"
  local CPU="$3"
  local TRIPLE="$4"
  local EXTRA_CFLAGS="$5"

  local PREFIX="${PREBUILT_OUT}/${ABI}"
  local JNI_ABI_DIR="${JNILIBS_OUT}/${ABI}"
  mkdir -p "${PREFIX}" "${JNI_ABI_DIR}"

  local CC="${TOOLCHAIN}/bin/${TRIPLE}${API_LEVEL}-clang"
  local CXX="${TOOLCHAIN}/bin/${TRIPLE}${API_LEVEL}-clang++"
  local AR="${TOOLCHAIN}/bin/llvm-ar"
  local NM="${TOOLCHAIN}/bin/llvm-nm"
  local RANLIB="${TOOLCHAIN}/bin/llvm-ranlib"
  local STRIP="${TOOLCHAIN}/bin/llvm-strip"

  pushd "${BUILD_WORK}/ffmpeg-${FFMPEG_VERSION}" >/dev/null
  make distclean >/dev/null 2>&1 || true

  ./configure \
    --prefix="${PREFIX}" \
    --target-os=android \
    --arch="${ARCH}" \
    --cpu="${CPU}" \
    --enable-cross-compile \
    --cc="${CC}" \
    --cxx="${CXX}" \
    --ar="${AR}" \
    --nm="${NM}" \
    --ranlib="${RANLIB}" \
    --strip="${STRIP}" \
    --sysroot="${TOOLCHAIN}/sysroot" \
    --extra-cflags="-O3 -fPIC ${EXTRA_CFLAGS}" \
    --extra-ldflags="-Wl,-z,max-page-size=16384" \
    --disable-gpl \
    --disable-nonfree \
    --enable-shared \
    --disable-static \
    --disable-programs \
    --disable-doc \
    --disable-debug \
    --enable-jni \
    --enable-mediacodec \
    --enable-avformat \
    --enable-avcodec \
    --enable-avfilter \
    --enable-swscale \
    --enable-swresample \
    --enable-avutil \
    --disable-vulkan

  make -j"$(nproc)"
  make install
  popd >/dev/null

  cp -f "${PREFIX}"/lib/lib*.so "${JNI_ABI_DIR}/"
}

# 32-bit ARM (armeabi-v7a)
build_abi "armeabi-v7a" "arm" "armv7-a" "armv7a-linux-androideabi" "-march=armv7-a -mfloat-abi=softfp -mfpu=neon"

# 64-bit ARM (arm64-v8a)
build_abi "arm64-v8a" "aarch64" "armv8-a" "aarch64-linux-android" ""

echo "FFmpeg ${FFMPEG_VERSION} compilado con libavfilter (LGPL) para 32-bit y 64-bit."
