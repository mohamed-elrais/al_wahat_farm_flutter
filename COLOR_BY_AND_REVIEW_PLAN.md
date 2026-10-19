# Map "colour by" and a useful inspection review

Started 2026-10-19 from the owner's requests and an iPhone screenshot of the
section G inspection review. Owner decisions and progress are recorded at
the end.

---

## A. Colour trees by…

### Now

- Trees are always coloured by **irrigation zone**: `FarmTree.color` comes
  from the zone's branch line or valve colour.
- The header has a **recenter** button (⊙) that only re-fits the view.
  The owner wants it replaced with a "colour by" button.

### What the data allows (read from the map and the live database)

| Colour by | Groups | Source |
|---|---|---|
| 1. Irrigation zone (now) | 122 zones | zone colour, as today |
| 2. Mainline isolation valve | 10 valves, ML-01 to ML-10 | Each valve feeds exactly one submain (01–10), and a tree's zone sits on one submain, so every tree has exactly one valve. (The mosque valve feeds no trees.) |
| 3. Section | 6 sections with trees (A, B, C, D, F, G) | `tree.section` |
| 4. Tree health | healthy, diseased, damaged, stunted, yellowing, needs review, not checked | The `health` field is "healthy" on all 1,539 trees today, because nothing ever sets it. From part B on, approving an inspection sets it (see B5), so this mode shows the real status |

### Proposal

- **The button.** The ⊙ in the map header becomes a palette button.
  - It opens a menu with the four choices; each shows a small strip of its
    colours and the current one has a tick.
  - On the full-screen map it replaces the reset (⟲) button. The section
    chip's ✕ already resets the view there.
- **The colours** are fixed in `app_visuals.dart`, like every other option,
  so the same valve or section always has the same colour.
  - **Valves:** 10 distinct colours. The valve diamonds ML-01 to ML-10 are
    drawn in their own colour, so you can see which valve feeds which trees.
  - **Sections:** 6 distinct colours (12 kept for future plantings).
  - **Health:**
    - each health status has its own colour: healthy green, then diseased,
      damaged, stunted, yellowing, needs monitoring and needs engineer
      review, the same colours as on the tree page;
    - **grey** for a *healthy* tree with no inspection in the last 14 days
      (owner decision 1), so "healthy" is never just "not looked at". A
      tree with a health problem keeps its colour even when it is overdue
      for a check.
- **Legend:** a small key at the bottom of the map shows the current
  mode's colours and names: valve numbers, section letters, or
  healthy/low/medium/high/urgent. Tapping it collapses or expands it.
- **The issue layer** (⚠) still wins when it's on: trees with matching
  issues are severity dots and the rest fade, as today. "Colour by" is for
  when the issue layer is off.
- **The choice is remembered** on the device, like the layer toggles.
- **Tests:** unit tests that each mode gives every tree a colour (valve
  mode: all 1,539 trees map to one of ML-01 to ML-10); the colour sets in
  the existing distinct-colour and contrast tests; goldens of the four
  modes; the full-screen button.

---

## B. Inspection review that helps the engineer decide

### Now (section G, from the screenshot and the live data)

- **The inspection:** 72 trees in 36 stations, walked in 43 minutes
  (11:04–11:47). It found 24 new issues and 1 existing issue still
  present, with 17 photos:
  - 9 pest or disease;
  - 6 tree damage;
  - 4 too much water;
  - 3 weeds;
  - 1 dripper;
  - 1 too little water.
- **The review screen shows none of this.** It is the generic task review
  (place, date, priority), then **17 identical rows: "مشكلة · مشكلة ·
  time"** with an icon instead of the photo. There is no tree, no issue
  type, no severity and no map, and the photos never load on this screen.
- **Correction (found while building R1):** approving an inspection with
  the existing `review_task` **does** open its "in review" issues. The 25
  section G issues, including 4 urgent, are still "in review" only because
  that inspection hasn't been reviewed yet. What was missing was turning
  them into work: no tasks were created and no tree health changed, which
  is what this plan adds.

### Proposal: an inspection review page

