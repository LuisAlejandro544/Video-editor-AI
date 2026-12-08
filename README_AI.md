# Guía Técnica de Integración IA (`README_AI.md`)

Documentación de referencia sobre cómo la integración actual de **Gemini** (`gemini-4-hydrogen`) opera sobre el proyecto sin usar modelos generativos de video.

## Flujo completo de una edición asistida

1. **Captura multimodal opcional (en el teléfono):**
   - Si está activada la casilla *"Ver capturas de pantalla del video"*, `PlatformMediaService.captureTimelineScreenshots` recorre los clips reales del proyecto.
   - Intenta primero extraer un fotograma JPEG (hasta 512 px de ancho) mediante FFmpeg puro (`vc_extract_frame_jpg` en Rust -> `vc_ffmpeg_extract_frame_jpg` en C++23 usando `AV_CODEC_ID_MJPEG`).
   - Si es necesario, usa `MediaMetadataRetriever` en Kotlin sobre `Dispatchers.IO` (`MethodChannel: com.velocut.editor/platform`).
   - Las capturas se codifican en Base64 (`image/jpeg`) y se adjuntan como `inlineData` en el mensaje hacia Gemini.

2. **Planificación del Director (`POST /api/ai/director`):**
   - Usa `@google/genai` con `model: "gemini-4-hydrogen"`, `responseMimeType: "application/json"` y `responseSchema` estricto.
   - Valida el estado de `clips` y `textOverlays` actuales y genera misiones autosuficientes.

3. **Ejecución aislada por Subagente (`POST /api/ai/subagent`):**
   - Recibe `subagentProfile`, `mission`, `timelineSummary` y `frameScreenshots` (sin `userPrompt`).
   - Usa Gemini `tools: [{ functionDeclarations }]` filtradas exclusivamente a `subagentProfile.allowedTools`.
   - Devuelve `actions` (`toolName` + `args`) que `GeminiDirectorService` aplica secuencialmente sobre `EditorController` (con soporte completo de **Deshacer / Rehacer**).

## Requisitos de entorno del servidor

- `GEMINI_API_KEY`: inyectada como variable de entorno del servidor (ver `.env.example`).
- `VELOCUT_AI_URL` (opcional al compilar Flutter con `--dart-define`): apunta por defecto a la URL de desarrollo del servidor Express. También puede cambiarse en la pantalla **Ajustes** de la app móvil sin reiniciar el código.
