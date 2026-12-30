// node --test server/voice_actions.test.mjs
// Changes by voice: offered by /ask, made only by /confirm (the green button).
import assert from 'node:assert/strict';
import test from 'node:test';

import { handleVoiceRequest, resetBurstLimits } from './voice.mjs';
import { ACTION_LINES, arabicNumber, stockSummary } from './voice/actions.mjs';
import { spokenDuration, spokenTime } from './voice/schedule.mjs';
import { matchItems, searchTokens } from './voice/matching.mjs';

const SUPABASE = 'https://ref.supabase.co';
const ME = '11111111-1111-4111-8111-111111111111';
const OTHER = '99999999-9999-4999-8999-999999999999';
const FARM = '22222222-2222-4222-8222-222222222222';
const LOG_ID = '66666666-6666-4666-8666-666666666666';
const ACTION_1 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
const ACTION_2 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
const OP = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const TASK = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const NOW = Date.UTC(2026, 11, 28, 8, 0);

const jwt = (claims) =>
  [
    Buffer.from('{"alg":"ES256","typ":"JWT"}').toString('base64url'),
    Buffer.from(JSON.stringify(claims)).toString('base64url'),
    'signature',
  ].join('.');
const TOKEN = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, exp: 2e9 });

const ITEMS = [
  { id: 'i110', category_id: 'c1', name: 'كوع UPVC لحام 110 مللي', unit: 'piece', quantity: 12, minimum_stock: 4, image_path: `${ME}/${FARM}/inventory/elbow110.jpg`, attributes: {} },
  { id: 'i90', category_id: 'c1', name: 'كوع UPVC لحام 90 مللي', unit: 'piece', quantity: 5, minimum_stock: null, image_path: null, attributes: {} },
  { id: 'i63', category_id: 'c1', name: 'ركاب 63×16 مللي', unit: 'piece', quantity: 2, minimum_stock: 10, image_path: null, attributes: {} },
  { id: 'iD', category_id: 'c2', name: 'نظارة 16 مللي', unit: 'piece', quantity: 40, minimum_stock: null, image_path: null, attributes: { 'المقاس': '16' } },
];
const CATEGORIES = [
  { id: 'c1', code: 'pipe_fittings', name: 'وصلات المواسير' },
  { id: 'c2', code: 'drip_parts', name: 'قطع التنقيط' },
];

class FakeBucket {
  async head() {
    return { size: 1 };
  }
}

