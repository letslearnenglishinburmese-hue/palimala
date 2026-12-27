/**
 * Pali Bank — Free AI Pāḷi Grammar Checker (Cloudflare Worker + Gemini Flash)
 *
 * Keeps GEMINI_API_KEY securely on the server (never inside the mobile APK).
 * Deploy:
 *   cd cloudflare_worker/pali-ai-checker
 *   npx wrangler login
 *   npx wrangler secret put GEMINI_API_KEY
 *   npx wrangler deploy
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

const MAX_REQUEST_BYTES = 4096;
const MINUTE_WINDOW_MS = 60_000;
const MAX_REQUESTS_PER_MINUTE = 12;

// Best-effort in-isolate per-IP sliding window rate limiter.
// Unauthenticated learners are still allowed, while automated bursts get 429.
const ipWindows = new Map();

function logError(event, extra = {}) {
  console.error(JSON.stringify({ level: 'error', event, ...extra }));
}

function checkRateLimit(clientIp, nowMs) {
  let bucket = ipWindows.get(clientIp);
  if (!bucket || nowMs - bucket.windowStart >= MINUTE_WINDOW_MS) {
    bucket = { windowStart: nowMs, count: 1 };
    ipWindows.set(clientIp, bucket);
  } else {
    if (bucket.count >= MAX_REQUESTS_PER_MINUTE) {
      return false;
    }
    bucket.count += 1;
  }
  if (ipWindows.size > 1000) {
    const cutoff = nowMs - MINUTE_WINDOW_MS;
    for (const [k, v] of ipWindows) {
      if (v.windowStart < cutoff) ipWindows.delete(k);
    }
  }
  return true;
}

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
    },
  });
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    const url = new URL(request.url);
    if (request.method === 'GET' && url.pathname === '/health') {
      return jsonResponse({
        ok: true,
        configured: Boolean(env.GEMINI_API_KEY),
      });
    }
    if (request.method !== 'POST') {
      return jsonResponse({ error: 'Method not allowed' }, 405);
    }

    const apiKey = env.GEMINI_API_KEY;
    if (!apiKey) {
      return jsonResponse({ error: 'AI service is not configured.' }, 503);
    }

    const clientIp =
      (request.headers.get('CF-Connecting-IP') || '').trim() || '__no_ip__';
    if (!checkRateLimit(clientIp, Date.now())) {
      return jsonResponse(
        { error: 'Too many requests. Please try again shortly.' },
        429,
      );
    }

    const contentLength = Number(request.headers.get('Content-Length') || '0');
    if (Number.isFinite(contentLength) && contentLength > MAX_REQUEST_BYTES) {
      return jsonResponse({ error: 'Request payload too large.' }, 413);
    }

    let rawBody;
    try {
      rawBody = await request.text();
    } catch {
      return jsonResponse({ error: 'Could not read request body.' }, 400);
    }
    if (new TextEncoder().encode(rawBody).byteLength > MAX_REQUEST_BYTES) {
      return jsonResponse({ error: 'Request payload too large.' }, 413);
    }

    let payload;
    try {
      payload = JSON.parse(rawBody);
    } catch {
      return jsonResponse({ error: 'Invalid JSON body.' }, 400);
    }

    const text = typeof payload?.text === 'string' ? payload.text.trim() : '';
    const lang = payload?.lang === 'en' ? 'en' : 'my';
    if (!text) {
      return jsonResponse({ error: 'Empty Pāḷi text.' }, 400);
    }
    if (text.length > 600) {
      return jsonResponse({ error: 'Text exceeds 600 characters.' }, 400);
    }

    const languageRule =
      lang === 'my'
        ? 'Write `explanation` and `notes` in pure, natural Myanmar (Burmese) using traditional Myanmar Pāḷi grammar terms (e.g. ပထမာ၊ ဒုတိယာ၊ တတိယာ၊ ကတ္တား၊ ကံ၊ ဧကဝုစ်၊ ဗဟုဝုစ်၊ ဝတ္တမာန်၊ အဇ္ဇတနီ) without mixing English words.'
        : 'Write `explanation` and `notes` in clear, concise English using standard English Pāḷi grammar terminology (Nominative, Accusative, Instrumental, Singular, Plural, Present, Aorist, etc.).';

    const prompt = `You are a senior Theravāda Pāḷi scholar and grammar teacher (Kaccāyana & Tipiṭaka standard).
Check the following Pāḷi sentence/phrase written by a student (it may be in Myanmar-script Pāḷi or Roman-script Pāḷi):

"""
${text}
"""

${languageRule}

Return ONLY valid JSON matching this exact schema (no markdown fences, no extra text):
{
  "isCorrect": boolean,
  "correctedPaliMm": "Corrected sentence in pure Myanmar-script Pāḷi",
  "correctedPaliRoman": "Corrected sentence in standard Roman Pāḷi with accurate diacritics (ā ī ū ṃ ṅ ñ ṭ ḍ ṇ ḷ)",
  "explanation": "Concise, encouraging grammatical explanation of what is right or what was fixed",
  "naturalSuggestionMm": "Optional more natural/idiomatic Pāḷi version in Myanmar script (or empty string if already natural)",
  "naturalSuggestionRoman": "Optional more natural/idiomatic Pāḷi version in Roman script (or empty string if already natural)",
  "breakdown": [
    { "word": "Pāḷi word", "grammar": "short case/tense/role note" }
  ]
}`;

    const geminiUrl =
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=${encodeURIComponent(apiKey)}`;

    try {
      const geminiRes = await fetch(geminiUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: prompt }] }],
          generationConfig: {
            temperature: 0.2,
            responseMimeType: 'application/json',
          },
        }),
      });

      if (!geminiRes.ok) {
        const errText = await geminiRes.text();
        logError('gemini_http_error', { status: geminiRes.status, detail: errText.slice(0, 300) });
        return jsonResponse(
          { error: 'AI service temporarily unavailable.' },
          502,
        );
      }

      const data = await geminiRes.json();
      const rawText =
        data?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || '';
      if (!rawText) {
        return jsonResponse({ error: 'Empty response from AI.' }, 502);
      }

      const cleaned = rawText
        .replace(/^```json\s*/i, '')
        .replace(/^```\s*/i, '')
        .replace(/```$/i, '')
        .trim();
      const parsed = JSON.parse(cleaned);

      return jsonResponse({
        isCorrect: Boolean(parsed.isCorrect),
        correctedPaliMm: String(parsed.correctedPaliMm || ''),
        correctedPaliRoman: String(parsed.correctedPaliRoman || ''),
        explanation: String(parsed.explanation || ''),
        naturalSuggestionMm: String(parsed.naturalSuggestionMm || ''),
        naturalSuggestionRoman: String(parsed.naturalSuggestionRoman || ''),
        breakdown: Array.isArray(parsed.breakdown)
          ? parsed.breakdown.slice(0, 12).map((b) => ({
              word: String(b?.word || ''),
              grammar: String(b?.grammar || ''),
            }))
          : [],
      });
    } catch (err) {
      logError('ai_checker_error', { message: String(err?.message || err) });
      return jsonResponse({ error: 'Failed to check Pāḷi sentence.' }, 500);
    }
  },
};
