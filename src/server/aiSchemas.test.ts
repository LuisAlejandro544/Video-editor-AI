import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildIsolatedSubagentPrompt,
  sanitizeSubagentCalls,
  selectAllowedToolDeclarations,
  type SubagentProfile,
  type TimelineSummary,
} from './aiSchemas.ts';

const sampleTimeline: TimelineSummary = {
  projectName: 'Demo Reel',
  aspectRatio: '9:16',
  totalDurationMs: 8000,
  playheadMs: 0,
  clips: [
    {
      index: 0,
      id: 'c1',
      title: 'Intro',
      timelineStartMs: 0,
      effectiveDurationMs: 4000,
      trimStartMs: 0,
      trimEndMs: 4000,
      sourceDurationMs: 4000,
      speed: 1,
      filter: 'none',
      transitionAfter: 'none',
      transitionDurationMs: 0,
    },
    {
      index: 1,
      id: 'c2',
      title: 'Cierre',
      timelineStartMs: 4000,
      effectiveDurationMs: 4000,
      trimStartMs: 0,
      trimEndMs: 4000,
      sourceDurationMs: 4000,
      speed: 1,
      filter: 'none',
      transitionAfter: 'none',
      transitionDurationMs: 0,
    },
  ],
  textOverlays: [],
};

test('selectAllowedToolDeclarations filters only authorized tools', () => {
  const decls = selectAllowedToolDeclarations([
    'add_text_overlay',
    'add_text_overlay',
  ]);
  assert.equal(decls.length, 1);
  assert.equal(decls[0]?.name, 'add_text_overlay');
});

test('buildIsolatedSubagentPrompt includes mission and excludes unrelated user context', () => {
  const profile: SubagentProfile = {
    id: 'text_agent',
    name: 'Tipógrafo',
    role: 'Especialista en textos',
    instructions: 'Inserta títulos cortos.',
    allowedTools: ['add_text_overlay'],
  };
  const prompt = buildIsolatedSubagentPrompt({
    profile,
    mission: 'Agrega el título "Bienvenidos" de 0ms a 2500ms.',
    timelineSummary: sampleTimeline,
    frameTimestampsMs: [500, 2000],
  });
  assert.ok(prompt.includes('ÚNICA MISIÓN ASIGNADA'));
  assert.ok(prompt.includes('500, 2000'));
});

test('sanitizeSubagentCalls rejects unauthorized tool calls', () => {
  const safe = sanitizeSubagentCalls(
    [
      { name: 'add_text_overlay', args: { text: 'Hola', startMs: 0, durationMs: 2000 } },
      { name: 'trim_clip', args: { clipIndex: 0, trimStartMs: 0, trimEndMs: 500 } },
    ],
    ['add_text_overlay'],
  );
  assert.equal(safe.length, 1);
  assert.equal(safe[0]?.toolName, 'add_text_overlay');
});
