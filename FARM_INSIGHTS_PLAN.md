# Farm insights and the owner dashboard

Written 2026-10-17. Based on the Flutter app (`lib/`), the database
migrations in `Al-Wahat-Farm-supabase`, and read-only queries on the live
database the same day. Build status is in "Status" at the end.

## Summary

- The database already records enough to answer most of the owner's daily
  questions: where the problems are, who is doing what, what is late, what
  is coming, and whether there is stock for it. Today almost none of it is
  shown; Home shows farm size, an issue count and three of today's tasks.
- The biggest finding is **coverage, not health**. Only one inspection was
  ever finished (section B, 3 September). Sections D, F and G have never
  been inspected, and four inspections were started and left unfinished.
  Inside the last 14 days only 85 of 1,539 trees (5.5%) were checked. A
  "96.8% healthy" figure would be misleading: most trees are simply
  unchecked. The dashboard must show coverage next to every health number.
- Problems cluster by **irrigation line**. Zone codes are the valve IDs on
  the map, so issues can be grouped per valve and submain. In zone
  B / SM01-05, 6 of 20 trees have water problems, a sign the line or valve
  is at fault, not the trees. That is one maintenance job, not six.
- **No issue has been fixed yet** (0 of 54 resolved), and **no review has
  ever been done** (two tasks are waiting). The loop from "found" to
  "fixed" to "checked" exists in the database but nobody is closing it.
- Some things cannot be measured yet because nothing records them: water
  actually delivered, time spent, cost, yield, equipment repairs, and
  planting progress. Each one needs a small, specific addition (listed in
  "What needs new data").
- Much of today's task data is test data ("test 22", "irr 10", "test
  schedule"). Clear it before the numbers are shown to the owner.

Start with an **action list** (what needs a decision now), **today's work
by person**, and **inspection coverage with health**. All three use data
that already exists and is reliable.

## What the app and database hold

Live counts on 2026-10-17. "Reliable" means the field is filled in
consistently and can be counted on.

| Area | Tables | Rows | State of the data |
|---|---|---|---|
| Farm layout | `farm_sections`, `irrigation_zones`, `trees` | 12 sections, 127 zones, 1,539 trees | Reliable. Every tree has GPS, section and zone; every zone has its valve code. Six sections have trees (A, B, C, D, F, G); E and L–Q have none |
| Tree health field | `trees.health_status` | 1,539 | **Not usable.** All trees still say "healthy"; nothing updates it |
| Tree age | `trees.planted_on` | 0 filled | Empty |
| Planting pits | `planting_pits` | 1,876 | All "planned", with no planned date and no marked or dug dates. The status flow exists but is unused |
| Issues | `tree_issues`, `tree_issue_events` | 54 issues, 58 events | Reliable. Type, severity, tree, time and reporter are always set. 53 open, 1 dismissed, 0 resolved. One person reported all of them |
| Inspections | `inspection_sessions`, `inspection_session_items`, `inspection_issue_observations` | 6 sessions, 1,739 tree checks, 54 observations | Reliable per tree (who checked it and when). 1 submitted, 4 left in progress, 1 not started |
| Tasks | `tasks`, `task_assignments`, `task_targets`, `task_activity_log` | 23 tasks, 39 assignments, 67 log entries | Status, type, date and assignee are reliable. `due_at` and `planned_duration_minutes` are **never** filled. Start and finish times are in the activity log |
| Fix work on issues | `task_tree_issues`, `tree_issue_claims` | 1, 0 | Built but almost unused |
| Reviews | `engineer_reviews` | **0** | Never used; 2 tasks waiting |
| Evidence photos | `task_photos` | 10 | Reliable when present |
| Schedules | `operation_plans`, `operation_plan_targets`, `operation_plan_runs` | 4 plans (2 irrigation, 2 fertilisation), 9 runs, 0 blocked | Reliable. Irrigation plans target the whole farm, not a zone |
| Stock | `inventory_items`, `inventory_transactions` | 25 items, 28 movements | Quantities are reliable. Only 5 items have a minimum. **No price or cost.** Use is linked to tasks |
| Notifications | `notifications` | 16 | Reliable. A 06:00 / 12:00 / 18:00 job already counts tasks and issues |
| Irrigation network | `assets/data/al_wahat_map_data.json` in the app | 133 valves, 131 flush valves, 64 risers, pumps, tanks | **Only in the app's map file, not in the database.** No repair history can be kept against it |

