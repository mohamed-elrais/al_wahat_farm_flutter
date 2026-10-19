# Inspection walk: shorter header, two palm issues, a useful full map

Started 2026-10-19 from the owner's iPhone screenshots of section B,
station 1. Owner decisions and progress are recorded at the end.

## 1. One compact header

### Now

The top of the walk screen is about 170 px tall before the map starts. It
is made of four separate blocks:

- an eyebrow, "جولة القسم";
- a large title, "فحص الأشجار", with "Section B" under it and a back arrow;
- a progress bar with "تم فحص 0 من 330 شجرة";
- a row with "المحطة 1 من 176" and the pause button.

The screen says "inspection" three times (eyebrow, title, and the task you
came from). The station and tree counts sit in two different rows.

### Proposal

Merge the four blocks into about 75 px:

```
┌────────────────────────────────────────┐
│ →  Section B · فحص الأشجار     ⏸ إيقاف │
│    المحطة 1 من 176 · 0 من 330 شجرة     │
│    ▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬     │
└────────────────────────────────────────┘
```

- **Line 1:** back arrow, the section name in a medium title with "فحص
  الأشجار" after it, and pause on the far side.
- **Line 2:** station number and trees checked together.
- **Line 3:** a thin progress bar.

The eyebrow goes. The station row goes too, because its text moves to
line 2 and pause moves to line 1. The same header is used before starting
and while a manager watches, but pause shows only while walking.

**What this gains:** about 95 px. That is enough for the two tree cards and
their "Report issue" buttons to be fully visible above the
"كلها سليمة · التالي" bar on an iPhone 11, with the bigger map.

## 2. Two new issue types: Dwarfism and Yellow leaves

| | Dwarfism | Yellow leaves |
|---|---|---|
| Arabic | تقزّم | اصفرار الأوراق |
| Database value | `dwarfism` | `yellow_leaves` |
| Picture | the tree icon with a down arrow in its corner, like "Tree damage" uses ✕ | a leaf, in a new mustard yellow (dark enough to read on the cream background) |
| Fix task made for it | engineer review | engineer review |

The type picker grows from 7 to 9 tiles, which makes a neat 3 × 3 grid on a
phone.

### What changes

**Database**, in two migrations, because Postgres can't use a new enum
value in the same step that adds it:

1. Add the two values to `tree_issue_type`.
2. Update the places that name every type:
   - `task_type_for_tree_issue`, which chooses the fix task;
   - the Arabic and English issue names in the notification and dashboard
     alert texts. Without this, the new types would show as "Other issue".

   `is_water_issue` stays as it is, because neither type is a water
   problem. The dashboard's "by type" counts pick up new types by
   themselves.

**App:**
- Add the types to the `TreeIssueType` enum, with wire values and English
  and Arabic labels.
- Give each one a fixed picture in `app_visuals.dart`, and add both to the
  icons guide.
- **Safety fix:** today an app that meets a type it doesn't know fails to
  load the issue list. Phones still running last week's app would hit this
  as soon as someone reports a dwarfism issue. Unknown types will read as
  "Other" from now on.
- Release order: deploy the app first, then add the database values, so
  most phones have the new app before the first new report.

**Tests:**
- Run the database changes as a rolled-back dry run on live data. It
  reports one new-type issue and checks the fix task and notification text.
- Add app unit tests and update the goldens (the picker and the icons
  guide).

## 3. A full map you can walk with

### Now

The full map is view-only. You can zoom and pan, and tapping an inspected
tree takes you back to its station. To report or move on you must close the
map, so nobody keeps it open while walking.

### Proposal

The full map becomes a second way to walk, with the same actions as the
main screen.

```
┌────────────────────────────────────────┐
│ ✕          خريطة الفحص                 │
│                                        │
│        (zoomable map, follows the      │
│         current station)               │
│                                        │
├────────────────────────────────────────┤
│ TREE-B-001 ✓ سليمة  │ TREE-B-023 ✓ سليمة│  ← tap to report
│ [‹ السابق]   [✓✓ كلها سليمة · التالي]  │
└────────────────────────────────────────┘
```