function fakeSupabase({ role = 'owner', tasks = [], claim, cancelled = 1, sections = [] } = {}) {
  const calls = [];
  const fetcher = async (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    const headers = new Headers(init.headers);
    const auth = headers.get('Authorization');
    const body = init.body ? JSON.parse(init.body) : undefined;
    calls.push({ path: url.pathname, search: decodeURIComponent(url.search), method: init.method ?? 'GET', auth, body });
    if (url.pathname === '/auth/v1/user') {
      return auth === `Bearer ${TOKEN}` ? Response.json({ id: ME }) : Response.json({}, { status: 401 });
    }
    if (auth !== `Bearer ${TOKEN}`) return Response.json({ message: 'JWT' }, { status: 401 });
    const rpc = /^\/rest\/v1\/rpc\/(\w+)$/.exec(url.pathname)?.[1];
    if (rpc === 'voice_begin_request') return Response.json({ allowed: true, id: LOG_ID, used: 1, limit: null });
    if (rpc === 'voice_finish_request') return new Response(null, { status: 204 });
    if (rpc === 'voice_offer_actions') {
      return Response.json(
        body.p_actions.map((_, i) => ({ id: [ACTION_1, ACTION_2][i], choice_group: 'g', expires_at: '2026-12-28T08:02:00Z' })),
      );
    }
    if (rpc === 'voice_claim_action') {
      const answer = typeof claim === 'function' ? claim(body) : claim;
      if (answer instanceof Error) return Response.json({ message: answer.message, code: 'P0002' }, { status: 404 });
      return Response.json(answer);
    }
    if (rpc === 'voice_settle_action') return new Response(null, { status: 204 });
    if (rpc === 'voice_cancel_actions') return Response.json(cancelled);
    if (rpc === 'record_inventory_transaction') return Response.json('tx-1');
    if (rpc === 'voice_record_stock_out') return Response.json('tx-2');
    if (rpc === 'start_assigned_task' || rpc === 'complete_task') return new Response(null, { status: 204 });
    if (rpc === 'create_operation_plan') return Response.json('plan-1');
    if (rpc === 'photo_path_access') {
      return Response.json(body.p_paths.map((path) => ({ path, can_view: true, can_write: false })));
    }
    if (rpc === 'voice_daily_summary') {
      return Response.json({ day: '2026-12-28', people: [{ name: 'Ahmed Salah', requests: 7, confirmed: [{ tool: 'record_inventory', summary: 'هسحب ٣ كوع' }], failed: 0 }] });
    }
    const table = /^\/rest\/v1\/(\w+)$/.exec(url.pathname)?.[1];
    const tables = {
      farm_memberships: [{ role, farm: { id: FARM, name: 'TEST Farm', timezone: 'Africa/Cairo' }, profile: { full_name: 'Mohamed Elrais' } }],
      inventory_items: ITEMS,
      inventory_categories: CATEGORIES,
      tasks,
      farm_sections: sections,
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
  return { calls, fetcher, rpc: (name) => calls.filter((c) => c.path === `/rest/v1/rpc/${name}`).map((c) => c.body) };
}

function scriptedModel(turns) {
  const requests = [];
  return {
    requests,
    provider: 'gemini',
    model: 'test-model',
    async chat(request) {
      requests.push(structuredClone(request));
      const turn = { text: '', toolCalls: [], usage: { inputTokens: 1, outputTokens: 1 }, ...turns.shift() };
      turn.message = { role: 'assistant', text: turn.text, toolCalls: turn.toolCalls };
      return turn;
    },
  };
}

const env = () => ({
  SUPABASE_URL: SUPABASE,
  SUPABASE_ANON_KEY: 'anon',
  GEMINI_API_KEY: 'k',
  PHOTOS: new FakeBucket(),
  PHOTO_URL_SECRET: 'secret',
});

async function call(path, body, { supabase, model }) {
  resetBurstLimits();
  const response = await handleVoiceRequest(
    new Request(`https://al-wahat-farm.pages.dev/api/voice/${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${TOKEN}` },
      body: JSON.stringify(body),
    }),
    env(),
    { fetch: supabase.fetcher, now: NOW, createModel: model ? () => model : undefined },
  );
  return { status: response.status, json: await response.json() };
}

const askBody = (text, alternatives = []) => ({ farmId: FARM, text, alternatives, source: 'voice' });
const stockOut = (item, quantity) => ({ toolCalls: [{ id: 'p', name: 'propose_stock_change', args: { item, quantity, direction: 'out' } }] });

test('a stock-out is offered with its photo and spoken summary, not made', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([stockOut('كوع UPVC 110', 3)]);
  const { json } = await call('ask', askBody('شيل ٣ كوع ١١٠'), { supabase, model });

  assert.equal(json.outcome, 'confirm');
  assert.equal(json.answer, 'هسحب ٣ كوع UPVC لحام 110 مللي من المخزن. موافق؟');
  assert.equal(json.actions.length, 1);
  const [action] = json.actions;
  assert.equal(action.id, ACTION_1);
  assert.equal(action.kind, 'stock_out');
  assert.equal(action.quantity, 3);
  assert.equal(action.inStock, 12);
  assert.equal(action.categoryCode, 'pipe_fittings');
  assert.match(action.photoUrl, /^https:\/\/al-wahat-farm\.pages\.dev\/api\/photos\/file\/.+elbow110\.jpg\?e=\d+&s=/);
  assert.equal(json.expiresAt, '2026-12-28T08:02:00Z');
  // One model call: the offer ends the turn.
  assert.equal(model.requests.length, 1);

  const [offer] = supabase.rpc('voice_offer_actions');
  assert.equal(offer.p_voice_log_id, LOG_ID);
  assert.equal(offer.p_ttl_seconds, 120);
  assert.deepEqual(offer.p_actions[0].args, {
    itemId: 'i110',
    transactionType: 'adjustment',
    quantity: -3,
    note: 'صرف بالمساعد الصوتي',
  });
  // Nothing was written to the stock.
  assert.deepEqual(supabase.rpc('record_inventory_transaction'), []);
  assert.equal(supabase.rpc('voice_finish_request')[0].p_outcome, 'answered');
});

