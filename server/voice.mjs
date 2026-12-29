// The voice assistant endpoint (VOICE_ASSISTANT.md), served by the Pages
// Function in functions/api/voice/[[route]].js:
//
//   POST /api/voice/ask      {farmId, text, alternatives?, source, history?}
//                            -> {answer, outcome, reason?, usage?, actions?, expiresAt?}
//   POST /api/voice/confirm  {actionId}  the green button -> {answer, outcome}
//   POST /api/voice/cancel   {actionId}  the red button   -> {answer, outcome}
//   POST /api/voice/live/start {farmId}  live trial: a one-session token
//                            -> {outcome: 'live', voiceLogId, session, ...} or a spoken line
//   POST /api/voice/live/tool  {farmId, voiceLogId, name, args, heard?}
//                            -> {result, actions?, expiresAt?} (one tool the live model called)
//   POST /api/voice/live/end   {voiceLogId, transcript, tools, error?} -> {ok}
//
// The phone sends what was heard (or typed) with the person's own Supabase
// app session token. The server checks the token with Supabase Auth, the
// person's farm membership and role, the daily limit and the off-topic pause
// (public.voice_begin_request), then asks the AI model through the
// provider-neutral layer (voice/model.mjs) with read-only farm tools that run
// as the person, so row level security applies. Every request is logged in
// public.voice_log (voice_finish_request). The AI key is a server secret and
// never reaches the phone. Questions are answered at once. A change (stock in
// or out, start or finish a task) is only offered: the answer then has
// outcome 'confirm' and the offered actions with their photos, and the
// change is made only by /confirm, the green button (voice/actions.mjs).
//
// env: SUPABASE_URL, SUPABASE_ANON_KEY; AI_PROVIDER, AI_MODEL and the
// provider's key (GEMINI_API_KEY) as in voice/model.mjs; optional
// VOICE_DAILY_LIMIT (default 40), VOICE_OFF_TOPIC_LIMIT (3),
// VOICE_OFF_TOPIC_PAUSE_MINUTES (10).

import { createClient } from '@supabase/supabase-js';
import { decodeJwt } from 'jose';

import { ToolError } from './mcp_tools.mjs';
import { cancel, confirm, offer, PROPOSE_TOOL_NAMES } from './voice/actions.mjs';
import { LINES, systemInstructions } from './voice/instructions.mjs';
import {
  createModel,
  ModelBlockedError,
  ModelUnavailableError,
} from './voice/model.mjs';
import { createLive, liveInstructions, liveSettings } from './voice/live.mjs';
import { farmDate, OFF_TOPIC_TOOL, toolDefinitions, toolsFor } from './voice/tools.mjs';

export const MAX_TOOL_ROUNDS = 4;
export const MAX_TEXT = 1000;
export const MAX_HISTORY = 6;
const MAX_BODY_BYTES = 16_384;
const MAX_ANSWER = 600;
// Per person, per Worker instance: a guard against a stuck button, not the
// daily limit (that one is in the database).
export const BURST_LIMIT = { windowMs: 60_000, max: 12 };

const buckets = new Map();

export function resetBurstLimits() {
  buckets.clear();
}

function json(body, status = 200, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...headers },
  });
}

// A spoken answer: always 200, so the phone says it.
function say(answer, outcome, extra = {}) {
  return json({ answer, outcome, ...extra });
}

function trimmed(value) {
  return typeof value === 'string' ? value.trim().replace(/\/+$/, '') : '';
}

function intSetting(value, fallback, min, max) {
  const n = Number.parseInt(value, 10);
  return Number.isInteger(n) && n >= min && n <= max ? n : fallback;
}

export function voiceLimits(env) {
  return {
    daily: intSetting(env.VOICE_DAILY_LIMIT, 40, 1, 1000),
    offTopic: intSetting(env.VOICE_OFF_TOPIC_LIMIT, 3, 1, 50),
    pauseMinutes: intSetting(env.VOICE_OFF_TOPIC_PAUSE_MINUTES, 10, 0, 1440),
  };
}

