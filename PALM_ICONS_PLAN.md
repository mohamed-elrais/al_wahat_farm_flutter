# Palm icons, grade picker and palm weevil

Owner request 2026-10-22, with a reference picture of five palms in
coloured circles (very weak to excellent).

## Owner decisions (2026-10-22)

- Grades are palm pictures, with a small name under each in the picker.
- Tree issue pictures follow the same palm style.
- "Palm weevil" replaces "Tree damage". The 6 open tree damage issues
  became **pest or disease**.
- An open palm weevil issue gives the tree a new health status, **weevil
  infested**, with its own map colour.
- Deploy once, at the end.

## Work

| Step | What | Status |
| --- | --- | --- |
| P1 | Icon font AwfIcons (`tool/icons/build_icons.py` → `assets/fonts/AwfIcons.ttf`, code points in `lib/app/theme/awf_icons.dart`): 5 grade palms, 9 issue pictures | done |
| P2 | Database: `palm_weevil` and `weevil_infested` (20261022100000), then health, fix task, notification text and the 6 issues (20261022100100); rolled-back trial on the live DB, applied | done |
| P3 | App: grade picker as palm badges with names; palm weevil in every list (`TreeIssueType.reportable`), tree damage retired; weevil infested health; new pictures everywhere; goldens | done |
| P4 | Deploy staging and production | done |

## Notes

- The icon font is bundled, so no text falls back to a downloaded font
  (see memory web-font-fallback-loop); `AwfIcons` is in
  `bundledFontFamilies`.
- An issue and the task that fixes it now share the colour, not the
  picture (app_visuals_test).
- A retired type still shows in the inspection sheet on a tree that already
  has it, so an old choice can be removed.
