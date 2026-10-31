# Observer-owner role (read only)

Owner request 2026-10-31: a new role, **observer-owner**, that can read
everything but can't add or edit anything.

## Owner decisions (2026-10-31)

1. It sees **everything the owner sees**, owner-only data included
   (offshoots, the owner dashboard).
2. It gets **the owner's alerts** (inbox and phone); tapping one opens the
   page read-only.
3. Accounts are added by hand: the person signs up, the owner gives the
   email, and the role is set on the farm once the app update is out. No
   members screen for now.

## How permissions work today (checked on the live database)

- Roles: owner, agricultural_engineer, worker, accountant (5 active members).
- **Every add or edit** checks for a named role (owner, engineer or worker).
  A new role on none of those lists is refused by the server everywhere,
  without touching any write function. That is the safety net: even if a
  button were missed in the app, the server says no.
- **Reading** is where the work is. Some read rules name the manager roles,
  so they would hide data from the new role:
  - 7 shared visibility checks (tasks, issues, inspections, claims, schedules,
    schedule runs, generation logs);
  - 7 table rules (memberships, inventory categories, items and history,
    schedules, offshoot counts, QR codes) and inventory pictures;
  - 6 read functions (owner dashboard, offshoots, schedule calendar, issue
    summaries, managers' issue list, schedule stock check).
- Alerts go to `farm_manager_ids` (owner and engineer).

## Work

| Step | What | Status |
| --- | --- | --- |
| D1 | Database: new role value `observer_owner` (own migration) | done (applied 2026-10-31; no account has it until A5) |
| D2 | Database: two read helpers, "reads like a manager" (owner, engineer, observer) and "reads like the owner" (owner, observer). Use them in the 7 visibility checks, 7 table rules, inventory pictures and the 6 read functions. Write checks are not touched. The observer joins `farm_manager_ids` for alerts | done. Also pins `can_operate_task` (start, finish, task photos, resolving issues), which was "can view the task" and would otherwise have let the observer work on tasks |
| D3 | Database trial, rolled back: a temporary observer membership reads the same rows as the owner on every screen's data, and every write (tasks, issues, inspections, reviews, inventory, schedules, trees, grade, health, offshoots) is refused | done: 22 reads identical to the owner; 40 writes refused, each by a role check |
| A1 | App: new role with Arabic and English names ("مالك (مشاهدة فقط)" / "Owner (view only)"). Split "sees the managers' pages" from "can change things": the observer gets the owner's pages with no add, edit, approve, scan, report or inspect buttons (about 23 screens check roles) | done. Reviews: the observer sees the review list, and a review opens the task page (same evidence, no decision buttons). Inspections: follows a walk without taking it over |
| A2 | App: the observer is never offered as a task assignee or inspector; an alert opens the page read-only; nothing is queued in the outbox | done (assignee and inspector lists already include only owner, engineer and worker) |
| A3 | Tests: a read-only walk through every main screen (no action buttons), the role parses, and the existing tests still pass | done |
| A4 | Deploy order: **app first** (staging, production), then the database. Older app builds stop on an unknown role, and the owner's and engineer's apps load the member list, so the role must not appear before every phone has the update | done 2026-10-31: app on staging and production, then the reads migration (DB repo 9a59637). Existing members checked afterwards: unchanged |
| A5 | Add the person: set `observer_owner` on their account (one write, with the email the owner gives) | done 2026-10-31: mohamed@alwahat.com and ibrahim@alwahat.com (new accounts, no earlier role); each reads the same data as the owner and is refused writes |

## Notes

- Same farm data, no copies: the observer reads live data like the owner.
- If a members screen is wanted later, it builds on this role.