test('when two items could match, both are offered as a choice', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([stockOut('كعاب UPVC', 2)]);
  const { json } = await call('ask', askBody('شيل ٢ كعاب'), { supabase, model });
  assert.equal(json.outcome, 'confirm');
  assert.equal(json.answer, ACTION_LINES.pickOne);
  assert.deepEqual(json.actions.map((a) => [a.id, a.title]), [
    [ACTION_1, 'كوع UPVC لحام 110 مللي'],
    [ACTION_2, 'كوع UPVC لحام 90 مللي'],
  ]);
  // The one with no photo has its name said twice.
  assert.equal(json.actions[1].summary, 'هسحب ٢ كوع UPVC لحام 90 مللي، كوع UPVC لحام 90 مللي، من المخزن. موافق؟');
  assert.equal(json.actions[1].photoUrl, null);
});

const stockIn = (item, quantity) => ({ toolCalls: [{ id: 'p', name: 'propose_stock_change', args: { item, quantity, direction: 'in' } }] });

test('not enough stock, a worker adding stock and an unknown item are refused through the model', async () => {
  for (const [role, turn, expected] of [
    ['owner', stockOut('ركاب', 5), /Not enough stock: ركاب 63×16 مللي has 2/],
    ['worker', stockIn('ركاب', 1), /Workers can take stock out, but only the owner or the agricultural engineer can add stock/],
    ['accountant', stockOut('ركاب', 1), /Only the owner or the agricultural engineer/],
    ['observer_owner', stockOut('ركاب', 1), /can look at the farm but not change it/],
    ['owner', stockOut('مضخة', 1), /No item in the store matches/],
  ]) {
    const supabase = fakeSupabase({ role });
    const model = scriptedModel([turn, { text: 'معلش' }]);
    const { json } = await call('ask', askBody('طلب'), { supabase, model });
    assert.equal(json.outcome, 'answered', role);
    assert.match(model.requests[1].messages.at(-1).results[0].result.error, expected);
    assert.deepEqual(supabase.rpc('voice_offer_actions'), []);
  }
});

test('the model words fail but a recognizer guess matches the item', async () => {
  const supabase = fakeSupabase();
  const model = scriptedModel([stockOut('نضارات', 4)]);
  const { json } = await call('ask', askBody('شيل ٤ نضارات', ['شيل ٤ نظارة ١٦']), { supabase, model });
  assert.equal(json.actions[0].title, 'نظارة 16 مللي');
});

test('the green button makes exactly the offered change with its op_id', async () => {
  const supabase = fakeSupabase({
    claim: { status: 'run', tool: 'record_inventory', op_id: OP, args: { itemId: 'i110', transactionType: 'addition', quantity: 3, note: 'وارد' } },
  });
  const { json } = await call('confirm', { actionId: ACTION_1 }, { supabase });
  assert.deepEqual(json, { answer: ACTION_LINES.done, outcome: 'done' });
  assert.deepEqual(supabase.rpc('record_inventory_transaction'), [
    { p_item_id: 'i110', p_transaction_type: 'addition', p_quantity: 3, p_note: 'وارد', p_op_id: OP },
  ]);
  assert.deepEqual(supabase.rpc('voice_record_stock_out'), []);
  const [settle] = supabase.rpc('voice_settle_action');
  assert.equal(settle.p_id, ACTION_1);
  assert.equal(settle.p_ok, true);
});

