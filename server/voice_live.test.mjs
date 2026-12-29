// node --test server/voice_live.test.mjs
// The live trial (VOICE_ASSISTANT.md, "7. Live trial"): a one-session token
// from live/start, farm tools through live/tool, the log closed by live/end.
import assert from 'node:assert/strict';
import test from 'node:test';

import { handleVoiceRequest, LIVE_HEARD_TEXT, resetBurstLimits } from './voice.mjs';
import { LINES } from './voice/instructions.mjs';
import { createLive, liveSettings } from './voice/live.mjs';
import { GEMINI_LIVE_WS_URL } from './voice/providers/gemini_live.mjs';
import { toolsFor } from './voice/tools.mjs';

const SUPABASE = 'https://ref.supabase.co';
const ME = '11111111-1111-4111-8111-111111111111';
const FARM = '22222222-2222-4222-8222-222222222222';
const LOG_ID = '66666666-6666-4666-8666-666666666666';
const ACTION = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
const NOW = Date.UTC(2026, 11, 29, 8, 0);

const jwt = (claims) =>
  [
    Buffer.from('{"alg":"ES256","typ":"JWT"}').toString('base64url'),
    Buffer.from(JSON.stringify(claims)).toString('base64url'),
    'signature',
  ].join('.');
const TOKEN = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, exp: 2e9 });

const ITEMS = [
  { id: 'i110', category_id: 'c1', name: 'كوع UPVC لحام 110 مللي', unit: 'piece', quantity: 12, minimum_stock: 4, image_path: null, attributes: {} },
];

function fake({ role = 'worker', begin = { allowed: true, id: LOG_ID, used: 2, limit: 40 }, gemini } = {}) {
  const calls = [];
  const fetcher = async (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    const headers = new Headers(init.headers);
    const auth = headers.get('Authorization');
    const body = init.body ? JSON.parse(init.body) : undefined;
    calls.push({ host: url.host, path: url.pathname, search: url.search, auth, apiKey: headers.get('x-goog-api-key'), body });
    if (url.host === 'generativelanguage.googleapis.com') {
      return gemini ? gemini(body) : Response.json({ name: 'auth_tokens/TEST-token' });
    }
    if (url.pathname === '/auth/v1/user') {
      return auth === `Bearer ${TOKEN}` ? Response.json({ id: ME }) : Response.json({}, { status: 401 });
    }
    if (auth !== `Bearer ${TOKEN}`) return Response.json({ message: 'JWT' }, { status: 401 });
    const rpc = /^\/rest\/v1\/rpc\/(\w+)$/.exec(url.pathname)?.[1];
    if (rpc === 'voice_begin_request') return Response.json(begin);
    if (rpc === 'voice_finish_request') return new Response(null, { status: 204 });
    if (rpc === 'voice_offer_actions') {
      return Response.json(body.p_actions.map(() => ({ id: ACTION, choice_group: 'g', expires_at: '2026-12-29T08:02:00Z' })));
    }
    const table = /^\/rest\/v1\/(\w+)$/.exec(url.pathname)?.[1];
    const tables = {
      farm_memberships: [{ role, farm: { id: FARM, name: 'TEST Farm', timezone: 'Africa/Cairo' }, profile: { full_name: 'Ahmed Salah' } }],
      inventory_items: ITEMS,
      inventory_categories: [{ id: 'c1', code: 'pipe_fittings', name: 'وصلات المواسير', is_active: true }],
      farm_sections: [],
      tasks: [],
    };
    if (table) {
      const rows = tables[table] ?? [];
      if (headers.get('Accept') === 'application/vnd.pgrst.object+json') {
        return rows.length ? Response.json(rows[0]) : Response.json({ code: 'PGRST116' }, { status: 406 });
      }
      return Response.json(rows);
    }
    return Response.json({ message: 'not found' }, { status: 404 });
  };
  return {
    calls,
    fetcher,
    rpc: (name) => calls.filter((c) => c.path === `/rest/v1/rpc/${name}`).map((c) => c.body),
    google: () => calls.filter((c) => c.host === 'generativelanguage.googleapis.com'),
  };
}

const env = (extra = {}) => ({ SUPABASE_URL: SUPABASE, SUPABASE_ANON_KEY: 'anon', GEMINI_API_KEY: 'k', ...extra });

