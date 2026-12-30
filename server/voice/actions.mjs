// Changes by voice (VOICE_ASSISTANT.md, step 5). The model never makes a
// change. It calls one of the propose_* tools below; the server checks the
// request (who may do it, which item or task, enough stock), and offers it
// (public.voice_offer_actions) with a fixed Arabic summary and the item's
// photo. The phone says the summary and shows the photo with a big green
// and a big red button. Only the green button (POST /api/voice/confirm)
// makes the change, by running exactly the offered connector tool with the
// offered op_id as the person. A spoken "yes" never does.
//
// Changes: stock in and out (record_inventory), start and finish a task
// (start_task, complete_task) and, for the owner and the engineer, a
// schedule of any kind (create_operation_plan, ./schedule.mjs). No tree problem reports
// by voice.
// Taking stock out runs public.voice_record_stock_out, which checks the offer
// itself and lets workers do it too (only this way, with the green button).

import { handlePhotoRequest } from '../photos.mjs';
import { READ_TOOLS, ToolError, WRITE_TOOLS } from '../mcp_tools.mjs';
import { matchItems } from './matching.mjs';
import { SCHEDULE_TOOL } from './schedule.mjs';

const readTool = Object.fromEntries(READ_TOOLS.map((tool) => [tool.name, tool]));
const writeTool = Object.fromEntries(WRITE_TOOLS.map((tool) => [tool.name, tool]));

export const OFFER_SECONDS = 120;

// Who may do what, as in the app (lib/shared/models/farm_role.dart): stock is
// changed by the owner and the agricultural engineer; tasks are started and
// finished by the people working them. The owner also lets workers take
// stock out by voice, with the green button (Dec 28); adding stock stays with
// the owner and the engineer. The observer owner only looks, and the
// accountant has no field work.
const STOCK_ROLES = new Set(['owner', 'agricultural_engineer']);
const STOCK_OUT_ROLES = new Set(['owner', 'agricultural_engineer', 'worker']);
const TASK_ROLES = new Set(['owner', 'agricultural_engineer', 'worker']);

// Fixed lines, spoken by the phone.
export const ACTION_LINES = {
  done: 'تمام، اتسجل.',
  cancelled: 'تمام، لغيته.',
  expired: 'الوقت خلص. قول الطلب تاني.',
  failed: 'معرفتش أسجلها. جرب من التطبيق.',
  notAllowed: 'مش مسموح لك تعمل ده من حسابك.',
  notEnough: 'الكمية اللي في المخزن مش كفاية.',
  wrongStatus: 'المهمة مش في الحالة اللي تسمح بده.',
  pickOne: 'لقيت أكتر من صنف. اختار الصورة الصح، أو دوس الأحمر.',
  gone: 'الطلب ده مش موجود.',
  scheduleDone: 'تمام، الجدول اتعمل. المهام هتوصل للعمال خلال ساعة.',
  badDates: 'التاريخ مش مظبوط. قول الطلب تاني بيوم تاني.',
};

const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';
export function arabicNumber(value) {
  const text = Number.isInteger(value) ? String(value) : String(Number(value.toFixed(3)));
  return text.replace(/\d/g, (d) => ARABIC_DIGITS[Number(d)]).replace('.', '٫').replace('-', '');
}

const UNIT_WORDS = {
  piece: '',
  kilogram: 'كيلو',
  gram: 'جرام',
  liter: 'لتر',
  milliliter: 'مللي',
  meter: 'متر',
};

// "هسحب ٣ كوع UPVC ١١٠ من المخزن. موافق؟" An item with no photo has its
// name said twice, since the worker can't check it by eye.
export function stockSummary({ direction, quantity, item, hasPhoto }) {
  const unit = UNIT_WORDS[item.unit] ? ` ${UNIT_WORDS[item.unit]}` : '';
  const name = hasPhoto ? item.name : `${item.name}، ${item.name}،`;
  return direction === 'out'
    ? `هسحب ${arabicNumber(quantity)}${unit} ${name} من المخزن. موافق؟`
    : `هضيف ${arabicNumber(quantity)}${unit} ${name} للمخزن. موافق؟`;
}

export function taskSummary({ kind, title }) {
  return kind === 'start' ? `هبدأ مهمة ${title}. موافق؟` : `هخلّص مهمة ${title}. موافق؟`;
}

