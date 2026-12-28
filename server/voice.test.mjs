// node --test server/voice.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';

import {
  handleVoiceRequest,
  MAX_TOOL_ROUNDS,
  parseAsk,
  resetBurstLimits,
  speakable,
  voiceLimits,
} from './voice.mjs';
import { LINES, systemInstructions } from './voice/instructions.mjs';
import { ModelUnavailableError } from './voice/model.mjs';
import { farmDate, normalizeArabic, searchTokens, toolsFor } from './voice/tools.mjs';

const SUPABASE = 'https://ref.supabase.co';
const ME = '11111111-1111-4111-8111-111111111111';
const FARM = '22222222-2222-4222-8222-222222222222';
const SECTION = '55555555-5555-4555-8555-555555555555';
const LOG_ID = '66666666-6666-4666-8666-666666666666';
const NOW = Date.UTC(2026, 11, 28, 21, 30); // 23:30 in Cairo

const jwt = (claims) =>
  [
    Buffer.from('{"alg":"ES256","typ":"JWT"}').toString('base64url'),
    Buffer.from(JSON.stringify(claims)).toString('base64url'),
    'signature',
  ].join('.');

const APP_SESSION = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, exp: 2e9 });
const OAUTH = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, client_id: 'claude-client', exp: 2e9 });

const MEMBERSHIP = {
  role: 'worker',
  farm: { id: FARM, name: 'TEST Al Wahat', timezone: 'Africa/Cairo' },
  profile: { full_name: 'Ahmed Salah' },
};

const TABLES = {
  farm_memberships: [MEMBERSHIP],
  farm_sections: [
    { id: SECTION, code: 'A', name: 'حوض أ', is_active: true, area_m2: 4200, irrigation_zones: [] },
  ],
  inventory_categories: [{ id: 'c1', name: 'وصلات المواسير', is_active: true }],
  inventory_items: [
    { id: 'i1', category_id: 'c1', name: 'كوع UPVC لحام 110 مللي', unit: 'piece', quantity: 12, minimum_stock: 4, attributes: { 'المقاس': '110' } },
    { id: 'i2', category_id: 'c1', name: 'ركاب 63×16 مللي', unit: 'piece', quantity: 3, minimum_stock: 10, attributes: {} },
    { id: 'i3', category_id: 'c1', name: 'نظارة 16 مللي', unit: 'piece', quantity: 2, minimum_stock: null, attributes: {} },
  ],
  tasks: [
    {
      id: 't1',
      title: 'TEST ري حوض أ',
      task_type: 'irrigation',
      status: 'assigned',
      priority: 'medium',
      section_id: SECTION,
      planned_start_time: '07:00',
      task_assignments: [{ assignee_profile_id: ME, is_active: true }],
    },
    { id: 't2', title: 'ملغاة', task_type: 'general', status: 'cancelled', task_assignments: [] },
  ],
};

// Supabase stand-in: only APP_SESSION and OAUTH are valid logins; data
// requests answer from TABLES and the voice RPCs.
function fakeSupabase({ tables = TABLES, begin = { allowed: true, id: LOG_ID, used: 3, limit: 40 } } = {}) {
  const calls = [];
  const fetcher = async (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    const headers = new Headers(init.headers);
    const auth = headers.get('Authorization');
    const method = (init.method ?? 'GET').toUpperCase();
    const body = init.body ? JSON.parse(init.body) : undefined;
    calls.push({ path: url.pathname, search: decodeURIComponent(url.search), method, auth, body });
    if (url.pathname === '/auth/v1/user') {
      return auth === `Bearer ${APP_SESSION}` || auth === `Bearer ${OAUTH}`
        ? Response.json({ id: ME })
        : Response.json({ msg: 'invalid' }, { status: 401 });
    }
    if (auth !== `Bearer ${APP_SESSION}`) return Response.json({ message: 'JWT' }, { status: 401 });
    if (url.pathname === '/rest/v1/rpc/voice_begin_request') return Response.json(begin);
    if (url.pathname === '/rest/v1/rpc/voice_finish_request') return new Response(null, { status: 204 });
    const table = /^\/rest\/v1\/(\w+)$/.exec(url.pathname)?.[1];
    if (table) {
      const rows = tables[table] ?? [];
      if (headers.get('Accept') === 'application/vnd.pgrst.object+json') {
        return rows.length
          ? Response.json(rows[0])
          : Response.json({ message: 'none', code: 'PGRST116' }, { status: 406 });
      }
      return Response.json(rows);
    }
    return Response.json({ message: 'not found' }, { status: 404 });
  };
  return {
    calls,
    fetcher,
    rpc: (name) => calls.filter((c) => c.path === `/rest/v1/rpc/${name}`).map((c) => c.body),
  };
}

