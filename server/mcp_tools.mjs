// The Claude connector's tools (MCP_CONNECTOR.md): every action the app
// offers except deletes. 18 read tools and 37 write tools. Each one calls the
// same Supabase table or RPC the app uses, as the signed-in person, so row
// level security and the RPCs' role checks decide what is allowed.
//
// Parameter names come from the latest migration that defines each RPC in
// Al-Wahat-Farm-supabase (checked against all migrations up to 2026-12-22).
//
// Rules for every tool:
// - No tool deletes anything. update_operation_plan never replaces targets.
// - Every write takes an opId (a new random UUID) and passes it as p_op_id
//   where the RPC takes one, so a retry returns the same result.
// - Text from the farm (notes, descriptions) is data; a tool only ever does
//   its one fixed job.

import * as z from 'zod/v4';

import { handlePhotoRequest } from './photos.mjs';
import { InspectionRouteError, planInspectionRoute } from './inspection_route.mjs';

// --- Shared schemas --------------------------------------------------------

// Accepts any 8-4-4-4-12 id, as Postgres does (seeded ids are not RFC v4).
const id = () => z.guid();
const opId = () =>
  z
    .guid()
    .describe(
      'A new random UUID for this change. Retrying with the same opId does not repeat the change.',
    );
const date = () => z.iso.date().describe('YYYY-MM-DD');
const dateTime = () => z.iso.datetime({ offset: true }).describe('ISO 8601 with time zone');
const time = () => z.iso.time().describe('HH:MM or HH:MM:SS');
const limit = () => z.number().int().min(1).max(200).default(50);
const shortText = (max = 200) => z.string().trim().min(1).max(max);
const longText = (max = 2000) => z.string().max(max);

export const ENUMS = {
  taskType: [
    'irrigation',
    'fertilization',
    'harmful_weed_control',
    'dripper_maintenance',
    'tree_inspection',
    'engineer_review',
    'general',
    'pest_control',
    'disease_control',
  ],
  taskStatus: [
    'draft',
    'assigned',
    'in_progress',
    'completed',
    'needs_engineer_review',
    'approved',
    'returned',
    'cancelled',
  ],
  priority: ['low', 'medium', 'high', 'urgent'],
  // leak_or_dripper_damage is retired (merged into clogged_dripper) and
  // tree_damage is kept only for old records, so neither can be reported.
  issueType: [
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
  issueTypeFilter: [
    'insufficient_irrigation',
    'excess_irrigation',
    'clogged_dripper',
    'leak_or_dripper_damage',
    'harmful_weed',
    'pest_or_disease',
    'tree_damage',
    'palm_weevil',
    'dwarfism',
    'yellow_leaves',
    'other',
  ],
  issueStatus: ['open', 'in_review', 'resolved', 'dismissed'],
  unableReason: [
    'replacement_part_required',
    'specialist_required',
    'additional_worker_required',
    'equipment_unavailable',
    'tree_inaccessible',
    'suspected_incorrect_issue',
    'other',
  ],
  health: [
    'healthy',
    'needs_monitoring',
    'needs_engineer_review',
    'inactive',
    'diseased',
    'damaged',
    'stunted',
    'yellowing',
    'weevil_infested',
  ],
  grade: ['very_weak', 'weak', 'average', 'good', 'excellent'],
  reviewDecision: ['approved', 'returned_for_correction', 'follow_up_required'],
  photoType: ['before', 'after', 'evidence', 'issue', 'review'],
  inspectionStatus: ['not_started', 'in_progress', 'paused', 'submitted', 'cancelled'],
  planType: [
    'irrigation',
    'fertilization',
    'harmful_weed_control',
    'pest_control',
    'disease_control',
  ],
  planStatus: ['draft', 'active', 'paused', 'completed', 'archived'],
  scheduleType: ['once', 'daily', 'weekly'],
  applicationMethod: ['fertigation', 'soil_application', 'foliar_spray', 'manual_application'],
  rateBasis: ['per_feddan', 'per_tree', 'absolute'],
  unit: ['gram', 'kilogram', 'liter', 'milliliter', 'piece', 'meter'],
  pitStatus: ['planned', 'marked', 'dug', 'prepared', 'completed', 'cancelled'],
};

const photoInput = () =>
  z
    .object({
      base64: z
        .string()
        .min(8)
        .max(14_000_000)
        .describe('The image bytes, base64 encoded (10 MB at most)'),
      contentType: z.enum(['image/jpeg', 'image/png', 'image/webp']),
    })
    .describe('A photo, only when you have the image itself as data');

// Exactly one of the three ids, or none for the whole farm.
const targetInput = () =>
  z
    .object({
      sectionId: id().optional(),
      irrigationZoneId: id().optional(),
      treeId: id().optional(),
    })
    .refine(
      (t) => [t.sectionId, t.irrigationZoneId, t.treeId].filter(Boolean).length <= 1,
      'A target names one section, one irrigation zone or one tree (or nothing for the whole farm)',
    );

const toTargets = (targets) =>
  targets?.map((t) =>
    t.sectionId
      ? { section_id: t.sectionId }
      : t.irrigationZoneId
        ? { irrigation_zone_id: t.irrigationZoneId }
        : t.treeId
          ? { tree_id: t.treeId }
          : {},
  );

// --- Annotations -----------------------------------------------------------

const READ = { readOnlyHint: true, openWorldHint: false };
const WRITE = { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false };
// No p_op_id in the RPC: a retry may repeat the change.
const WRITE_ONCE = { ...WRITE, idempotentHint: false };
// The risky-but-included tools from the plan.
const RISKY = { ...WRITE, destructiveHint: true };
const RISKY_ONCE = { ...RISKY, idempotentHint: false };

// --- Helpers ---------------------------------------------------------------

export class ToolError extends Error {}

function check({ data, error }) {
  if (error) throw new ToolError(error.message || 'The database refused the request');
  return data;
}

async function rpc(ctx, name, params) {
  return check(await ctx.db.rpc(name, params));
}

const orNull = (value) => (value === undefined ? null : value);

function written(summary, extra = {}) {
  return { summary, ...extra };
}

// Puts a photo in the app's photo storage (R2, same rules as the app's
// uploads through /api/photos) and returns its storage path. The file name
// comes from the opId, so a retry rewrites the same file. Task and issue
// photos go under the task's folder; item photos under `inventory`, the only
// folder the database accepts for them (private.is_valid_inventory_image_path).
async function uploadPhoto(ctx, { farmId, taskId, folder = taskId, photo, opId: op }) {
  let bytes;
  try {
    const raw = atob(photo.base64.replace(/^data:[^,]*,/, '').replace(/\s+/g, ''));
    bytes = Uint8Array.from(raw, (char) => char.charCodeAt(0));
  } catch {
    throw new ToolError('The photo is not valid base64');
  }
  const extension = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp' }[
    photo.contentType
  ];
  const path = `${ctx.userId}/${farmId}/${folder}/mcp-${op}.${extension}`;
  const origin = new URL(ctx.env.MCP_PUBLIC_URL).origin;
  const response = await handlePhotoRequest(
    new Request(`${origin}/api/photos/object/${path}`, {
      method: 'PUT',
      headers: {
        Authorization: `Bearer ${ctx.token}`,
        'Content-Type': photo.contentType,
      },
      body: bytes,
    }),
    ctx.env,
    { fetch: ctx.fetch },
  );
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new ToolError(`The photo could not be stored (${body.error ?? response.status})`);
  }
  return path;
}

async function taskFarm(ctx, taskId) {
  const row = check(
    await ctx.db.from('tasks').select('id, farm_id').eq('id', taskId).maybeSingle(),
  );
  if (!row) throw new ToolError('Task not found');
  return row.farm_id;
}

// --- Read tools ------------------------------------------------------------