test('a worker takes stock out: offered with the green button, made by voice_record_stock_out', async () => {
  let supabase = fakeSupabase({ role: 'worker' });
  const model = scriptedModel([stockOut('ركاب', 1)]);
  const { json } = await call('ask', askBody('صرفت ركاب واحد'), { supabase, model });
  assert.equal(json.outcome, 'confirm');
  assert.equal(json.actions[0].title, 'ركاب 63×16 مللي');

  supabase = fakeSupabase({
    role: 'worker',
    claim: { status: 'run', tool: 'record_inventory', op_id: OP, args: { itemId: 'i63', transactionType: 'adjustment', quantity: -1, note: 'صرف' } },
  });
  const confirmed = await call('confirm', { actionId: ACTION_1 }, { supabase });
  assert.deepEqual(confirmed.json, { answer: ACTION_LINES.done, outcome: 'done' });
  assert.deepEqual(supabase.rpc('voice_record_stock_out'), [{ p_action_id: ACTION_1 }]);
  assert.deepEqual(supabase.rpc('record_inventory_transaction'), []);
  assert.equal(supabase.rpc('voice_settle_action')[0].p_ok, true);

  // The database refuses (role or stock): the worker hears it plainly.
  supabase = fakeSupabase({
    role: 'worker',
    claim: { status: 'run', tool: 'record_inventory', op_id: OP, args: { itemId: 'i63', quantity: -1 } },
  });
  const original = supabase.fetcher;
  supabase.fetcher = async (input, init) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    if (url.pathname === '/rest/v1/rpc/voice_record_stock_out') {
      return Response.json({ message: 'Adjustment would make stock negative (available 0)', code: '23514' }, { status: 400 });
    }
    return original(input, init);
  };
  assert.equal((await call('confirm', { actionId: ACTION_1 }, { supabase })).json.answer, ACTION_LINES.notEnough);
  assert.equal(supabase.rpc('voice_settle_action')[0].p_ok, false);
});

test('a second tap, an expired offer and a refused change are said plainly', async () => {
  let supabase = fakeSupabase({ claim: { status: 'confirmed', result: {} } });
  assert.equal((await call('confirm', { actionId: ACTION_1 }, { supabase })).json.answer, ACTION_LINES.done);
  assert.deepEqual(supabase.rpc('record_inventory_transaction'), []);

  supabase = fakeSupabase({ claim: { status: 'expired' } });
  assert.equal((await call('confirm', { actionId: ACTION_1 }, { supabase })).json.answer, ACTION_LINES.expired);

  supabase = fakeSupabase({ claim: new Error('Voice change not found') });
  assert.equal((await call('confirm', { actionId: ACTION_1 }, { supabase })).json.answer, ACTION_LINES.gone);

  // The app refuses the change (stock moved since): the failure is settled.
  supabase = fakeSupabase({ claim: { status: 'run', tool: 'start_task', op_id: OP, args: { taskId: TASK } } });
  const original = supabase.fetcher;
  supabase.fetcher = async (input, init) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    if (url.pathname === '/rest/v1/rpc/start_assigned_task') {
      return Response.json({ message: 'Only assigned or returned tasks can be started', code: '23514' }, { status: 400 });
    }
    return original(input, init);
  };
  const { json } = await call('confirm', { actionId: ACTION_1 }, { supabase });
  assert.equal(json.answer, ACTION_LINES.wrongStatus);
  assert.equal(supabase.rpc('voice_settle_action')[0].p_ok, false);
});

