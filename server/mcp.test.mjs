// node --test server/mcp.test.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

import {
  handleMcpRequest,
  handleProtectedResourceMetadata,
  RATE_LIMIT,
  resetRateLimits,
} from './mcp.mjs';
import { READ_TOOLS, WRITE_TOOLS } from './mcp_tools.mjs';

const SUPABASE = 'https://ref.supabase.co';
const ME = '11111111-1111-4111-8111-111111111111';
const FARM = '22222222-2222-4222-8222-222222222222';
const TASK = '33333333-3333-4333-8333-333333333333';
const OP = '44444444-4444-4444-8444-444444444444';
const NOW = Date.UTC(2026, 11, 22, 10, 0);

const jwt = (claims) =>
  [
    Buffer.from('{"alg":"ES256","typ":"JWT"}').toString('base64url'),
    Buffer.from(JSON.stringify(claims)).toString('base64url'),
    'signature',
  ].join('.');

const OAUTH = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, client_id: 'claude-client', exp: 2e9 });
const APP_SESSION = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, exp: 2e9 });
const OTHER_ISSUER = jwt({ iss: 'https://evil.example/auth/v1', sub: ME, client_id: 'x' });

class FakeBucket {
  constructor() {
    this.objects = new Map();
  }
  async put(key, body, options) {
    this.objects.set(key, { bytes: new Uint8Array(body), type: options.httpMetadata.contentType });
  }
  async head(key) {
    return this.objects.has(key) ? { size: 1 } : null;
  }
}

// Supabase stand-in. Only OAUTH and APP_SESSION are valid logins.
function fakeSupabase({ rpc = {}, tables = {} } = {}) {
  const calls = [];
  const fetcher = async (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url);
    const headers = new Headers(init.headers);
    const auth = headers.get('Authorization');
    const method = (init.method ?? 'GET').toUpperCase();
    const body = init.body ? JSON.parse(init.body) : undefined;
    calls.push({ path: url.pathname, search: url.search, method, auth, body });
    if (url.pathname === '/auth/v1/user') {
      if (auth === `Bearer ${OAUTH}` || auth === `Bearer ${APP_SESSION}`) {
        return Response.json({ id: ME });
      }
      return Response.json({ msg: 'invalid' }, { status: 401 });
    }
    if (auth !== `Bearer ${OAUTH}`) return Response.json({ message: 'JWT' }, { status: 401 });
    if (url.pathname === '/rest/v1/rpc/photo_path_access') {
      return Response.json(
        body.p_paths.map((path) => ({
          path,
          can_view: true,
          can_write: path.startsWith(`${ME}/`),
        })),
      );
    }
    const rpcMatch = /^\/rest\/v1\/rpc\/(\w+)$/.exec(url.pathname);
    if (rpcMatch) {
      const answer = rpc[rpcMatch[1]];
      if (answer instanceof Error) {
        return Response.json({ message: answer.message, code: 'P0001' }, { status: 400 });
      }
      return Response.json(answer ?? null);
    }
    const tableMatch = /^\/rest\/v1\/(\w+)$/.exec(url.pathname);
    if (tableMatch) {
      if (method === 'POST' && tableMatch[1] === 'mcp_audit_log') {
        return new Response(null, { status: 201 });
      }
      const rows = tables[tableMatch[1]] ?? [];
      if (headers.get('Accept') === 'application/vnd.pgrst.object+json') {
        return rows.length
          ? Response.json(rows[0])
          : Response.json({ message: 'none', code: 'PGRST116' }, { status: 406 });
      }
      return Response.json(rows);
    }
    return Response.json({ message: 'not found' }, { status: 404 });
  };
  return { calls, fetcher, rpcCalls: (name) => calls.filter((c) => c.path === `/rest/v1/rpc/${name}`) };
}

const env = () => ({
  SUPABASE_URL: SUPABASE,
  SUPABASE_ANON_KEY: 'anon',
  MCP_PUBLIC_URL: 'https://al-wahat-farm.pages.dev/mcp',
  PHOTOS: new FakeBucket(),
  PHOTO_URL_SECRET: 'secret',
});

