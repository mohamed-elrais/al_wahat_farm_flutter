# Map "colour by" and a useful inspection review

Started 2026-10-19 from the owner's requests and an iPhone screenshot of the
section G inspection review. Owner decisions are recorded at the end;
nothing is built yet.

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
| 4. Tree health | healthy, or worst open issue | The `health` field is "healthy" on all 1,539 trees, so it is useless. Health has to come from **open issues**, the same rule as the dashboard's health score |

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
    - no open issue: calm green;
    - an open issue: the colour of its worst severity, using the
      app-wide severity ramp with the "low" step made distinct from
      healthy green;
    - **grey** for trees with no inspection in the last 14 days (owner
      decision 1), so "no issue" is never mistaken for "healthy". An open
      issue still shows its severity colour even when the tree is overdue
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
- **Approving the review does nothing to the issues.** All 25 issues from
  that inspection, **including 4 urgent**, are still "in review". In the
  database only a single-issue engineer-review task can move an issue to
  "open", and the fix-task tool refuses "in review" issues. So nothing an
  inspection finds can become work today.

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
│ Section G: 24 confirmed issues on 20 trees                    │
│ [Create one fix task for section G]  (who, when, untick any)  │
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
5. **Next step (owner decision 3):**
   - after approval, the page offers **one fix task for the section**,
     with every confirmed issue on it;
   - the engineer picks who and when, can untick issues to leave out, and
     the title is filled in ("Fix issues · Section G");
   - it uses the existing `create_issue_fix_task`, which takes any list of
     issues, so no database change is needed for this step;
   - mixed issue types make a "general" task, and the priority is the
     worst severity.
6. **The generic photo list is fixed for every task type:** it shows real
   thumbnails with the photo's caption, using the same photo links as the
   rest of the app.

### Database

- **New RPC `approve_inspection_review(task_id, decisions, note)`:**
  - managers only;
  - checks every issue belongs to this inspection;
  - sets each one open (with any severity change) or dismissed, and writes
    `tree_issue_events`;
  - approves the task through the same path as `review_task`, all in one
    transaction.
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
| C1 | Colour sets (valves, sections, health) in `app_visuals.dart`, with distinctness and contrast tests |
| C2 | Painter colour modes, valve diamonds in their colour, the legend, the choice remembered |
| C3 | The palette button in the header and on the full-screen map (replacing ⊙ and ⟲); goldens of the four modes |
| R1 | Database: `approve_inspection_review`, with a rolled-back dry run on the section G inspection |
| R2 | Review page for inspections: summary, map, issue list with photos and decisions |
| R3 | Approve and return flow; one fix task for the section |
| R4 | Real photo thumbnails in the generic review for every task type |
| Deploy | Database first, then staging and production at the end, as before |

## Owner decisions (2026-10-19)

1. **Health colours:** green for no open issue, the severity colour for the
   worst open issue, and **grey for trees not inspected in the last 14
   days**.
2. **Approving an inspection:** every issue found starts **confirmed**. The
   engineer only marks wrong ones or changes a severity.
3. **Fix tasks:** offered **per section**, as one task for the section's
   confirmed issues, after approval.
