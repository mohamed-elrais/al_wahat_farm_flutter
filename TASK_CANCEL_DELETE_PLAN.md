# Cancelling and deleting tasks

Plan: the Claude Doc "Farm app: deleting and cancelling tasks plan" (Dec 27, 2026).
Database: Al-Wahat-Farm-supabase migration `20261227120000_cancel_and_soft_delete_tasks.sql`.

## Who may do what

| Action | Who | From | Who can read it after |
| --- | --- | --- | --- |
| Cancel | Owner, agricultural engineer | New, In progress, Returned | Same people as before |
| Delete | Owner | The above, and Cancelled | The farm's owner only |
| Restore | Owner; the engineer for their own cancel within 10 minutes | Cancelled or deleted | Same as before it was cancelled |

Done tasks (waiting for review, completed, approved) can't be cancelled or deleted.
Nothing is ever erased: a delete is a cancel plus `deleted_at`, and row-level
security hides the task, its photos, history, inspection and notices from
everyone but the owner.

## In the app

- Task screen: the ⋮ menu at the top has Cancel task, Delete task (owner) and
  Restore. A deleted task shows a banner and a "Deleted by" line.
- Tasks page: long-press a task to start selecting, tick more, then Cancel or
  Delete in the bar at the bottom.
- Both open one sheet: what will happen, who is told, warnings (work started,
  inspection, photos), a reason (Made by mistake, Duplicate, No longer needed,
  Other with a note), and the button.
- After the press, a bar shows Undo for 10 seconds.
- Online only: offline, the actions say "Needs internet" and nothing is queued.
- Cancelling an inspection task cancels its inspection; restoring brings it
  back paused, with its saved stations.
- Deleted tasks show under the owner's Cancelled filter with a Deleted badge.
- The Claude connector has `cancel_tasks` and no delete.

## Compatibility

App versions already out stop on a history action they don't know, so the
database logs a delete as a `cancelled` line and a restore as a `commented`
line, with `metadata.event` set to `deleted` or `restored`. Unknown
notification kinds (`task_cancelled`, `task_restored`) already show as a
general notice in older versions.

The app reads the new `deleted_at`, `deleted_by_profile_id` and
`deletion_reason` columns, so the migration must be applied before this app
version is deployed.
