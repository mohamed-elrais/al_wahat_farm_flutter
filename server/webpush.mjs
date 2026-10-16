// Web Push with the browser's own crypto (no libraries), for the Pages
// Function in functions/api/push/[[route]].js (NOTIFICATIONS_PLAN.md).
//
// - Message encryption: RFC 8291 ("aes128gcm" content coding, RFC 8188).
// - Sender identity: VAPID, RFC 8292 (an ES256 JWT signed with our key).

const encoder = new TextEncoder();

export function base64url(bytes) {
  let text = '';
  for (const byte of bytes) text += String.fromCharCode(byte);
  return btoa(text).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function fromBase64url(value) {
  const text = atob(value.replace(/-/g, '+').replace(/_/g, '/'));
  return Uint8Array.from(text, (char) => char.charCodeAt(0));
}

function concat(...parts) {
  const out = new Uint8Array(parts.reduce((n, part) => n + part.length, 0));
  let offset = 0;
  for (const part of parts) {
    out.set(part, offset);
    offset += part.length;
  }
  return out;
}

// HKDF-SHA-256 (extract and expand) for `length` bytes.
async function hkdf(salt, ikm, info, length) {
  const key = await crypto.subtle.importKey('raw', ikm, 'HKDF', false, [
    'deriveBits',
  ]);
  const bits = await crypto.subtle.deriveBits(
    { name: 'HKDF', hash: 'SHA-256', salt, info },
    key,
    length * 8,
  );
  return new Uint8Array(bits);
}

// Encrypts `payload` (bytes) for one browser subscription.
// `p256dh` and `auth` are the subscription's base64url keys.
// Returns the request body: header (salt, record size, our public key)
// followed by one encrypted record.
export async function encryptPayload(payload, p256dh, auth, deps = {}) {
  const receiverPublic = fromBase64url(p256dh);
  const authSecret = fromBase64url(auth);
  const salt = deps.salt ?? crypto.getRandomValues(new Uint8Array(16));

  const ours =
    deps.keyPair ??
    (await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, [
      'deriveBits',
    ]));
  const ourPublic = new Uint8Array(
    await crypto.subtle.exportKey('raw', ours.publicKey),
  );
  const theirs = await crypto.subtle.importKey(
    'raw',
    receiverPublic,
    { name: 'ECDH', namedCurve: 'P-256' },
    false,
    [],
  );
  const shared = new Uint8Array(
    await crypto.subtle.deriveBits(
      { name: 'ECDH', public: theirs },
      ours.privateKey,
      256,
    ),
  );

  const keyInfo = concat(
    encoder.encode('WebPush: info\0'),
    receiverPublic,
    ourPublic,
  );
  const ikm = await hkdf(authSecret, shared, keyInfo, 32);
  const cek = await hkdf(
    salt,
    ikm,
    encoder.encode('Content-Encoding: aes128gcm\0'),
    16,
  );
  const nonce = await hkdf(
    salt,
    ikm,
    encoder.encode('Content-Encoding: nonce\0'),
    12,
  );

  // One record: the payload, then the last-record delimiter 0x02.
  const plaintext = concat(payload, new Uint8Array([2]));
  const key = await crypto.subtle.importKey('raw', cek, 'AES-GCM', false, [
    'encrypt',
  ]);
  const ciphertext = new Uint8Array(
    await crypto.subtle.encrypt({ name: 'AES-GCM', iv: nonce }, key, plaintext),
  );

  const recordSize = new Uint8Array([0, 0, 16, 0]); // 4096
  return concat(
    salt,
    recordSize,
    new Uint8Array([ourPublic.length]),
    ourPublic,
    ciphertext,
  );
}

// The VAPID `Authorization` header for a push service endpoint.
// `privateJwk` is our P-256 key as a JWK (with x, y and d).
export async function vapidAuthorization(endpoint, privateJwk, subject, nowMs) {
  const audience = new URL(endpoint).origin;
  const header = base64url(encoder.encode(JSON.stringify({ typ: 'JWT', alg: 'ES256' })));
  const claims = base64url(
    encoder.encode(
      JSON.stringify({
        aud: audience,
        exp: Math.floor(nowMs / 1000) + 12 * 3600,
        sub: subject,
      }),
    ),
  );
  const key = await crypto.subtle.importKey(
    'jwk',
    { ...privateJwk, key_ops: ['sign'], ext: true },
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign'],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      { name: 'ECDSA', hash: 'SHA-256' },
      key,
      encoder.encode(`${header}.${claims}`),
    ),
  );
  const publicKey = base64url(
    concat(new Uint8Array([4]), fromBase64url(privateJwk.x), fromBase64url(privateJwk.y)),
  );
  return `vapid t=${header}.${claims}.${base64url(signature)}, k=${publicKey}`;
}
