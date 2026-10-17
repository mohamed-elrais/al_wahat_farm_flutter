# Owner dashboard

Started 2026-10-17. A proposal for the owner's review; nothing is built yet.

## Why, and for whom

The owner and the agricultural engineer open the app to answer four
questions:

1. **What needs me today?** Urgent problems, work waiting for my decision.
2. **Is today's work getting done?** By whom, and what is late.
3. **How are the trees?** Where the problems are, and whether they are
   getting better or worse.
4. **What is coming?** Scheduled operations and whether there is stock
   for them.

The current Home answers almost none of these. It shows a fixed hero
("Your farm. Tree by tree."), farm size (trees, sections, zones, pits), the
active-issue count and a short list of today's tasks. Workers keep the
current simple Home; owners and engineers get the dashboard in its place.

## What the farm's data shows (live, read-only, 2026-10-17)

| Fact | Why it matters for the design |
|---|---|
| 1,539 trees in 6 sections with trees (A–D, F, G); sections L–Q are empty | Show only sections that have trees |
| 53 open issues on 50 trees: 5 urgent, 2 high, 11 medium, 35 low | Urgent ones must be at the top, not inside a count |
| By type: weeds 19, too little water 13, dripper 11, pest/disease 6, damage 2, too much water 1 | A "by type" row with the issue icons shows what kind of work is needed |
| Section B: 40 of 330 trees have open issues (12%); A: 10 of 298; C, D, F and G: none | Sections with zero issues may not have been inspected yet (only 6 inspections so far). Health must show **when each section was last checked** |
| Every tree's `health_status` is "healthy", never updated | Don't use that field. Tree health comes from open issues instead (see Metrics) |
| Tasks: 12 assigned, 4 in progress, 2 waiting for review, 1 draft, 4 completed; **7 overdue** | "Overdue" and "waiting for review" are the owner's main to-dos |
| Open tasks per person: Mohamed Elrais 13, Hassan 8, Al-Saghir 7, Ahmed 1 | Workload per person is worth showing, to balance assignments |

## The dashboard, top to bottom (phone)

```
┌───────────────────────────────────┐
│ Saturday 17 October               │
│ 3 things need you today           │  ← one-line status
├───────────────────────────────────┤
│ NEEDS YOUR ATTENTION              │  1
│ 🔴 5 urgent issues        Open ›  │
│ 📋 2 tasks to review    Review ›  │
│ ⏰ 7 overdue tasks        Plan ›  │
│ 📦 Urea low: 4 kg left     Add ›  │
├───────────────────────────────────┤
│ TODAY'S WORK          6 of 10 ███░│  2
│ (H) Hassan     3/4  last 10:32 ›  │
│ (S) Al-Saghir  2/3  last 09:50 ›  │
│ (A) Ahmed      1/3  not started ⚠ │
│ [+ New task]                      │
├───────────────────────────────────┤
│ TREE HEALTH       96.8% no issues │  3
│ 🔴5 🟠2 🟡11 ⚪35  open issues     │
│ 🌿19 💧13 🔧11 🐛6 …   by type    │
│ ▣B 12% ▣A 3% ▢C ▢D ▢F ▢G          │
│ B, A checked this week;           │
│ C, D, F, G not checked in 30 days │
│ [Plan an inspection]              │
├───────────────────────────────────┤
│ THIS WEEK      new 9 · fixed 4 ↘  │  4
│ on time 70% · returned 1          │
├───────────────────────────────────┤
│ COMING UP (7 days)                │  5
│ Sun 💧 Irrigation B · Hassan      │
│ Wed 🌱 Fertilization · ⚠ stock    │
│ [All schedules]                   │
└───────────────────────────────────┘
```

On a tablet or computer, the same cards sit in two columns: attention and
today's work on the left, tree health, the week and coming up on the right.

### 1. Needs your attention (the action list)

One line per thing that needs a decision, worst first. Each line has a
count, an icon and colour from `app_visuals.dart`, and one button that
opens the filtered list or does the job. The card is hidden when nothing
needs attention (it then shows "All clear today").

| Line | Shown when | Button opens |
|---|---|---|
| Urgent and high issues not yet handled | open or in review, severity high or urgent | Issues list filtered to those |
| Tasks waiting for review | status `needs_engineer_review` | Review queue |
| Overdue tasks | not done, date before today | Tasks filtered to overdue, to reassign or reschedule |
| Tasks with no one assigned | `draft`, or no active assignee | The task, to assign |
| Schedules skipped for stock (last 7 days) | blocked run | The schedule |
| Products below minimum | quantity ≤ minimum | The product, to add stock |
| Issues open more than 7 days with no task | issue still open | The issue, to create a task |
| A worker with today's tasks but no activity by 10:00 | no start or completion today | That worker's tasks |

