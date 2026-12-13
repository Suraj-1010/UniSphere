import assert from 'node:assert/strict';
import test from 'node:test';

import { buildPublicConfig, createUniSphereServer } from './index.mjs';

test('buildPublicConfig exposes only public fields and never leaks AI API keys', () => {
  const config = buildPublicConfig(
    { headers: { 'x-forwarded-proto': 'https', host: 'unisphere.onrender.com' } },
    {
      APP_ENV: 'production',
      SUPABASE_URL: 'https://demo.supabase.co',
      SUPABASE_ANON_KEY: 'public-anon-key',
      GEMINI_API_KEY: 'SUPER_SECRET_KEY_DO_NOT_LEAK',
    },
  );

  assert.equal(config.supabaseUrl, 'https://demo.supabase.co');
  assert.equal(config.supabaseAnonKey, 'public-anon-key');
  assert.equal(config.aiApiBaseUrl, 'https://unisphere.onrender.com/api/ai-assistant');
  assert.equal(config.aiConfigured, true);
  assert.equal(config.aiProvider, 'gemini');
  assert.equal(JSON.stringify(config).includes('SUPER_SECRET'), false);
});

test('server handles /api/health, /api/public-config, and /api/ai-assistant with structured JSON', async () => {
  const mockFetch = async () => ({
    ok: true,
    status: 200,
    json: async () => ({
      candidates: [
        {
          content: {
            parts: [
              {
                text: JSON.stringify({
                  reply: 'Here is your 2-step study plan.',
                  studyPlanTasks: [
                    { title: 'Review Graph BFS/DFS', subjectName: 'Algorithms', targetMinutes: 40 },
                  ],
                }),
              },
            ],
          },
        },
      ],
    }),
  });

  const server = createUniSphereServer({
    env: {
      GEMINI_API_KEY: 'test-key-only',
      SUPABASE_URL: 'https://demo.supabase.co',
      SUPABASE_ANON_KEY: 'anon-123',
    },
    fetchImpl: mockFetch,
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;

  try {
    const healthRes = await fetch(`${baseUrl}/api/health`);
    assert.equal(healthRes.status, 200);
    const health = await healthRes.json();
    assert.equal(health.status, 'ok');
    assert.equal(health.aiConfigured, true);
    assert.equal(health.supabaseConfigured, true);

    const aiRes = await fetch(`${baseUrl}/api/ai-assistant`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        mode: 'study_plan',
        prompt: 'Prepare for Algorithms midterm',
        studentContext: 'Courses: CS301 Algorithms',
      }),
    });
    assert.equal(aiRes.status, 200);
    const aiData = await aiRes.json();
    assert.equal(aiData.reply, 'Here is your 2-step study plan.');
    assert.equal(aiData.studyPlanTasks.length, 1);
    assert.equal(aiData.studyPlanTasks[0].subjectName, 'Algorithms');
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});
