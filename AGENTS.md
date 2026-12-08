# Arquitectura Multi-Agente (`AGENTS.md`)

VeloCut utiliza un patrón jerárquico **Director–Subagentes** sobre una línea de tiempo compartida.

## Principio de aislamiento estricto

1. **El Director (`POST /api/ai/director`):**
   - Es el **único** agente que conoce la petición original del usuario (`userPrompt`).
   - Recibe el resumen técnico de la línea de tiempo (`TimelineSummary`), la lista de subagentes disponibles y, si el usuario activa la opción multimodal, capturas JPEG extraídas del video real.
   - **No modifica clips ni ejecuta herramientas del editor.** Su salida es un plan JSON estructurado con:
     - `directorSummary`: explicación breve del plan.
     - `createdSubagents`: nuevos subagentes especializados que el Director instancia dinámicamente si ninguno existente cubre el rol requerido.
     - `delegatedTasks`: lista ordenada de misiones concretas (`mission`, `targetSubagentId`, `inspectFrameTimestampsMs`).

2. **Los Subagentes (`POST /api/ai/subagent`):**
   - **No conocen nada de la petición original del usuario.** El parámetro `userPrompt` jamás se envía al endpoint ni aparece en su prompt.
   - Cada subagente recibe únicamente:
     - Su propio perfil (`name`, `role`, `instructions`, `allowedTools`).
     - Su **única misión** redactada por el Director (`mission`).
     - El resumen técnico actual de la línea de tiempo y, si corresponde, las capturas JPEG de los milisegundos indicados.
   - Sus llamadas a funciones (`FunctionCall`) se filtran estrictamente en el servidor (`sanitizeSubagentCalls`) y en Rust (`is_tool_authorized`) contra `allowedTools`.

## Subagentes integrados por defecto

| ID | Nombre | Herramientas autorizadas |
| :--- | :--- | :--- |
| `sub_textos` | Tipógrafo | `add_text_overlay` |
| `sub_transiciones` | Maestro de Transiciones | `set_clip_transition` |
| `sub_montaje` | Editor de Ritmo | `split_clip_at`, `trim_clip`, `set_clip_speed`, `apply_color_filter` |

## Creación dinámica de Subagentes

- **Por el usuario:** Desde la pestaña **Agentes** (`AgentsScreen`), mediante el popup *Nuevo Subagente*, eligiendo nombre, rol, instrucciones y el subconjunto exacto de herramientas permitidas.
- **Por el Director:** Si la tarea requiere un perfil específico nuevo, el Director lo define en `createdSubagents` y queda registrado en `EditorController` para ejecutar su misión.