async function call(path, body, { supabase = fake(), environment = env(), token = TOKEN } = {}) {
  resetBurstLimits();
  const response = await handleVoiceRequest(
    new Request(`https://al-wahat-farm.pages.dev/api/voice/${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      body: JSON.stringify(body),
    }),
    environment,
    { fetch: supabase.fetcher, now: NOW },
  );
  return { status: response.status, json: await response.json(), supabase };
}

test('live/start opens the log row and returns a one-session token locked to the setup', async () => {
  const { json, supabase } = await call('live/start', { farmId: FARM });
  assert.equal(json.outcome, 'live');
  assert.equal(json.voiceLogId, LOG_ID);
  assert.equal(json.provider, 'gemini');
  assert.equal(json.model, 'gemini-live-1');
  assert.equal(json.maxSeconds, 300);
  assert.deepEqual(json.usage, { used: 2, limit: 40 });
  assert.equal(json.session.url, GEMINI_LIVE_WS_URL);
  assert.equal(json.session.token, 'auth_tokens/TEST-token');
  assert.equal(json.session.setup.model, 'models/gemini-live-1');
  assert.equal(json.session.setup.generationConfig.speechConfig.languageCode, 'ar-EG');
  assert.deepEqual(json.session.setup.generationConfig.responseModalities, ['AUDIO']);
  assert.match(json.session.setup.systemInstruction.parts[0].text, /Live conversation/);
  assert.match(json.session.setup.systemInstruction.parts[0].text, /Ahmed, a farm worker/);
  // The key went in the header, never in the URL, and never back to the phone.
  const [google] = supabase.google();
  assert.equal(google.path, '/v1alpha/auth_tokens');
  assert.equal(google.search, '');
  assert.equal(google.apiKey, 'k');
  assert.ok(!JSON.stringify(json).includes('"k"'));
  assert.equal(google.body.uses, 1);
  assert.equal(google.body.expireTime, new Date(NOW + 330_000).toISOString());
  assert.equal(google.body.newSessionExpireTime, new Date(NOW + 60_000).toISOString());
  // The REST shape (as @google/genai sends it): the setup message itself,
  // with no field mask, so every field in it is locked. Not the SDK-only
  // liveConnectConstraints, which Google refuses with 400.
  assert.deepEqual(Object.keys(google.body).sort(), ['bidiGenerateContentSetup', 'expireTime', 'newSessionExpireTime', 'uses']);
  const locked = google.body.bidiGenerateContentSetup;
  assert.deepEqual(locked, json.session.setup);
  assert.deepEqual(
    locked.tools[0].functionDeclarations.map((d) => d.name),
    toolsFor('worker').map((t) => t.name),
  );
  assert.match(json.session.url, /v1alpha\.GenerativeService\.BidiGenerateContentConstrained$/);
  // Counted as one request toward the daily limit.
  const [begin] = supabase.rpc('voice_begin_request');
  assert.equal(begin.p_heard_text, LIVE_HEARD_TEXT);
  assert.equal(begin.p_source, 'voice');
  assert.deepEqual(supabase.rpc('voice_finish_request'), []);
});

test('live/start: not set up, turned off, over the limit, or Gemini busy', async () => {
  assert.deepEqual((await call('live/start', { farmId: FARM }, { environment: env({ GEMINI_API_KEY: '' }) })).json, {
    answer: LINES.notSetUp,
    outcome: 'not_set_up',
  });
  assert.equal((await call('live/start', { farmId: FARM }, { environment: env({ VOICE_LIVE: 'off' }) })).json.outcome, 'not_set_up');

  const limited = fake({ begin: { allowed: false, reason: 'daily_limit', used: 40, limit: 40 } });
  const over = await call('live/start', { farmId: FARM }, { supabase: limited });
  assert.equal(over.json.answer, LINES.dailyLimit);
  assert.deepEqual(limited.google(), []);

  const refused = fake({
    gemini: () => Response.json({ error: { status: 'INVALID_ARGUMENT', message: 'Invalid JSON payload received. Unknown name "x"' } }, { status: 400 }),
  });
  const bad = await call('live/start', { farmId: FARM }, { supabase: refused });
  assert.equal(bad.json.answer, LINES.error);
  assert.equal(bad.json.reason, 'provider_refused');
  // What failed reaches the phone and the log, in Google's words.
  assert.equal(bad.json.detail, 'Gemini auth_tokens answered 400 INVALID_ARGUMENT: Invalid JSON payload received. Unknown name "x"');
  assert.equal(refused.rpc('voice_finish_request')[0].p_error, `ModelRequestError: ${bad.json.detail}`);
  assert.ok(!bad.json.detail.includes('k"'));

  const busy = fake({ gemini: () => Response.json({ error: { status: 'RESOURCE_EXHAUSTED' } }, { status: 429 }) });
  const failed = await call('live/start', { farmId: FARM }, { supabase: busy });
  assert.equal(failed.json.answer, LINES.unavailable);
  const [finish] = busy.rpc('voice_finish_request');
  assert.equal(finish.p_id, LOG_ID);
  assert.equal(finish.p_outcome, 'error');
  assert.match(finish.p_error, /429 RESOURCE_EXHAUSTED/);
});

test('live routes need an app login, a member and a valid body', async () => {
  assert.equal((await call('live/start', { farmId: FARM }, { token: null })).status, 401);
  assert.equal((await call('live/start', { farmId: 'x' })).status, 400);
  assert.equal((await call('live/tool', { farmId: FARM, name: 'search_inventory' })).status, 400);
  assert.equal((await call('live/end', { voiceLogId: 'x' })).status, 400);
});

test('live/tool runs a read tool as the person', async () => {
  const { json, supabase } = await call('live/tool', {
    farmId: FARM,
    voiceLogId: LOG_ID,
    name: 'search_inventory',
    args: { query: 'كوع' },
    heard: ['كام كوع عندنا'],
  });
  assert.equal(json.result.items[0].name, 'كوع UPVC لحام 110 مللي');
  assert.equal(json.result.items[0].quantity, 12);
  assert.ok(supabase.calls.filter((c) => c.path === '/rest/v1/inventory_items').every((c) => c.auth === `Bearer ${TOKEN}`));
});

test('live/tool offers a change for the green button and never makes it', async () => {
  const { json, supabase } = await call('live/tool', {
    farmId: FARM,
    voiceLogId: LOG_ID,
    name: 'propose_stock_change',
    args: { item: 'كوع UPVC 110', quantity: 3, direction: 'out' },
  });
  assert.equal(json.outcome, 'confirm');
  assert.equal(json.result.status, 'waiting_for_green_button');
  // No photo: the item's name is said twice.
  assert.equal(json.result.say, 'هسحب ٣ كوع UPVC لحام 110 مللي، كوع UPVC لحام 110 مللي، من المخزن. موافق؟');
  assert.equal(json.answer, json.result.say);
  assert.equal(json.actions[0].id, ACTION);
  assert.equal(json.actions[0].kind, 'stock_out');
  assert.equal(json.expiresAt, '2026-12-29T08:02:00Z');
  assert.equal(supabase.rpc('voice_offer_actions')[0].p_voice_log_id, LOG_ID);
  assert.deepEqual(supabase.rpc('record_inventory_transaction'), []);
  assert.deepEqual(supabase.rpc('voice_record_stock_out'), []);
});

test('live/tool: off topic says the fixed line; unknown tools and refusals go back to the model', async () => {
  const off = await call('live/tool', { farmId: FARM, voiceLogId: LOG_ID, name: 'not_farm_related', args: {} });
  assert.deepEqual(off.json, { result: { say: LINES.offTopic } });
  const unknown = await call('live/tool', { farmId: FARM, voiceLogId: LOG_ID, name: 'delete_everything', args: {} });
  assert.match(unknown.json.result.error, /No tool named/);
  // A worker can't see the owners' daily summary tool.
  const owner = await call('live/tool', { farmId: FARM, voiceLogId: LOG_ID, name: 'voice_activity', args: {} });
  assert.match(owner.json.result.error, /No tool named/);
});

test('live/end closes the log row with the transcript', async () => {
  const { json, supabase } = await call('live/end', {
    voiceLogId: LOG_ID,
    transcript: [
      { role: 'user', text: 'كام كوع عندنا؟' },
      { role: 'assistant', text: 'عندك ١٢ كوع.' },
      { role: 'system', text: 'ignored' },
    ],
    tools: [{ tool: 'search_inventory', ok: true }, { nope: 1 }],
    error: null,
  });
  assert.deepEqual(json, { ok: true });
  const [finish] = supabase.rpc('voice_finish_request');
  assert.equal(finish.p_id, LOG_ID);
  assert.equal(finish.p_outcome, 'answered');
  assert.equal(finish.p_answer_text, 'U: كام كوع عندنا؟\nA: عندك ١٢ كوع.');
  assert.deepEqual(finish.p_tool_calls, [{ tool: 'search_inventory', ok: true, reportedBy: 'phone' }]);
  assert.equal(finish.p_provider, 'gemini');
  assert.equal(finish.p_model, 'gemini-live-1');

  const lost = await call('live/end', { voiceLogId: LOG_ID, transcript: [], tools: [], error: 'connection_lost' });
  assert.equal(lost.supabase.rpc('voice_finish_request')[0].p_outcome, 'error');
});

test('live settings: model, length and switching off', () => {
  assert.deepEqual(
    { ...liveSettings(env({ AI_LIVE_MODEL: 'gemini-3.8-live', VOICE_LIVE_MAX_SECONDS: '120' })) },
    { provider: 'gemini', model: 'gemini-3.8-live', keyName: 'GEMINI_API_KEY', configured: true, known: true, enabled: true, maxSeconds: 120 },
  );
  assert.equal(liveSettings(env({ VOICE_LIVE_MAX_SECONDS: '5' })).maxSeconds, 300);
  assert.equal(createLive(env({ VOICE_LIVE: 'off' })), null);
  assert.equal(createLive(env({ AI_LIVE_PROVIDER: 'nobody' })), null);
  assert.equal(createLive(env()).model, 'gemini-live-1');
});
