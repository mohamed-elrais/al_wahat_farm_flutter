# Farm map: less crowded at every zoom

Started 2026-10-19 from the owner's iPhone screenshot of the farm map,
zoomed in on a planted section with issues; the full-screen controls (5)
were added the same day. Owner decisions and progress are
recorded at the end.

## What makes it crowded

Measured in the code and on the live data (read-only):

1. **Sizes are fixed to the map, not the screen.**
   - Palms are about 8 m apart, which is about 9 map units.
   - Every marker is sized in map units: a tree's radius is 4.4, an issue
     ring 7.6, a pit 4.2, a pipe 1.5–3 wide.
   - Zooming in therefore enlarges the markers exactly as much as the gaps
     between them. The crowding is the same at every zoom, which is what
     the screenshot shows.
   - At the closest zoom (8×) a tree's issue ring is about 120 px wide on
     screen, while trees are about 72 px apart. The pipes become 12–24 px
     bands, and the valve diamonds cover the trees beside them.
2. **Each tree with an issue draws three things:** the tree dot, a coloured
   ring around it, and a number badge to its upper right. The ring and badge
   reach over the neighbouring trees, so the numbers overlap ("2" behind
   "1" in the screenshot).
3. **1,876 planting pits are on the map, all of them "planned".**
   - That is more pits than trees (1,539).
   - Each is a grey ring with a dot, and they fill the unplanted areas
     shown at the top and right of the screenshot.
   - The pits layer is on by default.
4. **Section labels** (a 44 × 34 card with the letter and tree count) also
   grow with zoom and cover trees in the middle of the section.

## The fix

### 1. Sizes follow the screen, up to the room available

Every marker gets a size in screen pixels, which is then turned into map
units for the current zoom. This is already done for the blue "you are
here" dot.

| Thing | On screen |
|---|---|
| Tree | radius = 35% of the screen gap between trees, between 1.5 and 9 px |
| Tree with an issue | a little larger than a tree (see 2) |
| Pit | about 70% of a tree, thin outline |
| Valve diamond | 6 px, 8 px when selected |
| Mainline / submain / branch line | 3 / 1.5 / 1.2 px |
| Section label | fixed 44 × 34 px; hidden once zoomed in so far that the section fills the screen (the header already names the section) |

**Effect:** zoomed out, the farm looks as it does today. Zoomed in, trees
stay small dots with clear space between them, so zooming in finally
separates them.

**Speed:**
- The map is redrawn only when the zoom crosses a step (every 25%), not on
  every frame of a pinch. That keeps it smooth on the iPhone 11.
- Tap tolerances already scale with zoom, so taps keep working.

### 2. One calm marker per tree with an issue

- **The tree dot itself takes the severity colour,** from the same scale as
  in the lists: urgent red, high orange, medium mustard, low green. This
  replaces the separate ring and badge. Trees without issues fade, as they
  do now in issue mode.
- **The number of issues** shows inside the dot only when the tree has 2
  or more issues and you are zoomed in enough for it to be readable. A
  single issue needs no number.
- **The selected tree** gets a white ring, as now.

```
now (zoomed in)              proposed (zoomed in)
 ((●))①((●))②                 ●    ●    ②    ●
((●))((●))①                   ●    ●    ●    ●
```

### 3. Planting pits

- Planned pits become tiny, faint dots, so the empty areas look calm but
  still show where trees will go (owner decision 2).
- In both cases, pits that are dug, prepared or planted keep their status
  colours, because they mean progress.

### 4. Detail when close (small extra)

When zoomed in far enough that trees are at least 40 px apart, each tree
shows its number in that section (for example "23"), small and grey beside
the dot. That helps find a tree in the field without tapping each one.
Zoomed out, numbers never show.

### 5. Full-screen map: the same controls as the normal map

**Now:**
- The full-screen map has only the issue button, the issue filters and
  exit.
- Tapping a tree there also selects its section. Other sections fade and
  their trees disappear.