test('only voice changes can run, whatever the row says', async () => {
  const supabase = fakeSupabase({ claim: { status: 'run', tool: 'cancel_tasks', op_id: OP, args: { taskIds: [TASK] } } });
  const { json } = await call('confirm', { actionId: ACTION_1 }, { supabase });
  assert.equal(json.outcome, 'failed');
  assert.deepEqual(supabase.rpc('cancel_tasks'), []);
});

test('the red button cancels the offer', async () => {
  const supabase = fakeSupabase();
  const { json } = await call('cancel', { actionId: ACTION_2 }, { supabase });
  assert.deepEqual(json, { answer: ACTION_LINES.cancelled, outcome: 'cancelled' });
  assert.deepEqual(supabase.rpc('voice_cancel_actions'), [{ p_id: ACTION_2 }]);
});

test('a worker finishes their own task by its words; someone else\'s is refused', async () => {
  const mine = {
    id: TASK, farm_id: FARM, title: 'TEST ري حوض أ', task_type: 'irrigation', status: 'in_progress',
    task_assignments: [{ assignee_profile_id: ME, is_active: true }],
  };
  let supabase = fakeSupabase({ role: 'worker', tasks: [mine] });
  let model = scriptedModel([{ toolCalls: [{ id: 'p', name: 'propose_complete_task', args: { task: 'ري', note: 'خلصت الري' } }] }]);
  let { json } = await call('ask', askBody('خلصت الري'), { supabase, model });
  assert.equal(json.answer, 'هخلّص مهمة TEST ري حوض أ. موافق؟');
  assert.equal(json.actions[0].kind, 'complete_task');
  assert.deepEqual(supabase.rpc('voice_offer_actions')[0].p_actions[0].args, { taskId: TASK, note: 'خلصت الري' });

  const theirs = { ...mine, status: 'assigned', task_assignments: [{ assignee_profile_id: OTHER, is_active: true }] };
  supabase = fakeSupabase({ role: 'worker', tasks: [theirs] });
  model = scriptedModel([{ toolCalls: [{ id: 'p', name: 'propose_start_task', args: { taskId: TASK } }] }, { text: 'المهمة دي مش بتاعتك' }]);
  ({ json } = await call('ask', askBody('ابدأ المهمة'), { supabase, model }));
  assert.equal(json.outcome, 'answered');
  assert.match(model.requests[1].messages.at(-1).results[0].result.error, /not assigned to you/);
});

test('owners get the daily summary tool with first names', async () => {
  const supabase = fakeSupabase({ role: 'owner' });
  const model = scriptedModel([{ toolCalls: [{ id: 's', name: 'voice_activity', args: {} }] }, { text: 'أحمد سحب ٣ كوع' }]);
  await call('ask', askBody('إيه اللي اتعمل النهارده؟'), { supabase, model });
  assert.ok(model.requests[0].tools.some((t) => t.name === 'voice_activity'));
  const result = model.requests[1].messages.at(-1).results[0].result;
  assert.equal(result.people[0].name, 'Ahmed');
  assert.equal(supabase.rpc('voice_daily_summary')[0].p_day, '2026-12-28');
});

test('matching: farm plurals, filler words and whole numbers', () => {
  assert.deepEqual(searchTokens('كم عدد الكعاب اللي عندنا'), ['كوع']);
  assert.deepEqual(searchTokens('شيل ٣ نضارات ١٦ مللي'), ['3', 'نظاره', '16']);
  assert.deepEqual(searchTokens('يو بي في سي ١١٠'), ['upvc', '110']);
  const found = matchItems(ITEMS, CATEGORIES, ['كوع 110']);
  assert.deepEqual(found.matches.map((m) => m.item.id), ['i110']);
  // 11 is not 110.
  assert.equal(matchItems(ITEMS, CATEGORIES, ['كوع 11']).matches.length, 2);
  assert.equal(matchItems(ITEMS, CATEGORIES, ['مضخة']).matches.length, 0);
  assert.equal(arabicNumber(12), '١٢');
  assert.equal(arabicNumber(2.5), '٢٫٥');
  assert.equal(
    stockSummary({ direction: 'in', quantity: 10, item: { name: 'سماد', unit: 'kilogram' }, hasPhoto: true }),
    'هضيف ١٠ كيلو سماد للمخزن. موافق؟',
  );
});

