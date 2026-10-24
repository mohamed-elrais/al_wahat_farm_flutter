# Icons update (owner's final icons guide)

Owner request 2026-10-24, with `al-wahat-final-icons-guide` (65 icons: 11
replaced, 54 kept) and the centred weevil.

## What changes

| Option | Today | New |
| --- | --- | --- |
| Tree inspection (task) | Pine tree (Material `park`) | Palm + magnifying glass |
| Dripper maintenance (task), Drippers (inventory) | Pipe wrench (Material `plumbing`) | Plain dripper with a drop |
| Dripper problem (issue) | Palm over a dripper line | Dripper + slash |
| Insufficient irrigation (issue) | Palm on cracked ground | Water drop + slash |
| Too much water (issue) | Upright palm + waves | Tilted palm + high waves |
| Harmful weed (issue) | Palm + grass | Same grass as the weed task (Material `grass`) |
| Pest or disease (issue), Diseased (health) | Palm + bug | Same bug as the pest task (Material `pest_control`) |
| Palm weevil (issue), Weevil infested (health) | Weevil drawn off-centre | Centred weevil, ridged wing covers |
| Herbicides (inventory) | Same grass as the weed task | No change (decision 1) |

The weed and pest task pictures don't change; their SVGs match today's
glyphs.

## Owner decisions (2026-10-24)

1. Herbicides keep the weed task's grass: a slash only ever means
   "missing or broken".
2. Harmful weed and pest-or-disease issues use the same picture as their
   tasks, as designed.
3. The weevil's antennae (1.9 → 2.4) and legs (2.4 → 2.8) are a little
   thicker, so they stay visible at chip size.

## Work

| Step | What | Status |
| --- | --- | --- |
| U1 | `tool/icons/build_icons.py` reads the guide's SVGs: white shapes only (the circle is the app's badge), strokes turned to outlines, the slash's coloured gap and the weevil's ridges cut out. New drawings on the same code points (dry, flood, dripper issue, weevil), new ones for inspection and the dripper. Previews at 64, 40 and 24 px. | done |
| U2 | Glyphs sized so a badge matches the SVG proportions. | done |
| U3 | `app_visuals.dart`: new pictures, **app colour tokens kept** (the guide's colours are close but not the same, and its two water icons share one colour). Rules and their tests updated (issue and fix task may now share a picture; slash means missing or broken). | done |
| U4 | Icons guide screen, goldens; commit; deploy staging and production. | done |

No database change.