Database functions the dashboard can build on:

- `list_tree_issue_summaries` and `list_manager_tree_issues`: issue lists
  with tree, section and assignment;
- `get_operation_plan_calendar`: scheduled runs between two dates;
- `check_operation_plan_inventory(plan, horizon_days)`: whether stock
  covers a plan's coming runs;
- `private.run_notification_jobs`: already counts today's tasks done, new
  issues and the review queue for the 18:00 summary.

In the app, the Issues screen already filters by type, severity, status,
section, age, assignment and source
(`issue_workspace_controller.dart`), so dashboard numbers can open it
pre-filtered at no extra cost. Tasks only have "today / all" and a
calendar; filters by person, overdue and status are missing.

## What the data says right now

These are real findings from the live database; they show the kind of
insight the dashboard should surface every day.

1. **Most of the farm is unchecked.**

   | Section | Trees | Ever inspected | In the last 14 days | Last checked |
   |---|---|---|---|---|
   | A | 298 | 86 | 85 | 15 Oct (inspection half done) |
   | B | 330 | 330 | 0 | 3 Sep |
   | C | 185 | 1 | 0 | 5 Sep (abandoned) |
   | D | 303 | 0 | 0 | never |
   | F | 351 | 0 | 0 | never |
   | G | 72 | 0 | 0 | never |

2. **Unfinished inspections pile up.** Section A has three open
   inspections (1, 0 and 85 trees done) and C has one with a single tree
   done since 3 September. Their tasks stay "in progress" for weeks and
   show up as overdue.
3. **Where inspected, about 1 tree in 8 has a problem.** B: 40 of 330
   trees (12%). Weeds (19), too little water (13) and blocked drippers (11)
   make up 80% of all issues. That is routine field work, not disease.
4. **Problems follow the irrigation lines.** In section B, submain SM01
   (zones 02 to 06) holds most of the section's issues, and zone SM01-05
   has 6 of its 20 trees with water problems. Checking that valve and line
   once is better than six tree visits.
5. **Nothing has been closed.** 0 issues resolved, 0 reviews done.
   Issues from 3 September are still open after six weeks.
6. **The owner is doing the work.** The owner holds 15 open assignments
   and the agricultural engineer holds 1. The two workers hold 11 and 12.
7. **"Late" can only be judged by day.** No task has a due time or a
   planned duration, so "late by two hours" is impossible today; "not done
   by its day" works.
8. **Stock warnings are mostly switched off.** 20 of 25 items have no
   minimum, so they can never raise a low-stock warning. One item that has
   a minimum is already below it: بوتافولفيك (Botafolfic), 8 kg left with
   a 12 kg minimum.

## Insights, by owner question

Each item says what question it answers, what data it uses, and what the
owner does with it. **Now** means the data exists today. **Needs data**
means something must be recorded first (see "What needs new data").

### 1. Farm performance and tree health

| Insight | Question it answers | Data | Decision it supports | When |
|---|---|---|---|---|
| **Inspection coverage**: trees checked in the last 14 days ÷ all trees, per section | Can I trust the health numbers? | `inspection_session_items.observed_at` with status inspected | Which section to inspect next | Now |
| **Issue rate among checked trees**: trees with an open issue ÷ trees checked, per section | How healthy is what we have looked at? | `tree_issues` (open, in review) and coverage | Whether a section needs a treatment round | Now |
| **Open issues by severity and by type** | What kind of work is waiting? | `tree_issues.severity`, `issue_type` | How many people to put on weeding, drippers or water | Now |
| **Issue map**: trees coloured by worst open issue | Where exactly are the problems? | Tree GPS and open issues; the map already draws trees | Plan one walking route for a fix crew | Now |
| **Found vs fixed per week**, open issues over time | Are we getting ahead or falling behind? | `reported_at`, `resolved_at`, `tree_issue_events` | Add people, or change how fixes are assigned | Now (meaningful once fixes start) |
| **Days to fix** by type and severity | How fast do we react? | `resolved_at − reported_at` | Set and enforce fix targets (urgent within 2 days, for example) | Now (no fixes yet) |
| Yield, fruit quality, growth per tree | Is the farm producing? | Nothing recorded | Harvest and fertiliser decisions | Needs data |
| Health by tree age | Are young trees struggling? | `planted_on` is empty | Target care at new plantings | Needs data (fill planting dates) |

