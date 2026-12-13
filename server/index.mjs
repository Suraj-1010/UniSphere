import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

const SYSTEM_PROMPT = [
  'You are UniSphere AI, a helpful, concise, accurate academic assistant for university students.',
  'Always remind students when appropriate that AI explanations are study assistance, not guaranteed exam answers.',
  'When student context is supplied, personalize recommendations to their real courses, deadlines, and study progress.',
].join(' ');

function detectAiProvider(env = process.env) {
  if ((env.GEMINI_API_KEY || '').trim()) return 'gemini';
  if ((env.OPENROUTER_API_KEY || '').trim()) return 'openrouter';
  if ((env.GROQ_API_KEY || '').trim()) return 'groq';
  return 'none';
}

function isSecureUrl(raw) {
  const trimmed = (raw || '').trim();
  if (!trimmed) return false;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'https:') return true;
    if (parsed.protocol === 'http:') {
      return (
        parsed.hostname === 'localhost' ||
        parsed.hostname === '127.0.0.1' ||
        parsed.hostname === '10.0.2.2'
      );
    }
    return false;
  } catch {
    return false;
  }
}

export function buildPublicConfig(req, env = process.env) {
  const supabaseUrl = isSecureUrl(env.SUPABASE_URL) ? env.SUPABASE_URL.trim() : '';
  const supabaseAnonKey = (env.SUPABASE_ANON_KEY || '').trim();
  const provider = detectAiProvider(env);

  let aiApiBaseUrl = isSecureUrl(env.AI_API_BASE_URL) ? env.AI_API_BASE_URL.trim() : '';
  if (!aiApiBaseUrl && provider !== 'none' && req) {
    const proto = (req.headers['x-forwarded-proto'] || 'http').toString().split(',')[0].trim();
    const host = (req.headers['x-forwarded-host'] || req.headers.host || '').toString().split(',')[0].trim();
    if (host) {
      const candidate = `${proto}://${host}/api/ai-assistant`;
      if (isSecureUrl(candidate)) {
        aiApiBaseUrl = candidate;
      }
    }
  }

  return {
    environment: (env.APP_ENV || env.NODE_ENV || 'production').trim(),
    supabaseUrl,
    supabaseAnonKey,
    aiApiBaseUrl,
    aiConfigured: provider !== 'none',
    aiProvider: provider,
  };
}

function buildUserPrompt({ mode, prompt, studentContext }) {
  const sections = [];
  if (studentContext && typeof studentContext === 'string' && studentContext.trim()) {
    sections.push(`Authorized Student Academic Context:\n${studentContext.trim()}`);
  }

  if (mode === 'study_plan') {
    sections.push(
      `Task: Create a practical study plan for: "${prompt}".\n` +
      'Respond ONLY with valid JSON matching this exact schema (no markdown fences):\n' +
      '{"reply":"short coaching summary","studyPlanTasks":[{"title":"task title","subjectName":"course or subject","targetMinutes":30}]}'
    );
  } else if (mode === 'quiz') {
    sections.push(
      `Task: Generate a 4-question multiple-choice practice quiz for: "${prompt}".\n` +
      'Respond ONLY with valid JSON matching this exact schema (no markdown fences):\n' +
      '{"reply":"short intro","generatedQuiz":{"quizTitle":"Quiz Title","courseName":"Subject","questions":[{"questionText":"Question?","options":["A","B","C","D"],"correctOptionIndex":0,"explanation":"Why A is correct."}]}}'
    );
  } else {
    sections.push(`Student Question (${mode || 'chat'}): ${prompt}`);
  }
  return sections.join('\n\n');
}

function parseStructuredAiOutput(rawText, mode) {
  const cleaned = (rawText || '').trim();
  if (mode !== 'study_plan' && mode !== 'quiz') {
    return { reply: cleaned || 'No response returned by AI provider.' };
  }

  const withoutFence = cleaned
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();

  try {
    const parsed = JSON.parse(withoutFence);
    return {
      reply: typeof parsed.reply === 'string' && parsed.reply.trim()
        ? parsed.reply.trim()
        : 'Generated academic guidance below.',
      studyPlanTasks: Array.isArray(parsed.studyPlanTasks) ? parsed.studyPlanTasks : undefined,
      generatedQuiz: parsed.generatedQuiz && typeof parsed.generatedQuiz === 'object'
        ? parsed.generatedQuiz
        : undefined,
    };
  } catch {
    return { reply: cleaned || 'Generated academic guidance.' };
  }
}