let nextId = 1;
async function mcp(body, { token = OAUTH, supabase = fakeSupabase(), environment = env(), method = 'POST', now = NOW } = {}) {
  const response = await handleMcpRequest(
    new Request('https://al-wahat-farm.pages.dev/mcp', {
      method,
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json, text/event-stream',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: method === 'POST' ? JSON.stringify(body) : undefined,
    }),
    environment,
    { fetch: supabase.fetcher, now },
  );
  return { response, supabase, environment };
}

const call = (name, args, options) =>
  mcp({ jsonrpc: '2.0', id: nextId++, method: 'tools/call', params: { name, arguments: args } }, options);

async function result(response) {
  const body = await response.json();
  assert.ok(body.result, `expected a result, got ${JSON.stringify(body)}`);
  return body.result;
}

test.beforeEach(() => resetRateLimits());

// --- Sign-in ---------------------------------------------------------------

test('without a token: 401 pointing at the protected resource metadata', async () => {
  const { response, supabase } = await mcp({}, { token: null });
  assert.equal(response.status, 401);
  assert.equal(
    response.headers.get('WWW-Authenticate'),
    'Bearer resource_metadata="https://al-wahat-farm.pages.dev/.well-known/oauth-protected-resource/mcp"',
  );
  assert.equal(supabase.calls.length, 0);
});

test("an app session token (no client_id) is refused without asking Supabase", async () => {
  const { response, supabase } = await mcp({}, { token: APP_SESSION });
  assert.equal(response.status, 401);
  assert.equal(supabase.calls.length, 0);
});

test('a token from another issuer is refused', async () => {
  const { response } = await mcp({}, { token: OTHER_ISSUER });
  assert.equal(response.status, 401);
});

test('a token Supabase rejects is refused', async () => {
  const expired = jwt({ iss: `${SUPABASE}/auth/v1`, sub: ME, client_id: 'claude-client', exp: 1 });
  const { response } = await mcp({}, { token: expired });
  assert.equal(response.status, 401);
});

test('a token for another user than Supabase reports is refused', async () => {
  const someoneElse = jwt({
    iss: `${SUPABASE}/auth/v1`,
    sub: '99999999-9999-4999-8999-999999999999',
    client_id: 'claude-client',
  });
  const supabase = fakeSupabase();
  const original = supabase.fetcher;
  supabase.fetcher = (input, init) =>
    new URL(input).pathname === '/auth/v1/user' ? Response.json({ id: ME }) : original(input, init);
  const { response } = await mcp({}, { token: someoneElse, supabase });
  assert.equal(response.status, 401);
});

test('only POST is served', async () => {
  const { response } = await mcp(null, { method: 'GET' });
  assert.equal(response.status, 405);
});

test('missing configuration is reported, not crashed on', async () => {
  const environment = env();
  delete environment.MCP_PUBLIC_URL;
  const { response } = await mcp({}, { environment });
  assert.equal(response.status, 500);
});

test('protected resource metadata names the MCP URL and the Supabase issuer', async () => {
  const response = handleProtectedResourceMetadata(
    new Request('https://al-wahat-farm.pages.dev/.well-known/oauth-protected-resource/mcp'),
    env(),
  );
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    resource: 'https://al-wahat-farm.pages.dev/mcp',
    authorization_servers: [`${SUPABASE}/auth/v1`],
    bearer_methods_supported: ['header'],
    resource_name: 'Al Wahat Farm',
  });
});

test('too many calls in a minute get 429', async () => {
  const supabase = fakeSupabase();
  for (let i = 0; i < RATE_LIMIT.max; i++) {
    const { response } = await mcp(
      { jsonrpc: '2.0', id: i, method: 'ping' },
      { supabase },
    );
    assert.equal(response.status, 200);
  }
  const { response } = await mcp({ jsonrpc: '2.0', id: 'x', method: 'ping' }, { supabase });
  assert.equal(response.status, 429);
  const later = await mcp(
    { jsonrpc: '2.0', id: 'y', method: 'ping' },
    { supabase, now: NOW + RATE_LIMIT.windowMs },
  );
  assert.equal(later.response.status, 200);
});

// --- Tool list -------------------------------------------------------------

test('initialize names the server and gives instructions', async () => {
  const { response } = await mcp({
    jsonrpc: '2.0',
    id: 1,
    method: 'initialize',
    params: {
      protocolVersion: '2025-06-18',
      capabilities: {},
      clientInfo: { name: 'test', version: '1' },
    },
  });
  const init = await result(response);
  assert.equal(init.serverInfo.name, 'al-wahat-farm');
  assert.match(init.instructions, /Nothing can be deleted/);
});

