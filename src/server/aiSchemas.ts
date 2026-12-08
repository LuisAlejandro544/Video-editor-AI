/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
 *
 * Descripción del archivo:
 * Esquemas puros, declaraciones de herramientas (`FunctionDeclaration`) de Gemini
 * y funciones de aislamiento para el sistema Director + Subagentes de VeloCut.
 * Garantiza que cada subagente reciba únicamente su misión aislada y las
 * herramientas explícitamente permitidas, sin conocer la petición original del usuario.
 */

import { Type, type FunctionDeclaration } from '@google/genai';

export type EditorToolName =
  | 'add_text_overlay'
  | 'set_clip_transition'
  | 'split_clip_at'
  | 'trim_clip'
  | 'set_clip_speed'
  | 'apply_color_filter';

export interface SubagentProfile {
  id: string;
  name: string;
  role: string;
  instructions: string;
  allowedTools: EditorToolName[];
}

export interface TimelineSummaryClip {
  index: number;
  id: string;
  title: string;
  timelineStartMs: number;
  effectiveDurationMs: number;
  trimStartMs: number;
  trimEndMs: number;
  sourceDurationMs: number;
  speed: number;
  filter: string;
  transitionAfter: string;
  transitionDurationMs: number;
}

export interface TimelineSummary {
  projectName: string;
  aspectRatio: string;
  totalDurationMs: number;
  playheadMs: number;
  clips: TimelineSummaryClip[];
  textOverlays: Array<{
    id: string;
    text: string;
    startMs: number;
    durationMs: number;
  }>;
}

export interface FrameScreenshotInput {
  timestampMs: number;
  mimeType: string;
  base64Data: string;
}

export interface DelegatedTask {
  taskId: string;
  targetSubagentId: string;
  mission: string;
  inspectFrameTimestampsMs: number[];
}

export interface DirectorPlanResult {
  directorSummary: string;
  createdSubagents: SubagentProfile[];
  delegatedTasks: DelegatedTask[];
}

export interface SubagentActionCall {
  toolName: EditorToolName;
  args: Record<string, unknown>;
}

export const ALL_EDITOR_TOOL_DECLARATIONS: Record<
  EditorToolName,
  FunctionDeclaration
> = {
  add_text_overlay: {
    name: 'add_text_overlay',
    description:
      'Agrega un texto superpuesto visible sobre el video en un rango de tiempo específico.',
    parameters: {
      type: Type.OBJECT,
      properties: {
        text: {
          type: Type.STRING,
          description: 'Contenido breve y legible del texto a mostrar.',
        },
        startMs: {
          type: Type.INTEGER,
          description: 'Milisegundo de inicio en la línea de tiempo (>= 0).',
        },
        durationMs: {
          type: Type.INTEGER,
          description: 'Duración del texto en milisegundos (entre 500 y 15000).',
        },
        yNormalized: {
          type: Type.NUMBER,
          description:
            'Posición vertical normalizada entre 0.15 (arriba) y 0.85 (abajo).',
        },
        fontSize: {
          type: Type.NUMBER,
          description: 'Tamaño de fuente sugerido entre 18 y 42.',
        },
        colorHex: {
          type: Type.STRING,
          description: 'Color hexadecimal RGB, por ejemplo #FFFFFF o #00D2FF.',
        },
      },
      required: ['text', 'startMs', 'durationMs'],
    },
  },
  set_clip_transition: {
    name: 'set_clip_transition',
    description:
      'Configura una transición visual (xfade de FFmpeg) inmediatamente después del clip indicado.',
    parameters: {
      type: Type.OBJECT,
      properties: {
        afterClipIndex: {
          type: Type.INTEGER,
          description:
            'Índice base 0 del clip tras el cual ocurre la transición (debe haber otro clip después).',
        },
        transitionType: {
          type: Type.STRING,
          description:
            'Tipo de transición: fade, wipeleft, wiperight, slideup, dissolve, circleopen o none.',
        },
        durationMs: {
          type: Type.INTEGER,
          description: 'Duración de la transición en ms (entre 250 y 1500).',
        },
      },
      required: ['afterClipIndex', 'transitionType', 'durationMs'],
    },
  },
  split_clip_at: {
    name: 'split_clip_at',
    description:
      'Divide el clip ubicado en el milisegundo indicado de la línea de tiempo en dos segmentos.',
    parameters: {
      type: Type.OBJECT,
      properties: {
        playheadMs: {
          type: Type.INTEGER,
          description: 'Posición exacta en milisegundos donde cortar.',
        },
      },
      required: ['playheadMs'],
    },
  },
  trim_clip: {
    name: 'trim_clip',
    description:
      'Recorta el inicio y fin fuente de un clip específico sin alterar otros clips.',
    parameters: {
      type: Type.OBJECT,
      properties: {
        clipIndex: {
          type: Type.INTEGER,
          description: 'Índice base 0 del clip a recortar.',
        },
        trimStartMs: {
          type: Type.INTEGER,
          description: 'Nuevo inicio fuente en milisegundos.',
        },
        trimEndMs: {
          type: Type.INTEGER,
          description: 'Nuevo fin fuente en milisegundos.',
        },
      },
      required: ['clipIndex', 'trimStartMs', 'trimEndMs'],
    },
  },
  set_clip_speed: {
    name: 'set_clip_speed',
    description: 'Cambia la velocidad de reproducción de un clip (0.25 a 4.0).',
    parameters: {
      type: Type.OBJECT,
      properties: {
        clipIndex: {
          type: Type.INTEGER,
          description: 'Índice base 0 del clip.',
        },
        speed: {
          type: Type.NUMBER,
          description: 'Multiplicador de velocidad entre 0.25 y 4.0.',
        },
      },
      required: ['clipIndex', 'speed'],
    },
  },
  apply_color_filter: {
    name: 'apply_color_filter',
    description: 'Aplica un ajuste de color predefinido al clip.',
    parameters: {
      type: Type.OBJECT,
      properties: {
        clipIndex: {
          type: Type.INTEGER,
          description: 'Índice base 0 del clip.',
        },
        filterName: {
          type: Type.STRING,
          description: 'Uno de: none, vivid, cinema, mono, warm.',
        },
      },
      required: ['clipIndex', 'filterName'],
    },
  },
};