### 2. Planning, assigning and tracking work

| Insight | Question it answers | Data | Decision it supports | When |
|---|---|---|---|---|
| **Today's progress**: done of planned, in progress, not started | Is today's work getting done? | `tasks.scheduled_for`, `status` | Step in before the day is lost | Now |
| **Overdue list**: not done and day passed | What slipped? | `scheduled_for`, `status` | Reassign, reschedule or cancel | Now |
| **Workload per person**: open tasks, today's tasks, overdue | Who is overloaded, who is free? | `task_assignments` (active) | Balance before assigning new work | Now |
| **Unassigned work**: draft tasks, tasks with no active assignee | What will never start because nobody owns it? | `tasks.status = draft`, `task_assignments` | Assign it | Now |
| **Issues with no fix task** | Which problems has nobody been sent to fix? | `tree_issues` without an active `task_tree_issues` or claim | Create a fix task | Now |
| **Coming up (7 days)** with stock check | What is planned, and can we do it? | `get_operation_plan_calendar`, `check_operation_plan_inventory` | Buy stock, or move a run | Now |
| Planned vs actual hours | Are task sizes realistic? | `planned_duration_minutes` never filled | Plan the week's labour | Needs data (fill duration when creating) |

### 3. Worker progress and delays

| Insight | Question it answers | Data | Decision it supports | When |
|---|---|---|---|---|
| **Person rows for today**: done of total, last activity time | Who has started, who has not? | `task_activity_log` (started, completed, photo added) by actor | Call the person who has not started by 10:00 | Now |
| **On-time rate per person** (done by its day), last 4 weeks | Who is reliable? | `completed_at` vs `scheduled_for` | Who gets the urgent jobs | Now (thin: only 4 tasks done) |
| **Returned-for-correction rate** | Whose work needs redoing? | `engineer_reviews.decision` | Training, or closer checks | Now (no reviews yet) |
| **Actual time on task**: started to completed | How long does a job really take? | Activity log start and completion times | Better task sizes | Now (approximate; pauses not recorded) |
| **Inspection pace**: trees per minute per inspector | Was the inspection done properly? | Session `started_at` / `submitted_at` and items | Re-check a rushed section. B's 330 trees took 14 minutes (about 2.5 s per tree), which is worth questioning | Now |
| **Stale tasks**: in progress more than 3 days | What is stuck? | Last activity per task | Unblock or cancel | Now |
| Hours worked, attendance | Is everyone on site? | Nothing recorded | Pay and staffing | Needs data |
| Worker location during work | Was the person at the tree? | Not recorded on task actions | Trust in remote work | Needs data (optional, privacy question) |

### 4. Inspections, irrigation, maintenance and recurring problems

