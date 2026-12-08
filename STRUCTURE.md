# Estructura del Proyecto (`STRUCTURE.md`)

Árbol de archivos real del repositorio y responsabilidad de cada módulo.

```text
/
├── server.ts                         # Servidor Express (puerto 3000): Vite + endpoints /api/ai/* con Gemini
├── package.json                      # Scripts dev/start/build/lint y dependencias Node
├── metadata.json                     # Metadatos del applet (incluye MAJOR_CAPABILITY_SERVER_SIDE_GEMINI_API)
├── index.html                        # HTML de entrada para el entorno web Hello World
├── src/
│   ├── App.tsx                       # Interfaz web mínima ("Hello World")
│   ├── main.tsx                      # Montaje React
│   ├── index.css                     # Estilos base Tailwind
│   └── server/
│       ├── aiSchemas.ts              # FunctionDeclarations de Gemini y aislamiento de subagentes
│       └── aiSchemas.test.ts         # Pruebas unitarias Node (`node:test`) de esquemas y permisos
├── .github/workflows/
│   └── build-apk.yml                 # CI con caché que compila FFmpeg, C++23, Rust y el APK Debug
└── mobile/
    ├── pubspec.yaml                  # Dependencias Flutter 3.50 / Dart 3.14 (licencias MIT / BSD)
    ├── analysis_options.yaml         # Reglas estrictas `flutter_lints`
    ├── lib/
    │   ├── main.dart                 # Punto de entrada Flutter (`VeloCutApp`)
    │   ├── theme/studio_theme.dart   # Paleta oscura de estudio
    │   ├── models/project_models.dart# Modelos: VideoProject, VideoClip, TransitionPreset, AgentProfile
    │   ├── ffi/rust_engine_bindings.dart # Enlaces `dart:ffi` a `libvelocut_engine.so`
    │   ├── services/
    │   │   ├── engine_service.dart   # Llamadas FFI en `Isolate.run` fuera del hilo UI
    │   │   ├── platform_media_service.dart # Extracción JPEG (FFmpeg/Kotlin) y MediaScanner
    │   │   └── gemini_director_service.dart # Orquestación móvil hacia /api/ai/director y /api/ai/subagent
    │   ├── state/editor_controller.dart # Estado, Undo/Redo, transiciones, textos y registro de subagentes
    │   ├── utils/time_formatter.dart # Formateo de códigos de tiempo
    │   ├── widgets/
    │   │   ├── studio_shell.dart     # Navegación de 4 pantallas (Proyectos, Plantillas, Agentes, Ajustes)
    │   │   ├── timeline_widget.dart  # Línea de tiempo multipista + selector popup de transiciones
    │   │   ├── editor_toolbar.dart   # Barra de herramientas con popups (Recorte, Velocidad, Filtros, Texto)
    │   │   └── director_popup.dart   # Popup del Director IA multimodal y log de delegación
    │   └── screens/
    │       ├── home_screen.dart      # Hub de proyectos e importación
    │       ├── templates_screen.dart # Plantillas por relación de aspecto
    │       ├── agents_screen.dart    # Pantalla para ver y crear Subagentes personalizados
    │       ├── editor_screen.dart    # Espacio principal de edición
    │       ├── export_screen.dart    # Configuración y progreso de exportación
    │       └── settings_screen.dart  # Preferencias globales y URL del servidor IA
    ├── test/
    │   └── editor_controller_test.dart # Pruebas unitarias Flutter
    ├── rust/
    │   ├── Cargo.toml                # Crate `velocut_engine` (Rust 1.100.1, Edition 2024)
    │   ├── build.rs                  # Enlazado a `libvelocut_ffmpeg.so` en Android 32/64 bits
    │   └── src/
    │       ├── lib.rs                # Exportaciones C ABI (`vc_*`)
    │       ├── timeline.rs           # Lógica pura, `TransitionKind`, `SubagentTool` y tests `cargo test`
    │       ├── ffmpeg_ffi.rs         # Bindings `extern "C"` hacia C++23
    │       └── export_worker.rs      # Hilo nativo de exportación con progreso atómico
    ├── native_ffmpeg/
    │   ├── CMakeLists.txt            # Compilación C++23 de `libvelocut_ffmpeg.so`
    │   ├── include/velocut_ffmpeg.h  # Cabecera C ABI sin wrappers
    │   └── src/
    │       ├── ffmpeg_probe.cpp      # Lectura de metadatos con `libavformat`
    │       ├── ffmpeg_transcode.cpp  # Recorte/velocidad/escala con `libavcodec` y `libswscale`
    │       └── ffmpeg_filter_and_frame.cpp # Extracción JPEG (`MJPEG`) y `libavfilter` (`xfade`)
    ├── scripts/
    │   └── build_ffmpeg_android.sh   # Compilación cruzada LGPL de FFmpeg 9.1 (32-bit y 64-bit)
    └── android/
        ├── settings.gradle.kts
        ├── build.gradle.kts
        ├── gradle.properties
        └── app/
            ├── build.gradle.kts      # AGP 9.3, compileSdk 37, minSdk 24, CMake + cargo-ndk
            └── src/main/
                ├── AndroidManifest.xml
                ├── kotlin/com/velocut/editor/MainActivity.kt
                └── res/...
```