test('18 read tools and 37 write tools, and none of them deletes', async () => {
  const { response } = await mcp({ jsonrpc: '2.0', id: 1, method: 'tools/list' });
  const { tools } = await result(response);
  assert.equal(READ_TOOLS.length, 18);
  assert.equal(WRITE_TOOLS.length, 37);
  assert.equal(tools.length, 55);
  assert.deepEqual(new Set(tools.map((t) => t.name)).size, 55);
  for (const tool of tools) {
    assert.doesNotMatch(tool.name, /delete|remove|purge/, tool.name);
    const isRead = READ_TOOLS.some((r) => r.name === tool.name);
    assert.equal(tool.annotations.readOnlyHint, isRead, tool.name);
    if (!isRead) {
      assert.ok(tool.inputSchema.required?.includes('opId'), `${tool.name} needs opId`);
    }
  }
  const risky = tools.filter((t) => t.annotations.destructiveHint).map((t) => t.name).sort();
  assert.deepEqual(risky, [
    'cancel_tasks',
    'complete_task',
    'create_farm',
    'dismiss_tree_issue',
    'generate_tasks_now',
    'reverse_task_inventory',
    'stop_weed_follow_ups',
    'update_operation_plan',
  ]);
});

test('no tool can call a deleting RPC or replace plan targets', () => {
  const source = readFileSync(new URL('./mcp_tools.mjs', import.meta.url), 'utf8');
  assert.doesNotMatch(source, /delete_push_subscription|\.delete\(/);
  assert.match(source, /p_replace_targets: false/);
  assert.doesNotMatch(source, /p_replace_targets: (?!false)/);
});

// --- Tool calls ------------------------------------------------------------

test('cancel_tasks sends the tasks, the reason and the op id', async () => {
  const supabase = fakeSupabase({ rpc: { cancel_tasks: 2 } });
  const { response } = await call(
    'cancel_tasks',
    { taskIds: [TASK, FARM], reason: 'TEST duplicate', opId: OP },
    { supabase },
  );
  const res = await result(response);
  assert.equal(res.isError, undefined);
  assert.deepEqual(JSON.parse(res.content[0].text), {
    summary: '2 task(s) cancelled.',
    taskIds: [TASK, FARM],
    cancelled: 2,
  });
  const [rpc] = supabase.rpcCalls('cancel_tasks');
  assert.equal(rpc.auth, `Bearer ${OAUTH}`);
  assert.deepEqual(rpc.body, { p_task_ids: [TASK, FARM], p_reason: 'TEST duplicate', p_op_id: OP });
});

test('get_tree_offshoot_history reads one tree\'s counts, newest first', async () => {
  const rows = [
    { id: 'b', offshoot_count: 6, counted_at: '2026-12-27T09:00:00Z', inspection_section_code: 'B' },
    { id: 'a', offshoot_count: 4, counted_at: '2026-12-03T09:00:00Z', inspection_section_code: null },
  ];
  const supabase = fakeSupabase({ rpc: { get_tree_offshoot_history: rows } });
  const { response } = await call('get_tree_offshoot_history', { treeId: FARM, limit: 1 }, { supabase });
  const res = await result(response);
  assert.equal(res.isError, undefined);
  assert.deepEqual(JSON.parse(res.content[0].text), { total: 2, rows: [rows[0]] });
  const [rpc] = supabase.rpcCalls('get_tree_offshoot_history');
  assert.equal(rpc.auth, `Bearer ${OAUTH}`);
  assert.deepEqual(rpc.body, { p_tree_id: FARM });
});

test('create_farm_task calls the RPC as the user and logs the call', async () => {
  const supabase = fakeSupabase({ rpc: { create_farm_task: TASK } });
  const { response } = await call(
    'create_farm_task',
    {
      farmId: FARM,
      taskType: 'irrigation',
      title: 'TEST irrigation section 4',
      scheduledFor: '2026-12-23',
      targets: [{ sectionId: FARM }, {}],
      opId: OP,
    },
    { supabase },
  );
  const res = await result(response);
  assert.equal(res.isError, undefined);
  assert.deepEqual(JSON.parse(res.content[0].text), {
    summary: 'Created irrigation task "TEST irrigation section 4".',
    taskId: TASK,
  });

  const [rpc] = supabase.rpcCalls('create_farm_task');
  assert.equal(rpc.auth, `Bearer ${OAUTH}`);
  assert.equal(rpc.body.p_farm_id, FARM);
  assert.equal(rpc.body.p_op_id, OP);
  assert.equal(rpc.body.p_priority, 'medium');
  assert.deepEqual(rpc.body.p_targets, [{ section_id: FARM }, {}]);
  assert.deepEqual(rpc.body.p_assignee_profile_ids, []);

  const auditRow = supabase.calls.find((c) => c.path === '/rest/v1/mcp_audit_log');
  assert.deepEqual(auditRow.body, {
    client_id: 'claude-client',
    farm_id: FARM,
    tool: 'create_farm_task',
    op_id: OP,
    result_id: TASK,
    error: null,
  });
  assert.equal(auditRow.auth, `Bearer ${OAUTH}`);
});

test("the app's error message comes back as a tool error and is logged", async () => {
  const supabase = fakeSupabase({
    rpc: { create_farm_task: new Error('Only the owner or agricultural engineer can create tasks') },
  });
  const { response } = await call(
    'create_farm_task',
    { farmId: FARM, taskType: 'general', title: 'TEST', opId: OP },
    { supabase },
  );
  const res = await result(response);
  assert.equal(res.isError, true);
  assert.equal(res.content[0].text, 'Only the owner or agricultural engineer can create tasks');
  const auditRow = supabase.calls.find((c) => c.path === '/rest/v1/mcp_audit_log');
  assert.equal(auditRow.body.error, 'Only the owner or agricultural engineer can create tasks');
});

test('bad input is refused before anything reaches the database', async () => {
  const supabase = fakeSupabase();
  const { response } = await call(
    'report_tree_issue',
    { treeId: FARM, issueType: 'tree_damage', severity: 'high', opId: OP },
    { supabase },
  );
  const body = await response.json();
  const failed = body.error ?? body.result?.isError;
  assert.ok(failed, JSON.stringify(body));
  assert.equal(supabase.rpcCalls('report_tree_issue').length, 0);
});

test('writes without an opId are refused', async () => {
  const supabase = fakeSupabase();
  const { response } = await call('start_task', { taskId: TASK }, { supabase });
  const body = await response.json();
  assert.ok(body.error ?? body.result?.isError);
  assert.equal(supabase.rpcCalls('start_assigned_task').length, 0);
});

test('update_operation_plan never replaces targets', async () => {
  const supabase = fakeSupabase();
  await call(
    'update_operation_plan',
    { operationPlanId: TASK, status: 'paused', opId: OP },
    { supabase },
  );
  const [rpc] = supabase.rpcCalls('update_operation_plan');
  assert.equal(rpc.body.p_replace_targets, false);
  assert.equal(rpc.body.p_targets, null);
  assert.equal(rpc.body.p_status, 'paused');
  assert.equal(rpc.body.p_title, null);
});

test('record_inventory only allows additions and adjustments', async () => {
  const supabase = fakeSupabase();
  const { response } = await call(
    'record_inventory',
    { itemId: TASK, transactionType: 'consumption', quantity: -2, opId: OP },
    { supabase },
  );
  const body = await response.json();
  assert.ok(body.error ?? body.result?.isError);
  assert.equal(supabase.rpcCalls('record_inventory_transaction').length, 0);
});

test('list_farms returns my role and the people I can assign', async () => {
  const supabase = fakeSupabase({
    tables: {
      farm_memberships: [
        {
          role: 'owner',
          farm: { id: FARM, name: 'Al Wahat', code: 'AW' },
          farm_id: FARM,
          profile_id: ME,
          profile: { full_name: 'Owner' },
        },
      ],
    },
  });
  const res = await result((await call('list_farms', {}, { supabase })).response);
  const [farm] = JSON.parse(res.content[0].text);
  assert.equal(farm.id, FARM);
  assert.equal(farm.myRole, 'owner');
  assert.deepEqual(farm.members, [{ profileId: ME, name: 'Owner', role: 'owner' }]);
  const reads = supabase.calls.filter((c) => c.path === '/rest/v1/farm_memberships');
  assert.match(reads[0].search, new RegExp(`profile_id=eq.${ME}`));
});

test('create_section_inspection sends the route the app would build', async () => {
  const fixture = JSON.parse(
    readFileSync(new URL('../test/fixtures/live_trees_2026_10_26.json', import.meta.url), 'utf8'),
  );
  const SECTION = '55555555-5555-4555-8555-555555555555';
  const trees = fixture
    .filter((t) => t.section === 'G')
    .map((t) => ({
      id: t.code,
      section_id: SECTION,
      tree_code: t.code,
      row_number: t.row,
      tree_number: t.number,
      latitude: t.lat,
      longitude: t.lng,
      is_active: true,
    }));
  const supabase = fakeSupabase({
    rpc: { create_section_inspection: [{ inspection_session_id: OP, task_id: TASK }] },
    tables: { farm_sections: [{ id: SECTION, code: 'G' }], trees },
  });
  const res = await result(
    (
      await call(
        'create_section_inspection',
        { sectionId: SECTION, inspectorProfileId: ME, title: 'TEST inspection G', opId: OP },
        { supabase },
      )
    ).response,
  );
  assert.equal(res.isError, undefined, res.content[0].text);
  const [rpc] = supabase.rpcCalls('create_section_inspection');
  assert.equal(rpc.body.p_route.length, 72);
  assert.equal(rpc.body.p_route_version, 3);
  assert.equal(rpc.body.p_route.at(-1).tree_id, 'TREE-G-385');
  assert.deepEqual(JSON.parse(res.content[0].text).taskId, TASK);
});

test('add_task_photo stores the image in your folder, then registers it', async () => {
  const supabase = fakeSupabase({
    rpc: { add_task_photo: OP },
    tables: { tasks: [{ id: TASK, farm_id: FARM }] },
  });
  const environment = env();
  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]).toString('base64');
  const res = await result(
    (
      await call(
        'add_task_photo',
        { taskId: TASK, photo: { base64: jpeg, contentType: 'image/jpeg' }, caption: 'TEST', opId: OP },
        { supabase, environment },
      )
    ).response,
  );
  assert.equal(res.isError, undefined, res.content[0].text);
  const path = `${ME}/${FARM}/${TASK}/mcp-${OP}.jpg`;
  assert.ok(environment.PHOTOS.objects.has(path));
  const [rpc] = supabase.rpcCalls('add_task_photo');
  assert.deepEqual(rpc.body, {
    p_task_id: TASK,
    p_storage_path: path,
    p_photo_type: 'evidence',
    p_caption: 'TEST',
  });
});

