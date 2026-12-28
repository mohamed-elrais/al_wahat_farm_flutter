// node --test server/voice_gemini.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';

import { createModel, modelSettings, ModelRequestError, ModelUnavailableError } from './voice/model.mjs';
import {
  createGeminiModel,
  fromGeminiResponse,
  GEMINI_DEFAULT_MODEL,
  toGeminiContents,
  toGeminiSchema,
  toGeminiTools,
} from './voice/providers/gemini.mjs';
import { ModelBlockedError } from './voice/errors.mjs';

const TOOL = {
  name: 'search_inventory',
  description: 'Stock',
  parameters: {
    type: 'object',
    properties: {
      query: { type: 'string', description: 'Words' },
      lowStockOnly: { type: 'boolean' },
      day: { type: 'string', enum: ['today', 'tomorrow'] },
      rows: { type: 'array', items: { type: 'integer' } },
    },
    required: ['query'],
    additionalProperties: false,
  },
};

test('config picks Gemini and its default model, and needs the key', () => {
  assert.deepEqual(modelSettings({}), {
    provider: 'gemini',
    model: GEMINI_DEFAULT_MODEL,
    keyName: 'GEMINI_API_KEY',
    configured: false,
    known: true,
  });
  assert.equal(createModel({}), null);
  assert.equal(createModel({ AI_PROVIDER: 'nobody', GEMINI_API_KEY: 'k' }), null);
  const model = createModel({ GEMINI_API_KEY: ' k ', AI_MODEL: 'gemini-3.5-flash' });
  assert.equal(model.provider, 'gemini');
  assert.equal(model.model, 'gemini-3.5-flash');
});

test('tool definitions become function declarations with Gemini types', () => {
  assert.deepEqual(toGeminiSchema(TOOL.parameters), {
    type: 'OBJECT',
    properties: {
      query: { type: 'STRING', description: 'Words' },
      lowStockOnly: { type: 'BOOLEAN' },
      day: { type: 'STRING', enum: ['today', 'tomorrow'] },
      rows: { type: 'ARRAY', items: { type: 'INTEGER' } },
    },
    required: ['query'],
  });
  const [tools] = toGeminiTools([TOOL, { name: 'none', description: 'x', parameters: { type: 'object', properties: {} } }]);
  assert.equal(tools.functionDeclarations.length, 2);
  assert.equal(tools.functionDeclarations[1].parameters, undefined);
  assert.equal(toGeminiTools([]), undefined);
});

test('turns map to contents; a kept model turn goes back unchanged', () => {
  const kept = {
    role: 'model',
    parts: [{ functionCall: { id: 'c1', name: 'search_inventory', args: { query: 'كوع' } }, thoughtSignature: 'sig' }],
  };
  const contents = toGeminiContents([
    { role: 'user', text: 'كم كوع' },
    { role: 'assistant', text: 'old', providerState: { gemini: { content: kept } } },
    { role: 'tool', results: [{ id: 'c1', name: 'search_inventory', result: { items: [] } }] },
    { role: 'tool', results: [{ id: 'local:0', name: 'list_sections', result: [{ code: 'A' }] }] },
    { role: 'assistant', text: 'تمام' },
  ]);
  assert.deepEqual(contents[0], { role: 'user', parts: [{ text: 'كم كوع' }] });
  assert.equal(contents[1], kept);
  assert.deepEqual(contents[2].parts[0].functionResponse, {
    id: 'c1',
    name: 'search_inventory',
    response: { items: [] },
  });
  // Arrays are wrapped (response must be an object); local ids are not sent.
  assert.deepEqual(contents[3].parts[0].functionResponse, {
    name: 'list_sections',
    response: { result: [{ code: 'A' }] },
  });
  assert.deepEqual(contents[4], { role: 'model', parts: [{ text: 'تمام' }] });
});

