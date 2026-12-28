// The voice assistant's tools (VOICE_ASSISTANT.md): a short list, not the
// connector's 55, so the model's choices stay simple and the prompt small.
// Each is written once, vendor-free (name, description, JSON Schema), and
// runs the farm connector's own tool code (../mcp_tools.mjs) as the signed-in
// person, so row level security and the app's role checks decide what each
// person may see. Results are trimmed to what a spoken answer needs: no
// phone numbers, emails or ids of people, and first names only.
//
// The tools here read. Changes (stock in and out, start and finish a task)
// are the propose_* tools in ./actions.mjs: they only offer a change, which
// the person makes with the green button.

import { READ_TOOLS, ToolError } from '../mcp_tools.mjs';
import { PROPOSE_TOOLS } from './actions.mjs';
import { matchItems, normalizeArabic, searchTokens } from './matching.mjs';

export { normalizeArabic, searchTokens };

const connector = Object.fromEntries(READ_TOOLS.map((tool) => [tool.name, tool]));

// Roles that see the whole farm's tasks and issues in the app.
const MANAGER_ROLES = new Set(['owner', 'observer_owner', 'agricultural_engineer']);

export const OFF_TOPIC_TOOL = 'not_farm_related';
const MAX_ROWS = 15;

// --- Text helpers ----------------------------------------------------------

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

// Every active tree's section and health, page by page (the API returns at
// most 1000 rows at a time).
async function activeTrees(ctx) {
  ctx.cache ??= {};
  if (!ctx.cache.trees) {
    const rows = [];
    for (let from = 0; from < 20000; from += 1000) {
      const { data, error } = await ctx.db
        .from('trees')
        .select('id, section_id, health_status')
        .eq('farm_id', ctx.farm.id)
        .eq('is_active', true)
        .order('id', { ascending: true })
        .range(from, from + 999);
      if (error) throw new ToolError(error.message || 'Trees could not be read');
      rows.push(...data);
      if (data.length < 1000) break;
    }
    ctx.cache.trees = rows;
  }
  return ctx.cache.trees;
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
      const low = (item) => item.minimum_stock != null && Number(item.quantity) <= Number(item.minimum_stock);
      const pool = args.lowStockOnly ? data.items.filter(low) : data.items;
      const row = (item) => ({
        itemId: item.id,
        name: item.name,
        category: categories.get(item.category_id),
        quantity: Number(item.quantity),
        unit: item.unit,
        minimumStock: item.minimum_stock == null ? undefined : Number(item.minimum_stock),
        lowStock: low(item) || undefined,
      });
      const hasQuery = typeof args.query === 'string' && searchTokens(args.query).length > 0;
      if (!hasQuery) {
        return { searchedFor: null, matched: pool.length, items: pool.slice(0, MAX_ROWS).map(row) };
      }
      // The model's words first, then what the recognizer heard.
      const found = matchItems(pool, data.categories, [args.query, ...(ctx.heard ?? [])], { max: MAX_ROWS });
      return {
        searchedFor: args.query,
        matchedOn: found.phrase ?? undefined,
        matched: found.close,
        items: found.matches.map((m) => row(m.item)),
        note: found.matches.length ? undefined : 'No item matched. Say so and ask for another word.',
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
    name: 'section_summary',
    description:
      "Every section side by side: how many trees, how many are not healthy, open tree problems and, for owners, the total offshoots (فسائل) from each tree's latest count. Use it for which section has the most or least of something (أكتر قطاع فيه فسائل), or a total for one section.",
    parameters: {
      type: 'object',
      properties: { sectionCode: { type: 'string', description: 'Only this section' } },
    },
    async run(ctx, args) {
      const all = (await sections(ctx)).filter((s) => s.is_active);
      const trees = await activeTrees(ctx);
      let offshoots = null;
      try {
        const { data, error } = await ctx.db.rpc('get_tree_offshoots', { p_farm_id: ctx.farm.id });
        if (error) throw error;
        offshoots = new Map((data ?? []).map((row) => [row.tree_id, Number(row.offshoot_count) || 0]));
      } catch {
        offshoots = null; // Only owners see offshoots.
      }
      const issues = await connector.list_tree_issues.run(ctx, {
        farmId: ctx.farm.id,
        managerView: isManager(ctx),
        status: 'open',
        onlyUnclaimed: false,
        limit: 200,
      });
      const allIssues = issues.rows;
      let rows = all.map((section) => {
        const inSection = trees.filter((t) => t.section_id === section.id);
        const counted = offshoots ? inSection.filter((t) => offshoots.has(t.id)) : [];
        return {
          code: section.code,
          name: section.name,
          trees: inSection.length,
          notHealthy: inSection.filter((t) => t.health_status && t.health_status !== 'healthy').length,
          openProblems: allIssues.filter((i) => i.section_id === section.id).length,
          offshoots: offshoots ? counted.reduce((sum, t) => sum + offshoots.get(t.id), 0) : undefined,
          treesWithOffshootCount: offshoots ? counted.length : undefined,
        };
      });
      if (args.sectionCode) {
        const wanted = normalizeArabic(args.sectionCode);
        rows = rows.filter((r) => normalizeArabic(r.code) === wanted || normalizeArabic(r.name) === wanted);
        if (!rows.length) throw new ToolError(`No section ${args.sectionCode}`);
      }
      return {
        sections: rows,
        note: [
          offshoots ? 'offshoots: total of the latest count of each tree; a section with treesWithOffshootCount 0 has not been counted yet.' : 'Offshoot counts are for owners only.',
          issues.total > 200 ? 'More than 200 open problems: problem counts cover the newest 200.' : null,
        ].filter(Boolean).join(' '),
      };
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

// Owners only: the day's voice activity per person (requests and the
// changes confirmed with the green button), from public.voice_daily_summary.
export const OWNER_TOOLS = [
  {
    name: 'voice_activity',
    description:
      "What each person did through the voice assistant on a day (today unless said): how many questions, and every change they confirmed, like stock taken out or tasks started or finished. For the owner's daily summary (ملخص النهارده).",
    parameters: { type: 'object', properties: { day: DAY } },
    async run(ctx, args) {
      const offset = { today: 0, tomorrow: 1, yesterday: -1 }[args.day] ?? 0;
      const { data, error } = await ctx.db.rpc('voice_daily_summary', {
        p_farm_id: ctx.farm.id,
        p_day: farmDate(ctx.farm.timezone, offset, ctx.now),
      });
      if (error) throw new ToolError(error.message || 'The summary could not be read');
      return {
        day: data.day,
        people: (data.people ?? []).map((p) => ({ ...p, name: firstName(p.name) })),
      };
    },
  },
];

const OWNER_ROLES = new Set(['owner', 'observer_owner']);

// The tools a person gets, decided by the server from their role (never by
// the model). Every role gets the read tools and the change tools (which
// refuse, with the reason, what the role may not do); owners also get the
// daily summary.
export function toolsFor(role) {
  return [
    ...VOICE_TOOLS,
    ...PROPOSE_TOOLS,
    ...(OWNER_ROLES.has(role) ? OWNER_TOOLS : []),
  ];
}

// The definitions the model sees.
export function toolDefinitions(tools) {
  return tools.map(({ name, description, parameters }) => ({ name, description, parameters }));
}
