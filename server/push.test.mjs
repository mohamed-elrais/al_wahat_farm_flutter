// node --test server/push.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';

import { handlePushRequest } from './push.mjs';
import { base64url, encryptPayload, fromBase64url, vapidAuthorization } from './webpush.mjs';

const encoder = new TextEncoder();
const decoder = new TextDecoder();

async function hkdf(salt, ikm, info, length) {
  const key = await crypto.subtle.importKey('raw', ikm, 'HKDF', false, ['deriveBits']);
  return new Uint8Array(
    await crypto.subtle.deriveBits({ name: 'HKDF', hash: 'SHA-256', salt, info }, key, length * 8),
  );
}

// A browser's side: its key pair and auth secret, and RFC 8291 decryption.
async function browser() {
  const keys = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, [
    'deriveBits',
  ]);
  const publicRaw = new Uint8Array(await crypto.subtle.exportKey('raw', keys.publicKey));
  const auth = crypto.getRandomValues(new Uint8Array(16));
  return {
    p256dh: base64url(publicRaw),
    auth: base64url(auth),
    async decrypt(body) {
      const salt = body.slice(0, 16);
      const idLength = body[20];
      const senderPublic = body.slice(21, 21 + idLength);
      const ciphertext = body.slice(21 + idLength);
      const sender = await crypto.subtle.importKey(
        'raw',
        senderPublic,
        { name: 'ECDH', namedCurve: 'P-256' },
        false,
        [],
      );
      const shared = new Uint8Array(
        await crypto.subtle.deriveBits({ name: 'ECDH', public: sender }, keys.privateKey, 256),
      );
      const keyInfo = new Uint8Array([
        ...encoder.encode('WebPush: info\0'),
        ...publicRaw,
        ...senderPublic,
      ]);
      const ikm = await hkdf(auth, shared, keyInfo, 32);
      const cek = await hkdf(salt, ikm, encoder.encode('Content-Encoding: aes128gcm\0'), 16);
      const nonce = await hkdf(salt, ikm, encoder.encode('Content-Encoding: nonce\0'), 12);
      const key = await crypto.subtle.importKey('raw', cek, 'AES-GCM', false, ['decrypt']);
      const plain = new Uint8Array(
        await crypto.subtle.decrypt({ name: 'AES-GCM', iv: nonce }, key, ciphertext),
      );
      assert.equal(plain[plain.length - 1], 2, 'last-record delimiter');
      return decoder.decode(plain.slice(0, -1));
    },
  };
}

async function vapidKey() {
  const pair = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, [
    'sign',
    'verify',
  ]);
  return { jwk: await crypto.subtle.exportKey('jwk', pair.privateKey), publicKey: pair.publicKey };
}

test('a browser can decrypt what we encrypt', async () => {
  const b = await browser();
  const body = await encryptPayload(encoder.encode('{"title":"مهمة جديدة"}'), b.p256dh, b.auth);
  assert.equal(body[20], 65, 'our public key length');
  assert.deepEqual([...body.slice(16, 20)], [0, 0, 16, 0], 'record size 4096');
  assert.equal(await b.decrypt(body), '{"title":"مهمة جديدة"}');
});

test('the VAPID token is signed by our key for the push service', async () => {
  const { jwk, publicKey } = await vapidKey();
  const header = await vapidAuthorization(
    'https://web.push.apple.com/abc',
    jwk,
    'https://farm.example',
    Date.UTC(2026, 9, 16, 10),
  );
  const match = /^vapid t=([^.]+)\.([^.]+)\.([^,]+), k=(.+)$/.exec(header);
  assert.ok(match);
  const claims = JSON.parse(decoder.decode(fromBase64url(match[2])));
  assert.equal(claims.aud, 'https://web.push.apple.com');
  assert.equal(claims.sub, 'https://farm.example');
  assert.equal(claims.exp, Date.UTC(2026, 9, 16, 10) / 1000 + 12 * 3600);
  const ok = await crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' },
    publicKey,
    fromBase64url(match[3]),
    encoder.encode(`${match[1]}.${match[2]}`),
  );
  assert.ok(ok, 'signature verifies');
  const raw = new Uint8Array(await crypto.subtle.exportKey('raw', publicKey));
  assert.equal(match[4], base64url(raw));
});

async function setup() {
  const { jwk } = await vapidKey();
  const env = {
    PUSH_SEND_SECRET: 'secret',
    VAPID_PRIVATE_JWK: JSON.stringify(jwk),
    VAPID_SUBJECT: 'https://farm.example',
  };
  const sent = [];
  const fetcher = async (endpoint, init) => {
    sent.push({ endpoint, init });
    if (endpoint.includes('gone')) return new Response('', { status: 410 });
    if (endpoint.includes('broken')) return new Response('', { status: 500 });
    return new Response('', { status: 201 });
  };
  const call = (body, secret = 'secret') =>
    handlePushRequest(
      new Request('https://farm.example/api/push/send', {
        method: 'POST',
        headers: { Authorization: `Bearer ${secret}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      }),
      env,
      { fetch: fetcher, now: Date.UTC(2026, 9, 16, 10) },
    );
  return { call, sent, env };
}

test('only the database (with the secret) can send', async () => {
  const { call, sent } = await setup();
  const response = await call({ messages: [] }, 'wrong');
  assert.equal(response.status, 401);
  assert.equal(sent.length, 0);
});

test('sends each message and reports gone subscriptions', async () => {
  const { call, sent } = await setup();
  const b = await browser();
  const message = (endpoint, extra = {}) => ({
    endpoint,
    p256dh: b.p256dh,
    auth: b.auth,
    title: 'New task: Water row 4',
    body: 'Tap to see what to do.',
    url: '/#/tasks/t1',
    tag: 'task_assigned:t1',
    ...extra,
  });
  const response = await call({
    messages: [
      message('https://fcm.googleapis.com/fcm/send/ok', { urgent: true }),
      message('https://fcm.googleapis.com/fcm/send/gone'),
      message('https://fcm.googleapis.com/fcm/send/broken'),
    ],
  });
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    sent: 1,
    failed: 1,
    gone: ['https://fcm.googleapis.com/fcm/send/gone'],
  });

  const first = sent[0];
  assert.equal(first.init.headers['Content-Encoding'], 'aes128gcm');
  assert.equal(first.init.headers.Urgency, 'high');
  assert.match(first.init.headers.Authorization, /^vapid t=.+, k=.+$/);
  assert.deepEqual(JSON.parse(await b.decrypt(first.init.body)), {
    title: 'New task: Water row 4',
    body: 'Tap to see what to do.',
    url: '/#/tasks/t1',
    tag: 'task_assigned:t1',
  });
  assert.equal(sent[1].init.headers.Urgency, 'normal');
});

test('refuses a bad endpoint and a missing configuration', async () => {
  const { call, env } = await setup();
  const response = await call({ messages: [{ endpoint: 'http://insecure.example/x' }] });
  assert.deepEqual(await response.json(), { sent: 0, failed: 1, gone: [] });

  delete env.VAPID_PRIVATE_JWK;
  assert.equal((await call({ messages: [] })).status, 500);
});
