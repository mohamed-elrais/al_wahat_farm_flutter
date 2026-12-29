// Gemini adapter for the live (real-time spoken) voice assistant
// (VOICE_ASSISTANT.md, "7. Live trial"). The phone talks to Gemini's Live API
// directly over a WebSocket, so the server's only job here is to mint a
// short-lived token for one session. The API key never leaves the server.
//
// REST: POST https://generativelanguage.googleapis.com/v1alpha/auth_tokens
// with the key in the x-goog-api-key header. The body is the REST shape the
// @google/genai SDK sends (tokens.create): uses, expireTime,
// newSessionExpireTime and bidiGenerateContentSetup, which is the session's
// setup message itself (model, generationConfig, systemInstruction, tools,
// transcription). With a setup and no fieldMask every field in it is
// locked, so the phone can't change the instructions or the tools.
// ("liveConnectConstraints" is only the SDK's own name: the REST API refuses
// it with 400 INVALID_ARGUMENT, which is what broke the first trial, Dec 29.)
// Ephemeral tokens are a v1alpha feature in the SDK, so the token and the
// WebSocket both use v1alpha. The phone then opens
// wss://.../v1alpha.GenerativeService.BidiGenerateContentConstrained?access_token=<token>
// and sends the same setup as its first message (web/live_client.js).

import { ModelRequestError, ModelUnavailableError } from '../errors.mjs';
import { toGeminiTools } from './gemini.mjs';

// Stable (GA) Live model, free on the Gemini API free tier (Dec 2026).
// AI_LIVE_MODEL overrides it.
export const GEMINI_LIVE_DEFAULT_MODEL = 'gemini-live-1';
export const GEMINI_TOKEN_URL = 'https://generativelanguage.googleapis.com/v1alpha/auth_tokens';
export const GEMINI_LIVE_WS_URL =
  'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';
export const LIVE_LANGUAGE = 'ar-EG';

const TOKEN_TIMEOUT_MS = 15_000;

// The session's setup, in the Live API's wire format. The token locks the
// same values, so the phone can't change them.
export function geminiLiveSetup({ model, system, tools, voiceName }) {
  const speechConfig = { languageCode: LIVE_LANGUAGE };
  if (voiceName) speechConfig.voiceConfig = { prebuiltVoiceConfig: { voiceName } };
  const setup = {
    model: `models/${model}`,
    generationConfig: { responseModalities: ['AUDIO'], speechConfig },
    systemInstruction: { parts: [{ text: system }] },
    inputAudioTranscription: {},
    outputAudioTranscription: {},
  };
  const geminiTools = toGeminiTools(tools);
  if (geminiTools) setup.tools = geminiTools;
  return setup;
}

export function createGeminiLive({ apiKey, model = GEMINI_LIVE_DEFAULT_MODEL, fetch: fetcher = fetch, voiceName }) {
  return {
    // Returns what the phone needs to open the session: {url, token, setup,
    // expiresAt}.
    async startSession({ system, tools, maxSeconds, now = new Date() }) {
      const setup = geminiLiveSetup({ model, system, tools, voiceName });
      const expiresAt = new Date(now.getTime() + (maxSeconds + 30) * 1000);
      const request = {
        uses: 1,
        expireTime: expiresAt.toISOString(),
        newSessionExpireTime: new Date(now.getTime() + 60_000).toISOString(),
        bidiGenerateContentSetup: setup,
      };

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), TOKEN_TIMEOUT_MS);
      let response;
      try {
        response = await fetcher(GEMINI_TOKEN_URL, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
          body: JSON.stringify(request),
          signal: controller.signal,
        });
      } catch (error) {
        throw new ModelUnavailableError(
          error?.name === 'AbortError' ? 'Gemini did not answer in time' : 'Gemini could not be reached',
        );
      } finally {
        clearTimeout(timer);
      }
      const body = await response.json().catch(() => null);
      if (!response.ok) {
        // Google's own reason (which field it refused) goes into the log and
        // to the phone, so a failure says what is wrong. It never holds the key.
        const reason = typeof body?.error?.message === 'string' ? body.error.message.replace(/\s+/g, ' ').slice(0, 300) : '';
        const message = `Gemini auth_tokens answered ${response.status}${body?.error?.status ? ` ${body.error.status}` : ''}${reason ? `: ${reason}` : ''}`;
        if (response.status === 429 || response.status >= 500) {
          throw new ModelUnavailableError(message, { status: response.status });
        }
        throw new ModelRequestError(message, { status: response.status });
      }
      const token = typeof body?.name === 'string' ? body.name : '';
      if (!token) throw new ModelRequestError('Gemini auth_tokens answered without a token');
      return { url: GEMINI_LIVE_WS_URL, token, setup, expiresAt: expiresAt.toISOString() };
    },
  };
}
