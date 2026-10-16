# Notifications

Started 2026-10-16. Owner decisions and progress are recorded below.

## Where we are

- **The bell is a placeholder.** The bell in the top bar always shows a red
  dot, and tapping it does nothing (`app_shell.dart`, `onPressed: () {}`).
- **People and volume:** 5 people (2 owners, 1 agricultural engineer, 2
  workers), about 10 tasks and 11 issues in the last 30 days.
- **Phones:** the app is used as a home-screen app (PWA) on phones. The
  owner's iPhone 11 runs iOS 27 with the app installed, which supports web
  push. Native builds exist but aren't the main way in.
- **Backend:** Supabase has `pg_cron`; the hourly job generates schedule
  tasks. `pg_net` (HTTP from the database) is available but not enabled yet.
  Cloudflare Pages Functions already run `/api/photos`.

## How to build it: three layers

### Layer 1: inbox in the app (works for everyone)

- **Database:** a `notifications` table with one row per person per event:
  - `profile_id`, `farm_id`, `kind`, `title`, `body`, the link target
    (task, issue or schedule), `created_at`, `read_at`.
  - Rows are written by the database itself (triggers and the hourly job),
    so every app version and every device sees the same list.
  - RLS: each person reads and marks only their own rows.
- **The bell shows the real unread count.** Its screen lists notifications
  newest first, each with the same icon and colour as its task or issue type
  (`app_visuals.dart`), so it reads without words. Tapping one opens the
  task, issue or schedule and marks it read.
- **Updates:** refresh when the app comes to the front and every few
  minutes while it's open; cached for offline like the task list.
- **Why first:** no permissions, no extra services, and it works in a
  browser tab, the installed app and native builds. Push (layer 2) just
  announces rows that already exist here.

### Layer 2: web push (the phone buzzes when the app is closed)

- **Standard Web Push (VAPID).**
  - Works on Android Chrome, desktop browsers, and on iPhone (iOS 16.4+)
    only for the home-screen app. iPhone Safari tabs can't get push.
  - Free, with no Firebase project.
- **Saving subscriptions:** after the person taps "Turn on notifications",
  the browser gives a subscription. The app sends it to
  `POST /api/push/subscribe` (our Pages Function, which checks the login),
  and it is stored in `push_subscriptions`, one row per device.
- **Sending:** a trigger on `notifications` insert uses `pg_net` to call
  `POST /api/push/send`, protected by a shared secret. The function
  encrypts and sends to each of that person's devices. Dead subscriptions
  (410 Gone) are deleted.
- **Keys:**
  - The VAPID private key and the shared secret are Pages secrets.
  - The public key is served by `/api/push/key`, so the web bundle still
    compiles only the Supabase URL and anon key.
- **Service worker:**
  - Flutter regenerates `flutter_service_worker.js` on every build, so
    `tool/build_web.sh` appends `importScripts('push_sw.js')` to it.
  - `push_sw.js` shows the notification, with the task type's emoji in the
    title and a short text.
  - Tapping the notification opens `/#/tasks/<id>`, or focuses the app if
    it is already open.
- **Asking for permission:**
  - iPhone only allows this from a tap inside the installed app, so the
    request is a button on a "Turn on notifications" card on Home and in
    More. It is never a pop-up at launch.
  - The card explains why in one line, and stays hidden once notifications
    are on.
- **Language:** a `profiles.preferred_language` column is saved when the
  person changes language, so each notification is written in their
  language.

### Layer 3 (later, only if the store apps are used): native push
Firebase Cloud Messaging for the iOS and Android builds, sent from the same
`notifications` rows. It needs a Firebase project and versions of
`firebase_messaging` that work with Flutter 3.13. Not needed while everyone
uses the home-screen app.

### Not recommended now
- **SMS:** costs money per message and needs an Egyptian SMS provider.
- **WhatsApp:** the Business API is paid and needs approved message
  templates. A WhatsApp voice note could help workers who don't read; we can
  revisit it later.

## Where to use it

| Event | Who gets it | When |
|---|---|---|
| A task is assigned to you by a manager | The assigned workers | Right away |
| Your tasks for the day (from schedules) | Each worker with tasks | One summary in the morning, not one per task |
| Your task was returned by the engineer | The workers on the task | Right away |
| A task needs engineer review | Engineer and owners | Right away |
| An issue is reported: high or critical | Engineer and owners | Right away |
| An issue is reported: low or medium | Engineer and owners | In the daily summary |
| A schedule was skipped: not enough stock | Owners and engineer | Right away |
| A product fell below its minimum stock | Owners and engineer | Right away, once per drop |
| Tasks still not started by midday, or overdue | The workers on them; managers in the summary | Once a day |
| A task was completed | Managers | In the daily summary (too many to push one by one) |

