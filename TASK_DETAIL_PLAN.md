# Task page: more informative, easier to read

Started 2026-10-16, from the owner's screenshot of the completed task
"test images".

## What the screen shows today, and what the data already has

The live data for "test images" (read-only check, 2026-10-16) compared with
the screen:

| The data has | The screen shows |
|---|---|
| Product يوني جيب (اقراص), with a photo | "Product to apply: 2.565 Pieces · Fertigation", with no name and no photo |
| Created by the schedule (`operation_plan_id`) | Nothing about the schedule |
| Completed by Mohamed Elrais at 11:33 | Only the "Completed" badge; who and when are in the activity list, with no name |
| 2.565 used, 26.435 left (the stock record) | Nothing |
| Each activity entry has the person who did it | The action and the time, with no name |
| Status Completed: no actions are possible | An "Actions" card with a title and nothing in it |
| No photos | A full "Evidence (0)" card |

Other problems:
- **Quantity:** "2.565 Pieces" is hard to read, and half-tablets are odd.
  The amount is the rate times the area, so tablets come out as fractions.
- **Layout:** the labels ("Product to apply") take half the width, which
  pushes the values into a narrow column.
- **Order:** the screen starts with Type, Target and Schedule. The worker's
  first question, "what do I use, and how much", is fifth.

## Who reads it, and what they need first

- **A worker (may not read well):** what to do (type icon), what to use
  (product photo, amount), where (map), and the one button to press.
- **A manager:** the same, plus the outcome: who did it, when, what was used,
  stock left, and which schedule it came from.

## Plan

### T1. "What to use" card at the top
- Large product photo (tap to zoom), product name, and the amount in big
  type with the unit ("2.57 tablets"), plus the method with its icon
  (Fertigation).
- Loaded with the task: one read of `inventory_items` by
  `instructions.inventory_item_id` (workers can already read inventory).
  If it is offline or missing, it falls back to the category icon and
  "Product".
- Before completion, show "In stock: 26.4" for managers, with a red
  warning when stock is short.

### T2. Clear summary rows
- **When:** date, and the time and duration if set ("16/10 · 30 min").
- **Where:** the target chips that open the map (they already exist).
- **Priority:** unchanged.
- **From schedule:** for managers, the schedule name, which opens the
  schedule (`/more/schedules/<id>`). The title is loaded by
  `operation_plan_id`.
- Labels stacked above values (small grey label, value under it) instead
  of a half-width label column, so long values aren't cramped.

### T3. "Result" card when the task is closed
- Completed: "Done by Mohamed Elrais · 16/10 11:33".
- Product used: "Used 2.57 tablets · 26.4 left". This comes from the
  `completed` activity metadata (`inventory.consumed`, `shortfall`) and the
  stock record. A shortfall shows in red ("short by 1.2").
- Review: approved or returned, and by whom, when the task needed review.
- Cancelled: who cancelled it and the reason.

### T4. No empty cards
- Hide the Actions card when there is nothing to do. While the task is
  open, the main action becomes a full-width button (Start, then Complete).
- Evidence: when there are no photos and the task is closed, show one small
  line ("No photos") instead of a full card. While the task is open, the
  "Add photo" button stays.

### T5. Activity says who
- "Mohamed Elrais completed the task · 11:33", with the person's name from
  the farm members. "Assigned to Hassan, Al-Saghir" instead of only
  "Assigned".
- A completion that used stock adds "used 2.57 tablets".

### T6. Readable numbers everywhere
- Quantities show at most 2 decimal places on screen (2.565 → 2.57,
  26.435 → 26.44); stored values are unchanged. This uses one helper, also
  used by inventory and schedules.

### T7. Tests and checks
- Widget tests: product name and photo, the result card, hidden empty
  cards, and activity names, in English and Arabic.
- Update the task detail golden. Check in headless Chrome on staging with
  "test images" (read-only: the task is already completed).

## Owner decisions (2026-10-16)

1. **Whole pieces:** products counted in pieces are rounded *up* to a whole
   number (2.565 → 3) in the schedule calculation, so the task, the stock
   check and the stock deducted all use whole pieces.
2. **Stock left:** everyone sees it, workers too.
3. **From schedule:** managers only, with a link.

## Progress

| Step | Status |
|---|---|
| Whole pieces (database) | Done: Supabase repo 978f708, applied live. Rolled-back test on the live tablet schedule: the stock check and a generated task both need 3 tablets, not 2.565 |
| T1 What to use | Done: `_ProductCard` (photo, name, amount, method, stock, "not enough in stock") |
| T2 Summary | Done: label above value; When includes the duration; "From schedule" link for managers |
| T3 Result | Done: `_ResultCard` (done by and when, used, short by, approved or returned, cancelled with reason, no photos) |
| T4 No empty cards | Done: Actions hidden when there is nothing to do, with full-width buttons; Evidence hidden when the task is closed and has no photos |
| T5 Activity says who | Done: name and time on each entry, "To: …" for assignments, "Used …" for completions. Member names now load for workers too |
| T6 Numbers | Done: `formatQuantity` shows at most 2 decimals |
| T7 Tests | Done: `test/widget/task_detail_informative_test.dart` (English and Arabic); task detail golden updated; full suite passes |
