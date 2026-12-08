# Contexto para Asistentes IA (`AI_CONTEXT.md`)

Reglas arquitectónicas y límites técnicos que cualquier IA o desarrollador debe respetar al modificar este proyecto.

1. **Separación Web vs. APK Móvil:**
   - El entorno web en `/` (`src/App.tsx`) debe mantenerse como un simple **Hello World** para que Vite compile sin fricción.
   - Toda la aplicación móvil real vive dentro de `/mobile`.
   - `server.ts` cumple doble rol: sirve Vite en el puerto 3000 y aloja las rutas `/api/ai/director` y `/api/ai/subagent` con `@google/genai` (`gemini-4-hydrogen`).

2. **Seguridad de `GEMINI_API_KEY`:**
   - Jamás colocar la API key en código cliente de Flutter ni en UI de ajustes.
   - Todas las llamadas a Gemini se ejecutan exclusivamente en `server.ts` usando `process.env.GEMINI_API_KEY`.

3. **Regla estricta de FFmpeg puro y licencias:**
   - El código C++23 en `mobile/native_ffmpeg/` debe invocar directamente la API C de FFmpeg 9.1 (`libavformat`, `libavcodec`, `libavfilter`, `libswscale`, `libavutil`) sin wrappers externos.
   - `mobile/scripts/build_ffmpeg_android.sh` compila **sin** `--enable-gpl` y **sin** `--enable-nonfree`, enlazando `.so` dinámicamente bajo LGPL.
   - Todas las dependencias Flutter y Rust deben usar licencias permisivas (MIT, BSD, Apache-2.0).

4. **Arquitecturas Android y concurrencia:**
   - Soportar siempre **32 bits (`armeabi-v7a`)** y **64 bits (`arm64-v8a`)** con `minSdk = 24`.
   - Nunca bloquear el hilo principal de Flutter: las llamadas FFI corren en `Isolate.run` y las operaciones Kotlin Android usan `kotlinx.coroutines` (`Dispatchers.IO`).

5. **Integridad de nombres y diseño:**
   - No usar marcas comerciales protegidas en archivos o identificadores.
   - Mantener pantallas separadas (Proyectos, Plantillas, Agentes, Ajustes, Editor, Exportación) y usar popups/modales para herramientas puntuales.
   - Documentar con comentarios claros el propósito de cada archivo de código.