// A model that answers each chat() with the next scripted turn.
function scriptedModel(turns) {
  const requests = [];
  return {
    requests,
    provider: 'gemini',
    model: 'test-model',
    async chat(request) {
      requests.push(structuredClone(request));
      const next = turns.shift();
      if (next instanceof Error) throw next;
      const turn = { text: '', toolCalls: [], usage: { inputTokens: 100, outputTokens: 10 }, ...next };
      turn.message = { role: 'assistant', text: turn.text, toolCalls: turn.toolCalls };
      return turn;
    },
  };
}

const env = (extra = {}) => ({ SUPABASE_URL: SUPABASE, SUPABASE_ANON_KEY: 'anon', GEMINI_API_KEY: 'k', ...extra });

async function ask(body, { token = APP_SESSION, supabase = fakeSupabase(), model, environment = env(), method = 'POST', path = '/api/voice/ask' } = {}) {
  resetBurstLimits();
  const response = await handleVoiceRequest(
    new Request(`https://al-wahat-farm.pages.dev${path}`, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: method === 'POST' ? JSON.stringify(body) : undefined,
    }),
    environment,
    { fetch: supabase.fetcher, now: NOW, createModel: model ? () => model : undefined },
  );
  return { response, json: await response.json(), supabase, model };
}

const QUESTION = { farmId: FARM, text: 'كم كوع عندنا', source: 'voice' };

test('refuses requests without a valid app session', async () => {
  assert.equal((await ask(QUESTION, { token: null })).response.status, 401);
  assert.equal((await ask(QUESTION, { token: 'not-a-jwt' })).response.status, 401);
  // The Claude connector's tokens are for /mcp, not the assistant.
  assert.equal((await ask(QUESTION, { token: OAUTH })).response.status, 403);
  assert.equal((await ask(QUESTION, { method: 'GET' })).response.status, 405);
  assert.equal((await ask(QUESTION, { path: '/api/voice/other' })).response.status, 404);
  assert.equal((await ask({ actionId: 'x' }, { path: '/api/voice/confirm' })).response.status, 400);
  assert.equal((await ask({ farmId: 'x', text: 'hi' })).response.status, 400);
});

test('only members of the farm can ask', async () => {
  const supabase = fakeSupabase({ tables: { ...TABLES, farm_memberships: [] } });
  const { response } = await ask(QUESTION, { supabase, model: scriptedModel([]) });
  assert.equal(response.status, 403);
  assert.deepEqual(supabase.rpc('voice_begin_request'), []);
});

test('without the AI key the phone hears that the assistant is not set up', async () => {
  const supabase = fakeSupabase();
  const { json } = await ask(QUESTION, { supabase, environment: env({ GEMINI_API_KEY: '' }) });
  assert.deepEqual(json, { answer: LINES.notSetUp, outcome: 'not_set_up' });
  assert.deepEqual(supabase.rpc('voice_begin_request'), []);
});

test('the daily limit answers without calling the model', async () => {
  const supabase = fakeSupabase({ begin: { allowed: false, reason: 'daily_limit', used: 40, limit: 40 } });
  const model = scriptedModel([]);
  const { json } = await ask(QUESTION, { supabase, model });
  assert.equal(json.answer, LINES.dailyLimit);
  assert.equal(json.outcome, 'limited');
  assert.equal(model.requests.length, 0);
  assert.deepEqual(supabase.rpc('voice_begin_request')[0], {
    p_farm_id: FARM,
    p_source: 'voice',
    p_heard_text: 'كم كوع عندنا',
    p_alternatives: [],
    p_daily_limit: 40,
    p_off_topic_limit: 3,
    p_off_topic_pause_minutes: 10,
  });
});