test('a photo that is not an image is refused and nothing is registered', async () => {
  const supabase = fakeSupabase({ tables: { tasks: [{ id: TASK, farm_id: FARM }] } });
  const res = await result(
    (
      await call(
        'add_task_photo',
        {
          taskId: TASK,
          photo: { base64: Buffer.from('not an image').toString('base64'), contentType: 'image/png' },
          opId: OP,
        },
        { supabase },
      )
    ).response,
  );
  assert.equal(res.isError, true);
  assert.equal(supabase.rpcCalls('add_task_photo').length, 0);
});

// --- Inventory photos ------------------------------------------------------

const ITEM = '66666666-6666-4666-8666-666666666666';
const JPEG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]).toString('base64');

test('set_inventory_item_photo stores the image in your inventory folder, then sets it', async () => {
  const supabase = fakeSupabase({
    tables: { inventory_items: [{ id: ITEM, farm_id: FARM, name: 'TEST elbow 16 mm' }] },
  });
  const environment = env();
  const res = await result(
    (
      await call(
        'set_inventory_item_photo',
        { itemId: ITEM, photo: { base64: JPEG, contentType: 'image/jpeg' }, opId: OP },
        { supabase, environment },
      )
    ).response,
  );
  assert.equal(res.isError, undefined, res.content[0].text);
  // The only folder the database accepts for item photos.
  const path = `${ME}/${FARM}/inventory/mcp-${OP}.jpg`;
  assert.ok(environment.PHOTOS.objects.has(path));
  assert.equal(environment.PHOTOS.objects.get(path).type, 'image/jpeg');
  const [rpc] = supabase.rpcCalls('update_inventory_item');
  assert.deepEqual(rpc.body, {
    p_item_id: ITEM,
    p_name: null,
    p_category_id: null,
    p_description: null,
    p_clear_description: false,
    p_minimum_stock: null,
    p_clear_minimum_stock: false,
    p_attributes: null,
    p_image_path: path,
    p_clear_image: false,
    p_is_active: null,
  });
  assert.deepEqual(JSON.parse(res.content[0].text).imagePath, path);
});

