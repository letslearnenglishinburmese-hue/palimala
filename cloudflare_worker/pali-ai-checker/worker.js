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
  'Access-Control-Allow-Headers': 'Content-Type',
};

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
    if (request.method !== 'POST') {
      return jsonResponse({ error: 'Method not allowed' }, 405);
    }

    const apiKey = env.GEMINI_API_KEY;
    if (!apiKey) {
      return jsonResponse(
        { error: 'GEMINI_API_KEY is not configured on this worker.' },
        500,
      );
    }

    let payload;
    try {
      payload = await request.json();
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
        return jsonResponse(
          { error: 'AI service temporarily unavailable', detail: errText.slice(0, 200) },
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
      return jsonResponse(
        { error: 'Failed to check Pāḷi sentence.', detail: String(err) },
        500,
      );
    }
  },
};