### 2. Today's work (are things getting done?)

- **One progress bar:** today's tasks done of total (scheduled for today or
  due today), plus how many are in progress.
- **One row per person working today:**
  - initials circle, name, done of total;
  - when they last did something (from task activity);
  - a warning mark if they have overdue tasks or nothing started.
  - Tapping a row shows that person's tasks.
- **Workload:** open tasks per person, so the owner can see who is
  overloaded before assigning.
- **Buttons:** New task, New inspection.

### 3. Tree health (how are the trees?)

- **Health score:** the share of trees with no open issue
  (1,489 of 1,539 = 96.8%). One big number, with the change from last week.
- **Open issues by severity:** four coloured counts using the severity
  bars; tapping one filters the issues list.
- **Open issues by type:** the issue-type icons with counts (weeds,
  water, drippers, pests), showing what kind of work is needed.
- **Sections:**
  - one tile per section, coloured by its share of trees with issues
    (green none, amber some, red many);
  - each tile shows when the section was last inspected;
  - a section not inspected for 30 days is outlined and labelled "not
    checked", so "no issues" is never mistaken for "healthy".
  - Tapping a tile opens the map on that section.
- **Button:** "Plan an inspection", which opens the inspection form for
  the section checked longest ago.

### 4. This week (getting better or worse?)

- New issues vs fixed issues this week, with a small arrow.
- Tasks finished on time (done by their date), as a percentage.
- Returned tasks (redo rate) and the average days from an issue being
  reported to being fixed.
- A 4-week sparkline of open issues: tapping the card shows the weekly
  numbers.

### 5. Coming up (next 7 days)

- One line per scheduled operation, from schedules: day, type icon, where,
  and who.
- A stock warning on any run the current stock won't cover
  (`check_operation_plan_inventory`).
- **Button:** All schedules.

## Metrics: exact definitions

| Metric | Definition |
|---|---|
| Open issue | `tree_issues.status` in (open, in_review) |
| Tree with issues | a tree with at least one open issue |
| Health score | 1 − (trees with issues ÷ active trees) |
| Today's tasks | `scheduled_for` = today (Cairo), or `due_at` today when there is no date; not cancelled |
| Done | status completed or approved |
| Overdue | not done and not cancelled, date before today |
| On time | done with `completed_at` on or before its date |
| Last activity | newest `task_activity_log.created_at` by that person today |
| Last inspected (section) | newest `inspection_sessions.submitted_at` for the section |
| Days to fix | `resolved_at − reported_at`, for issues fixed in the period |

All dates are in Cairo time, and every number opens the list behind it.

## How to build it

- **One database function** `get_owner_dashboard(p_farm_id)` returns every
  number above as one JSON, computed in Postgres in a single round trip.
  It is managers only (`is_operational_manager`).
- **Cached on the phone** like the task list, so the dashboard opens
  offline with the last numbers and a "last updated" time.
- **Refreshes** when the app comes to the front and every few minutes, the
  same way as the inbox.
- **Built from the existing pieces:** `WahatCard`, `OptionBadge`,
  severity bars, task-type and issue-type visuals. There is no chart
  library; the bars and the sparkline are drawn with Flutter, which keeps
  the app small and works on Flutter 3.13.
- **Every number opens a filtered screen.** Some filters are new: overdue
  tasks, issues by severity or type, tasks by person.

## Phases

| Phase | What |
|---|---|
| D1 | Database: `get_owner_dashboard`; dry run on live data; tests of each number against hand counts |
| D2 | App: dashboard screen for owners and the engineer (workers keep Home); attention list and today's work; offline cache; new filters (overdue, by person) |
| D3 | Tree health: score, severity and type rows, section tiles with "last inspected", Plan an inspection |
| D4 | This week and coming up: trends, sparkline, schedule list with stock warnings |
| D5 | Two-column tablet layout, Arabic check, goldens, check on the owner's iPhone |

## Questions for the owner

1. **Where:** should the dashboard replace Home for owners and the
   engineer (recommended), or be a separate tab?
2. **Health:** should every open issue count against tree health, or only
   medium and above? Low issues are 35 of the 53.
3. **Inspections:** how often should each section be inspected: every 14
   days, every 30 days, or something else? This sets when a section shows
   "not checked".
4. **"No activity" alert:** is 10:00 the right time to flag a worker who
   hasn't started?