async function callGeminiFreeApi({ promptText, mode, env, fetchImpl }) {
  const apiKey = env.GEMINI_API_KEY.trim();
  const model = (env.AI_MODEL || 'gemini-2.5-flash').trim();
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`;

  const body = {
    systemInstruction: { parts: [{ text: SYSTEM_PROMPT }] },
    contents: [{ role: 'user', parts: [{ text: promptText }] }],
    generationConfig: {
      temperature: 0.4,
      ...(mode === 'study_plan' || mode === 'quiz'
        ? { responseMimeType: 'application/json' }
        : {}),
    },
  };

  const res = await fetchImpl(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const detail = data?.error?.message || `HTTP ${res.status}`;
    throw new Error(`Gemini API error: ${detail}`);
  }

  const text = (data?.candidates?.[0]?.content?.parts || [])
    .map((p) => p?.text || '')
    .join('')
    .trim();
  return parseStructuredAiOutput(text, mode);
}

async function callOpenAiCompatibleApi({ endpoint, apiKey, model, extraHeaders, promptText, mode, fetchImpl }) {
  const res = await fetchImpl(endpoint, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${apiKey}`,
      ...extraHeaders,
    },
    body: JSON.stringify({
      model,
      temperature: 0.4,
      messages: [
        { role: 'system', content: SYSTEM_PROMPT },
        { role: 'user', content: promptText },
      ],
    }),
  });

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const detail = data?.error?.message || `HTTP ${res.status}`;
    throw new Error(`AI provider error: ${detail}`);
  }

  const text = data?.choices?.[0]?.message?.content || '';
  return parseStructuredAiOutput(text, mode);
}

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
  });
  res.end(body);
}

function readJsonBody(req, maxBytes = 65536) {
  return new Promise((resolve, reject) => {
    let total = 0;
    const chunks = [];
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error('Request payload too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const raw = Buffer.concat(chunks).toString('utf-8').trim();
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        reject(new Error('Invalid JSON request body'));
      }
    });
    req.on('error', reject);
  });
}