// The person's own app session token, checked with Supabase Auth (as
// server/photos.mjs does). Connected-app tokens (the Claude connector) are
// refused: the assistant is part of the app.
async function authenticate(request, supabaseUrl, anonKey, fetcher) {
  const match = /^Bearer\s+(\S+)$/i.exec(request.headers.get('Authorization') ?? '');
  if (!match) return { status: 401 };
  const token = match[1];
  let claims;
  try {
    claims = decodeJwt(token);
  } catch {
    return { status: 401 };
  }
  if (claims.iss !== `${supabaseUrl}/auth/v1`) return { status: 401 };
  if (typeof claims.client_id === 'string' && claims.client_id !== '') return { status: 403 };
  const response = await fetcher(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey: anonKey, Authorization: `Bearer ${token}` },
  });
  if (response.status >= 500) throw new Error(`auth check failed: ${response.status}`);
  if (!response.ok) return { status: 401 };
  const user = await response.json();
  if (!user?.id || user.id !== claims.sub) return { status: 401 };
  return { token, userId: user.id };
}

function burstLimited(userId, now) {
  const bucket = buckets.get(userId);
  if (!bucket || now - bucket.start >= BURST_LIMIT.windowMs) {
    buckets.set(userId, { start: now, count: 1 });
    if (buckets.size > 10_000) buckets.clear();
    return false;
  }
  bucket.count += 1;
  return bucket.count > BURST_LIMIT.max;
}

const GUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Checks and cleans the phone's request body; null when it's not usable.
export function parseAsk(body) {
  if (!body || typeof body !== 'object') return null;
  const text = typeof body.text === 'string' ? body.text.trim() : '';
  if (!GUID.test(body.farmId ?? '') || !text || text.length > MAX_TEXT) return null;
  const source = body.source === 'typed' ? 'typed' : 'voice';
  const alternatives = (Array.isArray(body.alternatives) ? body.alternatives : [])
    .filter((alt) => typeof alt === 'string')
    .map((alt) => alt.trim().slice(0, MAX_TEXT))
    .filter((alt) => alt && alt !== text)
    .slice(0, 2);
  const history = (Array.isArray(body.history) ? body.history : [])
    .filter(
      (turn) =>
        turn &&
        (turn.role === 'user' || turn.role === 'assistant') &&
        typeof turn.text === 'string' &&
        turn.text.trim(),
    )
    .slice(-MAX_HISTORY)
    .map((turn) => ({ role: turn.role, text: turn.text.trim().slice(0, 500) }));
  return { farmId: body.farmId.toLowerCase(), text, source, alternatives, history };
}