test('set_inventory_item_photo: an unknown item stores nothing', async () => {
  const supabase = fakeSupabase();
  const environment = env();
  const res = await result(
    (
      await call(
        'set_inventory_item_photo',
        { itemId: ITEM, photo: { base64: JPEG, contentType: 'image/jpeg' }, opId: OP },
        { supabase, environment },
      )
    ).response,
  );
  assert.equal(res.isError, true);
  assert.match(res.content[0].text, /Inventory item not found/);
  assert.equal(environment.PHOTOS.objects.size, 0);
  assert.equal(supabase.rpcCalls('update_inventory_item').length, 0);
});

test('set_inventory_item_photo refuses a file that is not an image', async () => {
  const supabase = fakeSupabase({
    tables: { inventory_items: [{ id: ITEM, farm_id: FARM, name: 'TEST elbow' }] },
  });
  const res = await result(
    (
      await call(
        'set_inventory_item_photo',
        {
          itemId: ITEM,
          photo: { base64: Buffer.from('not an image').toString('base64'), contentType: 'image/png' },
          opId: OP,
        },
        { supabase },
      )
    ).response,
  );
  assert.equal(res.isError, true);
  assert.equal(supabase.rpcCalls('update_inventory_item').length, 0);
});

test("set_inventory_item_photo passes the database's refusal on as it is", async () => {
  const supabase = fakeSupabase({
    rpc: {
      update_inventory_item: new Error(
        'Only the owner or agricultural engineer can manage inventory',
      ),
    },
    tables: { inventory_items: [{ id: ITEM, farm_id: FARM, name: 'TEST elbow' }] },
  });
  const res = await result(
    (
      await call(
        'set_inventory_item_photo',
        { itemId: ITEM, photo: { base64: JPEG, contentType: 'image/jpeg' }, opId: OP },
        { supabase },
      )
    ).response,
  );
  assert.equal(res.isError, true);
  assert.match(res.content[0].text, /Only the owner or agricultural engineer/);
});