**a. Tap a tree to report it.** Each tree is hit-tested, picking the
nearest tree within a finger's width at the current zoom. The tapped tree
gets a ring.

| Tree tapped | What happens |
|---|---|
| In the current station | The report sheet opens straight away. It is the same sheet as on the main screen, so photos, severity and notes all work |
| In a station already saved | That station opens, then its report sheet. Changes are saved again when you press next |
| In a station not reached yet | Blocked, with the message "You'll reach this tree at station N", as today; the walk stays in order |

**b. Next and back on the map:**
- A bottom panel shows the station's two tree chips (code and state; tap
  one to report) and the same two buttons as the main screen: "‹ Previous"
  and "All healthy · Next" (or "Save · Next" once an issue is chosen).
- When you press next, the map moves to the new station if you are zoomed
  in, so it keeps up with you along the aisle. A turn-around instruction
  appears on the panel at the end of an aisle.
- Closing the map returns to the main screen at the same station.

**How it's built:**
- The walk's state (station, marks, chosen issues, busy) moves into a small
  controller shared by the main screen and the map. Both always show the
  same thing, and the saving code isn't duplicated.
- The map page only draws and forwards taps.

**Tests:** widget tests for:
- tapping a tree in the current station;
- tapping a tree in a saved station;
- tapping a tree not reached yet;
- next and previous from the map, and the map following the station.

Each test runs in English and Arabic. The full map also gets a golden.

## Phases

| Phase | What | Needs a decision |
|---|---|---|
| U1 | Compact header; golden of the walk screen at 390 × 844 | no |
| U2 | Unknown issue types read as "Other" (safety fix), deployed before U3 | no |
| U3 | Dwarfism and yellow leaves: database migrations with a dry run, app types, pictures, labels, fix tasks | decided |
| U4 | Full map: shared walk controller, tap a tree to report, previous and next, follow the station | decided |

Each phase is tested, committed, and deployed to staging and production,
like the earlier plans.

## Owner decisions (2026-10-19)

1. **Dwarfism** creates an engineer review task: the engineer looks first,
   because dwarfism has many causes.
2. **Yellow leaves** also creates an engineer review task: yellowing can
   come from nutrition or from water, so the engineer decides.
3. **A tree not reached yet**, when tapped on the full map, is blocked with
   "You'll reach this tree at station N". The walk stays in order.

## Progress

| Phase | Status |
|---|---|
| U1 | Done (6361598). The header is the section name and pause on one line, then the station and trees inspected over a thin bar. "Tree inspection" was dropped from the top line because the progress line already says "inspected". Pause turns icon-only at large text sizes. Arabic golden `inspection_walk_ar_390x844.png` |
| U2 | Done (5bbfa88). Unknown issue types read as "Other" |
| U3 | Done: app 612899c, database 77119f5. Dwarfism is a tree in tree green with a down arrow; yellow leaves is a leaf in mustard. Both create engineer review tasks. The live database was changed in two steps: the enum values first, then a rolled-back dry run of the second migration (fix tasks engineer review; titles "مشكلة جديدة: تقزّم" and "New issue: Yellow leaves"), then the real migration |
| U4 | Done (3e70e3b). The walk screen shares its state with the full map through `InspectionWalkControls`. The map opens zoomed so the trees fill about 90% of the height, centred on the station without showing empty canvas. It follows each station change while zoomed in, and closes when the walk leaves its stations. Tests: reporting from the map, trees further along blocked, next and back, Arabic panel, golden `inspection_full_map_ar_390x844.png` |
| Deploy | Database applied 2026-10-19; app deployed to staging and production after all four phases, as the owner asked |
| People | On the iPhone: walk a few stations from the full map, report a tree from it, and report a dwarfism or yellow-leaves issue, then check the engineer review task it creates |

