/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
 *
 * Descripción del archivo:
 * Servidor Express unificado (puerto 3000) que sirve el entorno web Hello World
 * mediante Vite en desarrollo y expone los endpoints `/api/ai/director` y
 * `/api/ai/subagent` usando `@google/genai` (modelo `gemini-4-hydrogen`)
 * exclusivamente del lado del servidor para mantener segura `GEMINI_API_KEY`.
 */

import express from 'express';
import path from 'path';
import { fileURLToPath } from 'url';
import { GoogleGenAI, Type, type Part } from '@google/genai';
import {
  buildIsolatedSubagentPrompt,
  sanitizeSubagentCalls,
  selectAllowedToolDeclarations,
  type DirectorPlanResult,
  type FrameScreenshotInput,
  type SubagentProfile,
  type TimelineSummary,
} from './src/server/aiSchemas.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const GEMINI_MODEL = 'gemini-4-hydrogen';

function createGeminiClient(): GoogleGenAI {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    throw new Error('GEMINI_API_KEY no está configurada en el servidor.');
  }
  return new GoogleGenAI({
    apiKey,
    httpOptions: {
      headers: {
        'User-Agent': 'aistudio-build',
      },
    },
  });
}

function buildMultimodalParts(
  textPrompt: string,
  screenshots: FrameScreenshotInput[] | undefined,
): Part[] {
  const parts: Part[] = [];
  if (Array.isArray(screenshots)) {
    for (const shot of screenshots.slice(0, 6)) {
      if (shot?.base64Data && shot?.mimeType) {
        parts.push({
          text: `Captura de video en ${shot.timestampMs} ms:`,
        });
        parts.push({
          inlineData: {
            mimeType: shot.mimeType,
            data: shot.base64Data,
          },
        });
      }
    }
  }
  parts.push({ text: textPrompt });
  return parts;
}