test('section summary answers which section has the most offshoots', async () => {
  const SEC_A = '55555555-5555-4555-8555-55555555555a';
  const SEC_D = '55555555-5555-4555-8555-55555555555d';
  const supabase = fakeSupabase({ role: 'owner' });
  const original = supabase.fetcher;
  supabase.fetcher = async (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    const json = (body) => Response.json(body);
    if (url.pathname === '/rest/v1/farm_sections') {
      return json([
        { id: SEC_A, code: 'A', name: 'A', is_active: true, irrigation_zones: [] },
        { id: SEC_D, code: 'D', name: 'D', is_active: true, irrigation_zones: [] },
      ]);
    }
    if (url.pathname === '/rest/v1/trees') {
      return json([
        { id: 't1', section_id: SEC_A, health_status: 'healthy' },
        { id: 't2', section_id: SEC_A, health_status: 'stunted' },
        { id: 't3', section_id: SEC_D, health_status: 'healthy' },
      ]);
    }
    if (url.pathname === '/rest/v1/rpc/get_tree_offshoots') {
      return json([{ tree_id: 't1', offshoot_count: 5 }, { tree_id: 't2', offshoot_count: 3 }]);
    }
    if (url.pathname === '/rest/v1/rpc/list_manager_tree_issues') {
      return json([{ tree_issue_id: 'x', section_id: SEC_A, section_code: 'A', issue_type: 'dwarfism', status: 'open' }]);
    }
    return original(input, init);
  };
  const model = scriptedModel([{ toolCalls: [{ id: 's', name: 'section_summary', args: {} }] }, { text: 'قطاع A' }]);
  await call('ask', askBody('ايه اكتر قطاع في فسائل عندنا'), { supabase, model });
  const result = model.requests[1].messages.at(-1).results[0].result;
  assert.deepEqual(result.sections, [
    { code: 'A', name: 'A', trees: 2, notHealthy: 1, openProblems: 1, offshoots: 8, treesWithOffshootCount: 2 },
    { code: 'D', name: 'D', trees: 1, notHealthy: 0, openProblems: 0, offshoots: 0, treesWithOffshootCount: 0 },
  ]);
  assert.match(result.note, /has not been counted yet/);
});

// --- Watering schedules by voice --------------------------------------------

const schedule = (args) => ({ toolCalls: [{ id: 'p', name: 'propose_watering_schedule', args }] });

test('a watering schedule is said back in full and offered, not made', async () => {
  // NOW is Dec 28 at 10:00 in Cairo, so 8 AM today has passed: it starts tomorrow.
  const supabase = fakeSupabase();
  const model = scriptedModel([schedule({ times: 3, startTime: '08:00', durationMinutes: 30 })]);
  const { json } = await call(
    'ask',
    askBody('أنا عايزك تعمليلي جدول ري لل3 أيام الجايين يبتدي الساعة 8 الصبح لمدة نص ساعة'),
    { supabase, model },
  );
  assert.equal(json.outcome, 'confirm');
  assert.equal(
    json.answer,
    'هعمل جدول ري كل المزرعة: كل يوم الساعة ٨ الصبح لمدة نص ساعة، ٣ مرات، من التلات ٢٩ ديسمبر لحد الخميس ٣١ ديسمبر، والمهام هتروح لكل العمال. موافق؟',
  );
  const [action] = json.actions;
  assert.equal(action.kind, 'watering_schedule');
  assert.equal(action.taskType, 'irrigation');
  assert.equal(action.quantity, null);
  assert.match(action.title, /كل المزرعة/);

  const [offer] = supabase.rpc('voice_offer_actions');
  assert.equal(offer.p_actions[0].tool, 'create_operation_plan');
  assert.deepEqual(offer.p_actions[0].args, {
    farmId: FARM,
    operationType: 'irrigation',
    title: 'ري كل المزرعة - 08:00',
    scheduleType: 'daily',
    startsOn: '2026-12-29',
    endsOn: '2026-12-31',
    scheduledStartTime: '08:00:00',
    plannedDurationMinutes: 30,
    repeatEvery: 1,
    status: 'active',
    description: 'اتعمل بالمساعد الصوتي.',
    targets: [{}],
    defaultAssigneeProfileIds: [],
    taskGrouping: 'per_target',
  });
  assert.deepEqual(supabase.rpc('create_operation_plan'), []);
});

