# Offshoots on the dashboard and the map (owner only)

Owner request 2026-10-24: use the offshoot counts on the dashboard, for the
owner only. Live data that day: 93 offshoots counted on 294 of 1,539 trees
(21–22 October), at most 5 on a tree.

## Owner decisions (2026-10-24)

- A dashboard card with **totals and coverage** and **per-section tiles**.
- The map gets an **Offshoots** colour (owner only); a section tile opens
  the map on that section in that colour.

## Work

| Step | What | Status |
| --- | --- | --- |
| O1 | Database: `get_tree_offshoots(farm)`, the latest count per active tree, owner only (offshoot rows are owner-only already) | done |
| O2 | App data: `farmOffshoots` on the tree record repository; `OffshootController` (owner only, cached on the phone for offline, updated at once after an Edit or a walk count); `OffshootSummary` per farm and section | done |
| O3 | Dashboard card: offshoots, trees counted of all with a bar, average per counted tree, last count; a tile per section; follows the dashboard's section choice; pull to refresh reloads it | done |
| O4 | Map: colour by → Offshoots (none, 1, 2–3, 4+, not counted) for the owner only; `/map?color=offshoots` | done |
| O5 | Arabic and English text, tests, goldens; deploy the database, then the app | done |

## Notes

- The big `get_owner_dashboard` stays as it is: engineers use it too, so
  owner-only numbers come from their own function.
