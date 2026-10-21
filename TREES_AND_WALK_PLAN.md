# Tree grade, offshoots, inspection map and farm map filters

Started 2026-10-21 from the owner's eight requests. The owner's answers
are at the end, before the progress.

## What the code shows today

- **Current station colour.** Current-station trees are orange
  (`#CC6637`) and trees with an issue are rust (`#B65535`). The two are
  almost the same colour. The arrow to the next station is orange too.
- **"Next" button.** It uses the default Material height of 40 px, both on
  the walk screen and under the full map. The usual comfortable size for a
  thumb outdoors is 52–56 px.
- **Tree numbers.** The home map shows numbers once you zoom in. The
  inspection map draws dots only.
- **Map direction.** The inspection map is always north up. **Every
  section's rows run east–west**: A–F have 13–15 rows of 14–23 trees each,
  and G has 12 rows of 6. So the inspector always walks east or west. The
  route already defines "left" and "right" as the inspector's own left and
  right while walking (`_sideForLane`), but on a north-up map those trees
  appear at the top and bottom of the screen.
- **Map filters.** Issue type and section are single-choice dropdowns. The
  filter's section is the same setting as the map's selected section. The
  "Active issues (N)" chip counts every tree with an issue and ignores the
  filters.
- **Photos.** A tree's photos are in three places:
  - **report photos:** `task_photos` on the issue's review task;
  - **inspection photos:** `inspection_issue_observations.photo_storage_path`;
  - **task photos:** `task_photos` on tasks aimed at the tree.

  The live database holds 57 task photos and 55 inspection photos. No
  screen shows them per tree.
- **Trees table.** It has `health_status` and nothing for how good a
  healthy tree is or how many offshoots it has.

## 1. Tree grade (how good the tree is)

A new **grade**, separate from health. Health says what is wrong; grade
says how well the tree is growing.

Five grades (owner decision 2026-10-21):

| Grade | Arabic | Colour |
|---|---|---|
| Very weak | ضعيفة جدًا | red-brown |
| Weak | ضعيفة | orange |
| Average | متوسطة | sand |
| Good | جيدة | light green |
| Excellent | ممتازة | deep green |
| Not graded | غير مقيّمة | grey (the default) |

- **Database:** a new enum `tree_grade`. On `trees`: `grade` (null means
  not graded), `grade_set_at` and `grade_set_by`. A `tree_grade_events`
  table keeps every change with who, when, and the inspection if there was
  one, so the history is kept.
- **Tree sheet (owner and engineer):**
  - a "Grade" row with the colour chip and the date;
  - a picker of five tiles;
  - saved with an RPC `set_tree_grade(p_tree_id, p_grade, p_op_id)` that
    goes through the phone's outbox, so it works with no internet.
- **During the inspection (optional):**
  - the sheet that opens when you tap a station tree gets a row of five
    small grade tiles above the issues;
  - nothing is selected by default, so skipping it adds no taps;
  - the tree's button shows its grade once picked.
- **Applying an inspection grade:**
  - the grade travels with the station save, as an optional field per
    tree, so phones still on the old version keep working;
  - it is applied to the tree when the station reaches the server, not at
    approval, because a grade is an observation and nothing needs
    confirming.
- **Map:** a fifth **Color by** mode, "Grade". The legend shows the five
  grades plus "not graded".
- **Icons guide:** a grade section is added.

## 2. Offshoots (owner only)

**Only the owner can see or enter the count** (owner decision 2026-10-21).

- **Database:** a separate table, `tree_offshoot_counts`, with the tree,
  the count, the date and who entered it. It is not a column on `trees`,
  because every member can read `trees`.
  - Its RLS lets only the farm's owner read or write it, so the rule holds
    even if someone changes the app.
  - Each count is kept with its date, so you can see the trees that are
    producing.
- **Entry:** an RPC `set_tree_offshoots(p_tree_id, p_count, p_op_id)`,
  which also refuses anyone but the owner. It is optional: leaving the
  field empty changes nothing.
- **Tree sheet:** for the owner only, an "Offshoots" row with − / +
  buttons, a number field (0–50) and the date of the last count. Other
  members don't see the row at all.

## 3. Current station: its own colour

- Current-station trees become **purple, with a white ring** (`#6D4AA8`;
  owner decision 2026-10-21). No other map element uses purple: green
  means done, rust means issue, grey means not reached, blue means water
  and your position.
- The arrow to the next station and the dashed "ahead" path turn purple
  too.
- When you mark an issue on a current-station tree, a small rust dot shows
  inside its purple circle, so you see the station's state at a glance.
- The legend's "Current station" swatch changes to match. The home map
  doesn't change.