test('a later time starts today; every other day, an end day and named sections', async () => {
  const sections = [
    { id: 's1', code: 'A', name: 'Section A', sort_order: 1, is_active: true, irrigation_zones: [] },
    { id: 's2', code: 'B', name: 'Section B', sort_order: 2, is_active: true, irrigation_zones: [] },
    { id: 's3', code: 'E', name: 'Section E', sort_order: 3, is_active: true, irrigation_zones: [] },
  ];
  let supabase = fakeSupabase({ sections });
  let model = scriptedModel([schedule({ times: 2, startTime: '16:30', durationMinutes: 60, everyDays: 2, sections: ['قطاع بي', 'B', 'سكشن إي'] })]);
  let { json } = await call('ask', askBody('ري قطاع ب يوم آه ويوم لأ'), { supabase, model });
  assert.equal(
    json.answer,
    'هعمل جدول ري قطاع B وقطاع E: يوم آه ويوم لأ الساعة ٤ ونص العصر لمدة ساعة، مرتين، من الاتنين ٢٨ ديسمبر لحد الأربع ٣٠ ديسمبر، والمهام هتروح لكل العمال. موافق؟',
  );
  let args = supabase.rpc('voice_offer_actions')[0].p_actions[0].args;
  assert.deepEqual([args.startsOn, args.endsOn, args.repeatEvery, args.targets], ['2026-12-28', '2026-12-30', 2, [{ sectionId: 's2' }, { sectionId: 's3' }]]);
  assert.equal(args.title, 'ري قطاع B وقطاع E - 16:30');

  // An end day instead of a count; the last day lands on a watering day.
  supabase = fakeSupabase();
  model = scriptedModel([schedule({ startsOn: '2027-01-01', endsOn: '2027-01-06', everyDays: 2, startTime: '7', durationMinutes: 45 })]);
  ({ json } = await call('ask', askBody('من أول يناير لحد ٦ يناير'), { supabase, model }));
  args = supabase.rpc('voice_offer_actions')[0].p_actions[0].args;
  assert.deepEqual([args.startsOn, args.endsOn, args.scheduledStartTime], ['2027-01-01', '2027-01-05', '07:00:00']);
  assert.match(json.answer, /٣ مرات/);

  // One watering is a once schedule.
  supabase = fakeSupabase();
  model = scriptedModel([schedule({ times: 1, startTime: '20:00', durationMinutes: 120 })]);
  ({ json } = await call('ask', askBody('ري النهارده بالليل'), { supabase, model }));
  args = supabase.rpc('voice_offer_actions')[0].p_actions[0].args;
  assert.deepEqual([args.scheduleType, args.startsOn, args.endsOn], ['once', '2026-12-28', '2026-12-28']);
  assert.equal(json.answer, 'هعمل جدول ري كل المزرعة: الساعة ٨ بالليل لمدة ساعتين، مرة واحدة، يوم الاتنين ٢٨ ديسمبر، والمهام هتروح لكل العمال. موافق؟');
});