test('a response gives text without thoughts, tool calls and usage', () => {
  const turn = fromGeminiResponse({
    candidates: [
      {
        finishReason: 'STOP',
        content: {
          role: 'model',
          parts: [
            { text: 'thinking', thought: true },
            { text: 'عندك ' },
            { text: '١٢ كوع' },
            { functionCall: { name: 'my_tasks', args: { day: 'today' } }, thoughtSignature: 's' },
          ],
        },
      },
    ],
    usageMetadata: { promptTokenCount: 900, candidatesTokenCount: 30, thoughtsTokenCount: 12 },
  });
  assert.equal(turn.text, 'عندك ١٢ كوع');
  assert.deepEqual(turn.toolCalls, [{ id: 'local:0', name: 'my_tasks', args: { day: 'today' } }]);
  assert.deepEqual(turn.usage, { inputTokens: 900, outputTokens: 42 });
  assert.equal(turn.message.providerState.gemini.content.parts[3].thoughtSignature, 's');
});

test('blocked prompts and answers are reported as blocked', () => {
  assert.throws(() => fromGeminiResponse({ promptFeedback: { blockReason: 'SAFETY' } }), ModelBlockedError);
  assert.throws(
    () => fromGeminiResponse({ candidates: [{ finishReason: 'SAFETY', content: { parts: [] } }] }),
    ModelBlockedError,
  );
  assert.throws(() => fromGeminiResponse({}), ModelRequestError);
});

test('the request goes to generateContent with the key in a header', async () => {
  const seen = [];
  const model = createGeminiModel({
    apiKey: 'secret-key',
    model: 'gemini-3.1-flash-lite',
    fetch: async (url, init) => {
      seen.push({ url, init, body: JSON.parse(init.body) });
      return Response.json({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: 'تمام' }] } }] });
    },
  });
  const turn = await model.chat({
    system: 'be short',
    messages: [{ role: 'user', text: 'أهلا' }],
    tools: [TOOL],
    maxOutputTokens: 256,
  });
  assert.equal(turn.text, 'تمام');
  const [{ url, init, body }] = seen;
  assert.equal(
    url,
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-lite:generateContent',
  );
  assert.ok(!url.includes('secret-key'));
  assert.equal(init.headers['x-goog-api-key'], 'secret-key');
  assert.deepEqual(body.systemInstruction, { parts: [{ text: 'be short' }] });
  assert.equal(body.generationConfig.maxOutputTokens, 256);
  assert.equal(body.tools[0].functionDeclarations[0].name, 'search_inventory');
  assert.deepEqual(body.toolConfig, { functionCallingConfig: { mode: 'AUTO' } });
});

test('quota and outages are "try later"; a bad key or model is not', async () => {
  const answering = (status, body = {}, headers = {}) =>
    createGeminiModel({
      apiKey: 'k',
      fetch: async () => Response.json(body, { status, headers }),
    });
  await assert.rejects(
    answering(429, {
      error: {
        status: 'RESOURCE_EXHAUSTED',
        details: [{ '@type': 'type.googleapis.com/google.rpc.RetryInfo', retryDelay: '37s' }],
      },
    }).chat({ messages: [{ role: 'user', text: 'x' }] }),
    (error) => error instanceof ModelUnavailableError && error.retryAfterSeconds === 37,
  );
  await assert.rejects(
    answering(503).chat({ messages: [{ role: 'user', text: 'x' }] }),
    ModelUnavailableError,
  );
  await assert.rejects(
    answering(400, { error: { status: 'INVALID_ARGUMENT' } }).chat({ messages: [{ role: 'user', text: 'x' }] }),
    (error) => error instanceof ModelRequestError && !String(error.message).includes('k'.repeat(2)),
  );
  const offline = createGeminiModel({
    apiKey: 'k',
    fetch: async () => {
      throw new TypeError('network');
    },
  });
  await assert.rejects(offline.chat({ messages: [{ role: 'user', text: 'x' }] }), ModelUnavailableError);
});