// Signed links for item photos, through the same rules as the app's own
// /api/photos (the person's token decides what they may see).
async function photoLinks(ctx, paths) {
  const wanted = [...new Set(paths.filter(Boolean))];
  if (!wanted.length || !ctx.env.PHOTOS || !ctx.env.PHOTO_URL_SECRET || !ctx.origin) return {};
  try {
    const response = await handlePhotoRequest(
      new Request(`${ctx.origin}/api/photos/sign`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${ctx.token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ paths: wanted }),
      }),
      ctx.env,
      { fetch: ctx.fetch, now: ctx.now?.getTime() },
    );
    if (!response.ok) return {};
    return (await response.json()).urls ?? {};
  } catch (error) {
    console.error('voice photos', error);
    return {};
  }
}

async function inventory(ctx) {
  ctx.cache ??= {};
  ctx.cache.inventory ??= await readTool.list_inventory.run(ctx, {
    farmId: ctx.farm.id,
    includeInactive: false,
    recentTransactions: 0,
  });
  return ctx.cache.inventory;
}

// The person's open tasks around today, for finding a task by its words.
async function myOpenTasks(ctx) {
  const rows = await readTool.list_tasks.run(ctx, {
    farmId: ctx.farm.id,
    assigneeProfileId: ctx.userId,
    status: ['assigned', 'returned', 'in_progress'],
    limit: 50,
  });
  return rows;
}

const GUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

async function findTask(ctx, args) {
  if (typeof args.taskId === 'string' && GUID.test(args.taskId)) {
    const task = await readTool.get_task.run(ctx, { taskId: args.taskId });
    if (task.farm_id !== ctx.farm.id) throw new ToolError('Task not found');
    return task;
  }
  const words = typeof args.task === 'string' ? args.task : '';
  const tasks = await myOpenTasks(ctx);
  if (!words.trim()) {
    if (tasks.length === 1) return tasks[0];
    throw new ToolError(
      tasks.length
        ? `Which task? Open tasks: ${tasks.map((t) => t.title).join(' | ')}`
        : 'You have no open tasks',
    );
  }
  const { matches, close } = matchItems(
    tasks.map((t) => ({ id: t.id, name: t.title, attributes: { type: t.task_type } })),
    [],
    [words, ...ctx.heard],
    { max: 5 },
  );
  if (!matches.length) throw new ToolError(`No open task of yours matches "${words}"`);
  if (close > 1) {
    throw new ToolError(`More than one task matches: ${matches.map((m) => m.item.name).join(' | ')}. Ask which one.`);
  }
  return tasks.find((t) => t.id === matches[0].item.id);
}

function assigned(task, userId) {
  return (task.task_assignments ?? []).some((a) => a.is_active && a.assignee_profile_id === userId);
}

// --- The tools the model sees ------------------------------------------------

