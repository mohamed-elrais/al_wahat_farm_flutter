// Gemini adapter for the live (real-time spoken) voice assistant
// (VOICE_ASSISTANT.md, "7. Live trial"). The phone talks to Gemini's Live API
// directly over a WebSocket, so the server's only job here is to mint a
// short-lived token for one session. The API key never leaves the server.
//
// REST: POST https://generativelanguage.googleapis.com/v1beta/auth_tokens with
// the key in the x-goog-api-key header. The token is locked
// (liveConnectConstraints) to the model and to this session's setup: the
// farm-only instructions, the person's tools, audio answers in Egyptian
// Arabic and transcripts of both sides. uses: 1 lets it open one session,
// newSessionExpireTime gives the phone a minute to open it and expireTime
// ends it. The phone then opens
// wss://.../GenerativeService.BidiGenerateContentConstrained?access_token=<token>
// and sends the same setup as its first message (web/live_client.js).

import { ModelRequestError, ModelUnavailableError } from '../errors.mjs';
import { GEMINI_ENDPOINT, toGeminiTools } from './gemini.mjs';

// Stable (GA) Live model, free on the Gemini API free tier (Dec 2026).
// AI_LIVE_MODEL overrides it.
export const GEMINI_LIVE_DEFAULT_MODEL = 'gemini-live-1';
export const GEMINI_LIVE_WS_URL =
  'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContentConstrained';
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
        liveConnectConstraints: {
          model: setup.model,
          config: {
            responseModalities: setup.generationConfig.responseModalities,
            speechConfig: setup.generationConfig.speechConfig,
            systemInstruction: setup.systemInstruction,
            tools: setup.tools,
            inputAudioTranscription: {},
            outputAudioTranscription: {},
          },
        },
      };

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), TOKEN_TIMEOUT_MS);
      let response;
      try {
        response = await fetcher(`${GEMINI_ENDPOINT}/auth_tokens`, {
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
        const message = `Gemini auth_tokens answered ${response.status}${body?.error?.status ? ` ${body.error.status}` : ''}`;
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
