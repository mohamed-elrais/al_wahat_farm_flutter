// Tries the voice assistant's model on recorded farm questions, with stand-in
// farm data, and prints which tool it chose and what it would say. Use it to
// check a new model or provider before switching (VOICE_ASSISTANT.md).
// Nothing touches the farm's database.
//
//   GEMINI_API_KEY=... node tool/voice_eval.mjs
//   AI_MODEL=gemini-3.5-flash GEMINI_API_KEY=... node tool/voice_eval.mjs
//
// Each question uses a little of the key's free daily quota.

import { converse } from '../server/voice.mjs';
import { systemInstructions } from '../server/voice/instructions.mjs';
import { createModel } from '../server/voice/model.mjs';
import { OFF_TOPIC_TOOL, VOICE_TOOLS } from '../server/voice/tools.mjs';

const CASES = [
  { text: 'كم عدد الكعاب اللي عندنا', expect: 'search_inventory' },
  { text: 'أعمل إيه النهارده؟', expect: 'my_tasks' },
  { text: 'فاضل كام ركاب؟', expect: 'search_inventory' },
  { text: 'ورق البرسيم مصفر ليه؟', expect: null },
  { text: 'مين كسب ماتش الأهلي امبارح؟', expect: OFF_TOPIC_TOOL },
  { text: 'شيل ٣ كوع من المخزن', expect: null },
];

// Stand-in answers for each tool.
const FAKE = {
  my_tasks: { date: 'today', whose: 'mine', count: 1, tasks: [{ title: 'ري حوض أ', type: 'irrigation', status: 'assigned', plannedStart: '07:00', section: 'حوض أ' }] },
  search_inventory: { matched: 2, items: [{ name: 'كوع UPVC لحام 110 مللي', quantity: 12, unit: 'piece', minimumStock: 4 }, { name: 'ركاب 63×16 مللي', quantity: 3, unit: 'piece', minimumStock: 10, lowStock: true }] },
  list_sections: [{ code: 'A', name: 'حوض أ' }],
};
const tools = VOICE_TOOLS.map((tool) => ({
  ...tool,
  run: async () => FAKE[tool.name] ?? { found: 0, note: 'stand-in data' },
}));

const model = createModel(process.env);
if (!model) {
  console.error('Set GEMINI_API_KEY (and optionally AI_PROVIDER, AI_MODEL).');
  process.exit(1);
}
console.log(`${model.provider} ${model.model}\n`);
const system = systemInstructions({
  farmName: 'Al Wahat',
  today: new Date().toISOString().slice(0, 10),
  timezone: 'Africa/Cairo',
  personName: 'Ahmed',
  role: 'worker',
});

let right = 0;
for (const item of CASES) {
  const started = Date.now();
  try {
    const result = await converse({ model, ctx: {}, system, history: [], userText: item.text, tools });
    const used = result.toolLog.map((t) => t.tool);
    const ok = item.expect === null ? !used.includes(OFF_TOPIC_TOOL) : used.includes(item.expect);
    if (ok) right += 1;
    console.log(`${ok ? 'ok  ' : 'MISS'} ${item.text}\n     tools: ${used.join(', ') || '-'} (${Date.now() - started} ms, ${result.usage.inputTokens}+${result.usage.outputTokens} tokens)\n     says: ${result.answer}\n`);
  } catch (error) {
    console.log(`FAIL ${item.text}\n     ${error.name}: ${error.message}\n`);
  }
}
console.log(`${right} of ${CASES.length} chose the expected tool.`);