test('a stock question runs the inventory tool as the person and is logged', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([
    { toolCalls: [{ id: 'c1', name: 'search_inventory', args: { query: 'الكوع' } }] },
    { text: '**عندك ١٢ كوع** UPVC ١١٠.' },
  ]);
  const { json } = await ask(
    { ...QUESTION, alternatives: ['كم كوع عندنا', 'كام كوع عندنا', 'x', 'y'], history: [{ role: 'user', text: 'أهلا' }, { role: 'assistant', text: 'أهلا بيك' }] },
    { supabase, model },
  );
  assert.equal(json.answer, 'عندك ١٢ كوع UPVC ١١٠.');
  assert.equal(json.outcome, 'answered');
  assert.deepEqual(json.usage, { used: 3, limit: 40 });

  // The model got the farm-only instructions, the history, the other guess
  // (the duplicate dropped) and only voice tools.
  const first = model.requests[0];
  assert.match(first.system, /TEST Al Wahat/);
  assert.match(first.system, /Ahmed, a farm worker/);
  assert.match(first.system, /Today is 2026-12-28/);
  assert.equal(first.messages.length, 3);
  assert.equal(first.messages[2].text, 'كم كوع عندنا\n(Other guesses of what was said: كام كوع عندنا | x)');
  assert.deepEqual(first.tools.map((t) => t.name), toolsFor('worker').map((t) => t.name));
  assert.ok(!first.tools.some((t) => t.name === 'voice_activity'));

  // The tool result the model saw: the elbow only, trimmed.
  const toolTurn = model.requests[1].messages.at(-1);
  assert.equal(toolTurn.role, 'tool');
  assert.deepEqual(toolTurn.results[0].result.items, [
    { itemId: 'i1', name: 'كوع UPVC لحام 110 مللي', category: 'وصلات المواسير', quantity: 12, unit: 'piece', minimumStock: 4, lowStock: undefined },
  ]);

  // Data was read with the person's own token.
  assert.ok(supabase.calls.filter((c) => c.path === '/rest/v1/inventory_items').every((c) => c.auth === `Bearer ${APP_SESSION}`));

  const [finish] = supabase.rpc('voice_finish_request');
  assert.equal(finish.p_id, LOG_ID);
  assert.equal(finish.p_outcome, 'answered');
  assert.equal(finish.p_provider, 'gemini');
  assert.equal(finish.p_model, 'test-model');
  assert.deepEqual(finish.p_tool_calls, [{ tool: 'search_inventory', args: { query: 'الكوع' }, ok: true }]);
  assert.equal(finish.p_input_tokens, 200);
  assert.deepEqual(supabase.rpc('voice_begin_request')[0].p_alternatives, ['كام كوع عندنا', 'x']);
});

test('off-topic requests get the fixed answer and count as off topic', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([{ toolCalls: [{ id: 'c', name: 'not_farm_related', args: {} }] }]);
  const { json } = await ask({ ...QUESTION, text: 'مين كسب الماتش؟' }, { supabase, model });
  assert.equal(json.answer, LINES.offTopic);
  assert.equal(json.outcome, 'off_topic');
  assert.equal(supabase.rpc('voice_finish_request')[0].p_outcome, 'off_topic');
});

test('a model outage says "try later" and logs an error', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([new ModelUnavailableError('Gemini answered 429')]);
  const { json } = await ask(QUESTION, { supabase, model });
  assert.equal(json.answer, LINES.unavailable);
  assert.equal(json.outcome, 'unavailable');
  const [finish] = supabase.rpc('voice_finish_request');
  assert.equal(finish.p_outcome, 'error');
  assert.match(finish.p_error, /429/);
});

test('tool rounds stop after the limit with a forced spoken answer', async () => {
  const supabase = fakeSupabase();
  const loop = { toolCalls: [{ id: 'c', name: 'list_sections', args: {} }] };
  const model = scriptedModel([...Array(MAX_TOOL_ROUNDS).fill(loop), { text: 'عندنا حوض واحد' }]);
  const { json } = await ask(QUESTION, { supabase, model });
  assert.equal(json.answer, 'عندنا حوض واحد');
  assert.equal(model.requests.length, MAX_TOOL_ROUNDS + 1);
  assert.equal(model.requests.at(-1).tools.length, 0);
  assert.equal(supabase.rpc('voice_finish_request')[0].p_tool_calls.length, MAX_TOOL_ROUNDS);
});