export const PROPOSE_TOOLS = [
  {
    name: 'propose_stock_change',
    description:
      'Take items out of the farm store (out: صرف، شيل، سحب) or add arriving stock (in: وصل، ضيف). Nothing changes until the person presses the green button. item is the item words as the person said them, with size if said, for example "كوع UPVC 110" or "ركاب".',
    parameters: {
      type: 'object',
      properties: {
        item: { type: 'string', description: 'Item words, singular' },
        quantity: { type: 'number', description: 'How many, as said (in the item unit)' },
        direction: { type: 'string', enum: ['out', 'in'] },
      },
      required: ['item', 'quantity', 'direction'],
    },
    async propose(ctx, args) {
      const direction = args.direction === 'in' ? 'in' : 'out';
      if (!(direction === 'in' ? STOCK_ROLES : STOCK_OUT_ROLES).has(ctx.role)) {
        throw new ToolError(
          ctx.role === 'observer_owner'
            ? 'This account can look at the farm but not change it.'
            : ctx.role === 'worker'
              ? 'Workers can take stock out, but only the owner or the agricultural engineer can add stock.'
              : 'Only the owner or the agricultural engineer can change stock in the app.',
        );
      }
      const quantity = Number(args.quantity);
      if (!Number.isFinite(quantity) || quantity <= 0 || quantity > 100000) {
        throw new ToolError('Ask how many: the quantity must be a number above zero.');
      }
      const data = await inventory(ctx);
      const { matches, close } = matchItems(data.items, data.categories, [args.item, ...ctx.heard]);
      if (!matches.length) throw new ToolError(`No item in the store matches "${args.item}". Ask for another word.`);
      if (close > 3) {
        throw new ToolError(
          `${close} items match "${args.item}", for example ${matches.map((m) => m.item.name).join(' | ')}. Ask for the size.`,
        );
      }
      if (direction === 'out') {
        const enough = matches.filter((m) => Number(m.item.quantity) >= quantity);
        if (!enough.length) {
          const item = matches[0].item;
          throw new ToolError(
            `Not enough stock: ${item.name} has ${Number(item.quantity)} ${item.unit}. Say how many are there.`,
          );
        }
        matches.splice(0, matches.length, ...enough);
      }
      const categoryCodes = new Map(data.categories.map((c) => [c.id, c.code]));
      const links = await photoLinks(ctx, matches.map((m) => m.item.image_path));
      return matches.map(({ item }) => {
        const photoUrl = item.image_path ? links[item.image_path] ?? null : null;
        return {
          tool: 'record_inventory',
          args: {
            itemId: item.id,
            transactionType: direction === 'in' ? 'addition' : 'adjustment',
            quantity: direction === 'in' ? quantity : -quantity,
            note: direction === 'in' ? 'وارد بالمساعد الصوتي' : 'صرف بالمساعد الصوتي',
          },
          summary: stockSummary({ direction, quantity, item, hasPhoto: Boolean(photoUrl) }),
          targetId: item.id,
          card: {
            kind: direction === 'in' ? 'stock_in' : 'stock_out',
            title: item.name,
            quantity,
            unit: item.unit,
            inStock: Number(item.quantity),
            photoUrl,
            categoryCode: categoryCodes.get(item.category_id) ?? null,
          },
        };
      });
    },
  },
  {
    name: 'propose_start_task',
    description:
      'Start one of the person\'s own tasks (ابدأ المهمة). Give taskId from my_tasks, or the task words. Nothing changes until the green button.',
    parameters: {
      type: 'object',
      properties: {
        taskId: { type: 'string' },
        task: { type: 'string', description: 'Words from the task title' },
      },
    },
    async propose(ctx, args) {
      return [await taskProposal(ctx, args, 'start')];
    },
  },
  {
    name: 'propose_complete_task',
    description:
      'Finish one of the person\'s own tasks (خلصت المهمة). Give taskId from my_tasks, or the task words, and an optional short note of what was done. Nothing changes until the green button.',
    parameters: {
      type: 'object',
      properties: {
        taskId: { type: 'string' },
        task: { type: 'string', description: 'Words from the task title' },
        note: { type: 'string', description: 'What was done, short' },
      },
    },
    async propose(ctx, args) {
      return [await taskProposal(ctx, args, 'complete')];
    },
  },
  {
    ...SCHEDULE_TOOL,
    // The product's photo goes on the card, signed as for stock changes.
    propose: (ctx, args) => SCHEDULE_TOOL.propose({ ...ctx, photoLinks: (paths) => photoLinks(ctx, paths) }, args),
  },
];

// The connector tools a confirmed offer may run, and nothing else.
export const VOICE_CHANGE_TOOLS = new Set(['record_inventory', 'start_task', 'complete_task', 'create_operation_plan']);

async function taskProposal(ctx, args, kind) {
  if (!TASK_ROLES.has(ctx.role)) {
    throw new ToolError(
      ctx.role === 'observer_owner'
        ? 'This account can look at the farm but not change it.'
        : 'This account has no field tasks.',
    );
  }
  const task = await findTask(ctx, args);
  if (!assigned(task, ctx.userId) && !STOCK_ROLES.has(ctx.role)) {
    throw new ToolError('This task is not assigned to you.');
  }
  const allowed = kind === 'start' ? ['assigned', 'returned'] : ['assigned', 'in_progress', 'returned'];
  if (!allowed.includes(task.status)) {
    throw new ToolError(`The task is ${task.status}, so it can't be ${kind === 'start' ? 'started' : 'finished'}.`);
  }
  const note = typeof args.note === 'string' && args.note.trim() ? args.note.trim().slice(0, 500) : undefined;
  return {
    tool: kind === 'start' ? 'start_task' : 'complete_task',
    args: { taskId: task.id, ...(note ? { note } : {}) },
    summary: taskSummary({ kind, title: task.title }),
    targetId: task.id,
    card: {
      kind: kind === 'start' ? 'start_task' : 'complete_task',
      title: task.title,
      taskType: task.task_type,
      photoUrl: null,
    },
  };
}

export const PROPOSE_TOOL_NAMES = new Set(PROPOSE_TOOLS.map((tool) => tool.name));

