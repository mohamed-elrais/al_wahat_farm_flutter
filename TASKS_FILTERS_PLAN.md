# Tasks page filters

The Tasks page opens on the work someone still has to act on, with Status first and the other
filters behind a Filters button. Every filter lives in the page address, so a link opens the page
already filtered.

## Status choices

| Choice | Database statuses | In the default view |
| --- | --- | --- |
| New (not started) | `draft`, `assigned` | yes |
| In progress | `in_progress`, `returned` | yes |
| Waiting for review | `needs_engineer_review` | yes |
| Done | `completed`, `approved` | no |
| Cancelled | `cancelled` | no, and shown to the **owner role only** |

"New" means nobody has pressed Start, so no work has been recorded. A reassignment is not work.

## Other filters

- **Date:** overdue (still open and dated before today), today, next 7 days, no date.
- **Person:** anyone, me, nobody assigned, or one member.
- **Section:** the task's section, or its tree's or zone's section when the task has none.
- **Type** and **priority:** one or more.

The list sorts overdue first (oldest at the top), then today, upcoming and undated. A list of
closed tasks only (Done, Cancelled) shows the newest first. Each Status chip shows its count under
the other filters. The calendar view follows every filter but the date.

## Addresses

All parameters are optional and comma separated where several values fit. Unknown values are
ignored.

| Parameter | Values |
| --- | --- |
| `status` | `new`, `in_progress`, `review`, `done`, `cancelled`, or `all` |
| `date` | `overdue`, `today`, `week`, `none` |
| `person` | a profile id, `me`, `none` |
| `section` | a section id |
| `type` | task type wire values, such as `irrigation` |
| `priority` | `urgent`, `high`, `medium`, `low` |
| `view` | `calendar` |

Examples (web: `https://al-wahat-farm.pages.dev/#` plus the path):

- `/tasks?status=new` - tasks nobody has started
- `/tasks?status=new&date=overdue` - late tasks nobody has started
- `/tasks?person=me&status=new,in_progress` - my open work
- `/tasks?status=cancelled` - cancelled tasks (owner only)

The older dashboard links (`focus=overdue|review|unassigned|in_progress`) still work and are
rewritten to the new form. Changing a filter rewrites the address in place; the back button of a
task keeps the list's filters. The link button copies the current filtered address.

## Deleting and cancelling tasks today

Checked in the live database on 2026-12-27: no role can delete a task (the `tasks` table has no
delete policy and no function deletes tasks), and ordinary tasks cannot be cancelled. A task only
becomes `cancelled` when an owner or agricultural engineer cancels an inspection. A Cancel task
action (owner only, with a reason) is a separate database change and is not part of this work.