| Insight | Question it answers | Data | Decision it supports | When |
|---|---|---|---|---|
| **Section inspection status**: last full inspection, unfinished ones | Which sections are overdue for a check? | `inspection_sessions` | Plan the next inspection; close or take over abandoned ones (`take_over_inspection` exists) | Now |
| **Hotspots by irrigation zone and submain** | Is this a tree problem or a line problem? | Open issues grouped by `trees.irrigation_zone_id`; the zone code names the valve and submain | Send a line or valve check instead of many tree fixes | Now |
| **Water problems per zone**: too little water, too much water, blocked dripper, leak | Which valves or lines need maintenance? | Issue types grouped by zone | Maintenance plan for the network | Now |
| **Recurring problems**: same tree or zone gets the same issue type again within 60 days of a fix | Do our fixes last? | `tree_issues` history per tree and type; `tree_issue_events` | Change the fix (replace a line instead of clearing it) | Now (will show once issues are resolved) |
| **Repeated sightings**: issue confirmed again in a later inspection | Which problems are lasting? | `tree_issue_events` "confirmed" | Raise severity or escalate | Now |
| **Schedule follow-through**: planned irrigation and fertiliser runs vs tasks done | Did the planned operations really happen? | `operation_plan_runs.generated_task_id` and the task's status | Chase missed runs | Now |
| **Fertiliser use per section** | What did each section receive? | `inventory_transactions` (consumption) → task → section | Check dosing against the plan | Now (2 records so far) |
| Water delivered per zone, irrigation hours | Did each zone get its water? | Irrigation tasks record nothing beyond done, and target the whole farm | Fix under- or over-watering at the source | Needs data |
| Repair history per valve, pump, riser | Which equipment keeps failing? | The network exists only in the app's map file | Replace failing equipment | Needs data |
| Weather, soil, water quality | Why do problems appear? | Nothing recorded | Timing of irrigation and treatments | Needs data |

### 5. Where to focus: a priority score

Combine what exists into one ranked list of places (zones), so the owner
does not have to read five cards to decide:

```
zone priority = 4 × urgent + 3 × high + 2 × medium + 1 × low   (open issues)
              + 2 per issue open more than 14 days
              + 3 if water-type issues hit 20% or more of the zone's trees
              + 2 if the zone was not inspected in the last 14 days
```

The top five zones, each with its main issue type and a "Create task"
button, answer "What should I do first?". The weights are a starting
point for the owner and engineer to tune; they should be stored in one
place in the database function so they are easy to change.

## The owner dashboard

Already decided on 2026-10-17 and kept here:

- the dashboard replaces Home for the owner and the agricultural engineer,
  and workers keep the current Home;
- every open issue of any severity counts against tree health;
- a section not inspected for 14 days is shown as "not checked";
- a worker with tasks today and nothing started by 10:00 Cairo time is
  flagged.

### Layout (phone, top to bottom)

```
┌───────────────────────────────────┐
│ Saturday 17 October               │
│ 4 things need you today           │
│ [Section ▾] [Today ▾]   ⟳ 09:42   │  ← filters, last updated
├───────────────────────────────────┤
│ NEEDS YOUR ATTENTION              │ 1  action list
│ 🔴 5 urgent issues        Open ›  │
│ 📋 2 tasks to review    Review ›  │
│ ⏰ 7 overdue tasks        Plan ›  │
│ 🧭 4 unfinished inspections  ›    │
│ 📦 Botafolfic 8 / 12 kg    Add ›  │
├───────────────────────────────────┤
│ TODAY'S WORK          2 of 9 ██░░░│ 2
│ (H) Hassan     1/4  last 10:32 ›  │
│ (S) Al-Saghir  1/3  last 09:50 ›  │
│ (M) Mohamed    0/2  not started ⚠ │
│ [+ Task]  [+ Inspection]          │
├───────────────────────────────────┤
│ COVERAGE AND HEALTH               │ 3
│ Checked in 14 days   85 / 1,539   │
│ ▓A 29%  ░B 0%  ░C ░D ░F ░G        │
│ Problems among checked: 12%       │
│ 🔴5 🟠2 🟡11 ⚪35                  │
│ 🌿19 💧13 🔧11 🐛6 …               │
│ [Plan next inspection: D]         │
├───────────────────────────────────┤
│ WHERE TO FOCUS                    │ 4  priority zones
│ B·SM01-05  💧 6/20 trees   Task › │
│ B·SM01-04  🌿💧 7 trees    Task › │
│ A·SM01-01  💧 5 trees      Task › │
│ [Open map with problems]          │
├───────────────────────────────────┤
│ THIS WEEK   found 9 · fixed 0 ↗   │ 5  trend
│ on time 50% · returned 0          │
│ ▁▂▃▅ open issues, 4 weeks         │
├───────────────────────────────────┤
│ COMING UP (7 days)                │ 6
│ Sun 💧 Irrigation · 3 people      │
│ Fri 🌱 Fertiliser · ⚠ stock       │
│ [All schedules]                   │
└───────────────────────────────────┘
```