test('watering schedules: who may, and what must be asked first', async () => {
  for (const [role, args, expected] of [
    ['worker', { times: 3, startTime: '08:00', durationMinutes: 30 }, /Only the owner or the agricultural engineer can make watering schedules/],
    ['observer_owner', { times: 3, startTime: '08:00', durationMinutes: 30 }, /can look at the farm but not change it/],
    ['owner', { times: 3, durationMinutes: 30 }, /Ask what time/],
    ['owner', { times: 3, startTime: '08:00' }, /Ask how long/],
    ['owner', { startTime: '08:00', durationMinutes: 30 }, /how many days/],
    ['owner', { times: 3, startTime: '08:00', durationMinutes: 30, startsOn: '2026-12-01' }, /start day has passed/],
    ['owner', { times: 400, startTime: '08:00', durationMinutes: 30 }, /one year at most/],
    ['owner', { times: 3, startTime: '08:00', durationMinutes: 30, everyDays: 20 }, /every 1 to 12 days/],
    ['owner', { times: 3, startTime: '08:00', durationMinutes: 30, sections: ['قطاع Z'] }, /No section matches/],
  ]) {
    const supabase = fakeSupabase({ role });
    const model = scriptedModel([schedule(args), { text: 'ok' }]);
    await call('ask', askBody('جدول ري'), { supabase, model });
    const toolTurn = model.requests[1].messages.at(-1);
    assert.match(JSON.stringify(toolTurn), expected, `${role} ${JSON.stringify(args)}`);
    assert.deepEqual(supabase.rpc('voice_offer_actions'), []);
  }
});

test('the green button makes the watering schedule with its op_id', async () => {
  const args = {
    farmId: FARM,
    operationType: 'irrigation',
    title: 'ري كل المزرعة - 08:00',
    scheduleType: 'daily',
    startsOn: '2026-12-29',
    endsOn: '2026-12-31',
    scheduledStartTime: '08:00:00',
    plannedDurationMinutes: 30,
    repeatEvery: 1,
    status: 'active',
    description: 'اتعمل بالمساعد الصوتي.',
    targets: [{}],
    defaultAssigneeProfileIds: [],
    taskGrouping: 'per_target',
  };
  const supabase = fakeSupabase({ claim: { status: 'run', tool: 'create_operation_plan', op_id: OP, args } });
  const { json } = await call('confirm', { actionId: ACTION_1 }, { supabase });
  assert.deepEqual(json, { answer: ACTION_LINES.scheduleDone, outcome: 'done' });
  const [plan] = supabase.rpc('create_operation_plan');
  assert.equal(plan.p_farm_id, FARM);
  assert.equal(plan.p_operation_type, 'irrigation');
  assert.equal(plan.p_status, 'active');
  assert.equal(plan.p_schedule_type, 'daily');
  assert.equal(plan.p_starts_on, '2026-12-29');
  assert.equal(plan.p_ends_on, '2026-12-31');
  assert.equal(plan.p_scheduled_start_time, '08:00:00');
  assert.equal(plan.p_planned_duration_minutes, 30);
  assert.equal(plan.p_repeat_every, 1);
  assert.deepEqual(plan.p_targets, [{}]);
  assert.deepEqual(plan.p_default_assignee_profile_ids, []);
  assert.equal(supabase.rpc('voice_settle_action')[0].p_ok, true);
});

test('spoken times and lengths', () => {
  assert.equal(spokenTime(8 * 60), '٨ الصبح');
  assert.equal(spokenTime(6 * 60 + 15), '٦ وربع الصبح');
  assert.equal(spokenTime(13 * 60), '١ الضهر');
  assert.equal(spokenTime(17 * 60 + 30), '٥ ونص العصر');
  assert.equal(spokenTime(21 * 60 + 10), '٩ و١٠ دقيقة بالليل');
  assert.equal(spokenTime(0), '١٢ بالليل');
  assert.deepEqual([15, 30, 45, 60, 90, 120, 180].map(spokenDuration), [
    'ربع ساعة', 'نص ساعة', '٤٥ دقيقة', 'ساعة', 'ساعة ونص', 'ساعتين', '٣ ساعات',
  ]);
});
