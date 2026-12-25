/**
 * Pali Bank — Free Push Notification Relay (Cloudflare Worker + FCM HTTP v1)
 *
 * Costs $0 (Cloudflare Workers Free Tier + Firebase Spark Plan FCM HTTP v1).
 * No Visa Card / No Blaze Plan / No Cloud Functions required.
 *
 * Secrets required (upload via Wrangler, NEVER commit to Git):
 *   npx wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON
 *
 * Deploy:
 *   cd cloudflare_worker/pali-push-notifier
 *   npx wrangler deploy
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const GOOGLE_TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SAFE_ID_RE = /^[A-Za-z0-9_-]{1,128}$/;

let cachedJwks = null;
let cachedJwksExpiry = 0;

let cachedAccessToken = null;
let cachedAccessTokenExpiry = 0;

// Best-effort in-isolate rate limiting (per sender -> last timestamp ms).
const senderLastPushMs = new Map();
const MIN_PUSH_INTERVAL_MS = 1200;

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
    },
  });
}

function base64UrlToBytes(input) {
  const padded = input
    .replace(/-/g, '+')
    .replace(/_/g, '/')
    .padEnd(Math.ceil(input.length / 4) * 4, '=');
  const bin = atob(padded);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

function bytesToBase64Url(bytes) {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function textToBase64Url(text) {
  return bytesToBase64Url(new TextEncoder().encode(text));
}

function pemToArrayBuffer(pem) {
  const clean = pem
    .replace(/-----BEGIN [^-]+-----/g, '')
    .replace(/-----END [^-]+-----/g, '')
    .replace(/\s+/g, '');
  const bin = atob(clean);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes.buffer;
}

async function getFirebaseJwks() {
  const now = Date.now();
  if (cachedJwks && now < cachedJwksExpiry) {
    return cachedJwks;
  }
  const res = await fetch(FIREBASE_JWKS_URL);
  if (!res.ok) {
    throw new Error(`Failed to fetch Firebase JWKS: ${res.status}`);
  }
  const data = await res.json();
  const keys = Array.isArray(data?.keys) ? data.keys : [];
  if (keys.length === 0) {
    throw new Error('Firebase JWKS returned empty key list');
  }
  cachedJwks = keys;
  cachedJwksExpiry = now + 50 * 60 * 1000;
  return keys;
}

async function verifyFirebaseIdToken(idToken, projectId) {
  const parts = idToken.split('.');
  if (parts.length !== 3) {
    throw new Error('Malformed JWT');
  }
  const [headerB64, payloadB64, sigB64] = parts;
  const header = JSON.parse(new TextDecoder().decode(base64UrlToBytes(headerB64)));
  const payload = JSON.parse(
    new TextDecoder().decode(base64UrlToBytes(payloadB64)),
  );

  if (header?.alg !== 'RS256' || typeof header?.kid !== 'string') {
    throw new Error('Unsupported JWT algorithm');
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (payload?.aud !== projectId) {
    throw new Error('Invalid token audience');
  }
  if (payload?.iss !== `https://securetoken.google.com/${projectId}`) {
    throw new Error('Invalid token issuer');
  }
  if (typeof payload?.sub !== 'string' || !SAFE_ID_RE.test(payload.sub)) {
    throw new Error('Invalid token subject');
  }
  if (typeof payload?.exp !== 'number' || payload.exp <= nowSec) {
    throw new Error('Token expired');
  }
  if (typeof payload?.iat !== 'number' || payload.iat > nowSec + 60) {
    throw new Error('Invalid token issued-at');
  }
  if (payload?.email_verified !== true) {
    throw new Error('Email not verified');
  }

  const jwks = await getFirebaseJwks();
  const jwk = jwks.find((k) => k.kid === header.kid);
  if (!jwk) {
    cachedJwks = null;
    throw new Error('Unknown signing key');
  }

  const key = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const signedData = new TextEncoder().encode(`${headerB64}.${payloadB64}`);
  const signature = base64UrlToBytes(sigB64);
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    signature,
    signedData,
  );
  if (!valid) {
    throw new Error('Invalid JWT signature');
  }

  return payload;
}

async function getGoogleAccessToken(serviceAccountJson) {
  const now = Date.now();
  if (cachedAccessToken && now < cachedAccessTokenExpiry) {
    return cachedAccessToken;
  }
  const sa = JSON.parse(serviceAccountJson);
  if (!sa?.client_email || !sa?.private_key) {
    throw new Error('Invalid FIREBASE_SERVICE_ACCOUNT_JSON');
  }
  const nowSec = Math.floor(now / 1000);
  const jwtHeader = textToBase64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const jwtClaim = textToBase64Url(
    JSON.stringify({
      iss: sa.client_email,
      scope:
        'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging',
      aud: GOOGLE_TOKEN_URL,
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  );
  const unsigned = `${jwtHeader}.${jwtClaim}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      'RSASSA-PKCS1-v1_5',
      key,
      new TextEncoder().encode(unsigned),
    ),
  );
  const assertion = `${unsigned}.${bytesToBase64Url(sig)}`;

  const res = await fetch(GOOGLE_TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!res.ok) {
    throw new Error(`OAuth token exchange failed: ${res.status}`);
  }
  const data = await res.json();
  if (!data?.access_token) {
    throw new Error('Missing access_token from Google OAuth');
  }
  cachedAccessToken = data.access_token;
  cachedAccessTokenExpiry = now + Math.max((data.expires_in || 3600) - 300, 60) * 1000;
  return cachedAccessToken;
}

async function firestoreGet(projectId, accessToken, docPath) {
  const url = `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(
    projectId,
  )}/databases/(default)/documents/${docPath}`;
  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (res.status === 404) return null;
  if (!res.ok) {
    throw new Error(`Firestore GET failed (${res.status}) for ${docPath}`);
  }
  return res.json();
}

async function firestoreDelete(projectId, accessToken, docPath) {
  const url = `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(
    projectId,
  )}/databases/(default)/documents/${docPath}`;
  await fetch(url, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${accessToken}` },
  });
}

function getStringField(doc, field) {
  const v = doc?.fields?.[field]?.stringValue;
  return typeof v === 'string' ? v : '';
}

function getStringArrayField(doc, field) {
  const values = doc?.fields?.[field]?.arrayValue?.values;
  if (!Array.isArray(values)) return [];
  return values
    .map((item) => item?.stringValue)
    .filter((v) => typeof v === 'string');
}

function isSanctionActive(doc) {
  if (!doc) return false;
  const status = getStringField(doc, 'status');
  if (!status || status === 'active') return false;
  if (status === 'banned' || status === 'deleted_permanent') return true;
  if (status === 'muted') {
    const until = doc?.fields?.until?.timestampValue;
    if (!until) return true;
    return Date.parse(until) > Date.now();
  }
  return false;
}

function sanitizeText(raw, maxLen) {
  if (typeof raw !== 'string') return '';
  return raw.replace(/[\r\n\t]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, maxLen);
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
        configured: Boolean(env.FIREBASE_SERVICE_ACCOUNT_JSON),
      });
    }
    if (request.method !== 'POST') {
      return jsonResponse({ error: 'Method not allowed' }, 405);
    }

    const projectId = env.FIREBASE_PROJECT_ID || 'palimala-18c4c';
    const saJson = env.FIREBASE_SERVICE_ACCOUNT_JSON;
    if (!saJson) {
      return jsonResponse(
        { error: 'Push notifier is not configured yet.' },
        503,
      );
    }

    const authHeader = request.headers.get('Authorization') || '';
    const match = authHeader.match(/^Bearer\s+(.+)$/i);
    if (!match) {
      return jsonResponse({ error: 'Missing Authorization bearer token.' }, 401);
    }

    let decoded;
    try {
      decoded = await verifyFirebaseIdToken(match[1].trim(), projectId);
    } catch (err) {
      return jsonResponse({ error: 'Unauthorized', detail: String(err.message || err) }, 401);
    }
    const senderUid = decoded.sub;

    const nowMs = Date.now();
    const lastMs = senderLastPushMs.get(senderUid) || 0;
    if (nowMs - lastMs < MIN_PUSH_INTERVAL_MS) {
      return jsonResponse({ ok: true, skipped: 'rate_limited' }, 200);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return jsonResponse({ error: 'Invalid JSON body.' }, 400);
    }

    const type = body?.type;
    const roomId = typeof body?.roomId === 'string' ? body.roomId.trim() : '';
    const targetUid =
      typeof body?.targetUid === 'string' ? body.targetUid.trim() : '';
    const senderName = sanitizeText(body?.senderName, 60) || 'Pāḷi Learner';
    const preview = sanitizeText(body?.preview, 140);

    if (
      type !== 'dm' &&
      type !== 'reply' &&
      type !== 'private_reply'
    ) {
      return jsonResponse({ error: 'Invalid notification type.' }, 400);
    }
    if (!SAFE_ID_RE.test(roomId) || !SAFE_ID_RE.test(targetUid)) {
      return jsonResponse({ error: 'Invalid roomId or targetUid.' }, 400);
    }
    if (targetUid === senderUid) {
      return jsonResponse({ ok: true, skipped: 'self' }, 200);
    }

    try {
      const accessToken = await getGoogleAccessToken(saJson);

      // Block spoofed/spam pushes from banned, muted, or deleted accounts.
      const sanctionDoc = await firestoreGet(
        projectId,
        accessToken,
        `chat_sanctions/${encodeURIComponent(senderUid)}`,
      );
      if (isSanctionActive(sanctionDoc)) {
        return jsonResponse({ ok: true, skipped: 'sanctioned' }, 200);
      }

      // Authorize membership strictly against Firestore before pushing.
      let title = senderName;
      if (type === 'dm') {
        const dmDoc = await firestoreGet(
          projectId,
          accessToken,
          `dm_rooms/${encodeURIComponent(roomId)}`,
        );
        if (!dmDoc) {
          return jsonResponse({ error: 'DM room not found.' }, 404);
        }
        const participants = getStringArrayField(dmDoc, 'participants');
        if (
          !participants.includes(senderUid) ||
          !participants.includes(targetUid)
        ) {
          return jsonResponse({ error: 'Forbidden for this DM room.' }, 403);
        }
        if (getStringField(dmDoc, 'status') === 'declined') {
          return jsonResponse({ ok: true, skipped: 'declined' }, 200);
        }
      } else if (type === 'private_reply') {
        const prDoc = await firestoreGet(
          projectId,
          accessToken,
          `private_rooms/${encodeURIComponent(roomId)}`,
        );
        if (!prDoc) {
          return jsonResponse({ error: 'Private room not found.' }, 404);
        }
        const members = getStringArrayField(prDoc, 'memberUids');
        if (!members.includes(senderUid) || !members.includes(targetUid)) {
          return jsonResponse({ error: 'Forbidden for this private room.' }, 403);
        }
        const roomName = getStringField(prDoc, 'name');
        title = roomName ? `${senderName} • ${roomName}` : `${senderName} (Reply)`;
      } else {
        title = `${senderName} replied to you`;
      }

      const tokenDoc = await firestoreGet(
        projectId,
        accessToken,
        `user_push_tokens/${encodeURIComponent(targetUid)}`,
      );
      const targetToken = getStringField(tokenDoc, 'token').trim();
      if (!targetToken) {
        return jsonResponse({ ok: true, skipped: 'no_token' }, 200);
      }

      senderLastPushMs.set(senderUid, nowMs);
      if (senderLastPushMs.size > 500) {
        const cutoff = nowMs - 60_000;
        for (const [k, ts] of senderLastPushMs) {
          if (ts < cutoff) senderLastPushMs.delete(k);
        }
      }

      const fcmUrl = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(
        projectId,
      )}/messages:send`;
      const fcmRes = await fetch(fcmUrl, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token: targetToken,
            notification: {
              title,
              body: preview || 'New Pāḷi message',
            },
            data: {
              type,
              roomId,
              senderUid,
              senderName,
              click_action: 'FLUTTER_NOTIFICATION_CLICK',
            },
            android: {
              priority: 'HIGH',
              notification: {
                channel_id: 'palimala_chat',
                sound: 'default',
                tag: `pali_chat_${roomId}`,
              },
            },
            apns: {
              payload: {
                aps: {
                  sound: 'default',
                },
              },
            },
          },
        }),
      });

      if (!fcmRes.ok) {
        const errBody = await fcmRes.text();
        if (
          fcmRes.status === 404 ||
          errBody.includes('UNREGISTERED') ||
          errBody.includes('registration-token-not-registered')
        ) {
          await firestoreDelete(
            projectId,
            accessToken,
            `user_push_tokens/${encodeURIComponent(targetUid)}`,
          );
          return jsonResponse({ ok: true, skipped: 'stale_token_removed' }, 200);
        }
        return jsonResponse(
          { error: 'FCM delivery failed', detail: errBody.slice(0, 200) },
          502,
        );
      }

      return jsonResponse({ ok: true, sent: true });
    } catch (err) {
      return jsonResponse(
        { error: 'Internal push relay error', detail: String(err.message || err).slice(0, 200) },
        500,
      );
    }
  },
};
