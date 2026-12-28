// The voice assistant's one model interface (VOICE_ASSISTANT.md). Nothing
// outside server/voice/providers/ knows which AI provider answers.
//
//   const model = createModel(env);
//   const turn = await model.chat({ system, messages, tools, maxOutputTokens });
//   // turn: { text, toolCalls: [{ id, name, args }], usage, message }
//
// messages are neutral turns:
//   { role: 'user', text }
//   { role: 'assistant', text?, toolCalls?: [{ id, name, args }], providerState? }
//   { role: 'tool', results: [{ id, name, result }] }
// Pass turn.message back as the assistant turn: it carries providerState,
// which an adapter may need (Gemini's thought signatures).
//
// tools are vendor-free: { name, description, parameters } where parameters
// is a small JSON Schema (object, string, integer, number, boolean, enum,
// array, description, required). Adapters convert them.
//
// Config (Cloudflare Pages secrets or variables):
//   AI_PROVIDER  'gemini' (default; the only adapter so far)
//   AI_MODEL     the provider's model id (default per provider)
//   GEMINI_API_KEY
// Switching provider later: add providers/<name>.mjs, register it below, set
// AI_PROVIDER, AI_MODEL and that provider's key.

import { createGeminiModel, GEMINI_DEFAULT_MODEL } from './providers/gemini.mjs';

export { ModelBlockedError, ModelRequestError, ModelUnavailableError } from './errors.mjs';

export const PROVIDERS = {
  gemini: {
    defaultModel: GEMINI_DEFAULT_MODEL,
    keyName: 'GEMINI_API_KEY',
    create: createGeminiModel,
  },
};

// The provider, model and whether its key is set, without the key itself.
export function modelSettings(env) {
  const provider = (env.AI_PROVIDER || 'gemini').trim().toLowerCase();
  const entry = PROVIDERS[provider];
  if (!entry) return { provider, model: null, configured: false, known: false };
  const model = (env.AI_MODEL || entry.defaultModel).trim();
  const key = env[entry.keyName];
  return {
    provider,
    model,
    keyName: entry.keyName,
    configured: typeof key === 'string' && key.trim() !== '',
    known: true,
  };
}

// The configured model, or null when the provider is unknown or its key is
// missing (the endpoint then answers that the assistant is not set up).
export function createModel(env, deps = {}) {
  const settings = modelSettings(env);
  if (!settings.known || !settings.configured) return null;
  const entry = PROVIDERS[settings.provider];
  const model = entry.create({
    apiKey: env[entry.keyName].trim(),
    model: settings.model,
    fetch: deps.fetch ?? fetch,
    timeoutMs: deps.timeoutMs,
  });
  return { provider: settings.provider, model: settings.model, chat: model.chat };
}