async function startServer() {
  const app = express();
  app.use(express.json({ limit: '15mb' }));

  app.get('/api/health', (_req, res) => {
    res.json({
      ok: true,
      model: GEMINI_MODEL,
      geminiConfigured: Boolean(process.env.GEMINI_API_KEY),
    });
  });

  /**
   * Endpoint del Director IA:
   * Recibe la petición del usuario, el resumen de línea de tiempo, los subagentes
   * disponibles y capturas de pantalla opcionales. NO edita el video directamente:
   * únicamente planifica misiones aisladas y puede crear nuevos subagentes.
   */
  app.post('/api/ai/director', async (req, res) => {
    try {
      const {
        userPrompt,
        timelineSummary,
        availableSubagents,
        frameScreenshots,
      } = req.body as {
        userPrompt?: string;
        timelineSummary?: TimelineSummary;
        availableSubagents?: SubagentProfile[];
        frameScreenshots?: FrameScreenshotInput[];
      };

      if (!userPrompt || !timelineSummary || !Array.isArray(availableSubagents)) {
        res.status(400).json({
          error:
            'Se requieren userPrompt, timelineSummary y availableSubagents.',
        });
        return;
      }

      const ai = createGeminiClient();

      const directorPrompt = [
        `Petición del usuario: "${userPrompt}"`,
        '',
        'Línea de tiempo actual:',
        JSON.stringify(timelineSummary, null, 2),
        '',
        'Subagentes existentes disponibles:',
        JSON.stringify(availableSubagents, null, 2),
        '',
        'INSTRUCCIONES DE DELEGACIÓN:',
        '1. Nunca ejecutes ediciones tú mismo. Delega misiones claras a subagentes.',
        '2. Cada subagente NO verá la petición original del usuario; redacta `mission` de forma autosuficiente con tiempos exactos en milisegundos, índices de clip y detalles concretos.',
        '3. Si ningún subagente existente tiene el rol o combinación de herramientas necesaria, crea uno nuevo en `createdSubagents` usando únicamente herramientas reales: add_text_overlay, set_clip_transition, split_clip_at, trim_clip, set_clip_speed, apply_color_filter.',
        '4. Si hay capturas adjuntas, úsalas para elegir momentos visuales óptimos e indica en `inspectFrameTimestampsMs` qué capturas debe revisar cada subagente.',
      ].join('\n');

      const response = await ai.models.generateContent({
        model: GEMINI_MODEL,
        contents: [
          {
            role: 'user',
            parts: buildMultimodalParts(directorPrompt, frameScreenshots),
          },
        ],
        config: {
          systemInstruction:
            'Eres el Director de Edición de VeloCut. Tu única responsabilidad es planificar y delegar tareas concretas a subagentes aislados. Responde siempre en JSON válido.',
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              directorSummary: {
                type: Type.STRING,
                description: 'Resumen breve en español del plan elegido.',
              },
              createdSubagents: {
                type: Type.ARRAY,
                description:
                  'Subagentes nuevos creados por el Director solo si hacen falta.',
                items: {
                  type: Type.OBJECT,
                  properties: {
                    id: { type: Type.STRING },
                    name: { type: Type.STRING },
                    role: { type: Type.STRING },
                    instructions: { type: Type.STRING },
                    allowedTools: {
                      type: Type.ARRAY,
                      items: { type: Type.STRING },
                    },
                  },
                  required: ['id', 'name', 'role', 'instructions', 'allowedTools'],
                },
              },
              delegatedTasks: {
                type: Type.ARRAY,
                items: {
                  type: Type.OBJECT,
                  properties: {
                    taskId: { type: Type.STRING },
                    targetSubagentId: { type: Type.STRING },
                    mission: { type: Type.STRING },
                    inspectFrameTimestampsMs: {
                      type: Type.ARRAY,
                      items: { type: Type.INTEGER },
                    },
                  },
                  required: [
                    'taskId',
                    'targetSubagentId',
                    'mission',
                    'inspectFrameTimestampsMs',
                  ],
                },
              },
            },
            required: ['directorSummary', 'createdSubagents', 'delegatedTasks'],
          },
        },
      });

      const rawText = (response.text ?? '{}').trim();
      const parsed = JSON.parse(rawText) as DirectorPlanResult;
      res.json(parsed);
    } catch (error) {
      const message =
        error instanceof Error ? error.message : 'Error interno en Director IA';
      res.status(500).json({ error: message });
    }
  });

  /**
   * Endpoint aislado de Subagente:
   * Jamás recibe `userPrompt`. Recibe únicamente su perfil, su única misión,
   * el resumen de línea de tiempo y capturas de pantalla opcionales.
   */
  app.post('/api/ai/subagent', async (req, res) => {
    try {
      const {
        subagentProfile,
        mission,
        timelineSummary,
        frameScreenshots,
      } = req.body as {
        subagentProfile?: SubagentProfile;
        mission?: string;
        timelineSummary?: TimelineSummary;
        frameScreenshots?: FrameScreenshotInput[];
      };

      if (!subagentProfile || !mission || !timelineSummary) {
        res.status(400).json({
          error: 'Se requieren subagentProfile, mission y timelineSummary.',
        });
        return;
      }

      const declarations = selectAllowedToolDeclarations(
        subagentProfile.allowedTools,
      );
      if (declarations.length === 0) {
        res.status(400).json({
          error: 'El subagente no tiene herramientas válidas asignadas.',
        });
        return;
      }

      const ai = createGeminiClient();
      const frameTimestampsMs = Array.isArray(frameScreenshots)
        ? frameScreenshots.map((f) => f.timestampMs)
        : [];

      const isolatedPrompt = buildIsolatedSubagentPrompt({
        profile: subagentProfile,
        mission,
        timelineSummary,
        frameTimestampsMs,
      });

      const response = await ai.models.generateContent({
        model: GEMINI_MODEL,
        contents: [
          {
            role: 'user',
            parts: buildMultimodalParts(isolatedPrompt, frameScreenshots),
          },
        ],
        config: {
          systemInstruction:
            'Eres un subagente especializado de edición de video. No conoces ninguna petición general del usuario; tu única misión es ejecutar exactamente la tarea asignada llamando a tus herramientas autorizadas.',
          tools: [{ functionDeclarations: declarations }],
        },
      });

      const actions = sanitizeSubagentCalls(
        response.functionCalls?.map((fc) => ({
          name: fc.name,
          args: (fc.args ?? {}) as Record<string, unknown>,
        })),
        subagentProfile.allowedTools,
      );

      res.json({
        subagentId: subagentProfile.id,
        mission,
        actions,
        notes: response.text ?? '',
      });
    } catch (error) {
      const message =
        error instanceof Error ? error.message : 'Error interno en Subagente IA';
      res.status(500).json({ error: message });
    }
  });

  if (process.env.NODE_ENV !== 'production') {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.resolve(__dirname, 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  const port = Number(process.env.PORT ?? 3000);
  app.listen(port, '0.0.0.0', () => {
    console.log(`VeloCut server listening on http://0.0.0.0:${port}`);
  });
}

startServer().catch((err) => {
  console.error('Failed to start server:', err);
  process.exit(1);
});