**Rules:**
- **Quiet hours:** from 21:00 to 06:00 (Cairo), pushes wait until 06:00;
  inbox rows still appear. High and critical issues ignore quiet hours.
- **Not yourself:** you don't get a notification about your own action.
- **One per event:** no repeats. The midday reminder sends at most once per
  task.

## Owner decisions (2026-10-16)

1. **Workers' summary:** one push at 06:00 (Cairo) with the day's tasks.
2. **Completed tasks:** managers get no push per task, only the inbox row and
   one daily summary (evening).
3. **Quiet hours:** 21:00 to 06:00 (Cairo). High and critical issues still
   push.

## Phases

| Phase | What |
|---|---|
| N1 | Database: `notifications`, RLS, triggers for the right-away events, `mark_notifications_read`, `preferred_language`; dry runs on live data rolled back |
| N2 | App inbox: real bell count, notifications screen with icons, tap to open, mark read, refresh, offline cache; tests in English and Arabic |
| N3 | Web push: VAPID keys and secrets, `/api/push/key`, `/subscribe`, `/send`; `push_sw.js` and the build step; the "Turn on notifications" card; `pg_net` trigger; tests for the function |
| N4 | Summaries and reminders: morning tasks summary, managers' daily summary, midday not-started reminder, quiet hours (in the hourly `pg_cron` job) |
| N5 | Checks with people: iPhone home-screen app and an Android phone get a push, tapping opens the task, Arabic text, nothing arrives at night |

## Costs and limits

Everything stays on free tiers. `pg_net` and `pg_cron` are part of
Supabase; Pages Functions allow 100,000 requests a day; the browser push
services (Apple, Google, Mozilla) are free. With 5 people, usage stays far
below every limit.

## Risks

- An iPhone only gets push in the home-screen app, after the person taps
  "Turn on". The inbox still shows everything.
- If a phone turns notifications off in its settings, the app can only show
  a hint; it can't turn them back on.
- Too many notifications get ignored, so the list above is kept short on
  purpose.

## Progress

| Phase | Status |
|---|---|
| N1 | Done: Supabase repo 3ac6213 (`pg_net` enabled; `notifications`, `push_subscriptions`, `private.push_requests`; triggers on task assignments, task activity, issues, schedule runs and stock; `dispatch_pushes`, `prune_push_subscriptions`; RPCs `mark_notifications_read`, `save_push_subscription`, `delete_push_subscription`, `set_preferred_language`, `push_public_key`). Rolled-back test on live data: an assignment reached the worker; a review request, an urgent issue and low stock each reached the 3 managers (low stock only once per drop); a return reached the worker; a worker reads only their own rows |
| N2 | Done: `lib/features/notifications/` (model, repository, controller with offline cache, provider refreshing every 2 minutes and on return to the app, screen at `/more/notifications`); the bell shows the real unread count; language saved for pushes; tests in English and Arabic; top bar golden updated (no fake red dot) |
| N3 | Done: `server/webpush.mjs` (RFC 8291 encryption and VAPID with WebCrypto, no libraries) and `server/push.mjs` at `/api/push/send` (shared secret; reports gone subscriptions), with round-trip decryption tests (`node --test server/push.test.mjs`). Keys: VAPID private key, subject and send secret are Pages secrets (production and preview); the public key, send URL and send secret are in Supabase Vault. Browser: `web/push_client.js` (`window.awfPush`), `web/push_sw.js` (show and open), imported into Flutter's worker by `tool/build_web.sh`. App: `PushController` and `PushSetupCard` (Home, and the notifications screen with iPhone and "blocked" help); the app icon badge shows the unread count |
| N4 | Done: Supabase repo 6597602, `private.run_notification_jobs` in the hourly `pg_cron` job `al_wahat_notifications_hourly` (5 past every hour). Rolled-back test on live data: 06:00 gave 3 people their "tasks today" (a second run added none), 12:00 gave 5 reminders, 18:00 gave 3 managers a summary |
| Checks done | Database to `/api/push/send` with the Vault secret: HTTP 200 `{"sent":0,"failed":0,"gone":[]}`; a wrong secret gets 401. Headless Chrome on staging: a test push through the service worker showed the Arabic title, text and link with no worker errors; `window.awfPush` loads (the first load during the deploy switch missed it, a reload fixed it); the Home card and the bell's screen show; the app saved the test account's language |
| N5 | People: on the iPhone home-screen app, tap "Turn on notifications", allow it, then have someone assign a task to you; check that the push arrives and that tapping it opens the task. Repeat on a worker's phone (Android or iPhone home-screen app). Check that nothing arrives between 21:00 and 06:00 except urgent issues |
