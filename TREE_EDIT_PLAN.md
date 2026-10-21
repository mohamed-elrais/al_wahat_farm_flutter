# Tree check in the walk and the tree sheet's Edit form

Owner request 2026-10-21, after TREES_AND_WALK_PLAN.md.

## Owner decisions (2026-10-21)

- Grade in the inspection stays **optional**.
- The Edit form offers **every health status**, and only the owner and
  agricultural engineers see it.
- **Newest wins** for health: a status set by hand stays until one of the
  tree's issues next changes, then the issues decide again. "Inactive" stays
  until someone edits it again (the database already leaves inactive trees
  alone).
- Offshoots stay owner only.

## Work

| Step | What | Status |
| --- | --- | --- |
| E1 | `set_tree_health` + `tree_health_events` (migration 20261021120000), rolled-back trial on the live DB, applied | done |
| E2 | Walk: the tree's sheet becomes "Tree check": grade (optional), new offshoots (owner only, 0–50), issues; tiles show both; queued after the station is saved | done |
| E3 | Tree sheet shows health, grade and offshoots only; Edit (owner and engineers) opens one form for health, grade and offshoots (owner) with one Save; outbox kind `set_tree_health`; warns when health disagrees with the tree's open issues | done |

## Notes

- `set_tree_health(p_tree_id, p_health, p_observed_at, p_op_id)`: owner or
  engineer only. A choice that reaches the server after a newer manual
  status, or after a newer event on the tree's issues, is kept in the
  history with `applied = false` and doesn't change the tree.
- Grade and offshoots in the walk aren't part of the station draft, like the
  grade before; they are queued after the station saves.
- Every new screen is checked with `textsWithoutBundledFont` (see
  memory web-font-fallback-loop).