test('create_inventory_item with a photo saves the item with its picture', async () => {
  const CATEGORY = '77777777-7777-4777-8777-777777777777';
  const supabase = fakeSupabase({ rpc: { create_inventory_item: ITEM } });
  const environment = env();
  const png = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a]).toString('base64');
  const res = await result(
    (
      await call(
        'create_inventory_item',
        {
          farmId: FARM,
          categoryId: CATEGORY,
          name: 'TEST tee 16 mm',
          unit: 'piece',
          initialQuantity: 12,
          photo: { base64: png, contentType: 'image/png' },
          opId: OP,
        },
        { supabase, environment },
      )
    ).response,
  );
  assert.equal(res.isError, undefined, res.content[0].text);
  const path = `${ME}/${FARM}/inventory/mcp-${OP}.png`;
  assert.ok(environment.PHOTOS.objects.has(path));
  const [rpc] = supabase.rpcCalls('create_inventory_item');
  assert.equal(rpc.body.p_image_path, path);
  assert.equal(rpc.body.p_initial_quantity, 12);
  assert.equal(rpc.body.p_op_id, OP);
});

test('create_inventory_item without a photo stores nothing', async () => {
  const supabase = fakeSupabase({ rpc: { create_inventory_item: ITEM } });
  const environment = env();
  const res = await result(
    (
      await call(
        'create_inventory_item',
        {
          farmId: FARM,
          categoryId: '77777777-7777-4777-8777-777777777777',
          name: 'TEST valve',
          unit: 'piece',
          opId: OP,
        },
        { supabase, environment },
      )
    ).response,
  );
  assert.equal(res.isError, undefined, res.content[0].text);
  assert.equal(environment.PHOTOS.objects.size, 0);
  assert.equal(supabase.rpcCalls('create_inventory_item')[0].body.p_image_path, null);
});