export function createUniSphereServer({
  webDir = path.resolve(__dirname, '../build/web'),
  env = process.env,
  fetchImpl = fetch,
} = {}) {
  const rateBuckets = new Map();

  function checkRateLimit(clientKey) {
    const now = Date.now();
    const windowMs = 60 * 60 * 1000;
    const maxPerHour = Number(env.AI_HOURLY_LIMIT || 30);
    const entry = rateBuckets.get(clientKey) || { count: 0, resetAt: now + windowMs, lastAt: 0 };

    if (now > entry.resetAt) {
      entry.count = 0;
      entry.resetAt = now + windowMs;
    }
    if (now - entry.lastAt < 1500) {
      return { allowed: false, status: 429, error: 'Please wait a moment before sending another AI request.' };
    }
    if (entry.count >= maxPerHour) {
      return { allowed: false, status: 429, error: `Hourly AI limit (${maxPerHour}/hr) reached. Try again later.` };
    }

    entry.count += 1;
    entry.lastAt = now;
    rateBuckets.set(clientKey, entry);
    return { allowed: true };
  }

  return http.createServer(async (req, res) => {
    const urlPath = (req.url || '/').split('?')[0];

    // CORS headers for cross-origin mobile/web API calls
    res.setHeader('Access-Control-Allow-Origin', env.CORS_ORIGIN || '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');

    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }

    if (req.method === 'GET' && urlPath === '/api/health') {
      const cfg = buildPublicConfig(req, env);
      return sendJson(res, 200, {
        status: 'ok',
        service: 'unisphere-render',
        supabaseConfigured: Boolean(cfg.supabaseUrl && cfg.supabaseAnonKey),
        aiConfigured: cfg.aiConfigured,
        aiProvider: cfg.aiProvider,
      });
    }

    if (req.method === 'GET' && urlPath === '/api/public-config') {
      return sendJson(res, 200, buildPublicConfig(req, env));
    }

    if (req.method === 'POST' && urlPath === '/api/ai-assistant') {
      const provider = detectAiProvider(env);
      if (provider === 'none') {
        return sendJson(res, 503, {
          error: 'No AI API key configured on server. Add GEMINI_API_KEY, OPENROUTER_API_KEY, or GROQ_API_KEY in Render Environment Variables.',
        });
      }

      const forwardedFor = (req.headers['x-forwarded-for'] || '').toString().split(',')[0].trim();
      const clientIp = forwardedFor || req.socket.remoteAddress || 'unknown';
      const limitCheck = checkRateLimit(clientIp);
      if (!limitCheck.allowed) {
        return sendJson(res, limitCheck.status, { error: limitCheck.error });
      }

      try {
        const body = await readJsonBody(req);
        const prompt = typeof body.prompt === 'string' ? body.prompt.trim() : '';
        const mode = typeof body.mode === 'string' ? body.mode.trim() : 'chat';
        const studentContext = typeof body.studentContext === 'string' ? body.studentContext : '';

        if (!prompt) {
          return sendJson(res, 400, { error: 'Prompt cannot be empty.' });
        }
        if (prompt.length > 4000) {
          return sendJson(res, 400, { error: 'Prompt is too long (max 4000 characters).' });
        }

        const promptText = buildUserPrompt({ mode, prompt, studentContext });
        let result;

        if (provider === 'gemini') {
          result = await callGeminiFreeApi({ promptText, mode, env, fetchImpl });
        } else if (provider === 'openrouter') {
          result = await callOpenAiCompatibleApi({
            endpoint: 'https://openrouter.ai/api/v1/chat/completions',
            apiKey: env.OPENROUTER_API_KEY.trim(),
            model: (env.AI_MODEL || 'openrouter/free').trim(),
            extraHeaders: {
              'HTTP-Referer': env.RENDER_EXTERNAL_URL || 'https://unisphere.onrender.com',
              'X-Title': 'UniSphere Student Assistant',
            },
            promptText,
            mode,
            fetchImpl,
          });
        } else {
          result = await callOpenAiCompatibleApi({
            endpoint: 'https://api.groq.com/openai/v1/chat/completions',
            apiKey: env.GROQ_API_KEY.trim(),
            model: (env.AI_MODEL || 'llama-3.3-70b-versatile').trim(),
            extraHeaders: {},
            promptText,
            mode,
            fetchImpl,
          });
        }

        return sendJson(res, 200, {
          ...result,
          provider,
        });
      } catch (err) {
        return sendJson(res, 502, {
          error: err instanceof Error ? err.message : 'AI request failed.',
        });
      }
    }

    // Serve static Flutter Web build with SPA fallback
    const safeRel = path.normalize(decodeURIComponent(urlPath)).replace(/^(\.\.[/\\])+/, '');
    let filePath = path.join(webDir, safeRel === path.sep ? 'index.html' : safeRel);

    if (!filePath.startsWith(webDir)) {
      res.writeHead(403);
      res.end('Forbidden');
      return;
    }

    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      filePath = path.join(webDir, 'index.html');
    }

    if (!fs.existsSync(filePath)) {
      return sendJson(res, 404, {
        error: 'Flutter web build not found. Run `flutter build web --release`.',
      });
    }

    const ext = path.extname(filePath).toLowerCase();
    const contentType = MIME_TYPES[ext] || 'application/octet-stream';
    const isIndex = path.basename(filePath) === 'index.html';

    res.writeHead(200, {
      'Content-Type': contentType,
      'Cache-Control': isIndex ? 'no-cache' : 'public, max-age=86400',
    });
    fs.createReadStream(filePath).pipe(res);
  });
}

// Start server when executed directly
if (process.argv[1] && path.resolve(process.argv[1]) === __filename) {
  const port = Number(process.env.PORT || 10000);
  const host = process.env.HOST || '0.0.0.0';
  const server = createUniSphereServer();
  server.listen(port, host, () => {
    console.log(`UniSphere Render server listening on http://${host}:${port} (AI provider: ${detectAiProvider()})`);
  });
}