On a tablet or computer: attention and today's work on the left; coverage,
focus, the week and coming up on the right, with the map of problems as a
large panel when the screen is wide.

### Key metrics (exact definitions)

| Metric | Definition |
|---|---|
| Open issue | `tree_issues.status` in (open, in_review) |
| Coverage (14 days) | active trees with an inspected `inspection_session_items` row in the last 14 days ÷ active trees |
| Issue rate among checked | checked trees (as above, or ever-checked for the section view) with an open issue ÷ checked trees |
| Today's tasks | `scheduled_for` = today in Cairo, or the Cairo date of `due_at` when there is no date; not cancelled |
| Done | status completed, approved, or waiting for review (the worker has finished) |
| Overdue | not done, not cancelled, date before today |
| On time | done, with the Cairo date of `completed_at` on or before its date |
| Stale task | in progress, and no activity-log entry for 3 days |
| Unfinished inspection | session in progress or paused, no item observed for 3 days |
| Last activity (person) | newest `task_activity_log.created_at` by that person today |
| Days to fix | `resolved_at − reported_at` for issues fixed in the period |
| Low stock | `quantity ≤ minimum_stock` (only items that have a minimum) |
| Zone priority | the formula in "Where to focus" |

All dates use Cairo time. Every number opens the list behind it.

### Visualisations

Keep them few and simple; there is no chart library and the app must stay
on Flutter 3.13 (see the toolchain note), so draw them with
`CustomPaint` as `option_visuals.dart` already does.

| Visual | Where | Why this form |
|---|---|---|
| Progress bar | Today's work | One glance answers "how much is done" |
| Section tiles, filled by coverage and outlined red by issue rate | Coverage and health | Shows "unchecked" and "unhealthy" side by side, so no-data is never read as healthy |
| Severity and type counts with the existing icons and colours (`app_visuals.dart`) | Coverage and health | Counts are clearer than a pie chart, and each opens a filter |
| Problem map: the existing farm map with trees coloured by worst open issue, and zones shaded by priority | Where to focus, map screen | The owner thinks in places; the map already exists |
| Four-week sparkline of open issues, found vs fixed bars | This week | Shows direction; tap for the weekly numbers |

### Alerts

Shown in the attention list; the ones marked "push" also go through the
existing notification system (`private.notify`), respecting quiet hours.

| Alert | Rule | Push |
|---|---|---|
| Urgent or high issue not handled | open, severity high or urgent, no fix task within 24 hours | Yes, once |
| Tasks waiting for review | status needs_engineer_review | In the 18:00 summary (exists) |
| Overdue tasks | rule above | In the 18:00 summary (add) |
| Worker not started | tasks today, no activity by 10:00 | Yes, to managers, once a day |
| Unfinished inspection | rule above | No |
| Section not checked | no inspection in 14 days | Weekly |
| Line problem | water-type issues on 20% or more of a zone's trees | Yes, once per zone |
| Low stock, or a coming run the stock won't cover | rules above and `check_operation_plan_inventory` | Yes, once per item |
| Issue seen again after a fix | same tree and type within 60 days of resolving | No |

### Filters

One filter row at the top applies to the whole dashboard.

- **Section** (only sections with trees): every card narrows to it.
- **Period:** today, 7 days, 30 days. It affects the trend and on-time
  numbers; "today's work" always means today.
- **Person:** today's work, overdue and the on-time rate for one person.

Screens opened from the dashboard need these filters, which do not exist
yet: tasks by person, overdue tasks, tasks by status, issues by zone.

### Quick actions

| Action | Where | Uses |
|---|---|---|
| Create a fix task for these issues | Urgent issues, priority zones, issues with no task | `create_farm_task` with targets, and `set_task_tree_issues` |
| Reassign, or move to today | Overdue and stale tasks | `set_task_assignments`; a new reschedule call |
| Review now | Review queue | Existing review screen |
| Plan the next inspection | Coverage card, choosing the section checked longest ago | Existing inspection form |
| Take over, or cancel, an unfinished inspection | Attention list | `take_over_inspection`, `set_inspection_session_status` |
| Add stock | Low-stock line | `record_inventory_transaction` |
| Call a worker | Person row | Phone number from `profiles` |

