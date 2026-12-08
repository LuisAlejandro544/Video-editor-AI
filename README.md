# VeloCut

Editor de video móvil modular para Android (32 bits `armeabi-v7a` y 64 bits `arm64-v8a`) orientado a distribución directa en APK, junto con un servidor Express de orquestación IA (Gemini) y una entrada web mínima (`Hello World`).

## Stack real implementado

- **Interfaz móvil:** Flutter 3.50.2 + Dart 3.14.2 (`material_ui`, `cupertino_ui`, `ffi`, `file_picker`, `path_provider`, `permission_handler`, `video_player`).
- **Motor nativo:** Rust 1.100.1 (Edition 2024, `libc`, `serde`, `serde_json`, `thiserror`) compilado como `libvelocut_engine.so`.
- **Procesamiento de video puro:** C++23 directo contra la API C de **FFmpeg 9.1 ("Gauss")** sin wrappers (`libavformat`, `libavcodec`, `libavfilter`, `libswscale`, `libavutil`), compilado como `libvelocut_ffmpeg.so` en modo LGPL dinámico (`--disable-gpl --disable-nonfree`).
- **Puente Android Kotlin:** `MainActivity.kt` con `kotlinx-coroutines-android` para precargar librerías compartidas en 32/64 bits, extraer capturas JPEG rápidas con `MediaMetadataRetriever` y registrar exportaciones con `MediaScannerConnection`.
- **Orquestador IA (servidor):** Express + `@google/genai` (`gemini-4-hydrogen`) en `server.ts` exponiendo `/api/ai/director` y `/api/ai/subagent`.
- **Entorno web:** React 19 + Vite sirviendo únicamente `Hello World` en `/src/App.tsx`.

## Cómo compilar y probar

### 1. Servidor web y pruebas de esquemas IA
```bash
npm install
npm run lint
npm run build
npx --yes tsx --test src/server/aiSchemas.test.ts
```

### 2. Compilación del APK Debug en la nube (GitHub Actions)
El flujo `.github/workflows/build-apk.yml` ejecuta `cargo clean`, `cargo check`, `cargo test`, compila FFmpeg 9.1 y C++23 para `armeabi-v7a` y `arm64-v8a`, compila Rust con `cargo-ndk`, ejecuta `flutter analyze` / `flutter test` y genera `app-debug.apk` como artefacto descargable.