When the task under review is a tree inspection, the review shows these
cards from top to bottom:

```
┌ Section G · Tree inspection                    [Needs review] ┐
│ Hassan · 19/10 11:04–11:47 (43 min) · 72/72 trees · 36 st.    │
│ 24 new issues · 1 still there · 0 no longer seen              │
│ 🔴4 🟠0 🟡2 🟢19   🐛9 🌳6 💧4 🌿3 🔧1 🚱1                   │
├ Map ──────────────────────────────────────────────────────────┤
│ section G, flagged trees in their severity colour; tap a tree │
├ Issues found (25) ─── [All] [🐛] [🌳] [💧] … filter by type ──┤
│ [photo] TREE-G-014 · 🐛 Pest or disease · 🔴 Urgent · new     │
│         "white scale on fronds"        [✓ Confirm] [✕ Wrong] │
│ [photo] TREE-G-015 · 🌳 Tree damage · 🟢 Low · new   [sev ▾]  │
│ …                                                             │
├ Decision ─────────────────────────────────────────────────────┤
│ [Approve: confirm 24, dismiss 1]     [Return to inspector]    │
├ Next step (after approval) ───────────────────────────────────┤
│ 💧 Water & drippers · 6 trees → 1 task   [who ▾] [when ▾]     │
│ 🌿 Harmful weeds · 3 trees → 1 task + every 14 days  [who ▾]  │
│ 🩺 Tree health · 15 trees → health changes, no task           │
└───────────────────────────────────────────────────────────────┘
```

