// Sends web pushes for the database (NOTIFICATIONS_PLAN.md), served by the
// Pages Function in functions/api/push/[[route]].js.
//
//   POST /api/push/send   Authorization: Bearer <PUSH_SEND_SECRET>
//   {"messages": [{endpoint, p256dh, auth, title, body, url, tag, urgent}]}
//   -> {"sent": n, "failed": n, "gone": [endpoint, ...]}
//
// Only the database calls this (private.dispatch_pushes through pg_net),
// with the shared secret it keeps in Vault. "gone" lists subscriptions the
// push service says no longer exist; the database then deletes them.
//
// env: PUSH_SEND_SECRET, VAPID_PRIVATE_JWK (JSON), VAPID_SUBJECT.

import { encryptPayload, vapidAuthorization } from './webpush.mjs';

export const MAX_MESSAGES = 500;
const encoder = new TextEncoder();

export async function handlePushRequest(request, env, deps = {}) {
  const fetcher = deps.fetch ?? fetch;
  const now = deps.now ?? Date.now();
  const url = new URL(request.url);
  if (url.pathname !== '/api/push/send') return json({ error: 'not_found' }, 404);
  if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);
  if (!env.PUSH_SEND_SECRET || !env.VAPID_PRIVATE_JWK || !env.VAPID_SUBJECT) {
    return json({ error: 'not_configured' }, 500);
  }
  if (!(await sameSecret(request.headers.get('Authorization') ?? '', `Bearer ${env.PUSH_SEND_SECRET}`))) {
    return json({ error: 'unauthorized' }, 401);
  }

  let messages;
  try {
    messages = (await request.json()).messages;
  } catch {
    return json({ error: 'bad_request' }, 400);
  }
  if (!Array.isArray(messages) || messages.length > MAX_MESSAGES) {
    return json({ error: 'bad_request' }, 400);
  }

  const jwk = JSON.parse(env.VAPID_PRIVATE_JWK);
  const authorizations = new Map();
  const results = await Promise.all(
    messages.map(async (message) => {
      try {
        if (
          typeof message?.endpoint !== 'string' ||
          !message.endpoint.startsWith('https://')
        ) {
          return 'failed';
        }
        const origin = new URL(message.endpoint).origin;
        if (!authorizations.has(origin)) {
          authorizations.set(
            origin,
            vapidAuthorization(message.endpoint, jwk, env.VAPID_SUBJECT, now),
          );
        }
        const payload = encoder.encode(
          JSON.stringify({
            title: message.title ?? '',
            body: message.body ?? '',
            url: message.url ?? '/',
            tag: message.tag ?? undefined,
          }),
        );
        const body = await encryptPayload(payload, message.p256dh, message.auth);
        const response = await fetcher(message.endpoint, {
          method: 'POST',
          headers: {
            Authorization: await authorizations.get(origin),
            'Content-Encoding': 'aes128gcm',
            'Content-Type': 'application/octet-stream',
            TTL: message.urgent ? '86400' : '43200',
            Urgency: message.urgent ? 'high' : 'normal',
          },
          body,
        });
        if (response.status === 404 || response.status === 410) return 'gone';
        return response.ok ? 'sent' : 'failed';
      } catch (error) {
        console.error('push', error);
        return 'failed';
      }
    }),
  );

  const gone = [
    ...new Set(
      messages.filter((_, index) => results[index] === 'gone').map((m) => m.endpoint),
    ),
  ];
  return json(
    {
      sent: results.filter((r) => r === 'sent').length,
      failed: results.filter((r) => r === 'failed').length,
      gone,
    },
    200,
  );
}

// Compares the two values by their SHA-256 digests, so the time taken does
// not depend on how much of the secret matches.
async function sameSecret(given, expected) {
  const [a, b] = await Promise.all([
    crypto.subtle.digest('SHA-256', encoder.encode(given)),
    crypto.subtle.digest('SHA-256', encoder.encode(expected)),
  ]);
  const x = new Uint8Array(a);
  const y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

function json(body, status) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
}
