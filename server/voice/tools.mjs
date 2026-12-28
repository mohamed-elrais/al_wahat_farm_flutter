// The voice assistant's tools (VOICE_ASSISTANT.md): a short list, not the
// connector's 55, so the model's choices stay simple and the prompt small.
// Each is written once, vendor-free (name, description, JSON Schema), and
// runs the farm connector's own tool code (../mcp_tools.mjs) as the signed-in
// person, so row level security and the app's role checks decide what each
// person may see. Results are trimmed to what a spoken answer needs: no
// phone numbers, emails or ids of people, and first names only.
//
// Day one is questions only: every tool here reads. The changes with a
// confirm (stock in and out, start and finish a task) come in the next step.

import { READ_TOOLS, ToolError } from '../mcp_tools.mjs';

const connector = Object.fromEntries(READ_TOOLS.map((tool) => [tool.name, tool]));

// Roles that see the whole farm's tasks and issues in the app.
const MANAGER_ROLES = new Set(['owner', 'observer_owner', 'agricultural_engineer']);

export const OFF_TOPIC_TOOL = 'not_farm_related';
const MAX_ROWS = 15;

// --- Text helpers ----------------------------------------------------------

// Arabic made comparable (as lib/core/speech/speech_service.dart): no
// diacritics or tatweel, one alef, ة as ه, ى as ي, Arabic-Indic digits as 0-9.
export function normalizeArabic(text) {
  return String(text ?? '')
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (d) => String(d.charCodeAt(0) - 0x06f0))
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[\u0622\u0623\u0625\u0671]/g, '\u0627')
    .replace(/\u0629/g, '\u0647')
    .replace(/\u0649/g, '\u064A')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim();
}

// Search words: normalized, without the article ال and very short words.
export function searchTokens(query) {
  return normalizeArabic(query)
    .split(' ')
    .map((word) => (word.length > 3 && word.startsWith('ال') ? word.slice(2) : word))
    .filter((word) => word.length >= 2);
}

const firstName = (name) => (typeof name === 'string' ? name.trim().split(/\s+/)[0] || null : null);
const clip = (text, max) =>
  typeof text === 'string' && text.trim() ? text.trim().slice(0, max) : undefined;

// The farm's calendar day for 'today', 'tomorrow' or 'yesterday'.
export function farmDate(timezone, offsetDays = 0, now = new Date()) {
  const shifted = new Date(now.getTime() + offsetDays * 86_400_000);
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: timezone || 'Africa/Cairo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(shifted);
}

// --- Cached farm lookups (one request) ---------------------------------------

async function sections(ctx) {
  ctx.cache ??= {};
  ctx.cache.sections ??= await connector.list_sections.run(ctx, {
    farmId: ctx.farm.id,
    includeInactive: true,
  });
  return ctx.cache.sections;
}

async function sectionName(ctx, sectionId) {
  if (!sectionId) return undefined;
  const row = (await sections(ctx)).find((s) => s.id === sectionId);
  return row ? row.name || row.code : undefined;
}

async function memberNames(ctx) {
  ctx.cache ??= {};
  if (!ctx.cache.members) {
    const farms = await connector.list_farms.run(ctx, {});
    const farm = farms.find((f) => f.id === ctx.farm.id);
    ctx.cache.members = new Map(
      (farm?.members ?? []).map((m) => [m.profileId, firstName(m.name)]),
    );
  }
  return ctx.cache.members;
}

const isManager = (ctx) => MANAGER_ROLES.has(ctx.role);

// --- Tools -------------------------------------------------------------------

const DAY = {
  type: 'string',
  enum: ['today', 'tomorrow', 'yesterday'],
  description: 'Which day; today when not said. اليوم أو بكرة أو امبارح',
};