## 4. Bigger "Next" button

- "Next" and "Back" become **56 px tall**, with 16 px text and a 22 px
  icon, on the walk screen and under the full map.
- "Back" stays narrower than "Next", so the two can't be mixed up.
- The issue sheet's "Done" button gets the same height.
- A golden test at 200% Arabic text checks that the bar doesn't overflow.

## 5. Tree numbers on the inspection map

- Same rule as the home map: a tree's number shows next to it once the
  trees are at least 40 px apart on screen. The numbers stay upright and
  the same size on screen while you zoom.
- **The current station's trees always show their numbers**, in the small
  map too, so you can match the tree in front of you with the screen.
- Numbers come from `treeLabelNumber` (the last part of the tree code), as
  on the home map.

## 6. Rotating the inspection map: "walk up"

**My recommendation: turn the map so your walking direction points up,
using the route, not the phone's compass.**

- Because every aisle runs east–west, the map turns by a quarter turn:
  - **walking east**, north is on your left;
  - **walking west**, north is on your right.

  Your left-hand trees appear on the left of the screen and your
  right-hand trees on the right. This matches the station's tree buttons,
  which are already in left/right order.
- At each U-turn (the end of an aisle) the map turns half a turn with a
  short, smooth animation, when you tap "Next" into the new aisle.
- A small **north arrow** in a corner shows where north is.
- A button in the full map switches between **"Walk up"** (the default)
  and **"North up"**. The phone remembers the choice.
- Tree numbers, the GPS dot and the legend stay upright. Tapping a tree
  still opens the right tree.

**Why not the compass:**
- On an iPhone home-screen app the compass needs a separate permission
  prompt.
- Steel pipes, pumps and vehicles near the aisles throw it off.
- The map would wobble with every step.
- The route already knows exactly which way you face, so it needs no
  sensor and works without GPS.

**The small map on the walk screen changes too.** With walk up, a section
that is wide east–west becomes tall, so the small map can no longer show
the whole section at a readable size. It becomes a **close-up that follows
you**: about 6 stations ahead and 2 behind, plus the neighbouring aisles.
"Open map" still shows the whole section.

**More ideas:**
- **Next-aisle hint:** on the last station of an aisle, the next aisle
  lights up and a U-turn arrow shows which way to turn. The panel already
  has the text; this puts it on the map. Small; I recommend it with the
  rotation.
- **"You are at station N?"** When GPS is on and puts you clearly at
  another station (more than 2 stations away), a small banner offers to
  jump there. Phone GPS is only accurate to about 5 m and the trees are
  8 m apart, so this would only suggest, never jump by itself. **Later**,
  after we see how good GPS is in the field.
- **Bigger tap area for station trees** on the full map, since your hands
  are often busy. Done together with the numbers.

## 7. Map filters: several types and sections, and a count

- **Issue type and section** become multi-select chips in the filter
  sheet. For example: dwarfism + yellow leaves, in sections A and C. "All"
  means none ticked.
- **Severity and status stay single choice**, unless you want those
  multi-select too.
- **Live count:** while you tick, the sheet shows "**12 trees match**" (and
  the number of issues). The apply button reads "**Show 12 trees**".
- **On the map:**
  - the chip reads "**Active issues: 12 of 40 trees**" when filters are on,
    and the tune button shows how many filters are on;
  - after applying, the map fits to the matching trees, or to the chosen
    sections when nothing matches;
  - "Show matching trees only" stays.
- The filter's sections are kept **separate from the map's selected
  section**, which stays single, since it zooms and drives the section
  buttons. Choosing exactly one section in the filter still selects it on
  the map, as now.
- The full-screen map gets the same sheet, count and chip.

## 8. Photos of the selected tree

- **Tree sheet:** a **"Photos (N)"** button next to "Report an issue". It
  is greyed out with "No photos" when there are none.
- **Gallery screen:**
  - a grid of thumbnails, newest first, under date headings;
  - each photo shows where it came from (issue report, inspection, task
    done), the issue type icon, who took it and when;
  - tapping opens the full-screen zoomable view, where you swipe left and
    right between photos.
- **Data:** one RPC, `get_tree_photos(p_tree_id)`, returns the photos from:
  1. report and resolution photos on the tree's issues;
  2. inspection photos of the tree;
  3. photos on tasks aimed at **this tree alone**.

  Photos from section-wide tasks (for example a water task across
  20 trees) are left out, because they don't show this tree.
- The RPC checks that the caller is an active farm member, and paths go
  through the existing R2/Supabase photo links.
- The photos need internet. Without it the gallery says so and offers to
  try again.

## Database changes

All in the database repo, as new migrations:

