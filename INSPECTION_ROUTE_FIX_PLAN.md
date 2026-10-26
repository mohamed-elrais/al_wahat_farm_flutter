# Inspection route fix (Section C pairs, aisle start)

Owner request 2026-10-26 (screenshot: Section C, station 40 of 107 shows
TREE-C-104 and TREE-C-133 together).

## What is wrong

Checked by running the route planner on the live trees (read-only).

1. **Trees far apart share a station.** The planner pairs the 1st tree of
   one row with the 1st tree of the other row, the 2nd with the 2nd, and so
   on, without looking at where they stand. That only works when both rows
   start at the same place.
   - Section C, aisle 3: row 5 has 17 trees (99–115) and row 6 only 11
     (128–138, east part). So 99 is paired with 128, …, 109 with 138: 11
     stations about 49 m apart.
   - Section D, aisle 7: row 14 has 4 trees (300–303) at the east end, paired
     with 277–280 at the west end of row 13: 4 stations about 150 m apart.
   - A, B, F and G are not affected.
2. **The last aisle of Section C starts at the far end.** Aisles simply take
   turns going east and west. Aisle 6 ends in the middle of the section
   (266 / 243), because rows 7–12 have only the east part. Aisle 7 (row 13)
   then starts at 277, 98 m to the west, and the inspector walks past trees
   277–288 to reach it and later walks back. 299 is 82 m away, and from there
   the walk goes 299 → 277, towards home. No other aisle in the farm starts
   at its far end.

## Fix (app only)

| Step | What | Status |
| --- | --- | --- |
| R1 | Pair by position: walk both rows of an aisle in step along the aisle; two trees share a station only when they stand level (within half a tree spacing). A tree with no partner gets its own station on its own side. C aisle 3 becomes 99…104 alone, then 105 + 128 … 115 + 138; D aisle 7 becomes 277…295 alone, then 296 + 300 … 299 + 303 | done |
| R2 | Each aisle after the first starts at the end nearest to where the last aisle ended (it only changes C aisle 7: 299 first, finishing at 277). The first aisle still starts at the lowest tree number, as the server requires | done |
| R3 | The walk map's turn for a one-station aisle no longer assumes the aisles take turns | checked, no change: the previous aisle is tried first, and a one-station aisle never flips (its start is its end) |
| R4 | Route version 3, so new and old walks can be told apart | done |
| R5 | Tests: live positions of Sections C and D as a test file; no station pairs trees more than one spacing apart; no aisle starts at its far end; A, B, F and G routes stay exactly the same. Refresh the old test copy of the farm (Section C was renumbered on 22 October) | done; the old test copy stays (refreshing it would change many map screenshots), the live copy is `test/fixtures/live_trees_2026_10_26.json` |
| R6 | Commit; deploy staging and production | done |

Owner decision 2026-10-26: no gate or "home" rule; the nearest end is enough (it only changes Section C).

## Effects

- **No database change.** The server accepts any order as long as every
  tree is in the walk once and it starts at the lowest number.
- **Only new walks change.** A walk keeps the route it was started with. No
  Section C or D walk is open now (C was submitted on 24 October; the open
  walk is in F, which doesn't change).
- **Same number of stations** (C 107, D 161): the short rows line up with
  the end of the long ones, so the partners simply move to the right
  stations.
- Old walks and their reviews keep showing the stations they were done with.
