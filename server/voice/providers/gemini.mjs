// Gemini adapter for the voice assistant's model interface (../model.mjs).
// Translates neutral turns and tool definitions to the Gemini API's
// generateContent format and back. Nothing else knows about Gemini.
//
// REST: POST https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent
// with the key in the x-goog-api-key header (never in the URL, so it can't
// reach a log). Function calling: tools[].functionDeclarations, the model
// answers with functionCall parts, and results go back as functionResponse
// parts. Gemini 3 models attach thought signatures to their parts and need
// them back unchanged in the next request, so each model turn's content is
// kept whole in providerState and sent back as it came.

import { ModelBlockedError, ModelRequestError, ModelUnavailableError } from '../errors.mjs';

// The plan's choice (free tier, lightest). AI_MODEL overrides it, for
// example gemini-3.5-flash if answers are weak.
export const GEMINI_DEFAULT_MODEL = 'gemini-3.1-flash-lite';
export const GEMINI_ENDPOINT = 'https://generativelanguage.googleapis.com/v1beta';

// One model call; a question can take a few calls (tool rounds). A 25 s limit
// ran out once on Dec 28 (voice_log), so allow 30 s.
const DEFAULT_TIMEOUT_MS = 30_000;
// Local ids for calls the API sent without one; never sent back to Gemini.
const LOCAL_ID = 'local:';
const BLOCKED_FINISH = new Set([
  'SAFETY',
  'RECITATION',
  'BLOCKLIST',
  'PROHIBITED_CONTENT',
  'SPII',
  'IMAGE_SAFETY',
]);

// JSON Schema (the small subset tools use) to Gemini's Schema object.
export function toGeminiSchema(schema) {
  if (!schema || typeof schema !== 'object') return undefined;
  const out = {};
  if (typeof schema.type === 'string') out.type = schema.type.toUpperCase();
  if (typeof schema.description === 'string') out.description = schema.description;
  if (Array.isArray(schema.enum)) out.enum = schema.enum.map(String);
  if (schema.type === 'string' && typeof schema.format === 'string' && schema.format === 'date-time') {
    out.format = 'date-time';
  }
  if (schema.properties && typeof schema.properties === 'object') {
    out.properties = {};
    for (const [key, value] of Object.entries(schema.properties)) {
      out.properties[key] = toGeminiSchema(value);
    }
  }
  if (Array.isArray(schema.required) && schema.required.length) out.required = [...schema.required];
  if (schema.items) out.items = toGeminiSchema(schema.items);
  return out;
}

export function toGeminiTools(tools) {
  if (!tools?.length) return undefined;
  return [
    {
      functionDeclarations: tools.map((tool) => {
        const declaration = { name: tool.name, description: tool.description };
        const parameters = toGeminiSchema(tool.parameters);
        // A tool without arguments sends no parameters at all.
        if (parameters && Object.keys(parameters.properties ?? {}).length) {
          declaration.parameters = parameters;
        }
        return declaration;
      }),
    },
  ];
}

// Neutral turns to Gemini contents.
export function toGeminiContents(messages) {
  const contents = [];
  for (const message of messages) {
    if (message.role === 'user') {
      contents.push({ role: 'user', parts: [{ text: String(message.text ?? '') }] });
    } else if (message.role === 'assistant') {
      const kept = message.providerState?.gemini?.content;
      if (kept) {
        contents.push(kept);
        continue;
      }
      const parts = [];
      if (message.text) parts.push({ text: message.text });
      for (const call of message.toolCalls ?? []) {
        const functionCall = { name: call.name, args: call.args ?? {} };
        if (call.id && !call.id.startsWith(LOCAL_ID)) functionCall.id = call.id;
        parts.push({ functionCall });
      }
      if (parts.length) contents.push({ role: 'model', parts });
    } else if (message.role === 'tool') {
      contents.push({
        role: 'user',
        parts: message.results.map((result) => {
          const functionResponse = {
            name: result.name,
            response:
              result.result && typeof result.result === 'object' && !Array.isArray(result.result)
                ? result.result
                : { result: result.result ?? null },
          };
          if (result.id && !result.id.startsWith(LOCAL_ID)) functionResponse.id = result.id;
          return { functionResponse };
        }),
      });
    }
  }
  return contents;
}

// A Gemini response to a neutral turn.
export function fromGeminiResponse(body) {
  const blockReason = body?.promptFeedback?.blockReason;
  if (blockReason) throw new ModelBlockedError(`Gemini blocked the prompt (${blockReason})`);
  const candidate = body?.candidates?.[0];
  if (!candidate) throw new ModelRequestError('Gemini returned no answer');
  if (BLOCKED_FINISH.has(candidate.finishReason)) {
    throw new ModelBlockedError(`Gemini stopped the answer (${candidate.finishReason})`);
  }
  const content = candidate.content ?? { role: 'model', parts: [] };
  const parts = Array.isArray(content.parts) ? content.parts : [];
  const text = parts
    .filter((part) => typeof part.text === 'string' && part.thought !== true)
    .map((part) => part.text)
    .join('')
    .trim();
  const toolCalls = parts
    .filter((part) => part.functionCall?.name)
    .map((part, index) => ({
      id: part.functionCall.id || `${LOCAL_ID}${index}`,
      name: part.functionCall.name,
      args: part.functionCall.args && typeof part.functionCall.args === 'object' ? part.functionCall.args : {},
    }));
  const usage = body.usageMetadata ?? {};
  return {
    text,
    toolCalls,
    finishReason: candidate.finishReason ?? null,
    usage: {
      inputTokens: usage.promptTokenCount ?? 0,
      outputTokens: (usage.candidatesTokenCount ?? 0) + (usage.thoughtsTokenCount ?? 0),
    },
    message: {
      role: 'assistant',
      text,
      toolCalls,
      providerState: { gemini: { content: { role: 'model', parts } } },
    },
  };
}

function retryAfter(response, body) {
  const header = Number(response.headers.get('Retry-After'));
  if (Number.isFinite(header) && header > 0) return header;
  const info = body?.error?.details?.find?.((d) => typeof d?.retryDelay === 'string');
  const seconds = info ? parseFloat(info.retryDelay) : NaN;
  return Number.isFinite(seconds) ? Math.ceil(seconds) : undefined;
}

export function createGeminiModel({ apiKey, model = GEMINI_DEFAULT_MODEL, fetch: fetcher = fetch, timeoutMs }) {
  const url = `${GEMINI_ENDPOINT}/models/${encodeURIComponent(model)}:generateContent`;
  return {
    async chat({ system, messages, tools, maxOutputTokens = 1024 }) {
      const request = {
        contents: toGeminiContents(messages),
        generationConfig: { maxOutputTokens },
      };
      if (system) request.systemInstruction = { parts: [{ text: system }] };
      const geminiTools = toGeminiTools(tools);
      if (geminiTools) {
        request.tools = geminiTools;
        request.toolConfig = { functionCallingConfig: { mode: 'AUTO' } };
      }

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs ?? DEFAULT_TIMEOUT_MS);
      let response;
      try {
        response = await fetcher(url, {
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
        const message = `Gemini answered ${response.status}${body?.error?.status ? ` ${body.error.status}` : ''}`;
        if (response.status === 429 || response.status >= 500) {
          throw new ModelUnavailableError(message, {
            status: response.status,
            retryAfterSeconds: retryAfter(response, body),
          });
        }
        throw new ModelRequestError(message, { status: response.status });
      }
      return fromGeminiResponse(body);
    },
  };
}