## What needs new data

Smallest change first. None of these blocks the first phases.

| Missing | Why the owner needs it | Smallest change |
|---|---|---|
| Clean data | Test tasks distort every number | Cancel or delete test tasks and sessions; close abandoned inspections |
| Stock minimums | 20 of 25 items can never warn | Fill `minimum_stock` (owner or engineer; no code change) |
| Planned duration and due time | Labour planning, "late by hours" | Make duration part of the task form and schedules, with sensible defaults per task type |
| Irrigation per zone | Did each zone get water, and how much? | Let irrigation plans target zones (the schema supports it); on completion record minutes run or cubic metres, optionally per zone |
| Network in the database | Repair history per valve, pump and riser | A `network_assets` table loaded from the map file (asset IDs already match zone codes), and an optional asset link on tasks and issues |
| Planting progress | Are the 1,876 pits moving? | Use the existing pit statuses and dates; a "mark pits" action on the map |
| Planting dates | Health by age, young-tree care | Fill `trees.planted_on`, even approximately (year) |
| Cost | What does each operation and section cost? | `unit_cost` on stock additions; labour cost per person later |
| Harvest | Production per section and tree | A harvest record (section or tree, date, kg, grade) in the season |
| Pauses and time worked | True time on task | Record pause and resume, or check-in and check-out |
| Weather and water quality | Why problems appear | A daily weather pull for the farm's location; manual EC/pH readings |

## Implementation plan

Ordered by value for the effort, starting with what the existing data
supports.

| Phase | What | Uses | Effort |
|---|---|---|---|
| **D0 Clean up** | Remove test tasks; close the four abandoned inspections; set minimums on the main products; agree the zone-priority weights | Owner and engineer, and a one-off script | Hours |
| **D1 Dashboard data** | One database function `get_owner_dashboard(p_farm_id, p_section_id, p_period)` returning every metric above as one JSON, managers only (`is_operational_manager`); tests that check each number against hand counts | Existing tables | 2–3 days |
| **D2 Action list and today's work** | Dashboard screen for owner and engineer; attention list; person rows with last activity; offline cache and refresh like the inbox; new task filters (person, overdue, status) | D1 | 3–4 days |
| **D3 Coverage and health** | Coverage tiles per section, issue rate among checked trees, severity and type rows, "Plan next inspection", take over or close unfinished inspections | D1 | 2–3 days |
| **D4 Where to focus** | Zone priority list, problem colouring on the map, issues filter by zone, "Create fix task" for a group of issues | D1; map already exists | 3–4 days |
| **D5 Alerts** | Overdue in the 18:00 summary; 10:00 not-started alert; line-problem and urgent-unhandled pushes; weekly not-checked alert | `private.run_notification_jobs` | 2 days |
| **D6 Trends and coming up** | This week card, sparkline, days to fix, on-time rate; 7-day schedule list with stock warnings | D1, `get_operation_plan_calendar`, `check_operation_plan_inventory` | 2–3 days |
| **D7 Layout and polish** | Tablet and computer layout, Arabic and RTL check, goldens, check on the owner's iPhone | — | 2 days |
| **E1 First data additions** | Task duration on the form; irrigation plans by zone with minutes or volume on completion; network assets table | Schema changes | 1 week |
| **E2 Later** | Planting progress, cost, harvest, weather | Schema and new screens | Per item |

Why this order:

- **D2 first** because it changes what the owner does today: the
  action list replaces checking several screens.
- **D3 before trends** because without coverage every health number
  misleads.
- **D4** turns 53 single issues into a handful of jobs.
- **Trends (D6) come late** because there are only weeks of data and no
  fixes yet; they become useful once issues start being resolved.

## Open questions for the owner

1. Are the zone-priority weights right? For example, should an old low
   issue weigh more than a new medium one?
2. Should the 14-day coverage rule be per tree (as above) or per section
   ("a full inspection of the section was submitted")?
3. Should the agricultural engineer, rather than the owner, receive the
   worker-not-started and line-problem alerts?
4. May test data be deleted, or only cancelled so it stays in history?