1. **Summary:**
   - who inspected, when, and how long it took;
   - trees and stations covered;
   - new issues, issues still there, and issues no longer seen (from each
     observation's outcome);
   - counts by severity and by type, with the app's icons.
2. **Map:** the section's walk map, already used while inspecting, with
   flagged trees in their worst severity colour. Tapping a tree scrolls to
   its issues.
3. **Issues found:**
   - **Each row** has the real photo (tap to zoom), the tree code, the
     issue type with its icon, the severity, whether it is new or still
     there, and the inspector's note.
   - **Every issue starts confirmed** (owner decision 2). The engineer only
     marks the wrong ones "✕ Wrong / not an issue", which dismisses them,
     or changes a severity.
   - **Filtering:** chips filter the list by type or severity. Rows are
     grouped by tree when one tree has several issues.
4. **Decision:**
   - **Approve** applies every issue decision and the task approval in one
     database step:
     - confirmed issues become **open**, with any severity changes;
     - wrong ones become **dismissed**.
   - **Return to inspector** keeps the current behaviour; the engineer
     writes which trees to recheck.
5. **What approval does with the confirmed issues (owner, 2026-10-19
   replan).** Approval sorts the confirmed issues into three groups:

   | Group | Issue types | What happens |
   |---|---|---|
   | **a. Water and drippers** | too little water, too much water, dripper problem | **One task per section** with all these trees, type *dripper maintenance* when every issue is a dripper problem, otherwise *irrigation*; title "Water & drippers · Section G" |
   | **b. Harmful weeds** | harmful weed | **A separate weed-control task per section**, then a **follow-up weed task every 14 days** with the trees whose weed issue is still open, until every one is resolved (see below) |
   | **c. Tree health** | pest or disease, tree damage, dwarfism, yellow leaves | **No task.** The tree's **health status changes** to a new status for its type: **Diseased**, **Damaged**, **Stunted** or **Yellowing**. It shows on the map's health colours, the tree page and the dashboard |
   | other | "other" | No task; health becomes the existing **Needs engineer review**, so the engineer looks at it |

   - **The approval sheet** shows the groups before anything is created:
     how many trees each has, and the task date (by default tomorrow).
   - **Workers:** the water task, the weed task and every weed follow-up go
     to **all active workers** (owner decision). The list is taken when
     each task is made, as for schedules, so a new worker also gets later
     follow-ups.
   - **Already on a task:** an issue that is already on an open task (for
     example "still there" from an earlier inspection) is not put on a
     second one.
   - **Fixing a tree:** tasks use the existing fix-task path. The worker
     marks each tree's issue fixed with a photo when required, and the
     engineer approves it when the task needs review.

   **Weed follow-ups (group b):**
   - The hourly job checks each weed task chain.
   - **14 days after the last weed task in the chain is completed**, it
     creates the next weed-control task:
     - only the trees whose weed issue is still open;
     - same section, all active workers, title "Weeds follow-up 2 ·
       Section G".
     - If a task runs late, the next one moves later too (owner decision).
   - The chain stops when every weed issue on it is resolved or dismissed.
     The engineer can also stop it from the task page.
   - The 06:00 summary tells the worker about the new task, like any
     scheduled task.

   **Tree health (group c):**
   - Approval sets each tree's `health_status` from its open health
     issues.
   - **More than one health issue on a tree:** the status follows the most
     severe one. On a tie the order is Diseased, then Damaged, then
     Yellowing, then Stunted.
   - **Back to healthy** when the last of those issues is resolved or
     dismissed, either by the engineer or by a later inspection that no
     longer sees it (owner decision).
   - **New health values in the database:** `diseased`, `damaged`,
     `stunted` and `yellowing`.
     - Each gets its own icon and colour in `app_visuals.dart`, and an
       Arabic and English label: مريضة، تالفة، متقزّمة، مصفرّة.
     - **Safety first, as with the issue types:** the app learns to read
       unknown health values (as "needs engineer review") and is deployed
       **before** any tree gets a new value. Today an unknown value would
       stop the farm data loading on older app versions.
   - The map's "colour by health" then uses this real status, plus grey for
     trees not inspected in 14 days.

### Database

- **New RPC `approve_inspection_review(task_id, decisions, assignments,
  note)`.** It is managers only and runs as one transaction:
  1. checks every issue belongs to this inspection;
  2. sets each one open (with any severity change) or dismissed, and
     writes `tree_issue_events`;
  3. creates the water-and-dripper task and the weed task through the
     existing `create_issue_fix_task` path, assigned to all active
     workers;
  4. starts a weed chain for the weed task;
  5. sets tree health for group c;
  6. approves the inspection task through the same path as `review_task`.
- **Weed chains:**
  - a new table `weed_follow_up_chains` (section, worker, last task, next
    due date, stopped);
  - `private.run_weed_follow_ups()` runs inside the hourly notification
    job and creates the next task when one is due.
- **Health:**
  - four new `tree_health_status` values, added in their own migration
    first;
  - `private.refresh_tree_health(tree)` works out a tree's health from its
    open health-group issues;
  - it is called on approval and whenever an issue on that tree is
    resolved or dismissed (trigger on `tree_issues`).
- **Dry runs, rolled back,** on the live section G inspection:
  - approve it and check the two tasks, the chain and the health of the
    15 trees;
  - then fake 14 days with the weed task completed, and check the
    follow-up.
- **Dry run:** a rolled-back run on the live section G inspection, which
  checks the counts after approval.
- **Existing stuck issues:** the 25 issues already in review get handled
  the moment someone reviews the waiting section G inspection with the
  new page. Nothing has to be migrated.

### Tests

- Widget tests in English and Arabic for: the summary numbers, filters,
  confirm and dismiss, severity change, the approve payload, and the
  fix-task step.
- A golden of the review page.
- Database: the dry run above.

---

## Phases

| Phase | What |
|---|---|
| H0 | Safety: unknown health values read as "needs engineer review"; health statuses get icons and colours (existing and the four new ones); deployed before any tree gets a new status |
| C1 | Colour sets (valves, sections, health) in `app_visuals.dart`, with distinctness and contrast tests |
| C2 | Painter colour modes, valve diamonds in their colour, the legend, the choice remembered |
| C3 | The palette button in the header and on the full-screen map (replacing ⊙ and ⟲); goldens of the four modes |
| R1 | Database: `approve_inspection_review` (issue decisions, the water task, the weed task and chain, tree health), weed follow-ups in the hourly job, the health trigger; rolled-back dry runs on the section G inspection |
| R2 | Review page for inspections: summary, map, issue list with photos and decisions |
| R3 | The approval sheet (the three groups, their tree counts, the task date) and return; the weed chain shown and stoppable on the task page; the new health statuses on the tree page |
| R4 | Real photo thumbnails in the generic review for every task type |
| Deploy | At the end: the database migrations (new enum values first), then staging and production. The first real approval is the waiting section G inspection, done in the new app |

## Owner decisions (2026-10-19)

1. **Health colours:** green for no open issue, the severity colour for the
   worst open issue, and **grey for trees not inspected in the last 14
   days**.
2. **Approving an inspection:** every issue found starts **confirmed**. The
   engineer only marks wrong ones or changes a severity.
3. ~~Fix tasks offered per section~~, replaced by the grouping below.
4. **Approval sorts issues (replan):**
   - water and dripper issues go on one task per section;
   - harmful weeds go on a separate task per section, followed up every 14
     days until resolved;
   - pest or disease, tree damage, dwarfism and yellow leaves change the
     tree's health and get no task.

5. **Group c health:** a new status for each type: Diseased, Damaged,
   Stunted, Yellowing.
6. **Workers:** generated tasks and weed follow-ups go to all active
   workers.
7. **Weed timing:** the next follow-up is due 14 days after the previous
   weed task is done.
8. **Recovery:** a tree is back to healthy when its last health issue is
   resolved or dismissed, or no longer seen by a later inspection.

### Choices I made (say if you want them different)

- **"Other"** gets no task; the tree becomes *Needs engineer review*.
- **Several health issues on one tree:** the status follows the most severe
  one; on a tie, Diseased, then Damaged, then Yellowing, then Stunted.
- **The task type** of the water task is *dripper maintenance* when every
  issue is a dripper problem, otherwise *irrigation*.

## Progress

| Phase | Status |
|---|---|
| H0 | Done (13e74fb). `TreeHealthStatus` gains diseased, damaged, stunted and yellowing, each mirroring its issue's picture; an unknown status reads as "needs engineer review". The tree sheet shows the translated status, and the icons guide lists health. Dwarfism moved to brown so that stunted doesn't look healthy |
| C1 | Done (90404aa). `MapPalettes`: 10 valve colours, 12 section colours, "not checked" grey |
| C2–C3 | Done (d5cb525). `MapColorBy` with zone, mainline valve, section and health. The palette button replaces ⊙ and ⟲, and a collapsible key shows the current mode. The choice is stored on the device (`awf_map_color_by`). Every one of the 1,539 trees maps to one of ML-01 to ML-10 |
| R1 | Done in the database repo (21d0c35). Migrations: the four health values (applied); `last_inspected_at` (applied before the app); `approve_inspection_review`, the health trigger, weed chains and the relaxed `set_task_tree_issues` (applied after the app). The rolled-back dry run on section G: 24 issues opened and 1 dismissed; the water task got 6 issues and the weed task 3, each for 2 workers; 10 trees diseased and 5 damaged; "not seen" brought a tree back to healthy; follow-up (2) took the 2 weed issues still open |
| R2–R4 | Done (80d101d). The inspection review panel: summary, severity map, issue list with photos and decisions, a preview of what approval does, and Approve. The plain photo list shows real thumbnails (`StoredPhoto`) |
| R3 (rest) | Done (17a975d). Weed tasks show their follow-up round, and managers can stop the chain |
| Deploy | Database and app on 2026-10-19, in the safe order: the column, then the app, then the approval migration |
| People | Approve the waiting section G inspection on the iPhone. Check the two tasks reach the workers and that the map's health colours show the diseased and damaged trees |

**Notes:**
- **Who a fix task is "claimed by":** on an all-workers task, the issues
  are claimed by the engineer who approved. Every worker on the task can
  still see and fix them; only the "claimed by" name shows the engineer.
- **Older app versions:** an app version from before today's deploy, still
  cached on a phone, could fail to load the farm once a tree has a new
  health status. Opening the app again loads the new version.