// The model's answer made fit to be spoken: no markdown, no list marks.
export function speakable(text) {
  return String(text ?? '')
    .replace(/[*_#`>|]/g, '')
    .replace(/^\s*[-•]\s+/gm, '')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, MAX_ANSWER);
}

function supabaseAs(supabaseUrl, anonKey, token, fetcher) {
  return createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` }, fetch: fetcher },
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}

async function membership(db, userId, farmId) {
  const { data, error } = await db
    .from('farm_memberships')
    .select('role, farm:farms(id, name, timezone), profile:profiles(full_name)')
    .eq('profile_id', userId)
    .eq('farm_id', farmId)
    .eq('is_active', true)
    .maybeSingle();
  if (error) throw new Error(`membership: ${error.message}`);
  return data?.farm ? data : null;
}

function clipArgs(args) {
  const text = JSON.stringify(args ?? {});
  return text.length > 1000 ? { cut: text.slice(0, 1000) } : args ?? {};
}

// Asks the model, running tools as asked, at most MAX_TOOL_ROUNDS rounds.
// Returns {answer, outcome, toolLog, usage}.
export async function converse({ model, ctx, system, history, userText, tools }) {
  const definitions = toolDefinitions(tools);
  const byName = new Map(tools.map((tool) => [tool.name, tool]));
  const messages = [...history, { role: 'user', text: userText }];
  const toolLog = [];
  const usage = { inputTokens: 0, outputTokens: 0 };

  for (let round = 0; round <= MAX_TOOL_ROUNDS; round += 1) {
    const last = round === MAX_TOOL_ROUNDS;
    const turn = await model.chat({
      system,
      messages,
      // The last round has no tools, so the model has to answer.
      tools: last ? [] : definitions,
      maxOutputTokens: 1024,
    });
    usage.inputTokens += turn.usage?.inputTokens ?? 0;
    usage.outputTokens += turn.usage?.outputTokens ?? 0;

    if (!turn.toolCalls.length || last) {
      const answer = speakable(turn.text);
      return { answer: answer || LINES.notUnderstood, outcome: 'answered', toolLog, usage };
    }
    if (turn.toolCalls.some((call) => call.name === OFF_TOPIC_TOOL)) {
      toolLog.push({ tool: OFF_TOPIC_TOOL, args: {}, ok: true });
      return { answer: LINES.offTopic, outcome: 'off_topic', toolLog, usage };
    }

    messages.push(turn.message);
    const results = [];
    for (const call of turn.toolCalls.slice(0, 5)) {
      const tool = byName.get(call.name);
      let result;
      if (tool && PROPOSE_TOOL_NAMES.has(tool.name)) {
        // A change: checked and offered, never made here.
        try {
          const proposals = await tool.propose(ctx, call.args ?? {});
          toolLog.push({ tool: tool.name, args: clipArgs(call.args), ok: true });
          return { answer: '', outcome: 'confirm', proposals, toolLog, usage };
        } catch (error) {
          const message = error instanceof ToolError ? error.message : 'The change could not be checked';
          if (!(error instanceof ToolError)) console.error('voice propose', tool.name, error);
          result = { error: message };
          toolLog.push({ tool: tool.name, args: clipArgs(call.args), ok: false, error: message.slice(0, 300) });
        }
      } else if (!tool) {
        result = { error: `No tool named ${call.name}` };
        toolLog.push({ tool: String(call.name).slice(0, 64), args: clipArgs(call.args), ok: false, error: 'unknown tool' });
      } else {
        try {
          result = await tool.run(ctx, call.args ?? {});
          toolLog.push({ tool: tool.name, args: clipArgs(call.args), ok: true });
        } catch (error) {
          const message =
            error instanceof ToolError ? error.message : 'The farm data could not be read';
          if (!(error instanceof ToolError)) console.error('voice tool', tool.name, error);
          result = { error: message };
          toolLog.push({ tool: tool.name, args: clipArgs(call.args), ok: false, error: message.slice(0, 300) });
        }
      }
      results.push({ id: call.id, name: call.name, result });
    }
    messages.push({ role: 'tool', results });
  }
  // Not reached: the last round always returns.
  return { answer: LINES.notUnderstood, outcome: 'answered', toolLog, usage };
}

export async function handleVoiceRequest(request, env, deps = {}) {
  const fetcher = deps.fetch ?? fetch;
  const now = deps.now ?? Date.now();
  const supabaseUrl = trimmed(env.SUPABASE_URL);
  if (!supabaseUrl || !env.SUPABASE_ANON_KEY) return json({ error: 'not_configured' }, 500);

  const route = new URL(request.url).pathname.replace(/^\/api\/voice\/?/, '');
  if (!['ask', 'confirm', 'cancel', ...LIVE_ROUTES].includes(route)) return json({ error: 'not_found' }, 404);
  if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405, { Allow: 'POST' });

  let auth;
  try {
    auth = await authenticate(request, supabaseUrl, env.SUPABASE_ANON_KEY, fetcher);
  } catch (error) {
    console.error('voice auth', error);
    return json({ error: 'auth_unavailable' }, 503);
  }
  if (!auth.userId) return json({ error: auth.status === 403 ? 'forbidden' : 'unauthorized' }, auth.status);

  if (burstLimited(auth.userId, now)) {
    return say(LINES.paused, 'limited', { reason: 'burst' });
  }

  const raw = await request.text();
  if (raw.length > MAX_BODY_BYTES) return json({ error: 'too_large' }, 413);
  if (LIVE_ROUTES.includes(route)) {
    return liveRequest(route, raw, { request, auth, supabaseUrl, env, fetcher, now, deps });
  }
  if (route !== 'ask') {
    return decide(route, raw, { auth, supabaseUrl, env, fetcher, now });
  }
  let ask;
  try {
    ask = parseAsk(JSON.parse(raw));
  } catch {
    ask = null;
  }
  if (!ask) return json({ error: 'bad_request' }, 400);

  const db = supabaseAs(supabaseUrl, env.SUPABASE_ANON_KEY, auth.token, fetcher);
  let member;
  try {
    member = await membership(db, auth.userId, ask.farmId);
  } catch (error) {
    console.error('voice membership', error);
    return say(LINES.error, 'error', { reason: 'membership' });
  }
  if (!member) return json({ error: 'forbidden' }, 403);

  const model = (deps.createModel ?? createModel)(env, { fetch: fetcher });
  if (!model) return say(LINES.notSetUp, 'not_set_up');

  const limits = voiceLimits(env);
  const begin = await db.rpc('voice_begin_request', {
    p_farm_id: ask.farmId,
    p_source: ask.source,
    p_heard_text: ask.text,
    p_alternatives: ask.alternatives,
    p_daily_limit: limits.daily,
    p_off_topic_limit: limits.offTopic,
    p_off_topic_pause_minutes: limits.pauseMinutes,
  });
  if (begin.error) {
    console.error('voice begin', begin.error.message);
    return say(LINES.error, 'error', { reason: 'begin' });
  }
  const started = begin.data;
  if (!started?.allowed) {
    return started?.reason === 'daily_limit'
      ? say(LINES.dailyLimit, 'limited', { reason: 'daily_limit', usage: { used: started.used, limit: started.limit } })
      : say(LINES.paused, 'limited', { reason: 'off_topic_pause', until: started?.until });
  }

  const ctx = {
    db,
    token: auth.token,
    userId: auth.userId,
    env,
    fetch: fetcher,
    now: new Date(now),
    origin: new URL(request.url).origin,
    voiceLogId: started.id,
    // What the recognizer heard, for matching item and task names.
    heard: [ask.text, ...ask.alternatives],
    role: member.role,
    farm: { id: member.farm.id, name: member.farm.name, timezone: member.farm.timezone },
  };
  const userText = ask.alternatives.length
    ? `${ask.text}\n(Other guesses of what was said: ${ask.alternatives.join(' | ')})`
    : ask.text;
  const system = systemInstructions({
    farmName: member.farm.name,
    today: farmDate(member.farm.timezone, 0, ctx.now),
    timezone: member.farm.timezone || 'Africa/Cairo',
    personName: (member.profile?.full_name ?? '').trim().split(/\s+/)[0] || null,
    role: member.role,
  });

  let result;
  let errorText = null;
  try {
    result = await converse({
      model,
      ctx,
      system,
      history: ask.history,
      userText,
      tools: toolsFor(member.role),
    });
  } catch (error) {
    errorText = `${error?.name ?? 'Error'}: ${error?.message ?? ''}`.slice(0, 1000);
    if (!(error instanceof ModelUnavailableError) && !(error instanceof ModelBlockedError)) {
      console.error('voice model', error);
    }
    result = {
      answer:
        error instanceof ModelUnavailableError
          ? LINES.unavailable
          : error instanceof ModelBlockedError
            ? LINES.notUnderstood
            : LINES.error,
      outcome: 'error',
      toolLog: [],
      usage: {},
    };
  }

  let offered = null;
  if (result.outcome === 'confirm') {
    try {
      offered = await offer(ctx, result.proposals);
      result.answer = offered.answer;
    } catch (error) {
      console.error('voice offer', error);
      errorText = String(error?.message ?? error).slice(0, 1000);
      result = { ...result, answer: LINES.error, outcome: 'error' };
    }
  }

  const finish = await db.rpc('voice_finish_request', {
    p_id: started.id,
    p_outcome: result.outcome === 'confirm' ? 'answered' : result.outcome,
    p_answer_text: result.answer,
    p_tool_calls: result.toolLog,
    p_error: errorText,
    p_provider: model.provider,
    p_model: model.model,
    p_input_tokens: result.usage.inputTokens ?? null,
    p_output_tokens: result.usage.outputTokens ?? null,
  });
  if (finish.error) console.error('voice finish', finish.error.message);

  return say(result.answer, result.outcome === 'error' ? 'unavailable' : result.outcome, {
    usage: { used: started.used, limit: started.limit },
    ...(offered ? { actions: offered.actions, expiresAt: offered.expiresAt } : {}),
  });
}

// The green and red buttons. The database checks that the action is the
// person's own, still waiting and not expired; the change itself runs as the
// person, so the app's own rules apply again.
async function decide(route, raw, { auth, supabaseUrl, env, fetcher, now }) {
  let actionId;
  try {
    actionId = JSON.parse(raw)?.actionId;
  } catch {
    actionId = null;
  }
  if (typeof actionId !== 'string' || !GUID.test(actionId)) return json({ error: 'bad_request' }, 400);
  const ctx = {
    db: supabaseAs(supabaseUrl, env.SUPABASE_ANON_KEY, auth.token, fetcher),
    token: auth.token,
    userId: auth.userId,
    env,
    fetch: fetcher,
    now: new Date(now),
  };
  try {
    const result = route === 'confirm' ? await confirm(ctx, actionId) : await cancel(ctx, actionId);
    return say(result.answer, result.outcome);
  } catch (error) {
    console.error('voice', route, error);
    return say(LINES.error, 'error');
  }
}

// --- Live trial (VOICE_ASSISTANT.md, "7. Live trial") ------------------------
//
// The phone streams the person's voice to the AI provider and plays its
// voice back (web/live_client.js). The server mints a token for one session
// (live/start, which counts as one request toward the daily limit and opens
// the session's voice_log row), runs each farm tool the model calls as the
// person (live/tool; a change is only offered, as in /ask, and made by the
// green button) and closes the row with the transcript (live/end).

export const LIVE_ROUTES = ['live/start', 'live/tool', 'live/end'];
export const LIVE_HEARD_TEXT = '[جلسة مباشرة]';
const MAX_LIVE_LOG = 2000;
const MAX_LIVE_TOOL_LOG = 40;

function liveTurns(value) {
  return (Array.isArray(value) ? value : [])
    .filter(
      (turn) =>
        turn &&
        (turn.role === 'user' || turn.role === 'assistant') &&
        typeof turn.text === 'string' &&
        turn.text.trim(),
    )
    .map((turn) => `${turn.role === 'user' ? 'U' : 'A'}: ${turn.text.trim().slice(0, 500)}`)
    .join('\n')
    .slice(0, MAX_LIVE_LOG);
}

async function liveRequest(route, raw, { request, auth, supabaseUrl, env, fetcher, now, deps }) {
  let body;
  try {
    body = JSON.parse(raw);
  } catch {
    body = null;
  }
  if (!body || typeof body !== 'object') return json({ error: 'bad_request' }, 400);
  const voiceLogId = typeof body.voiceLogId === 'string' ? body.voiceLogId.toLowerCase() : '';
  if (route !== 'live/start' && !GUID.test(voiceLogId)) return json({ error: 'bad_request' }, 400);
  const db = supabaseAs(supabaseUrl, env.SUPABASE_ANON_KEY, auth.token, fetcher);

  if (route === 'live/end') {
    // The phone's report of the session; the row is the caller's own (the
    // database checks), and the tools listed were run through live/tool.
    const tools = (Array.isArray(body.tools) ? body.tools : [])
      .filter((t) => t && typeof t.tool === 'string')
      .slice(0, MAX_LIVE_TOOL_LOG)
      .map((t) => ({ tool: t.tool.slice(0, 64), ok: t.ok !== false, reportedBy: 'phone' }));
    const settings = liveSettings(env);
    const error = typeof body.error === 'string' && body.error.trim() ? body.error.trim().slice(0, 200) : null;
    const finish = await db.rpc('voice_finish_request', {
      p_id: voiceLogId,
      p_outcome: error ? 'error' : 'answered',
      p_answer_text: liveTurns(body.transcript) || null,
      p_tool_calls: tools,
      p_error: error,
      p_provider: settings.provider,
      p_model: settings.model,
      p_input_tokens: null,
      p_output_tokens: null,
    });
    if (finish.error) console.error('voice live end', finish.error.message);
    return json({ ok: !finish.error });
  }

  const farmId = typeof body.farmId === 'string' ? body.farmId.toLowerCase() : '';
  if (!GUID.test(farmId)) return json({ error: 'bad_request' }, 400);
  let member;
  try {
    member = await membership(db, auth.userId, farmId);
  } catch (error) {
    console.error('voice membership', error);
    return say(LINES.error, 'error', { reason: 'membership' });
  }
  if (!member) return json({ error: 'forbidden' }, 403);
  const farm = { id: member.farm.id, name: member.farm.name, timezone: member.farm.timezone };

  if (route === 'live/start') {
    const live = (deps.createLive ?? createLive)(env, { fetch: fetcher });
    if (!live) return say(LINES.notSetUp, 'not_set_up');
    const limits = voiceLimits(env);
    const begin = await db.rpc('voice_begin_request', {
      p_farm_id: farmId,
      p_source: 'voice',
      p_heard_text: LIVE_HEARD_TEXT,
      p_alternatives: [],
      p_daily_limit: limits.daily,
      p_off_topic_limit: limits.offTopic,
      p_off_topic_pause_minutes: limits.pauseMinutes,
    });
    if (begin.error) {
      console.error('voice live begin', begin.error.message);
      return say(LINES.error, 'error', { reason: 'begin' });
    }
    const started = begin.data;
    if (!started?.allowed) {
      return started?.reason === 'daily_limit'
        ? say(LINES.dailyLimit, 'limited', { reason: 'daily_limit', usage: { used: started.used, limit: started.limit } })
        : say(LINES.paused, 'limited', { reason: 'off_topic_pause', until: started?.until });
    }
    const today = new Date(now);
    const system = liveInstructions({
      farmName: member.farm.name,
      today: farmDate(member.farm.timezone, 0, today),
      timezone: member.farm.timezone || 'Africa/Cairo',
      personName: (member.profile?.full_name ?? '').trim().split(/\s+/)[0] || null,
      role: member.role,
    });
    try {
      const session = await live.startSession({
        system,
        tools: toolDefinitions(toolsFor(member.role)),
        maxSeconds: live.maxSeconds,
        now: today,
      });
      return json({
        answer: '',
        outcome: 'live',
        voiceLogId: started.id,
        provider: live.provider,
        model: live.model,
        maxSeconds: live.maxSeconds,
        session,
        usage: { used: started.used, limit: started.limit },
      });
    } catch (error) {
      if (!(error instanceof ModelUnavailableError)) console.error('voice live start', error);
      const finish = await db.rpc('voice_finish_request', {
        p_id: started.id,
        p_outcome: 'error',
        p_answer_text: null,
        p_tool_calls: [],
        p_error: `${error?.name ?? 'Error'}: ${error?.message ?? ''}`.slice(0, 1000),
        p_provider: live.provider,
        p_model: live.model,
        p_input_tokens: null,
        p_output_tokens: null,
      });
      if (finish.error) console.error('voice live finish', finish.error.message);
      // The reason travels to the phone too, so the app can show what failed
      // (the provider's own words, never the key).
      return say(error instanceof ModelUnavailableError ? LINES.unavailable : LINES.error, 'unavailable', {
        reason: error instanceof ModelUnavailableError ? 'provider_unavailable' : 'provider_refused',
        detail: String(error?.message ?? '').slice(0, 400),
      });
    }
  }

  // live/tool: one tool the live model called, run as the person.
  const name = typeof body.name === 'string' ? body.name.slice(0, 64) : '';
  const args = body.args && typeof body.args === 'object' && !Array.isArray(body.args) ? body.args : {};
  const heard = (Array.isArray(body.heard) ? body.heard : [])
    .filter((text) => typeof text === 'string' && text.trim())
    .slice(-3)
    .map((text) => text.trim().slice(0, MAX_TEXT));
  if (name === OFF_TOPIC_TOOL) return json({ result: { say: LINES.offTopic } });
  const tool = toolsFor(member.role).find((t) => t.name === name);
  if (!tool) return json({ result: { error: `No tool named ${name}` } });
  const ctx = {
    db,
    token: auth.token,
    userId: auth.userId,
    env,
    fetch: fetcher,
    now: new Date(now),
    origin: new URL(request.url).origin,
    voiceLogId,
    heard,
    role: member.role,
    farm,
  };
  if (PROPOSE_TOOL_NAMES.has(tool.name)) {
    let proposals;
    try {
      proposals = await tool.propose(ctx, args);
    } catch (error) {
      if (!(error instanceof ToolError)) console.error('voice live propose', tool.name, error);
      return json({ result: { error: error instanceof ToolError ? error.message : 'The change could not be checked' } });
    }
    try {
      const offered = await offer(ctx, proposals);
      return json({
        result: { status: 'waiting_for_green_button', say: offered.answer },
        answer: offered.answer,
        outcome: 'confirm',
        actions: offered.actions,
        expiresAt: offered.expiresAt,
      });
    } catch (error) {
      console.error('voice live offer', error);
      return json({ result: { error: 'The change could not be offered. Ask them to try again.' } });
    }
  }
  try {
    return json({ result: await tool.run(ctx, args) });
  } catch (error) {
    if (!(error instanceof ToolError)) console.error('voice live tool', tool.name, error);
    return json({ result: { error: error instanceof ToolError ? error.message : 'The farm data could not be read' } });
  }
}