## Status

| Phase | State | Evidence |
|---|---|---|
| D0 Clean up | Not done: owner's call | Deleting or cancelling test tasks and closing the abandoned inspections changes live records; left to the owner (open question 4). The dashboard shows them as they are |
| D1 Dashboard data | Done | Al-Wahat-Farm-supabase `79cdd6f`, migration `20261017120000`, applied after a rolled-back dry run on live data matched the hand counts (53 open issues, 5 urgent, 7 overdue, 85 of 1,539 trees checked, zone B·SM01-05 a line problem). pgTAP `owner_dashboard` 24/24, run against the live database inside a rolled-back transaction |
| D2 Action list and today's work | Done | Dashboard replaces Home for owner and engineer; attention list, today's work per person (last activity, not started after 10:00, call), section and period filters, offline cache. Task links (`/tasks?focus=overdue\|review\|unassigned\|in_progress&person=`) and issue links (`/issues?severity=&status=&type=&section=&zone=&assigned=no`). Tests: unit 21, widget 8 (English, Arabic RTL, 320 px phone) |
| D3 Coverage and health | Done | Coverage first (trees checked in 14 days, per-section tiles filled by coverage, outlined amber/red by issue rate, "Not checked" when nothing was checked in the window), problems among checked trees, open issues by severity and type (each opens the filtered list), section tile opens the map on the section, "Plan next inspection" for the section checked longest ago. Unfinished inspections open their task (take over or close there). Widget tests and goldens updated |
| D4 Where to focus | Done | Zones ranked by the priority score (weights in `get_owner_dashboard`), line-problem zones outlined with "check the valve and line first", per-zone Issues (`/issues?zone=`), Map (`/map?focus=zone:&issues=1`, issue layer on) and "Fix task": one assigned task for the zone's confirmed open issues through the new `create_issue_fix_task` (Al-Wahat-Farm-supabase `8e99a0a`, migration `20261017140000`, pgTAP `issue_fix_task` 13/13 live in a rolled-back transaction). Online only; in-review issues are left out until confirmed |
| D5 Alerts | Done | `private.run_dashboard_alerts` in the hourly job (Al-Wahat-Farm-supabase `eed475e`, `d35886b`; migrations `20261017160000`, `20261017161000`): Saturday 08:00 sections not inspected in 14 days; 09:00 one daily message for urgent/high issues waiting over a day with nobody on them (pushes in quiet hours when any is urgent) and line problems with recent water issues (once a month per zone); 10:00 workers with tasks today and nothing recorded; overdue count in the 18:00 summary. Managers only; these pushes open the dashboard. pgTAP `dashboard_alerts` 12/12 live in a rolled-back transaction. Preview on live data: at most 3 messages a day per manager (7 unhandled urgent/high issues; 2 workers not started), weekly sections B, C, D, F, G; no line-problem alert because B's water issues are six weeks old. The engineer gets the same alerts as the owner (open question 3) |
| D6 Trends and coming up | Done | Found and fixed for the chosen period against the period before, "falling behind" or "keeping up", tasks done on their day, reviewed tasks sent back, days from report to fix, a 4-week line of open issues (2 px, latest point marked, no grid) with a weekly table under it; next 7 days of scheduled runs by day with "Not enough stock" from `check_operation_plan_inventory`, each opening its schedule |
| D7 Layout and polish | Done, except the phone check | Two columns from 820 px (decisions, people and schedule left; trees, focus and trend right); one column on phones in reading order. Goldens: English and Arabic at 390 px, English at 1024 px; widget tests at 320 px and in Arabic right to left. 👤 Open: a look on the owner's iPhone with real data (the test login in config.json is a placeholder, so staging was checked through the API and database, not in a signed-in browser) |

## Notes from building

- **Done** counts tasks waiting for review: the worker has finished.
- The zone fix task is online only, and leaves out issues still waiting for confirmation (`in_review`), because `set_task_tree_issues` accepts only confirmed open issues. Today that excludes section A's 11 issues until the engineer confirms them.
- The task list now loads each task's active assignees (`task_assignments` embedded), so "tasks by person" works offline from the cache.
