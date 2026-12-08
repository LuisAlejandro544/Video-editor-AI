# Roadmap de VeloCut

Estado actual y siguientes hitos basados estrictamente en la arquitectura real del proyecto.

## Fase 1 — Base Modular y Motor Nativo (Completado)
- Entorno web `Hello World` sobre Vite + Express (`server.ts`).
- Pantallas separadas en Flutter 3.50: Proyectos (`HomeScreen`), Plantillas (`TemplatesScreen`), Editor (`EditorScreen`), Agentes (`AgentsScreen`), Exportación (`ExportScreen`) y Ajustes (`SettingsScreen`).
- Motor Rust 1.100.1 (`velocut_engine`) con cálculos de línea de tiempo, cortes, recorte, velocidad, transiciones `xfade` acotadas y pruebas unitarias.
- Puente C++23 (`velocut_ffmpeg`) sobre FFmpeg 9.1 puro (`avformat`, `avcodec`, `avfilter`, `swscale`) sin `--enable-gpl`.

## Fase 2 — Director Gemini + Subagentes Aislados (Completado)
- Endpoints `POST /api/ai/director` y `POST /api/ai/subagent` usando `gemini-4-hydrogen` del lado del servidor.
- Aislamiento estricto: los subagentes nunca reciben la petición original del usuario; solo su única misión y sus herramientas permitidas.
- Extracción multimodal de capturas JPEG (`vc_ffmpeg_extract_frame_jpg` en C++/FFmpeg y `MediaMetadataRetriever` en Kotlin).
- Creación dinámica de subagentes tanto por el Director como desde la pantalla `Agentes` por el usuario.
- Pipeline CI Debug APK con caché en `.github/workflows/build-apk.yml`.

## Fase 3 — Próximas Capacidades Nativas
- Detección automática de silencios (`silencedetect`) y cambios de escena (`scdet`) en `libavfilter` C++23.
- Composición completa multipista de exportación (concatenación de N clips + quemado de todos los `TextOverlay` renderizados a PNG con transparencia vía `overlay`).
- Superposición de imágenes/stickers de usuario (`ImageOverlay`) en línea de tiempo y exportador.
- Soporte opcional de transcripción local con `whisper.cpp` (licencia MIT) para subtítulos automáticos.