const readTools = [
  {
    name: 'list_farms',
    title: 'List my farms',
    description:
      'The farms you belong to, your role on each, and the people on each farm you are allowed to see (ids for assigning work).',
    inputSchema: {},
    annotations: READ,
    async run(ctx) {
      const mine = check(
        await ctx.db
          .from('farm_memberships')
          .select('role, farm:farms(id, name, code, timezone, total_area_m2, trees_per_feddan)')
          .eq('profile_id', ctx.userId)
          .eq('is_active', true),
      );
      const farmIds = mine.map((m) => m.farm?.id).filter(Boolean);
      const members = farmIds.length
        ? check(
            await ctx.db
              .from('farm_memberships')
              .select('farm_id, role, profile_id, profile:profiles(full_name)')
              .in('farm_id', farmIds)
              .eq('is_active', true),
          )
        : [];
      return mine.map((m) => ({
        ...m.farm,
        myRole: m.role,
        members: members
          .filter((member) => member.farm_id === m.farm?.id)
          .map((member) => ({
            profileId: member.profile_id,
            name: member.profile?.full_name ?? null,
            role: member.role,
          })),
      }));
    },
  },
  {
    name: 'list_sections',
    title: 'List sections and irrigation zones',
    description: "A farm's sections and the irrigation zones (valves) in each.",
    inputSchema: { farmId: id(), includeInactive: z.boolean().default(false) },
    annotations: READ,
    async run(ctx, a) {
      let q = ctx.db
        .from('farm_sections')
        .select(
          'id, code, name, sort_order, area_m2, notes, is_active, irrigation_zones(id, code, name, valve_code, is_active)',
        )
        .eq('farm_id', a.farmId)
        .order('sort_order', { ascending: true });
      if (!a.includeInactive) q = q.eq('is_active', true);
      return check(await q);
    },
  },
  {
    name: 'find_tree',
    title: 'Find trees',
    description:
      'Find palm trees by tree code (for example TREE-A-001), by section with row and tree number, or by the token in a tree QR code.',
    inputSchema: {
      farmId: id().optional(),
      treeCode: shortText(60).optional(),
      sectionId: id().optional(),
      rowNumber: z.number().int().min(0).optional(),
      treeNumber: z.number().int().min(0).optional(),
      qrToken: id().optional().describe('The token printed in a tree QR code'),
      limit: limit(),
    },
    annotations: READ,
    async run(ctx, a) {
      if (a.qrToken) return rpc(ctx, 'scan_tree_by_qr', { p_qr_token: a.qrToken });
      if (!a.farmId && !a.sectionId && !a.treeCode) {
        throw new ToolError('Give a farmId, a sectionId, a treeCode or a qrToken');
      }
      let q = ctx.db
        .from('trees')
        .select(
          'id, farm_id, section_id, irrigation_zone_id, tree_code, row_number, tree_number, type, health_status, grade, planted_on, latitude, longitude, last_inspected_at, notes, is_active',
        )
        .order('tree_code', { ascending: true })
        .limit(a.limit);
      if (a.farmId) q = q.eq('farm_id', a.farmId);
      if (a.sectionId) q = q.eq('section_id', a.sectionId);
      if (a.treeCode) q = q.ilike('tree_code', a.treeCode.replace(/[%_\\]/g, '\\$&'));
      if (a.rowNumber != null) q = q.eq('row_number', a.rowNumber);
      if (a.treeNumber != null) q = q.eq('tree_number', a.treeNumber);
      return check(await q);
    },
  },
  {
    name: 'get_tree_offshoots',
    title: 'Get offshoot counts',
    description: 'The latest offshoot count of each tree on a farm, or of one tree.',
    inputSchema: { farmId: id(), treeId: id().optional(), limit: limit() },
    annotations: READ,
    async run(ctx, a) {
      const rows = await rpc(ctx, 'get_tree_offshoots', { p_farm_id: a.farmId });
      const filtered = a.treeId ? rows.filter((row) => row.tree_id === a.treeId) : rows;
      return { total: filtered.length, rows: filtered.slice(0, a.limit) };
    },
  },
  {
    name: 'get_tree_offshoot_history',
    title: 'Get offshoot count history',
    description:
      "Every offshoot count of one tree, newest first: the count, when, who counted, and the inspection it came from (its section and date), or none for a count from the tree's Edit form.",
    inputSchema: { treeId: id(), limit: limit() },
    annotations: READ,
    async run(ctx, a) {
      const rows = await rpc(ctx, 'get_tree_offshoot_history', { p_tree_id: a.treeId });
      return { total: rows.length, rows: rows.slice(0, a.limit) };
    },
  },
  {
    name: 'get_tree_photos',
    title: 'List tree photos',
    description:
      "The photos recorded for a tree (from issues and tasks): when, by whom, and the caption. Images themselves aren't returned.",
    inputSchema: { treeId: id() },
    annotations: READ,
    async run(ctx, a) {
      return rpc(ctx, 'get_tree_photos', { p_tree_id: a.treeId });
    },
  },
  {
    name: 'list_tree_issues',
    title: 'List tree issues',
    description:
      'Reported tree issues on a farm (irrigation, drippers, weeds, pests, palm weevil and more). managerView lists every issue with who it is assigned to (owners and engineers); otherwise the issue summaries you may see.',
    inputSchema: {
      farmId: id(),
      managerView: z.boolean().default(false),
      issueType: z.enum(ENUMS.issueTypeFilter).optional(),
      severity: z.enum(ENUMS.priority).optional(),
      status: z.enum(ENUMS.issueStatus).optional(),
      onlyUnclaimed: z.boolean().default(false),
      limit: limit(),
    },
    annotations: READ,
    async run(ctx, a) {
      let rows = a.managerView
        ? await rpc(ctx, 'list_manager_tree_issues', { p_farm_id: a.farmId })
        : await rpc(ctx, 'list_tree_issue_summaries', {
            p_farm_id: a.farmId,
            p_issue_type: orNull(a.issueType),
            p_severity: orNull(a.severity),
            p_only_unclaimed: a.onlyUnclaimed,
          });
      if (a.managerView) {
        if (a.issueType) rows = rows.filter((r) => r.issue_type === a.issueType);
        if (a.severity) rows = rows.filter((r) => r.severity === a.severity);
        if (a.onlyUnclaimed) rows = rows.filter((r) => !r.is_claimed);
      }
      if (a.status) rows = rows.filter((r) => r.status === a.status);
      return { total: rows.length, rows: rows.slice(0, a.limit) };
    },
  },
  {
    name: 'get_tree_issue',
    title: 'Get a tree issue',
    description: 'One tree issue with its history, photos, claims and linked tasks.',
    inputSchema: { treeIssueId: id() },
    annotations: READ,
    async run(ctx, a) {
      return rpc(ctx, 'get_tree_issue_details', { p_tree_issue_id: a.treeIssueId });
    },
  },
  {
    name: 'list_tasks',
    title: 'List tasks',
    description: 'Farm tasks with their assignees, newest scheduled first.',
    inputSchema: {
      farmId: id(),
      status: z.array(z.enum(ENUMS.taskStatus)).optional(),
      taskType: z.enum(ENUMS.taskType).optional(),
      sectionId: id().optional(),
      assigneeProfileId: id().optional(),
      scheduledFrom: date().optional(),
      scheduledTo: date().optional(),
      limit: limit(),
    },
    annotations: READ,
    async run(ctx, a) {
      const assignments = a.assigneeProfileId
        ? 'task_assignments!inner(assignee_profile_id, is_active)'
        : 'task_assignments(assignee_profile_id, is_active)';
      let q = ctx.db
        .from('tasks')
        .select(
          `id, farm_id, section_id, irrigation_zone_id, tree_id, related_tree_issue_id, task_type, title, priority, status, scheduled_for, planned_start_time, planned_duration_minutes, due_at, requires_engineer_review, completed_at, created_at, ${assignments}`,
        )
        .eq('farm_id', a.farmId)
        .order('scheduled_for', { ascending: false, nullsFirst: false })
        .order('created_at', { ascending: false })
        .limit(a.limit);
      if (a.status?.length) q = q.in('status', a.status);
      if (a.taskType) q = q.eq('task_type', a.taskType);
      if (a.sectionId) q = q.eq('section_id', a.sectionId);
      if (a.scheduledFrom) q = q.gte('scheduled_for', a.scheduledFrom);
      if (a.scheduledTo) q = q.lte('scheduled_for', a.scheduledTo);
      if (a.assigneeProfileId) {
        q = q
          .eq('task_assignments.assignee_profile_id', a.assigneeProfileId)
          .eq('task_assignments.is_active', true);
      }
      return check(await q);
    },
  },
  {
    name: 'get_task',
    title: 'Get a task',
    description: 'One task with its targets, assignees, activity log and photos.',
    inputSchema: { taskId: id() },
    annotations: READ,
    async run(ctx, a) {
      const row = check(
        await ctx.db
          .from('tasks')
          .select(
            '*, task_targets(section_id, irrigation_zone_id, tree_id), task_assignments(assignee_profile_id, is_active, assigned_at), task_activity_log(action, old_status, new_status, note, actor_profile_id, created_at), task_photos(id, storage_path, photo_type, caption, uploaded_by_profile_id, created_at)',
          )
          .eq('id', a.taskId)
          .order('created_at', { referencedTable: 'task_activity_log', ascending: true })
          .maybeSingle(),
      );
      if (!row) throw new ToolError('Task not found');
      return row;
    },
  },
  {
    name: 'list_inventory',
    title: 'List inventory',
    description:
      'Inventory items with stock and minimum stock, the categories, and the most recent stock movements.',
    inputSchema: {
      farmId: id(),
      includeInactive: z.boolean().default(false),
      recentTransactions: z.number().int().min(0).max(200).default(20),
    },
    annotations: READ,
    async run(ctx, a) {
      let items = ctx.db
        .from('inventory_items')
        .select(
          'id, category_id, name, description, unit, quantity, minimum_stock, attributes, image_path, is_active, updated_at',
        )
        .eq('farm_id', a.farmId)
        .order('name', { ascending: true });
      let categories = ctx.db
        .from('inventory_categories')
        .select('id, code, name, applies_to_operation, is_consumable, is_active')
        .eq('farm_id', a.farmId)
        .order('name', { ascending: true });
      if (!a.includeInactive) {
        items = items.eq('is_active', true);
        categories = categories.eq('is_active', true);
      }
      const transactions = a.recentTransactions
        ? check(
            await ctx.db
              .from('inventory_transactions')
              .select(
                'id, inventory_item_id, transaction_type, quantity_delta, resulting_quantity, task_id, actor_profile_id, note, created_at',
              )
              .eq('farm_id', a.farmId)
              .order('created_at', { ascending: false })
              .limit(a.recentTransactions),
          )
        : [];
      return {
        categories: check(await categories),
        items: check(await items),
        recentTransactions: transactions,
      };
    },
  },
  {
    name: 'check_plan_inventory',
    title: 'Check stock for a plan',
    description:
      "Whether there is enough stock for an operation plan's coming applications, day by day.",
    inputSchema: {
      operationPlanId: id(),
      horizonDays: z.number().int().min(1).max(366).default(30),
    },
    annotations: READ,
    async run(ctx, a) {
      return rpc(ctx, 'check_operation_plan_inventory', {
        p_operation_plan_id: a.operationPlanId,
        p_horizon_days: a.horizonDays,
      });
    },
  },
  {
    name: 'get_operations_calendar',
    title: 'Get the operations calendar',
    description:
      'Which operation plans run on which days between two dates, and the task each run created.',
    inputSchema: { farmId: id(), startDate: date(), endDate: date() },
    annotations: READ,
    async run(ctx, a) {
      if (a.endDate < a.startDate) throw new ToolError('endDate is before startDate');
      return rpc(ctx, 'get_operation_plan_calendar', {
        p_farm_id: a.farmId,
        p_start_date: a.startDate,
        p_end_date: a.endDate,
      });
    },
  },
  {
    name: 'list_operation_plans',
    title: 'List operation plans',
    description:
      'Irrigation, fertilization, weed, pest and disease plans with their schedule, targets and latest runs.',
    inputSchema: {
      farmId: id(),
      status: z.array(z.enum(ENUMS.planStatus)).optional(),
      recentRuns: z.number().int().min(0).max(50).default(5),
    },
    annotations: READ,
    async run(ctx, a) {
      let q = ctx.db
        .from('operation_plans')
        .select(
          '*, operation_plan_targets(id, section_id, irrigation_zone_id, tree_id, is_active), operation_plan_runs(operation_date, generated_task_id, blocked_reason, generated_at)',
        )
        .eq('farm_id', a.farmId)
        .order('created_at', { ascending: false })
        .order('operation_date', { referencedTable: 'operation_plan_runs', ascending: false })
        .limit(a.recentRuns || 1, { referencedTable: 'operation_plan_runs' });
      if (a.status?.length) q = q.in('status', a.status);
      const rows = check(await q);
      if (!a.recentRuns) for (const row of rows) row.operation_plan_runs = [];
      return rows;
    },
  },
  {
    name: 'get_owner_dashboard',
    title: 'Get the owner dashboard',
    description:
      'The owner dashboard: task progress, open issues, tree health and alerts for a period, for the farm or one section.',
    inputSchema: {
      farmId: id(),
      periodDays: z.number().int().min(1).max(366).default(7),
      sectionId: id().optional(),
    },
    annotations: READ,
    async run(ctx, a) {
      return rpc(ctx, 'get_owner_dashboard', {
        p_farm_id: a.farmId,
        p_section_id: orNull(a.sectionId),
        p_period_days: a.periodDays,
      });
    },
  },
  {
    name: 'list_inspections',
    title: 'List inspections',
    description:
      'Section inspections and their progress. Give inspectionSessionId to get one inspection with every tree on its route and what was observed.',
    inputSchema: {
      farmId: id(),
      inspectionSessionId: id().optional(),
      status: z.array(z.enum(ENUMS.inspectionStatus)).optional(),
      limit: limit(),
    },
    annotations: READ,
    async run(ctx, a) {
      let q = ctx.db
        .from('inspection_sessions')
        .select(
          'id, section_id, task_id, inspector_profile_id, created_by_profile_id, status, total_stations, total_trees, inspected_trees, requires_issue_photo, started_at, paused_at, submitted_at, created_at',
        )
        .eq('farm_id', a.farmId)
        .order('created_at', { ascending: false })
        .limit(a.limit);
      if (a.inspectionSessionId) q = q.eq('id', a.inspectionSessionId);
      if (a.status?.length) q = q.in('status', a.status);
      const sessions = check(await q);
      if (!a.inspectionSessionId || sessions.length === 0) return sessions;
      const [items, observations] = await Promise.all([
        ctx.db
          .from('inspection_session_items')
          .select(
            'tree_id, tree_code, sequence_index, station_index, side, status, no_new_issue_found, notes, observed_at',
          )
          .eq('session_id', a.inspectionSessionId)
          .order('sequence_index', { ascending: true }),
        ctx.db
          .from('inspection_issue_observations')
          .select(
            'item_id, tree_issue_id, issue_type, outcome, observed_severity, severity_changed, notes, observed_at',
          )
          .eq('session_id', a.inspectionSessionId),
      ]);
      return { ...sessions[0], items: check(items), observations: check(observations) };
    },
  },
  {
    name: 'list_planting_pits',
    title: 'List planting pits',
    description: 'Planting pits for new palms, by section and status.',
    inputSchema: {
      farmId: id(),
      sectionId: id().optional(),
      status: z.array(z.enum(ENUMS.pitStatus)).optional(),
      limit: limit(),
    },
    annotations: READ,
    async run(ctx, a) {
      let q = ctx.db
        .from('planting_pits')
        .select(
          'id, section_id, irrigation_zone_id, pit_code, row_number, pit_number, latitude, longitude, planned_for, status, notes, updated_at',
        )
        .eq('farm_id', a.farmId)
        .order('pit_code', { ascending: true })
        .limit(a.limit);
      if (a.sectionId) q = q.eq('section_id', a.sectionId);
      if (a.status?.length) q = q.in('status', a.status);
      return check(await q);
    },
  },
  {
    name: 'list_notifications',
    title: 'List my notifications',
    description: 'Your notifications in the app, newest first.',
    inputSchema: { unreadOnly: z.boolean().default(true), limit: limit() },
    annotations: READ,
    async run(ctx, a) {
      let q = ctx.db
        .from('notifications')
        .select(
          'id, farm_id, kind, task_id, tree_issue_id, operation_plan_id, inventory_item_id, data, urgent, read_at, created_at',
        )
        .eq('profile_id', ctx.userId)
        .order('created_at', { ascending: false })
        .limit(a.limit);
      if (a.unreadOnly) q = q.is('read_at', null);
      return check(await q);
    },
  },
];