- There are no section chips, no "All", no reset and no layers button, so
  you can't undo the selection or change layers without leaving full
  screen.
- Tapping empty ground clears only a selected valve, not a tree or a pit.

**Proposal:** a slim control bar at the top of the full-screen map.

```
┌──────────────────────────────────────────┐
│ [Section B ✕]  [⟲]  [◫ layers]  [⚠][⚙]  [⤡] │
└──────────────────────────────────────────┘
```

- **Section chip:** shows the selected section with ✕ to go back to the
  whole farm. Tapping the chip itself opens the section list (All, A, B, …)
  to switch section without leaving full screen.
- **Reset (⟲):** clears the section, tree, pit and valve selection and fits
  the whole farm, like the reset on the normal map.
- **Layers:** the same menu as the normal map (trees, pits, irrigation,
  utilities, valves, flush valves, water supply). It becomes one shared
  widget so the two can't drift apart.
- **Issues and filters** stay as they are. **Exit** stays in its corner.
- **Tapping empty ground** clears the selected tree, pit or valve. The
  section stays until you press ✕ or reset.
- Everything changes the same state as the normal map, so leaving full
  screen keeps the same section, layers and selection.

## Phases

| Phase | What |
|---|---|
| M1 | Screen-sized markers, lines and labels, redrawn only when the zoom crosses a step. Unit tests check that sizes stay constant on screen across zoom levels. Goldens of the whole farm, a section, and a close zoom |
| M2 | Issue markers: severity-coloured trees, numbers only for 2+ issues when zoomed in. Updated issue-mode tests and goldens |
| M3 | Planned pits as tiny faint dots; other pit statuses keep their colours |
| M4 | Tree numbers when zoomed in close |
| M5 | Full-screen controls: section chip with ✕ and a section list, reset, the shared layers menu, and tapping empty ground to clear a selection. Widget tests: clear a section, switch section, toggle a layer in full screen and find it still set after leaving; also in Arabic |
| Check | The owner opens the map on the iPhone at section B with issues on, and pinches from the whole farm down to single trees |

As before, the app is tested and committed after each phase and deployed
to staging and production at the end. No database changes are needed.

## Owner decisions (2026-10-19)

1. **Issue look:** colour the tree. The dot takes the severity colour, and
   a number shows inside only for 2 or more issues when zoomed in. No rings
   or badges.
2. **Planned pits:** small and faint. Dug, prepared and planted pits keep
   their colours.

## Progress

| Phase | Status |
|---|---|
| M1 | Done (ae6cbb0). `FarmMapSizes` turns screen pixels into canvas units at the current zoom. A tree's radius is 35% of the on-screen gap between trees, from 1.3 to 9 px; lines stop growing at 1.5–4 px. The map is redrawn in 25% zoom steps. Section cards are drawn on top and hide once trees are 30 px apart. Goldens `map_clarity_{farm,section,close}_390x640.png` |
| M2 | Done (b93feeb). A tree with an issue is one dot in its severity colour, 20% larger than a tree. The count shows inside for 2 or more issues once the dot is 7 px across |
| M3 | Done (454ea02). Planned pits are faint dots of 0.7–2.5 px; other pit statuses keep their rings |
| M4 | Done (5f6da53). Once trees are 40 px apart, each shows the number from its label code (TREE-B-023 → 23) |
| M5 | Done (7436dd4). The full-screen bar has reset, the shared layers menu, issues and filters, and exit; a section chip under it has ✕ and opens a section list. Tapping empty ground clears the selection. Tests cover clearing, switching, reset, layers kept after leaving, and Arabic. Golden `map_clarity_fullscreen_390x844.png` |
| Deploy | Staging and production on 2026-10-19, after all five phases |
| People | On the iPhone, open the map with issues on and pinch from the whole farm down to single trees. In full screen, select a section and clear it with ✕, then switch a layer off |

**Note:** at whole-farm zoom a tap within 30 px of a valve still selects the valve before a tree, as before. Zoom in or choose a section to tap single trees.

