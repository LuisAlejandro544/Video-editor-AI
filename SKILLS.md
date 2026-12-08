# Skills Disponibles para Director y Subagentes (`SKILLS.md`)

Documentación exacta y verificada de las capacidades y herramientas disponibles en el código fuente actual. **No incluye capacidades no implementadas.**

---

## 1. Skill del Director Orquestador

- **Identificador de endpoint:** `POST /api/ai/director` (`server.ts`)
- **Modelo asignado:** `gemini-4-hydrogen`
- **Entradas disponibles:**
  - `userPrompt`: Petición en lenguaje natural del usuario.
  - `timelineSummary`: Estado real de clips (`index`, `id`, `title`, `timelineStartMs`, `effectiveDurationMs`, `trimStartMs`, `trimEndMs`, `sourceDurationMs`, `speed`, `filter`, `transitionAfter`, `transitionDurationMs`) y `textOverlays`.
  - `availableSubagents`: Lista de perfiles de subagentes activos (integrados, creados por el usuario o creados previamente).
  - `frameScreenshots`: Hasta 6 capturas JPEG (`timestampMs`, `mimeType: "image/jpeg"`, `base64Data`) extraídas del video real cuando el modo multimodal está activado.
- **Capacidades del Director:**
  1. Inspeccionar capturas visuales del video y metadatos temporales.
  2. Crear subagentes nuevos (`createdSubagents`) asignándoles `id`, `name`, `role`, `instructions` y un subconjunto válido de `allowedTools`.
  3. Delegar una o más misiones secuenciales (`delegatedTasks`) indicando `targetSubagentId`, `mission` autosuficiente e `inspectFrameTimestampsMs`.
- **Restricción:** El Director **no** tiene `FunctionDeclaration` de edición directa; solo planifica y delega.

---

## 2. Skills y Herramientas de los Subagentes

- **Identificador de endpoint:** `POST /api/ai/subagent` (`server.ts`)
- **Modelo asignado:** `gemini-4-hydrogen`
- **Aislamiento:** Nunca recibe `userPrompt`. Únicamente recibe `subagentProfile`, `mission`, `timelineSummary` y `frameScreenshots`.

### Catálogo completo de herramientas reales (`src/server/aiSchemas.ts` + `EditorController`)

#### `add_text_overlay` — Colocar texto en el video
- **Qué hace:** Inserta un objeto `TextOverlay` visible en el visor previo y en la pista de texto de la línea de tiempo.
- **Parámetros:**
  - `text` *(string, requerido)*: Texto a mostrar.
  - `startMs` *(integer, requerido)*: Milisegundo de inicio en la línea de tiempo (`>= 0`).
  - `durationMs` *(integer, requerido)*: Duración en milisegundos (`500` a `15000`).
  - `yNormalized` *(number, opcional)*: Posición vertical entre `0.15` (arriba) y `0.85` (abajo).
  - `fontSize` *(number, opcional)*: Tamaño entre `14` y `48` (recomendado `18`–`42`).
  - `colorHex` *(string, opcional)*: Color RGB hexadecimal (ej. `#FFFFFF`, `#00D2FF`).

#### `set_clip_transition` — Configurar transición FFmpeg `xfade`
- **Qué hace:** Asigna una transición visual después del clip indicado hacia el siguiente clip, acotada automáticamente por Rust/Dart a un máximo de la mitad del clip más corto (`250` a `1500` ms). Ejecutada en nativo por `vc_ffmpeg_apply_xfade_and_overlay` (`libavfilter`).
- **Parámetros:**
  - `afterClipIndex` *(integer, requerido)*: Índice base 0 del clip previo a la transición.
  - `transitionType` *(string, requerido)*: Valores exactos soportados: `none`, `fade`, `wipeleft`, `wiperight`, `slideup`, `dissolve`, `circleopen`.
  - `durationMs` *(integer, requerido)*: Duración en ms (`250` a `1500`).

#### `split_clip_at` — Dividir clip en la línea de tiempo
- **Qué hace:** Divide en dos segmentos el clip que cruza el milisegundo `playheadMs` (respetando margen de seguridad de `150` ms respecto a los bordes).
- **Parámetros:**
  - `playheadMs` *(integer, requerido)*: Milisegundo exacto de corte.

#### `trim_clip` — Recortar inicio/fin fuente del clip
- **Qué hace:** Ajusta `trimStartMs` y `trimEndMs` dentro de `sourceDurationMs` manteniendo al menos `200` ms de duración.
- **Parámetros:**
  - `clipIndex` *(integer, requerido)*: Índice base 0 del clip.
  - `trimStartMs` *(integer, requerido)*: Nuevo inicio en ms.
  - `trimEndMs` *(integer, requerido)*: Nuevo fin en ms.

#### `set_clip_speed` — Ajustar velocidad del clip
- **Qué hace:** Cambia el multiplicador de velocidad (`0.25` a `4.0`) y recalcula la duración efectiva en la línea de tiempo.
- **Parámetros:**
  - `clipIndex` *(integer, requerido)*: Índice base 0 del clip.
  - `speed` *(number, requerido)*: Factor de velocidad (`0.25` a `4.0`).

#### `apply_color_filter` — Aplicar filtro predefinido
- **Qué hace:** Asigna uno de los presets de color disponibles al clip indicado.
- **Parámetros:**
  - `clipIndex` *(integer, requerido)*: Índice base 0 del clip.
  - `filterName` *(string, requerido)*: Valores exactos soportados: `none`, `vivid`, `cinema`, `mono`, `warm`.

---

## 3. Capacidades Nativas de Soporte (C++23 / Rust / Kotlin)

- **Extracción de capturas JPEG para visión multimodal:**
  - C++23 (`vc_ffmpeg_extract_frame_jpg`) usando `libavformat` + `libavcodec` (`AV_CODEC_ID_MJPEG`) + `libswscale`.
  - Respaldo Android por hardware en Kotlin (`MainActivity.kt` -> `MediaMetadataRetriever` en `Dispatchers.IO`).
- **Inspección de archivo (`vc_probe_media`):** Resolución, duración en ms y FPS reales mediante `libavformat`.
- **Transcodificación (`vc_start_export`):** Recorte, velocidad por PTS, escala y codificación MP4 (`h264_mediacodec`, `libopenh264` o `mpeg4`).
- **Transiciones (`vc_export_transition_pair`):** Grafo `libavfilter` con `xfade` entre dos clips.