export function selectAllowedToolDeclarations(
  allowedTools: EditorToolName[],
): FunctionDeclaration[] {
  const unique = Array.from(new Set(allowedTools));
  const declarations: FunctionDeclaration[] = [];
  for (const name of unique) {
    const decl = ALL_EDITOR_TOOL_DECLARATIONS[name];
    if (decl) {
      declarations.push(decl);
    }
  }
  return declarations;
}

export function buildIsolatedSubagentPrompt(params: {
  profile: SubagentProfile;
  mission: string;
  timelineSummary: TimelineSummary;
  frameTimestampsMs: number[];
}): string {
  // IMPORTANTE: Nunca incluir aquí la petición original del usuario.
  // El subagente solo conoce su rol, su única misión y los datos técnicos del proyecto.
  const lines = [
    `Subagente: ${params.profile.name} (${params.profile.role})`,
    `Instrucciones del rol: ${params.profile.instructions}`,
    `ÚNICA MISIÓN ASIGNADA: ${params.mission}`,
    '',
    'Resumen técnico actual de la línea de tiempo:',
    JSON.stringify(params.timelineSummary, null, 2),
  ];

  if (params.frameTimestampsMs.length > 0) {
    lines.push(
      '',
      `Se adjuntan capturas de pantalla del video en los milisegundos: ${params.frameTimestampsMs.join(', ')}. Úsalas para decidir ubicación visual, texto legible y momento oportuno.`,
    );
  }

  lines.push(
    '',
    'Ejecuta únicamente las llamadas a herramientas necesarias para completar tu única misión.',
  );

  return lines.join('\n');
}

export function sanitizeSubagentCalls(
  rawCalls: Array<{ name?: string; args?: Record<string, unknown> }> | undefined,
  allowedTools: EditorToolName[],
): SubagentActionCall[] {
  if (!rawCalls || rawCalls.length === 0) {
    return [];
  }
  const allowedSet = new Set<string>(allowedTools);
  const validated: SubagentActionCall[] = [];
  for (const call of rawCalls) {
    if (!call.name || !allowedSet.has(call.name)) {
      continue;
    }
    validated.push({
      toolName: call.name as EditorToolName,
      args: call.args ?? {},
    });
  }
  return validated;
}