1. `tree_grade` enum, in its own migration, before anything that uses it.
2. Columns `grade`, `grade_set_at` and `grade_set_by` on `trees`;
   tables `tree_grade_events` and `tree_offshoot_counts` (owner-only RLS).
3. RPCs `set_tree_grade`, `set_tree_offshoots` (owner only) and
   `get_tree_photos`. `save_inspection_station` accepts an optional grade
   per tree.

**Deploy order** (as last time):
1. Apply the columns and enum first. They are harmless to the current app.
2. Deploy the app that reads them.
3. Apply the RPCs.

Checks on the live database are read-only, plus dry runs that are rolled
back. No test records.

## Phases

| Phase | What | Database |
|---|---|---|
| T1 | Inspection map: purple current station (3), 56 px buttons (4), tree numbers (5) | — |
| T2 | Walk up rotation, north arrow, follow-me small map, next-aisle hint (6) | — |
| T3 | Farm map filters: multi-select type and section, live count, chip "12 of 40" (7) | — |
| T4 | Tree photos: `get_tree_photos`, Photos button, gallery with swipe (8) | RPC |
| T5 | Tree grade and offshoots: columns, history, RPCs, tree sheet, outbox, optional grade in the inspection, "Grade" colour mode (1, 2) | enum, columns, tables, RPCs, station save |
| T6 | Tests and goldens (Arabic 390 px and 200% text), deploy to staging and production | — |

T1–T3 are app-only and can ship first, if you want them sooner.

## Tests

- **Unit:**
  - the rotation angle for walking east and west, and at U-turns;
  - tapping a tree on the rotated map maps back to the right tree;
  - filter matching with several types and sections, and the counts;
  - grade and offshoot parsing, with unknown values falling back.
- **Widget:**
  - the Next button is at least 56 px tall;
  - the filter sheet's live count and the "12 of 40" chip;
  - the tree sheet's grade picker, and offshoots for the owner only;
  - the gallery's grid and swipe.
- **Goldens:**
  - the walk map: purple current station, numbers, walk up east and west;
  - the farm map in Grade mode;
  - the gallery in Arabic.
- **Database dry runs:**
  - `set_tree_offshoots` refused for an engineer and accepted for the
    owner;
  - `get_tree_photos` returns all three sources for a section G tree.

## Owner decisions (2026-10-21)

- **Grade:** set on the tree sheet by the owner and engineers, and
  optionally by the inspector during the walk.
- **Grade levels:** five (very weak, weak, average, good, excellent).
- **Offshoots:** only the owner can see and enter them.
- **Current station:** purple.

## Progress

| Phase | Status |
|---|---|
| T1–T2 | Done (0e0e734). Purple current station, with a rust dot for a tree given an issue at this station. Next, Back and Done are 56 px. Tree numbers show once trees are 40 px apart, and always for the current station. The map turns walk-up from the route; it flips at each U-turn (animated on the small map), shows a north arrow, and a switch in the full map goes back to north up, remembered on the phone. The small map follows the station; the next aisle lights up at the end of an aisle. The full map opens zoomed far enough to show tree numbers |
| T3 | Done (afec6f1). Issue type and section are multi-select chips with a live "N trees match · M issues" count and a "Show N trees" button. The chip reads "Active issues: N of M trees". The map fits the matching trees |
| T4 | Done (db9082a; database c853e16). `get_tree_photos` (security invoker) returns inspection photos per tree, photos on the tree's own issue tasks and on tasks aimed at it alone, once per storage path. Inspection tasks are left out on the task side: issues found in an inspection link to the whole section's task. Live: 55 photos across 55 trees |
| T5 | Done (d44d88f; database 106c780). `trees.grade` plus its history; `set_tree_grade` for owners and engineers, or the inspector of an open inspection that includes the tree, and an older choice never replaces a newer grade. `tree_offshoot_counts` is owner-only, both reading and writing. Both save on the phone first through the outbox. The map has a "Grade" colour mode. The walk's issue sheet has an optional grade row; the grade is sent after the station |
| T6 | 646 tests pass. Migrations applied on 2026-10-21 before the app deploy (dry runs rolled back: engineer, owner, worker and worker-inspector cases). App deployed to staging and production |
| People | On the iPhone: walk a few stations walk-up and check left and right match your hands; tap Next with gloves; filter by two issue types; open Photos on a section G tree with an inspection photo; grade a tree and count offshoots as the owner |

**Changed from the plan:**
- A grade picked during the walk is its own queued operation sent right after the station, instead of a field inside `save_inspection_station`. The large station function stays unchanged, and the database checks the inspector's right to grade.
- Offshoot counts are 0–50 in the app; the database accepts up to 500.