test('a failing or unknown tool is reported to the model, not to the phone', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([
    { toolCalls: [{ id: 'a', name: 'delete_everything', args: {} }, { id: 'b', name: 'find_tree', args: { sectionCode: 'Z' } }] },
    { text: 'مش لاقي الحوض ده' },
  ]);
  const { json } = await ask(QUESTION, { supabase, model });
  assert.equal(json.answer, 'مش لاقي الحوض ده');
  const results = model.requests[1].messages.at(-1).results;
  assert.deepEqual(results.map((r) => r.result), [{ error: 'No tool named delete_everything' }, { error: 'No section Z' }]);
  assert.deepEqual(
    supabase.rpc('voice_finish_request')[0].p_tool_calls.map((t) => [t.tool, t.ok]),
    [['delete_everything', false], ['find_tree', false]],
  );
});

test('"what should I do today" reads my tasks for the farm day', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([
    { toolCalls: [{ id: 'c', name: 'my_tasks', args: { day: 'tomorrow', everyone: true } }] },
    { text: 'عندك ري حوض أ الساعة ٧' },
  ]);
  await ask({ ...QUESTION, text: 'أعمل إيه بكرة؟' }, { supabase, model });
  const result = model.requests[1].messages.at(-1).results[0].result;
  // 23:30 in Cairo on Dec 28: tomorrow is Dec 29. A worker can't ask for everyone.
  assert.equal(result.date, '2026-12-29');
  assert.equal(result.whose, 'mine');
  assert.deepEqual(result.tasks.map((t) => [t.title, t.section, t.plannedStart]), [['TEST ري حوض أ', 'حوض أ', '07:00']]);
  const taskQuery = supabase.calls.find((c) => c.path === '/rest/v1/tasks');
  assert.match(taskQuery.search, new RegExp(`task_assignments.assignee_profile_id=eq.${ME}`));
  assert.match(taskQuery.search, /scheduled_for=gte.2026-12-29/);
});

test('request parsing and answer cleaning', () => {
  const parsed = parseAsk({
    farmId: FARM.toUpperCase(),
    text: '  سؤال ',
    source: 'typed',
    history: Array.from({ length: 9 }, (_, i) => ({ role: i % 2 ? 'assistant' : 'user', text: `t${i}` })).concat([{ role: 'system', text: 'x' }]),
  });
  assert.equal(parsed.farmId, FARM);
  assert.equal(parsed.text, 'سؤال');
  assert.equal(parsed.source, 'typed');
  assert.deepEqual(parsed.history.map((t) => t.text), ['t3', 't4', 't5', 't6', 't7', 't8']);
  assert.equal(parseAsk({ farmId: FARM, text: 'x'.repeat(1001) }), null);
  assert.equal(parseAsk({ farmId: FARM, text: '' }), null);
  assert.equal(speakable('- أول\n- تاني **مهم**'), 'أول تاني مهم');
  assert.deepEqual(voiceLimits({ VOICE_DAILY_LIMIT: '25', VOICE_OFF_TOPIC_LIMIT: 'x' }), { daily: 25, offTopic: 3, pauseMinutes: 10 });
});

test('Arabic search words and farm days', () => {
  assert.equal(normalizeArabic('نظّارة ١٦'), 'نظاره 16');
  assert.deepEqual(searchTokens('الكوع UPVC'), ['كوع', 'upvc']);
  assert.equal(farmDate('Africa/Cairo', 0, new Date(NOW)), '2026-12-28');
  assert.equal(farmDate('Africa/Cairo', -1, new Date(NOW)), '2026-12-27');
  const text = systemInstructions({ farmName: 'F', today: '2026-12-28', timezone: 'Africa/Cairo', personName: null, role: 'owner' });
  assert.match(text, /the farm owner/);
  assert.match(text, /not_farm_related/);
});
