// The live voice assistant's provider-neutral layer (VOICE_ASSISTANT.md,
// "7. Live trial"), beside model.mjs. In live mode the phone streams audio to
// the AI provider and hears its voice back; the server mints a one-session
// token, runs the farm tools the model calls (POST /api/voice/live/tool) and
// logs the session. Nothing outside server/voice/providers/ and
// web/live_client.js knows which provider talks.
//
//   const live = createLive(env);
//   const session = await live.startSession({ system, tools, maxSeconds });
//   // session: { url, token, setup, expiresAt } for web/live_client.js
//
// Config (Cloudflare Pages secrets or variables):
//   AI_LIVE_PROVIDER  'gemini' (default; the only adapter so far)
//   AI_LIVE_MODEL     the provider's live model id (default gemini-live-1)
//   AI_LIVE_VOICE     optional voice name of the provider
//   VOICE_LIVE        'off' hides live mode (the phone hears "not set up")
//   VOICE_LIVE_MAX_SECONDS  one session's length, default 300 (5 minutes)
//   GEMINI_API_KEY    the same key as the questions-only assistant
// Adding a provider: add providers/<name>_live.mjs, register it below, and
// add its wire protocol to web/live_client.js (PROTOCOLS).

import { createGeminiLive, GEMINI_LIVE_DEFAULT_MODEL } from './providers/gemini_live.mjs';
import { systemInstructions } from './instructions.mjs';

export const LIVE_PROVIDERS = {
  gemini: {
    defaultModel: GEMINI_LIVE_DEFAULT_MODEL,
    keyName: 'GEMINI_API_KEY',
    create: createGeminiLive,
  },
};

export function liveSettings(env) {
  const provider = (env.AI_LIVE_PROVIDER || 'gemini').trim().toLowerCase();
  const entry = LIVE_PROVIDERS[provider];
  const enabled = String(env.VOICE_LIVE ?? 'on').trim().toLowerCase() !== 'off';
  const seconds = Number.parseInt(env.VOICE_LIVE_MAX_SECONDS, 10);
  const maxSeconds = Number.isInteger(seconds) && seconds >= 30 && seconds <= 900 ? seconds : 300;
  if (!entry) return { provider, model: null, configured: false, known: false, enabled, maxSeconds };
  const key = env[entry.keyName];
  return {
    provider,
    model: (env.AI_LIVE_MODEL || entry.defaultModel).trim(),
    keyName: entry.keyName,
    configured: typeof key === 'string' && key.trim() !== '',
    known: true,
    enabled,
    maxSeconds,
  };
}

// The configured live provider, or null when live mode is off, the provider
// is unknown or its key is missing.
export function createLive(env, deps = {}) {
  const settings = liveSettings(env);
  if (!settings.enabled || !settings.known || !settings.configured) return null;
  const entry = LIVE_PROVIDERS[settings.provider];
  const live = entry.create({
    apiKey: env[entry.keyName].trim(),
    model: settings.model,
    fetch: deps.fetch ?? fetch,
    voiceName: (env.AI_LIVE_VOICE || '').trim() || undefined,
  });
  return {
    provider: settings.provider,
    model: settings.model,
    maxSeconds: settings.maxSeconds,
    startSession: live.startSession,
  };
}

// The questions-and-changes instructions plus what is different when the
// model speaks itself and hears the person directly.
export function liveInstructions(options) {
  return [
    systemInstructions(options),
    '',
    'Live conversation:',
    '- You hear the person and your voice is played on their phone. Speak Egyptian Arabic, warm and short. Wait for them to finish; if you did not catch it, ask them to say it again.',
    '- Some tool results have a "say" line. Say that line as it is (you may add a short question after it), and never contradict it.',
    '- After a propose_ tool, the change is NOT made: the phone shows it with a big green button. Say the "say" line and tell them to press the green button if it is right, or the red one if not. Never say it is done.',
    '- A message that starts with "[التطبيق]" comes from the app, not from the person: it tells you what happened after a button was pressed. Tell the person in one short sentence.',
    '- If not_farm_related answers, say its line and nothing more.',
  ].join('\n');
}