// Offers the proposals for this voice request; returns what the phone shows.
export async function offer(ctx, proposals) {
  const { data, error } = await ctx.db.rpc('voice_offer_actions', {
    p_voice_log_id: ctx.voiceLogId,
    p_actions: proposals.map((p) => ({
      tool: p.tool,
      args: p.args,
      summary: p.summary,
      target_id: p.targetId ?? null,
    })),
    p_ttl_seconds: OFFER_SECONDS,
  });
  if (error) throw new Error(`offer: ${error.message}`);
  return {
    answer: proposals.length > 1 ? ACTION_LINES.pickOne : proposals[0].summary,
    expiresAt: data[0]?.expires_at ?? null,
    actions: proposals.map((p, index) => ({ id: data[index].id, summary: p.summary, ...p.card })),
  };
}

function failureLine(message) {
  const text = String(message ?? '');
  if (/negative|available/i.test(text)) return ACTION_LINES.notEnough;
  if (/not assigned|only the owner|not allowed|permission|cannot be changed|cannot take|look at the farm/i.test(text)) {
    return ACTION_LINES.notAllowed;
  }
  if (/status|can be started|cannot be completed/i.test(text)) return ACTION_LINES.wrongStatus;
  if (/start date|end date|one year|past/i.test(text)) return ACTION_LINES.badDates;
  return ACTION_LINES.failed;
}

// Stock out by voice goes through voice_record_stock_out, not
// record_inventory, which the app keeps for managers: it makes exactly the
// offered (and now claimed) change, once per offer, for the owner, the
// engineer and workers alike. Adding stock stays on record_inventory.
function isStockOut(state) {
  return state.tool === 'record_inventory' && Number(state.args?.quantity) < 0;
}

async function stockOutByVoice(ctx, actionId) {
  const { data, error } = await ctx.db.rpc('voice_record_stock_out', { p_action_id: actionId });
  if (error) throw new ToolError(error.message);
  return { transactionId: data };
}

// The green button: claim, run exactly the offered tool with its op_id as the
// person, settle. Returns {answer, outcome}.
export async function confirm(ctx, actionId) {
  const claim = await ctx.db.rpc('voice_claim_action', { p_id: actionId });
  if (claim.error) {
    if (claim.error.code === 'P0002') return { answer: ACTION_LINES.gone, outcome: 'gone' };
    throw new Error(`claim: ${claim.error.message}`);
  }
  const state = claim.data ?? {};
  if (state.status === 'confirmed') return { answer: ACTION_LINES.done, outcome: 'done' };
  if (state.status === 'expired') return { answer: ACTION_LINES.expired, outcome: 'expired' };
  if (state.status === 'cancelled') return { answer: ACTION_LINES.cancelled, outcome: 'cancelled' };
  if (state.status === 'failed') return { answer: failureLine(state.error), outcome: 'failed' };
  if (state.status !== 'run') return { answer: ACTION_LINES.failed, outcome: 'failed' };

  const tool = writeTool[state.tool];
  let ok = false;
  let result = null;
  let errorText = null;
  if (!tool || !VOICE_CHANGE_TOOLS.has(state.tool)) {
    errorText = `Tool ${state.tool} is not a voice change`;
  } else {
    try {
      result = isStockOut(state)
        ? await stockOutByVoice(ctx, actionId)
        : await tool.run(ctx, { ...state.args, opId: state.op_id });
      ok = true;
    } catch (error) {
      errorText = error instanceof ToolError ? error.message : 'Something went wrong on the server';
      if (!(error instanceof ToolError)) console.error('voice confirm', state.tool, error);
    }
  }
  const settle = await ctx.db.rpc('voice_settle_action', {
    p_id: actionId,
    p_ok: ok,
    p_result: ok ? result : null,
    p_error: ok ? null : errorText,
  });
  if (settle.error) console.error('voice settle', settle.error.message);
  return ok
    ? { answer: state.tool === 'create_operation_plan' ? ACTION_LINES.scheduleDone : ACTION_LINES.done, outcome: 'done' }
    : { answer: failureLine(errorText), outcome: 'failed' };
}

// The red button: cancels the offer and any choices offered with it.
export async function cancel(ctx, actionId) {
  const { error } = await ctx.db.rpc('voice_cancel_actions', { p_id: actionId });
  if (error && error.code !== 'P0002') throw new Error(`cancel: ${error.message}`);
  return { answer: ACTION_LINES.cancelled, outcome: 'cancelled' };
}
