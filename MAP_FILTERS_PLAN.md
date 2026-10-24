# Map filters and actions

Owner request 2026-10-24, with a screenshot of the map's colour menu:
analyse every filter, the duplicate section filter, and the clash between
"colour by" and the issue filter; plan one clearer set of filters.

## Owner decisions (2026-10-24)

- Issues become a **colour by** mode; issue type, severity and status are
  filters that work with any colour. The issues chip goes.
- Trees that don't match are **faded**; one switch hides them.
- Sections are picked with **one compact chip** (several in the sheet).
- The filter sheet also filters by **health and grade**.

## What the map has today

| Control | Where | What it does |
| --- | --- | --- |
| Colour by (palette) | header, full screen | Zone, mainline valve, section, health, grade. Remembered on the device. A legend shows in the map's corner. |
| Layers | header, full screen | 7 switches: trees, planting pits, irrigation, buildings, zone valves, flush valves, water supply. Not remembered. |
| Section chips | row under the header | "All 12 sections" plus 12 wide chips (name / trees / pits), scrolled sideways. Zooms to the section and hides the trees of the others. |
| Section chip + list | full screen only | The same section choice in another form. |
| Active issues chip | under the section row, only when issues exist | Turns the issue layer on. |
| Issue filters sheet | button next to the chip | Issue type, **section (several)**, severity (one), status (one), "only matching trees". |
| Section actions | under everything, managers, one section chosen | Create task, create inspection, add pit: two rows of buttons on a phone. |
| Zoom, location, legend | over the map | — |

Links into the map: `/map?issues=1` (dashboard) turns the issue layer on;
`focus=tree|zone|section` opens on one thing.

## Problems found

1. **Two section filters that disagree.** The chip row picks one section;
   the issue sheet picks several. Choose B in the sheet, then tap chip C:
   the map shows C's trees but still counts and marks B's issues, so C shows
   none. Choosing 2+ sections in the sheet clears the chip row back to
   "All". Full screen has a third control for the same choice.
2. **Colour by is ignored while issues are on.** Trees turn severity
   colours, every other tree fades to 15 % of its grade or zone colour, and
   the legend disappears, yet the menu still ticks "Grade". Severity uses
   red, orange, yellow and green, the same colours that mean health and
   grade, so a green dot can mean "low severity" or "excellent". There is no
   way to see, say, the grade of trees with palm weevil.
3. **No filter for health or grade.** You can colour by them but cannot
   show only weak or weevil-infested trees.
4. **Hidden state.** Issue filters show only as a number on a button;
   "only matching trees" is buried in the sheet. The issue filter
   survives leaving the map; the section doesn't.
5. **Tapping a tree changes the section filter.** In the whole-farm view,
   tapping one tree hides the trees of the other 11 sections.
6. **Space on a phone.** Header + section row + issue row + two rows of
   section actions take about a third of the screen before the map starts.

## Proposal: three separate questions

- **Colour by** answers *what colour means*: zone, mainline valve,
  section, health, grade, and a new **issues** mode (severity colours, trees
  without an issue in light grey). Exactly one at a time; the tick and the
  legend always match the map.
- **Filter** answers *which trees*: sections, health, grade, and issues
  (type, severity, status). Trees that don't match are faded, or hidden
  with one switch. Filters work with any colour: "palm weevil" + colour by
  grade shows the weevil trees by grade.
- **Layers** stays for *what else is drawn* (pits, pipes, valves,
  buildings).

### Phone layout (mirrored in Arabic)

```
┌────────────────────────────────────────┐
│ Farm overview          ⛶   🎨   ◫   ⚲ ³ │  full screen, colour, layers, filter (count)
│ [▦ All sections ▾] [Palm weevil ✕] [High ✕] Clear │
│ ┌────────────────────────────────────┐ │
│ │                                    │ │
│ │               map                  │ │
│ │                                    │ │
│ │ 🎨 Grade  ● excellent ● good …     │ │
│ └────────────────────────────────────┘ │
```

- One line under the header: a **section chip** (tap for the list of
  sections with tree and pit counts, ✕ for the whole farm), then one chip
  per active filter with ✕, then "Clear". With nothing filtered it is just
  the section chip. Full screen shows the same line.
- **One filter sheet** (⚲), the same in normal and full screen: sections
  (12 small chips, several allowed), health, grade, issue type, severity,
  status (all several-choice chips), "hide trees that don't match", a live
  count and **Show 37 trees**.
- **Section actions** become one "Section B ⋯" button in that line
  (managers, one section chosen): create task, create inspection, add pit.
  Also available in full screen.
- The **issues chip** goes; colour by → issues replaces it. The dashboard
  link opens the map coloured by issues (not saved as the device choice).
- Tapping a tree selects it without changing the section filter.
- Tapping a section's label on the map chooses that section.

## Work

| Step | What | Status |
| --- | --- | --- |
| F1 | One `MapFilter` value (sections, health, grades, issue types, severities, statuses, hide others) with a tested `matches` function; it replaces `_section`, `_issueSections`, `_issueFilter` and the separate issue fields. Painter takes the matching tree ids and the chosen sections. | done |
| F2 | Colour by → issues: severity colour for trees with matching issues, grey for others; legend with the severity ramp. | done |
| F3 | The filter sheet (shared by normal and full screen) with live count. | done |
| F4 | The active-filter line: section chip and list, filter chips with ✕, Clear, section actions menu; replaces the chip row, the issues row and the two action rows. | done |
| F5 | Tree tap keeps the section; tap a section label to choose it; `/map?issues=1` → colour by issues. | done |
| F6 | Arabic and English text, widget tests (map_filter_test, map_reset_fullscreen_test, map_create_task_test, map_focus_test), goldens, tile test; commit, deploy staging and production. | done |

No database change.

## Notes

- The managers' issue list also holds resolved and dismissed issues; the
  map now uses only open and in-review ones (it used to mark trees with
  closed issues too).
- The filter results are worked out once per change (`_matches`): new
  sets would make the web map redraw every tile (see map-draw-batching).
- Leaving the map tab clears the sections (the camera goes back to the
  whole farm) but keeps the other filters, which stay visible in the line.