export const VOICE_TOOLS = [
  {
    name: 'my_tasks',
    description:
      'The tasks assigned to the person asking for one day (today unless they say otherwise), with status, time and section. Use it for "what should I do today" (أعمل إيه النهارده). Managers can ask for the whole farm with everyone=true.',
    parameters: {
      type: 'object',
      properties: {
        day: DAY,
        date: { type: 'string', description: 'A date YYYY-MM-DD instead of day' },
        everyone: {
          type: 'boolean',
          description: 'Whole farm instead of only my tasks (owners and engineers only)',
        },
      },
    },
    async run(ctx, args) {
      const offset = { today: 0, tomorrow: 1, yesterday: -1 }[args.day] ?? 0;
      const date =
        typeof args.date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(args.date)
          ? args.date
          : farmDate(ctx.farm.timezone, offset, ctx.now);
      const everyone = args.everyone === true && isManager(ctx);
      const rows = await connector.list_tasks.run(ctx, {
        farmId: ctx.farm.id,
        assigneeProfileId: everyone ? undefined : ctx.userId,
        scheduledFrom: date,
        scheduledTo: date,
        limit: 50,
      });
      const names = everyone ? await memberNames(ctx) : null;
      const tasks = [];
      for (const task of rows.filter((t) => t.status !== 'cancelled' && t.status !== 'draft')) {
        tasks.push({
          taskId: task.id,
          title: task.title,
          type: task.task_type,
          status: task.status,
          priority: task.priority,
          plannedStart: task.planned_start_time ?? undefined,
          durationMinutes: task.planned_duration_minutes ?? undefined,
          section: await sectionName(ctx, task.section_id),
          assignees: names
            ? (task.task_assignments ?? [])
                .filter((a) => a.is_active)
                .map((a) => names.get(a.assignee_profile_id))
                .filter(Boolean)
            : undefined,
        });
      }
      return { date, whose: everyone ? 'whole farm' : 'mine', count: tasks.length, tasks: tasks.slice(0, 25) };
    },
  },
  {
    name: 'get_task',
    description: 'One task in detail: what to do, when, its status and who it is assigned to.',
    parameters: {
      type: 'object',
      properties: { taskId: { type: 'string', description: 'The taskId from my_tasks' } },
      required: ['taskId'],
    },
    async run(ctx, args) {
      const task = await connector.get_task.run(ctx, { taskId: args.taskId });
      const names = await memberNames(ctx);
      return {
        taskId: task.id,
        title: task.title,
        type: task.task_type,
        status: task.status,
        priority: task.priority,
        date: task.scheduled_for ?? undefined,
        plannedStart: task.planned_start_time ?? undefined,
        durationMinutes: task.planned_duration_minutes ?? undefined,
        description: clip(task.description, 500),
        instructions: clip(task.instructions, 500),
        section: await sectionName(ctx, task.section_id),
        assignees: (task.task_assignments ?? [])
          .filter((a) => a.is_active)
          .map((a) => names.get(a.assignee_profile_id))
          .filter(Boolean),
        photos: (task.task_photos ?? []).length,
      };
    },
  },
  {
    name: 'search_inventory',
    description:
      'Stock in the farm store: item names (Arabic), quantity, unit and minimum stock. Search with one or two words in the singular, for example كوع, ركاب, بداية, نظارة, UPVC 110. Leave query empty with lowStockOnly=true for what is running low.',
    parameters: {
      type: 'object',
      properties: {
        query: { type: 'string', description: 'Words from the item name, singular' },
        lowStockOnly: { type: 'boolean', description: 'Only items at or under their minimum stock' },
      },
    },
    async run(ctx, args) {
      const data = await connector.list_inventory.run(ctx, {
        farmId: ctx.farm.id,
        includeInactive: false,
        recentTransactions: 0,
      });
      const categories = new Map(data.categories.map((c) => [c.id, c.name]));
      const tokens = searchTokens(args.query);
      const scored = [];
      for (const item of data.items) {
        const low = item.minimum_stock != null && Number(item.quantity) <= Number(item.minimum_stock);
        if (args.lowStockOnly && !low) continue;
        const haystack = normalizeArabic(
          [
            item.name,
            item.description,
            categories.get(item.category_id),
            ...Object.entries(item.attributes ?? {}).flat().map(String),
          ].join(' '),
        );
        const hits = tokens.filter((t) => haystack.includes(t)).length;
        if (tokens.length && hits === 0) continue;
        scored.push({
          score: tokens.length ? hits / tokens.length : 1,
          row: {
            itemId: item.id,
            name: item.name,
            category: categories.get(item.category_id),
            quantity: Number(item.quantity),
            unit: item.unit,
            minimumStock: item.minimum_stock == null ? undefined : Number(item.minimum_stock),
            lowStock: low || undefined,
          },
        });
      }
      scored.sort((a, b) => b.score - a.score || a.row.name.localeCompare(b.row.name, 'ar'));
      const best = scored[0]?.score ?? 0;
      const matches = scored.filter((s) => s.score === best || s.score >= 0.5).map((s) => s.row);
      return {
        searchedFor: args.query ?? null,
        matched: matches.length,
        items: matches.slice(0, MAX_ROWS),
        note: matches.length ? undefined : 'No item matched. Try another word.',
      };
    },
  },
  {
    name: 'list_sections',
    description: "The farm's sections (قطاعات/أحواض) with their codes, names and area.",
    parameters: { type: 'object', properties: {} },
    async run(ctx) {
      const rows = (await sections(ctx)).filter((s) => s.is_active);
      return rows.map((s) => ({
        code: s.code,
        name: s.name,
        areaM2: s.area_m2 ?? undefined,
        irrigationZones: (s.irrigation_zones ?? []).filter((z) => z.is_active).length,
      }));
    },
  },
  {
    name: 'find_tree',
    description:
      'Find a palm tree by its code (for example TREE-A-001) or by section code with row and tree number, and say its health and grade.',
    parameters: {
      type: 'object',
      properties: {
        treeCode: { type: 'string' },
        sectionCode: { type: 'string', description: 'For example A' },
        rowNumber: { type: 'integer' },
        treeNumber: { type: 'integer' },
      },
    },
    async run(ctx, args) {
      let sectionId;
      if (args.sectionCode) {
        const wanted = normalizeArabic(args.sectionCode);
        const section = (await sections(ctx)).find(
          (s) => normalizeArabic(s.code) === wanted || normalizeArabic(s.name) === wanted,
        );
        if (!section) throw new ToolError(`No section ${args.sectionCode}`);
        sectionId = section.id;
      }
      if (!args.treeCode && !sectionId) throw new ToolError('Say a tree code or a section');
      const rows = await connector.find_tree.run(ctx, {
        farmId: ctx.farm.id,
        treeCode: args.treeCode,
        sectionId,
        rowNumber: Number.isInteger(args.rowNumber) ? args.rowNumber : undefined,
        treeNumber: Number.isInteger(args.treeNumber) ? args.treeNumber : undefined,
        limit: 10,
      });
      const trees = [];
      for (const tree of rows) {
        trees.push({
          treeCode: tree.tree_code,
          section: await sectionName(ctx, tree.section_id),
          row: tree.row_number,
          tree: tree.tree_number,
          health: tree.health_status,
          grade: tree.grade ?? undefined,
          lastInspected: tree.last_inspected_at ?? undefined,
          notes: clip(tree.notes, 200),
        });
      }
      return { found: trees.length, trees };
    },
  },
  {
    name: 'list_tree_issues',
    description:
      'Tree problems reported on the farm (irrigation, drippers, weeds, pests, palm weevil, dwarfism, yellow leaves): how many and on which trees. Open ones unless a status is asked for.',
    parameters: {
      type: 'object',
      properties: {
        issueType: {
          type: 'string',
          enum: [
            'insufficient_irrigation',
            'excess_irrigation',
            'clogged_dripper',
            'harmful_weed',
            'pest_or_disease',
            'palm_weevil',
            'dwarfism',
            'yellow_leaves',
            'other',
          ],
        },
        status: { type: 'string', enum: ['open', 'in_review', 'resolved', 'dismissed'] },
        sectionCode: { type: 'string' },
      },
    },
    async run(ctx, args) {
      const result = await connector.list_tree_issues.run(ctx, {
        farmId: ctx.farm.id,
        managerView: isManager(ctx),
        issueType: args.issueType,
        status: args.status ?? 'open',
        onlyUnclaimed: false,
        limit: 200,
      });
      let rows = result.rows;
      if (args.sectionCode) {
        const wanted = normalizeArabic(args.sectionCode);
        rows = rows.filter((r) => normalizeArabic(r.section_code) === wanted);
      }
      const byType = {};
      for (const row of rows) byType[row.issue_type] = (byType[row.issue_type] ?? 0) + 1;
      return {
        status: args.status ?? 'open',
        total: rows.length,
        byType,
        issues: rows.slice(0, MAX_ROWS).map((r) => ({
          treeIssueId: r.tree_issue_id,
          tree: r.tree_code,
          section: r.section_code,
          type: r.issue_type,
          severity: r.severity,
          status: r.status,
          reportedAt: r.reported_at,
          assignedTo: firstName(r.assigned_name) ?? undefined,
        })),
      };
    },
  },
  {
    name: 'get_tree_issue',
    description: 'One tree problem in detail: what was reported, its history and the tasks for it.',
    parameters: {
      type: 'object',
      properties: { treeIssueId: { type: 'string', description: 'From list_tree_issues' } },
      required: ['treeIssueId'],
    },
    async run(ctx, args) {
      const details = await connector.get_tree_issue.run(ctx, { treeIssueId: args.treeIssueId });
      const issue = details?.issue ?? {};
      return {
        type: issue.issue_type,
        severity: issue.severity,
        status: issue.status,
        description: clip(issue.description, 400),
        reportedAt: issue.reported_at ?? issue.created_at,
        resolvedAt: issue.resolved_at ?? undefined,
        events: (details?.events ?? []).length,
        latestEvents: (details?.events ?? []).slice(0, 3).map((e) => e.event_type ?? e.action),
        tasks: (details?.linked_tasks ?? []).slice(0, 5).map((t) => ({ title: t.title, status: t.status })),
      };
    },
  },
  {
    name: OFF_TOPIC_TOOL,
    description:
      'Call this, and nothing else, when the request is not about Al Wahat Farm work or farming (sports, news, jokes, other people, anything else). The app then gives the fixed polite answer.',
    parameters: { type: 'object', properties: {} },
    async run() {
      return { offTopic: true };
    },
  },
];

// The tools a person gets, decided by the server from their role (never by
// the model). Day one: the same read tools for every role.
export function toolsFor() {
  return VOICE_TOOLS;
}

// The definitions the model sees.
export function toolDefinitions(tools) {
  return tools.map(({ name, description, parameters }) => ({ name, description, parameters }));
}