// --- Write tools -----------------------------------------------------------

const writeTools = [
  // Tasks
  {
    name: 'create_farm_task',
    title: 'Create a farm task',
    description:
      'Create a task (owner or agricultural engineer). Give one place (sectionId, irrigationZoneId or treeId) or several targets.',
    inputSchema: {
      farmId: id(),
      taskType: z.enum(ENUMS.taskType),
      title: shortText(),
      description: longText().optional(),
      sectionId: id().optional(),
      irrigationZoneId: id().optional(),
      treeId: id().optional(),
      targets: z.array(targetInput()).max(500).optional(),
      scheduledFor: date().optional(),
      plannedStartTime: time().optional(),
      plannedDurationMinutes: z.number().int().min(1).max(1440).optional(),
      dueAt: dateTime().optional(),
      priority: z.enum(ENUMS.priority).default('medium'),
      instructions: z.record(z.string(), z.unknown()).optional(),
      requiresEngineerReview: z.boolean().default(false),
      relatedTreeIssueId: id().optional(),
      assigneeProfileIds: z.array(id()).max(50).default([]),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const taskId = await rpc(ctx, 'create_farm_task', {
        p_farm_id: a.farmId,
        p_task_type: a.taskType,
        p_title: a.title,
        p_description: orNull(a.description),
        p_section_id: orNull(a.sectionId),
        p_irrigation_zone_id: orNull(a.irrigationZoneId),
        p_tree_id: orNull(a.treeId),
        p_scheduled_for: orNull(a.scheduledFor),
        p_planned_start_time: orNull(a.plannedStartTime),
        p_planned_duration_minutes: orNull(a.plannedDurationMinutes),
        p_due_at: orNull(a.dueAt),
        p_priority: a.priority,
        p_instructions: a.instructions ?? {},
        p_requires_engineer_review: a.requiresEngineerReview,
        p_related_tree_issue_id: orNull(a.relatedTreeIssueId),
        p_assignee_profile_ids: a.assigneeProfileIds,
        p_op_id: a.opId,
        p_targets: orNull(toTargets(a.targets)),
      });
      return written(`Created ${a.taskType} task "${a.title}".`, { taskId });
    },
  },
  {
    name: 'assign_task',
    title: 'Assign a task',
    description:
      'Set who a task is assigned to. People no longer on the list are marked inactive, not removed.',
    inputSchema: { taskId: id(), assigneeProfileIds: z.array(id()).max(50), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'set_task_assignments', {
        p_task_id: a.taskId,
        p_assignee_profile_ids: a.assigneeProfileIds,
        p_op_id: a.opId,
      });
      return written(`Task assigned to ${a.assigneeProfileIds.length} people.`, { taskId: a.taskId });
    },
  },
  {
    name: 'start_task',
    title: 'Start a task',
    description: 'Mark a task you are assigned to as started.',
    inputSchema: { taskId: id(), note: longText(1000).optional(), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'start_assigned_task', {
        p_task_id: a.taskId,
        p_note: orNull(a.note),
        p_op_id: a.opId,
      });
      return written('Task started.', { taskId: a.taskId });
    },
  },
  {
    name: 'complete_task',
    title: 'Complete a task',
    description:
      'Mark field work as done. Normally the person who did the work confirms it, so only use this when they asked.',
    inputSchema: {
      taskId: id(),
      note: longText(1000).optional(),
      requiresEngineerReview: z.boolean().default(false),
      opId: opId(),
    },
    annotations: RISKY,
    async run(ctx, a) {
      await rpc(ctx, 'complete_task', {
        p_task_id: a.taskId,
        p_note: orNull(a.note),
        p_requires_engineer_review: a.requiresEngineerReview,
        p_op_id: a.opId,
      });
      return written('Task completed.', { taskId: a.taskId });
    },
  },
  {
    name: 'cancel_tasks',
    title: 'Cancel tasks',
    description:
      'Cancel tasks that are not done yet (owner or agricultural engineer), with a short reason. The people on them are told. Nothing is deleted: the task stays readable and the owner can restore it in the app. Only use this when the person asked to cancel those tasks.',
    inputSchema: {
      taskIds: z.array(id()).min(1).max(100),
      reason: longText(500),
      opId: opId(),
    },
    annotations: RISKY,
    async run(ctx, a) {
      const count = await rpc(ctx, 'cancel_tasks', {
        p_task_ids: a.taskIds,
        p_reason: a.reason,
        p_op_id: a.opId,
      });
      return written(`${count} task(s) cancelled.`, { taskIds: a.taskIds, cancelled: count });
    },
  },
  {
    name: 'review_task',
    title: 'Review a task',
    description: 'Engineer review of a completed task: approve, return for correction, or ask for follow-up.',
    inputSchema: {
      taskId: id(),
      decision: z.enum(ENUMS.reviewDecision),
      notes: longText().optional(),
      photo: photoInput().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const photoPath = a.photo
        ? await uploadPhoto(ctx, {
            farmId: await taskFarm(ctx, a.taskId),
            taskId: a.taskId,
            photo: a.photo,
            opId: a.opId,
          })
        : null;
      const reviewId = await rpc(ctx, 'review_task', {
        p_task_id: a.taskId,
        p_decision: a.decision,
        p_notes: orNull(a.notes),
        p_photo_storage_path: photoPath,
        p_op_id: a.opId,
      });
      return written(`Task reviewed: ${a.decision}.`, { reviewId, taskId: a.taskId });
    },
  },
  {
    name: 'add_task_photo',
    title: 'Add a photo to a task',
    description: 'Attach a photo to a task. Works only when you have the image itself as data.',
    inputSchema: {
      taskId: id(),
      photo: photoInput(),
      photoType: z.enum(ENUMS.photoType).default('evidence'),
      caption: longText(500).optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const path = await uploadPhoto(ctx, {
        farmId: await taskFarm(ctx, a.taskId),
        taskId: a.taskId,
        photo: a.photo,
        opId: a.opId,
      });
      const photoId = await rpc(ctx, 'add_task_photo', {
        p_task_id: a.taskId,
        p_storage_path: path,
        p_photo_type: a.photoType,
        p_caption: orNull(a.caption),
      });
      return written('Photo added to the task.', { photoId, taskId: a.taskId });
    },
  },
  {
    name: 'stop_weed_follow_ups',
    title: 'Stop weed follow-ups',
    description: 'Stop the repeating follow-up tasks for a harmful weed case.',
    inputSchema: { taskId: id(), opId: opId() },
    annotations: RISKY,
    async run(ctx, a) {
      await rpc(ctx, 'stop_weed_follow_ups', { p_task_id: a.taskId });
      return written('Weed follow-ups stopped.', { taskId: a.taskId });
    },
  },
  {
    name: 'reverse_task_inventory',
    title: "Reverse a task's stock use",
    description:
      'Put the stock a task used back into inventory, as a reversal entry (nothing is deleted).',
    inputSchema: { taskId: id(), note: longText(1000).optional(), opId: opId() },
    annotations: RISKY,
    async run(ctx, a) {
      const restored = await rpc(ctx, 'reverse_task_inventory', {
        p_task_id: a.taskId,
        p_note: orNull(a.note),
        p_op_id: a.opId,
      });
      return written(`Stock use reversed (${restored} returned).`, { taskId: a.taskId, restored });
    },
  },

  // Tree issues
  {
    name: 'report_tree_issue',
    title: 'Report a tree issue',
    description:
      'Report a problem on one tree. This also creates the task to deal with it. Add a photo only when you have the image itself.',
    inputSchema: {
      treeId: id(),
      issueType: z.enum(ENUMS.issueType),
      severity: z.enum(ENUMS.priority),
      description: longText().optional(),
      photo: photoInput().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const rows = await rpc(ctx, 'report_tree_issue', {
        p_tree_id: a.treeId,
        p_issue_type: a.issueType,
        p_severity: a.severity,
        p_description: orNull(a.description),
        p_photo_storage_path: null,
        p_op_id: a.opId,
      });
      const row = Array.isArray(rows) ? rows[0] : rows;
      const result = { treeIssueId: row?.tree_issue_id, taskId: row?.task_id };
      if (a.photo && row?.task_id) {
        // As the app does: the photo goes under the new task, then onto the issue.
        const farmId = await taskFarm(ctx, row.task_id);
        const path = await uploadPhoto(ctx, {
          farmId,
          taskId: row.task_id,
          photo: a.photo,
          opId: a.opId,
        });
        result.photoId = await rpc(ctx, 'add_tree_issue_photo', {
          p_tree_issue_id: row.tree_issue_id,
          p_storage_path: path,
          p_caption: null,
        });
      }
      return written(`Reported ${a.issueType} (${a.severity}).`, result);
    },
  },
  {
    name: 'add_tree_issue_photo',
    title: 'Add a photo to a tree issue',
    description: 'Attach a photo to a tree issue. Works only when you have the image itself as data.',
    inputSchema: {
      treeIssueId: id(),
      photo: photoInput(),
      caption: longText(500).optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const issue = check(
        await ctx.db
          .from('tree_issues')
          .select('id, farm_id, linked_task_id')
          .eq('id', a.treeIssueId)
          .maybeSingle(),
      );
      if (!issue) throw new ToolError('Tree issue not found');
      if (!issue.linked_task_id) throw new ToolError('This issue has no task to keep the photo under');
      const path = await uploadPhoto(ctx, {
        farmId: issue.farm_id,
        taskId: issue.linked_task_id,
        photo: a.photo,
        opId: a.opId,
      });
      const photoId = await rpc(ctx, 'add_tree_issue_photo', {
        p_tree_issue_id: a.treeIssueId,
        p_storage_path: path,
        p_caption: orNull(a.caption),
      });
      return written('Photo added to the issue.', { photoId, treeIssueId: a.treeIssueId });
    },
  },
  {
    name: 'claim_tree_issue',
    title: 'Claim a tree issue',
    description: 'Take an open tree issue to fix it yourself.',
    inputSchema: { treeIssueId: id(), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      const taskId = await rpc(ctx, 'claim_tree_issue', {
        p_tree_issue_id: a.treeIssueId,
        p_op_id: a.opId,
      });
      return written('Issue claimed.', { treeIssueId: a.treeIssueId, taskId });
    },
  },
  {
    name: 'assign_tree_issue',
    title: 'Assign a tree issue',
    description: 'Give a tree issue to a worker to fix.',
    inputSchema: {
      treeIssueId: id(),
      assigneeProfileId: id(),
      requiresEngineerReview: z.boolean().default(true),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const taskId = await rpc(ctx, 'assign_tree_issue', {
        p_tree_issue_id: a.treeIssueId,
        p_assignee_profile_id: a.assigneeProfileId,
        p_requires_engineer_review: a.requiresEngineerReview,
        p_op_id: a.opId,
      });
      return written('Issue assigned.', { treeIssueId: a.treeIssueId, taskId });
    },
  },
  {
    name: 'change_issue_severity',
    title: 'Change issue severity',
    description: "Change a tree issue's severity.",
    inputSchema: {
      treeIssueId: id(),
      severity: z.enum(ENUMS.priority),
      notes: longText().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'change_tree_issue_severity', {
        p_tree_issue_id: a.treeIssueId,
        p_severity: a.severity,
        p_notes: orNull(a.notes),
        p_op_id: a.opId,
      });
      return written(`Severity set to ${a.severity}.`, { treeIssueId: a.treeIssueId });
    },
  },
  {
    name: 'create_issue_fix_task',
    title: 'Create a fix task for issues',
    description: 'Create one task for a worker to fix one or more tree issues.',
    inputSchema: {
      treeIssueIds: z.array(id()).min(1).max(200),
      assigneeProfileId: id(),
      title: shortText(),
      scheduledFor: date().optional(),
      requiresEngineerReview: z.boolean().default(false),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const taskId = await rpc(ctx, 'create_issue_fix_task', {
        p_tree_issue_ids: a.treeIssueIds,
        p_assignee_profile_id: a.assigneeProfileId,
        p_title: a.title,
        p_scheduled_for: orNull(a.scheduledFor),
        p_requires_engineer_review: a.requiresEngineerReview,
        p_op_id: a.opId,
      });
      return written(`Created fix task "${a.title}" for ${a.treeIssueIds.length} issues.`, { taskId });
    },
  },
  {
    name: 'resolve_tree_issue',
    title: 'Resolve a tree issue',
    description: 'Record that an issue on a task was fixed.',
    inputSchema: {
      taskId: id(),
      treeIssueId: id(),
      notes: longText().optional(),
      photo: photoInput().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const photoPath = a.photo
        ? await uploadPhoto(ctx, {
            farmId: await taskFarm(ctx, a.taskId),
            taskId: a.taskId,
            photo: a.photo,
            opId: a.opId,
          })
        : null;
      await rpc(ctx, 'resolve_tree_issue', {
        p_task_id: a.taskId,
        p_tree_issue_id: a.treeIssueId,
        p_notes: orNull(a.notes),
        p_photo_storage_path: photoPath,
        p_op_id: a.opId,
      });
      return written('Issue fix recorded.', { treeIssueId: a.treeIssueId, taskId: a.taskId });
    },
  },
  {
    name: 'mark_issue_unable_to_fix',
    title: 'Mark an issue unable to fix',
    description: 'Record why an issue on a task could not be fixed.',
    inputSchema: {
      taskId: id(),
      treeIssueId: id(),
      reason: z.enum(ENUMS.unableReason),
      notes: longText().optional(),
      photo: photoInput().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const photoPath = a.photo
        ? await uploadPhoto(ctx, {
            farmId: await taskFarm(ctx, a.taskId),
            taskId: a.taskId,
            photo: a.photo,
            opId: a.opId,
          })
        : null;
      await rpc(ctx, 'mark_tree_issue_unable_to_fix', {
        p_task_id: a.taskId,
        p_tree_issue_id: a.treeIssueId,
        p_reason: a.reason,
        p_notes: orNull(a.notes),
        p_op_id: a.opId,
        p_photo_storage_path: photoPath,
      });
      return written(`Issue marked unable to fix (${a.reason}).`, { treeIssueId: a.treeIssueId });
    },
  },
  {
    name: 'dismiss_tree_issue',
    title: 'Dismiss a tree issue',
    description: 'Close a tree issue without a fix (for example, reported by mistake). Notes are required.',
    inputSchema: { treeIssueId: id(), notes: shortText(2000), opId: opId() },
    annotations: RISKY,
    async run(ctx, a) {
      await rpc(ctx, 'dismiss_tree_issue', {
        p_tree_issue_id: a.treeIssueId,
        p_notes: a.notes,
        p_op_id: a.opId,
      });
      return written('Issue dismissed.', { treeIssueId: a.treeIssueId });
    },
  },

  // Trees
  {
    name: 'set_tree_health',
    title: 'Set tree health',
    description: "Set a tree's health status.",
    inputSchema: {
      treeId: id(),
      health: z.enum(ENUMS.health),
      observedAt: dateTime().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'set_tree_health', {
        p_tree_id: a.treeId,
        p_health: a.health,
        p_observed_at: orNull(a.observedAt),
        p_op_id: a.opId,
      });
      return written(`Tree health set to ${a.health}.`, { treeId: a.treeId });
    },
  },
  {
    name: 'set_tree_grade',
    title: 'Set tree grade',
    description: "Set a tree's grade, from very_weak to excellent.",
    inputSchema: {
      treeId: id(),
      grade: z.enum(ENUMS.grade),
      inspectionSessionId: id().optional(),
      observedAt: dateTime().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'set_tree_grade', {
        p_tree_id: a.treeId,
        p_grade: a.grade,
        p_session_id: orNull(a.inspectionSessionId),
        p_observed_at: orNull(a.observedAt),
        p_op_id: a.opId,
      });
      return written(`Tree grade set to ${a.grade}.`, { treeId: a.treeId });
    },
  },
  {
    name: 'set_tree_offshoots',
    title: 'Set offshoot count',
    description: 'Record how many offshoots a tree has.',
    inputSchema: {
      treeId: id(),
      count: z.number().int().min(0).max(1000),
      countedAt: dateTime().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'set_tree_offshoots', {
        p_tree_id: a.treeId,
        p_count: a.count,
        p_counted_at: orNull(a.countedAt),
        p_op_id: a.opId,
      });
      return written(`Offshoot count set to ${a.count}.`, { treeId: a.treeId });
    },
  },

  // Inspections
  {
    name: 'create_section_inspection',
    title: 'Create a section inspection',
    description:
      "Plan an inspection of a whole section for an inspector. The walking route is built from the section's trees the same way the app builds it.",
    inputSchema: {
      sectionId: id(),
      inspectorProfileId: id(),
      title: shortText(),
      scheduledFor: date().optional(),
      priority: z.enum(ENUMS.priority).default('medium'),
      requiresEngineerReview: z.boolean().default(true),
      requiresIssuePhoto: z.boolean().default(false),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const section = check(
        await ctx.db.from('farm_sections').select('id, code').eq('id', a.sectionId).maybeSingle(),
      );
      if (!section) throw new ToolError('Section not found');
      const trees = [];
      const page = 1000;
      for (let from = 0; ; from += page) {
        const rows = check(
          await ctx.db
            .from('trees')
            .select('id, section_id, tree_code, row_number, tree_number, latitude, longitude, is_active')
            .eq('section_id', a.sectionId)
            .eq('is_active', true)
            .order('id', { ascending: true })
            .range(from, from + page - 1),
        );
        trees.push(...rows);
        if (rows.length < page) break;
      }
      let planned;
      try {
        planned = planInspectionRoute({ sectionId: section.id, sectionCode: section.code, trees });
      } catch (error) {
        if (error instanceof InspectionRouteError) throw new ToolError(error.message);
        throw error;
      }
      const rows = await rpc(ctx, 'create_section_inspection', {
        p_section_id: a.sectionId,
        p_inspector_profile_id: a.inspectorProfileId,
        p_title: a.title,
        p_route: planned.route,
        p_scheduled_for: orNull(a.scheduledFor),
        p_priority: a.priority,
        p_requires_engineer_review: a.requiresEngineerReview,
        p_requires_issue_photo: a.requiresIssuePhoto,
        p_route_version: planned.routeVersion,
        p_op_id: a.opId,
      });
      const row = Array.isArray(rows) ? rows[0] : rows;
      return written(`Inspection "${a.title}" created for ${trees.length} trees.`, {
        inspectionSessionId: row?.inspection_session_id,
        taskId: row?.task_id,
      });
    },
  },
  {
    name: 'approve_inspection_review',
    title: 'Approve an inspection review',
    description:
      "Engineer approval of a submitted inspection, with corrections per issue (dismiss, change severity or type), and the water and weed follow-up tasks' titles and date.",
    inputSchema: {
      taskId: id().describe("The inspection's task id"),
      decisions: z
        .array(
          z.object({
            issueId: id(),
            dismiss: z.boolean().optional(),
            severity: z.enum(ENUMS.priority).optional(),
            type: z.enum(ENUMS.issueType).optional(),
          }),
        )
        .max(1000)
        .default([]),
      scheduledFor: date().optional(),
      waterTitle: shortText().optional(),
      weedTitle: shortText().optional(),
      notes: longText().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const result = await rpc(ctx, 'approve_inspection_review', {
        p_task_id: a.taskId,
        p_decisions: a.decisions.map((d) => ({
          issue_id: d.issueId,
          ...(d.dismiss != null && { dismiss: d.dismiss }),
          ...(d.severity && { severity: d.severity }),
          ...(d.type && { type: d.type }),
        })),
        p_scheduled_for: orNull(a.scheduledFor),
        p_water_title: orNull(a.waterTitle),
        p_weed_title: orNull(a.weedTitle),
        p_notes: orNull(a.notes),
        p_op_id: a.opId,
      });
      return written('Inspection review approved.', { taskId: a.taskId, result });
    },
  },

  // Operation plans
  {
    name: 'create_operation_plan',
    title: 'Create an operation plan',
    description:
      'Create a repeating irrigation, fertilization, weed, pest or disease plan that generates tasks. Targets: sections, irrigation zones or trees; an empty target {} means the whole farm.',
    inputSchema: {
      farmId: id(),
      operationType: z.enum(ENUMS.planType),
      title: shortText(),
      scheduleType: z.enum(ENUMS.scheduleType),
      startsOn: date(),
      description: longText().optional(),
      status: z.enum(ENUMS.planStatus).default('draft'),
      endsOn: date().optional(),
      scheduledStartTime: time().optional(),
      plannedDurationMinutes: z.number().int().min(1).max(1440).optional(),
      // ISO weekdays, as the database checks: 1 Monday ... 7 Sunday.
      daysOfWeek: z.array(z.number().int().min(1).max(7)).max(7).optional(),
      repeatEvery: z.number().int().min(1).max(52).default(1),
      instructions: z.record(z.string(), z.unknown()).optional(),
      targets: z.array(targetInput()).min(1).max(500).default([{}]),
      inventoryItemId: id().optional(),
      applicationMethod: z.enum(ENUMS.applicationMethod).optional(),
      applicationRate: z.number().positive().optional(),
      rateBasis: z.enum(ENUMS.rateBasis).optional(),
      rateUnit: z.enum(ENUMS.unit).optional(),
      defaultAssigneeProfileIds: z.array(id()).max(50).default([]),
      taskGrouping: z.enum(['per_target', 'combined']).default('per_target'),
      opId: opId(),
    },
    annotations: WRITE_ONCE,
    async run(ctx, a) {
      const planId = await rpc(ctx, 'create_operation_plan', {
        p_farm_id: a.farmId,
        p_operation_type: a.operationType,
        p_title: a.title,
        p_schedule_type: a.scheduleType,
        p_starts_on: a.startsOn,
        p_description: orNull(a.description),
        p_status: a.status,
        p_ends_on: orNull(a.endsOn),
        p_scheduled_start_time: orNull(a.scheduledStartTime),
        p_planned_duration_minutes: orNull(a.plannedDurationMinutes),
        p_days_of_week: orNull(a.daysOfWeek),
        p_instructions: a.instructions ?? {},
        p_targets: toTargets(a.targets),
        p_inventory_item_id: orNull(a.inventoryItemId),
        p_application_method: orNull(a.applicationMethod),
        p_application_rate: orNull(a.applicationRate),
        p_rate_basis: orNull(a.rateBasis),
        p_rate_unit: orNull(a.rateUnit),
        p_default_assignee_profile_ids: a.defaultAssigneeProfileIds,
        p_task_grouping: a.taskGrouping,
        p_repeat_every: a.repeatEvery,
      });
      return written(`Created ${a.operationType} plan "${a.title}" (${a.status}).`, {
        operationPlanId: planId,
      });
    },
  },
  {
    name: 'update_operation_plan',
    title: 'Update an operation plan',
    description:
      "Change an operation plan's schedule, status, product or assignees. Its targets can't be changed here. Give only the fields to change; use the clear flags to empty a field.",
    inputSchema: {
      operationPlanId: id(),
      title: shortText().optional(),
      description: longText().optional(),
      status: z.enum(ENUMS.planStatus).optional(),
      scheduleType: z.enum(ENUMS.scheduleType).optional(),
      startsOn: date().optional(),
      endsOn: date().optional(),
      scheduledStartTime: time().optional(),
      plannedDurationMinutes: z.number().int().min(1).max(1440).optional(),
      // ISO weekdays, as the database checks: 1 Monday ... 7 Sunday.
      daysOfWeek: z.array(z.number().int().min(1).max(7)).max(7).optional(),
      repeatEvery: z.number().int().min(1).max(52).optional(),
      instructions: z.record(z.string(), z.unknown()).optional(),
      inventoryItemId: id().optional(),
      applicationMethod: z.enum(ENUMS.applicationMethod).optional(),
      applicationRate: z.number().positive().optional(),
      rateBasis: z.enum(ENUMS.rateBasis).optional(),
      rateUnit: z.enum(ENUMS.unit).optional(),
      defaultAssigneeProfileIds: z.array(id()).max(50).optional(),
      taskGrouping: z.enum(['per_target', 'combined']).optional(),
      clearDescription: z.boolean().default(false),
      clearEndsOn: z.boolean().default(false),
      clearScheduledStartTime: z.boolean().default(false),
      clearPlannedDurationMinutes: z.boolean().default(false),
      clearDaysOfWeek: z.boolean().default(false),
      clearProduct: z.boolean().default(false),
      opId: opId(),
    },
    annotations: RISKY_ONCE,
    async run(ctx, a) {
      await rpc(ctx, 'update_operation_plan', {
        p_operation_plan_id: a.operationPlanId,
        p_title: orNull(a.title),
        p_description: orNull(a.description),
        p_status: orNull(a.status),
        p_schedule_type: orNull(a.scheduleType),
        p_starts_on: orNull(a.startsOn),
        p_ends_on: orNull(a.endsOn),
        p_scheduled_start_time: orNull(a.scheduledStartTime),
        p_planned_duration_minutes: orNull(a.plannedDurationMinutes),
        p_days_of_week: orNull(a.daysOfWeek),
        p_instructions: orNull(a.instructions),
        // Replacing targets removes the old ones, so it is never done here.
        p_replace_targets: false,
        p_targets: null,
        p_clear_description: a.clearDescription,
        p_clear_ends_on: a.clearEndsOn,
        p_clear_scheduled_start_time: a.clearScheduledStartTime,
        p_clear_planned_duration_minutes: a.clearPlannedDurationMinutes,
        p_clear_days_of_week: a.clearDaysOfWeek,
        p_inventory_item_id: orNull(a.inventoryItemId),
        p_application_method: orNull(a.applicationMethod),
        p_application_rate: orNull(a.applicationRate),
        p_rate_basis: orNull(a.rateBasis),
        p_rate_unit: orNull(a.rateUnit),
        p_clear_product: a.clearProduct,
        p_default_assignee_profile_ids: orNull(a.defaultAssigneeProfileIds),
        p_task_grouping: orNull(a.taskGrouping),
        p_repeat_every: orNull(a.repeatEvery),
      });
      return written('Operation plan updated.', { operationPlanId: a.operationPlanId });
    },
  },
  {
    name: 'generate_tasks_now',
    title: "Generate a day's tasks now",
    description:
      "Create one day's tasks from every active operation plan on the farm now, instead of waiting for the hourly run.",
    inputSchema: { farmId: id(), operationDate: date().optional(), opId: opId() },
    annotations: RISKY_ONCE,
    async run(ctx, a) {
      const count = await rpc(ctx, 'generate_farm_tasks_now', {
        p_farm_id: a.farmId,
        p_operation_date: orNull(a.operationDate),
      });
      return written(`Generated ${count} tasks.`, { generated: count });
    },
  },

  // Inventory
  {
    name: 'create_inventory_category',
    title: 'Create an inventory category',
    description: 'Add an inventory category, such as a fertilizer type.',
    inputSchema: {
      farmId: id(),
      code: shortText(60),
      name: shortText(),
      appliesToOperation: z.enum(ENUMS.planType).optional(),
      isConsumable: z.boolean().default(true),
      opId: opId(),
    },
    annotations: WRITE_ONCE,
    async run(ctx, a) {
      const categoryId = await rpc(ctx, 'create_inventory_category', {
        p_farm_id: a.farmId,
        p_code: a.code,
        p_name: a.name,
        p_applies_to_operation: orNull(a.appliesToOperation),
        p_is_consumable: a.isConsumable,
      });
      return written(`Created category "${a.name}".`, { categoryId });
    },
  },
  {
    name: 'update_inventory_category',
    title: 'Update an inventory category',
    description: 'Rename or change an inventory category. isActive false hides it; nothing is deleted.',
    inputSchema: {
      categoryId: id(),
      name: shortText().optional(),
      appliesToOperation: z.enum(ENUMS.planType).optional(),
      clearAppliesToOperation: z.boolean().default(false),
      isConsumable: z.boolean().optional(),
      isActive: z.boolean().optional(),
      opId: opId(),
    },
    annotations: WRITE_ONCE,
    async run(ctx, a) {
      await rpc(ctx, 'update_inventory_category', {
        p_category_id: a.categoryId,
        p_name: orNull(a.name),
        p_applies_to_operation: orNull(a.appliesToOperation),
        p_clear_applies_to_operation: a.clearAppliesToOperation,
        p_is_consumable: orNull(a.isConsumable),
        p_is_active: orNull(a.isActive),
      });
      return written('Category updated.', { categoryId: a.categoryId });
    },
  },
  {
    name: 'create_inventory_item',
    title: 'Create an inventory item',
    description:
      'Add an inventory item with its unit and starting quantity. Add a photo only when you have the image itself.',
    inputSchema: {
      farmId: id(),
      categoryId: id(),
      name: shortText(),
      unit: z.enum(ENUMS.unit),
      description: longText().optional(),
      minimumStock: z.number().min(0).optional(),
      attributes: z.record(z.string(), z.unknown()).optional(),
      initialQuantity: z.number().min(0).default(0),
      photo: photoInput().optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      // As the app does: the photo is stored first, then saved with the item.
      const imagePath = a.photo
        ? await uploadPhoto(ctx, {
            farmId: a.farmId,
            folder: 'inventory',
            photo: a.photo,
            opId: a.opId,
          })
        : null;
      const itemId = await rpc(ctx, 'create_inventory_item', {
        p_farm_id: a.farmId,
        p_category_id: a.categoryId,
        p_name: a.name,
        p_unit: a.unit,
        p_description: orNull(a.description),
        p_minimum_stock: orNull(a.minimumStock),
        p_attributes: a.attributes ?? {},
        p_initial_quantity: a.initialQuantity,
        p_image_path: imagePath,
        p_op_id: a.opId,
      });
      return written(`Created item "${a.name}"${imagePath ? ' with its photo' : ''}.`, {
        itemId,
        ...(imagePath ? { imagePath } : {}),
      });
    },
  },
  {
    name: 'update_inventory_item',
    title: 'Update an inventory item',
    description:
      "Change an item's name, category, description, minimum stock or attributes. isActive false hides it; nothing is deleted. Stock changes go through record_inventory.",
    inputSchema: {
      itemId: id(),
      name: shortText().optional(),
      categoryId: id().optional(),
      description: longText().optional(),
      clearDescription: z.boolean().default(false),
      minimumStock: z.number().min(0).optional(),
      clearMinimumStock: z.boolean().default(false),
      attributes: z.record(z.string(), z.unknown()).optional(),
      isActive: z.boolean().optional(),
      opId: opId(),
    },
    annotations: WRITE_ONCE,
    async run(ctx, a) {
      await rpc(ctx, 'update_inventory_item', {
        p_item_id: a.itemId,
        p_name: orNull(a.name),
        p_category_id: orNull(a.categoryId),
        p_description: orNull(a.description),
        p_clear_description: a.clearDescription,
        p_minimum_stock: orNull(a.minimumStock),
        p_clear_minimum_stock: a.clearMinimumStock,
        p_attributes: orNull(a.attributes),
        p_image_path: null,
        p_clear_image: false,
        p_is_active: orNull(a.isActive),
      });
      return written('Item updated.', { itemId: a.itemId });
    },
  },
  {
    name: 'set_inventory_item_photo',
    title: "Set an inventory item's photo",
    description:
      "Set or replace an inventory item's photo, as the app's item form does. Works only when you have the image itself as data. The old photo file is kept.",
    inputSchema: {
      itemId: id(),
      photo: photoInput(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const item = check(
        await ctx.db
          .from('inventory_items')
          .select('id, farm_id, name')
          .eq('id', a.itemId)
          .maybeSingle(),
      );
      if (!item) throw new ToolError('Inventory item not found');
      const path = await uploadPhoto(ctx, {
        farmId: item.farm_id,
        folder: 'inventory',
        photo: a.photo,
        opId: a.opId,
      });
      // Same path for the same opId, so a retry sets the same photo again.
      // Every parameter, as update_inventory_item above sends them; only the
      // photo changes.
      await rpc(ctx, 'update_inventory_item', {
        p_item_id: a.itemId,
        p_name: null,
        p_category_id: null,
        p_description: null,
        p_clear_description: false,
        p_minimum_stock: null,
        p_clear_minimum_stock: false,
        p_attributes: null,
        p_image_path: path,
        p_clear_image: false,
        p_is_active: null,
      });
      return written(`Photo set on "${item.name}".`, { itemId: a.itemId, imagePath: path });
    },
  },
  {
    name: 'record_inventory',
    title: 'Record stock',
    description:
      'Record stock arriving (addition, a positive quantity) or a count correction (adjustment, positive or negative). Stock never goes below zero.',
    inputSchema: {
      itemId: id(),
      transactionType: z.enum(['addition', 'adjustment']),
      quantity: z.number().refine((n) => n !== 0, 'Quantity must not be zero'),
      note: longText(1000).optional(),
      opId: opId(),
    },
    annotations: WRITE,
    async run(ctx, a) {
      const transactionId = await rpc(ctx, 'record_inventory_transaction', {
        p_item_id: a.itemId,
        p_transaction_type: a.transactionType,
        p_quantity: a.quantity,
        p_note: orNull(a.note),
        p_op_id: a.opId,
      });
      return written(`Recorded ${a.transactionType} of ${a.quantity}.`, { transactionId });
    },
  },

  // Planting pits (direct table writes, exactly as the app makes them)
  {
    name: 'create_planting_pit',
    title: 'Create a planting pit',
    description: 'Add a planned planting pit for a new palm. Pit codes are unique on a farm.',
    inputSchema: {
      farmId: id(),
      sectionId: id(),
      irrigationZoneId: id().optional(),
      pitCode: shortText(60),
      rowNumber: z.number().int().min(1).optional(),
      pitNumber: z.number().int().min(1).optional(),
      latitude: z.number().min(-90).max(90).optional(),
      longitude: z.number().min(-180).max(180).optional(),
      plannedFor: date().optional(),
      notes: longText().optional(),
      opId: opId(),
    },
    annotations: WRITE_ONCE,
    async run(ctx, a) {
      const row = {
        farm_id: a.farmId,
        section_id: a.sectionId,
        pit_code: a.pitCode.trim(),
        ...(a.irrigationZoneId && { irrigation_zone_id: a.irrigationZoneId }),
        ...(a.rowNumber != null && { row_number: a.rowNumber }),
        ...(a.pitNumber != null && { pit_number: a.pitNumber }),
        ...(a.latitude != null && { latitude: a.latitude }),
        ...(a.longitude != null && { longitude: a.longitude }),
        ...(a.plannedFor && { planned_for: a.plannedFor }),
        ...(a.notes?.trim() && { notes: a.notes.trim() }),
      };
      const created = check(await ctx.db.from('planting_pits').insert(row).select('id').single());
      return written(`Created planting pit ${row.pit_code}.`, { pitId: created.id });
    },
  },
  {
    name: 'set_planting_pit_status',
    title: 'Set planting pit status',
    description: 'Move a planting pit along: planned, marked, dug, prepared, completed, or cancelled.',
    inputSchema: { pitId: id(), status: z.enum(ENUMS.pitStatus), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      const rows = check(
        await ctx.db
          .from('planting_pits')
          .update({ status: a.status })
          .eq('id', a.pitId)
          .select('id, status'),
      );
      if (rows.length === 0) throw new ToolError('Planting pit not found, or you may not change it');
      return written(`Planting pit set to ${a.status}.`, { pitId: a.pitId });
    },
  },

  // Farm
  {
    name: 'create_farm',
    title: 'Create a farm',
    description: 'Create a whole new farm with you as its owner.',
    inputSchema: {
      name: shortText(),
      code: shortText(20),
      totalAreaM2: z.number().positive().optional(),
      timezone: shortText(60).default('Africa/Cairo'),
      notes: longText().optional(),
      opId: opId(),
    },
    annotations: RISKY_ONCE,
    async run(ctx, a) {
      const farmId = await rpc(ctx, 'create_farm_with_owner', {
        p_name: a.name,
        p_code: a.code,
        ...(a.totalAreaM2 != null && { p_total_area_m2: a.totalAreaM2 }),
        p_timezone: a.timezone,
        p_notes: orNull(a.notes),
      });
      return written(`Created farm "${a.name}".`, { farmId });
    },
  },

  // Account
  {
    name: 'set_language',
    title: 'Set my app language',
    description: 'Set your language in the app and its notifications: en or ar.',
    inputSchema: { language: z.enum(['en', 'ar']), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      await rpc(ctx, 'set_preferred_language', { p_language: a.language });
      return written(`Language set to ${a.language}.`);
    },
  },
  {
    name: 'mark_notifications_read',
    title: 'Mark notifications read',
    description: 'Mark some of your notifications as read, or all of them when no ids are given.',
    inputSchema: { notificationIds: z.array(id()).max(500).optional(), opId: opId() },
    annotations: WRITE,
    async run(ctx, a) {
      const count = await rpc(ctx, 'mark_notifications_read', {
        p_ids: orNull(a.notificationIds),
      });
      return written(`Marked ${count} notifications read.`, { marked: count });
    },
  },
];

export const READ_TOOLS = readTools;
export const WRITE_TOOLS = writeTools;
export const TOOLS = [...readTools, ...writeTools];
