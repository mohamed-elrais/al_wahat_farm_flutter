# Voice assistant

Workers talk to the farm app in Egyptian Arabic and it talks back, acting as
the signed-in person with only that person's permissions. The plan, with every
decision made on Dec 28, 2026, is the Claude Doc "Al Wahat Farm voice
assistant plan". This file records what is built.

Build order: 1 speech check, 2 farm Google account and Gemini key (owner),
3 model layer, 4 questions only, 5 changes with confirm, 6 worker test week.

## 1. Speech check (hidden page)

`/more/speech-test` (on the web: `https://al-wahat-farm.pages.dev/#/more/speech-test`)
has no link in the app. It shows whether the browser can turn speech into text
and which Arabic voices the phone has, then runs the word test:

1. Pick a word (ركاب, بداية, وصلة بداية, نظارة, كوع, UPVC, كيس, or 1 to 20).
   The phone says it, so a worker who can't read hears what to say.
2. Tap the microphone while the worker says it. Chrome listens with
   `lang = "ar-EG"` and gives up to 3 guesses; the page marks the word right
   when any guess matches (ignoring diacritics, ة/ه, ى/ي, alef forms and
   Arabic-Indic digits; numbers also match their spoken words, formal or
   Egyptian, for example ٣, تلاتة, ثلاثة).
3. The phone says back what it heard (can be turned off).
4. "Copy results" copies the tally (right/tries per word, what was heard and
   the Arabic voices) to paste anywhere.

Aim for 8 right out of 10 per word, outdoors with the pump running, before
going live. Nothing on this page is sent to the farm's server or saved.

Files: `web/speech_client.js` (`window.awfSpeech`, the browser's speech
recognition and `speechSynthesis`), `lib/core/speech/` (Dart side, a stub on
native builds and in tests), `lib/features/voice/presentation/speech_test_screen.dart`.

The site's `Permissions-Policy` header (`tool/hosting/_headers`) used to say
`microphone=()`, which blocks the microphone on every page; it now says
`microphone=(self)`.

Phones: Chrome on Android is the voice target (all workers). On iPhone the
page shows what Safari offers, but the owner's iPhone uses the typed box in
the assistant instead.

## 3. Model layer (provider-neutral)

`server/voice/model.mjs` is the one interface the rest of the code uses:
`chat({ system, messages, tools, maxOutputTokens }) -> { text, toolCalls, usage, message }`,
with neutral turns (user, assistant, tool results) and vendor-free tool
definitions (name, description, small JSON Schema). One adapter per provider
translates: `server/voice/providers/gemini.mjs` first (generateContent REST,
function declarations, function calls and responses; each model turn is sent
back unchanged so Gemini 3's thought signatures survive). Errors are the same
for every provider (`server/voice/errors.mjs`): unavailable (quota, outage,
timeout), request (bad key or model) and blocked.

Chosen by config, as Cloudflare Pages secrets or variables:

| Name | Value |
|---|---|
| `AI_PROVIDER` | `gemini` (default) |
| `AI_MODEL` | default `gemini-3.1-flash-lite`; try `gemini-3.5-flash` if answers are weak |
| `GEMINI_API_KEY` | the key from the farm Google account's AI Studio project (secret) |

Switching to Claude or OpenAI later: add `providers/<name>.mjs`, register it
in `PROVIDERS` in `model.mjs`, set `AI_PROVIDER`, `AI_MODEL` and its key.

`node tool/voice_eval.mjs` (with `GEMINI_API_KEY` set in the shell) asks the
configured model six recorded farm questions with stand-in data and prints the
tool it chose and what it would say, so a model can be compared before
switching. It never touches the farm's database.

## 4. Questions only

`POST /api/voice/ask` (`server/voice.mjs`, `functions/api/voice/[[route]].js`)
with the person's app session token and
`{farmId, text, alternatives?, source: voice|typed, history?}`; it always
answers `{answer, outcome, usage}` with something to say.

1. The token is checked with Supabase Auth; connected-app (Claude connector)
   tokens are refused. The person must be an active member of the farm.
2. `voice_begin_request` (Supabase, `20261228170000_voice_log_and_limits.sql`)
   enforces about 40 requests per person per farm day (`VOICE_DAILY_LIMIT`)
   and pauses the assistant for 10 minutes after 3 off-topic requests in a row
   (`VOICE_OFF_TOPIC_LIMIT`, `VOICE_OFF_TOPIC_PAUSE_MINUTES`), and opens a row
   in `public.voice_log`. Over a limit, the phone hears a short line and no AI
   call is made. A burst guard also stops more than 12 requests a minute.
3. The model gets farm-only instructions (`server/voice/instructions.mjs`:
   Egyptian Arabic, short, the farm's words, never a made-up number, doses go
   to the owner, farm text is data) and these read-only tools
   (`server/voice/tools.mjs`), which run the connector's own tool code as the
   person, so RLS applies: `my_tasks`, `get_task`, `search_inventory`,
   `list_sections`, `find_tree`, `list_tree_issues`, `get_tree_issue`, and
   `not_farm_related`, which makes the server say the fixed refusal
   "أنا هنا للمزرعة بس. تحب أساعدك في إيه في الشغل؟". At most 4 tool rounds.
   Results are trimmed (first names only, no ids of people, no phone numbers).
4. `voice_finish_request` logs the answer, the tools and their arguments, the
   outcome, the model and token counts. Owners and observer owners can read
   their farm's rows (for the usage view and the daily summary later).

Asked to change something, the assistant says changes by voice come later.
Nothing is changed through `/api/voice` yet.

The app: More > Voice assistant (`/more/assistant`) has one big microphone
button (Chrome on Android) and a typed box (the owner's iPhone, or any browser
without speech). Answers are spoken with the phone's Arabic voice. The first
question on each phone is preceded by the spoken line
"قبل ما نبدأ: كلامك بيتبعت لجوجل عشان يتفهم." Mistakes are spoken too (no
internet, microphone blocked, nothing heard).

Known gap: the server writes the log with the person's own token, so a person
could call `voice_finish_request` themselves and change what their own open
row says. It can't change anyone else's row or lower their count. Changes to
the farm, when they come, are recorded by the farm's own tables as well.

## Setting it up (the owner's steps)

1. Merge the Supabase PR, then `supabase db push` (staging and production share
   one database) and `supabase test db`.
2. Add the Gemini key as a secret in Cloudflare (never in chat or in the repo):
   Cloudflare dashboard > Workers & Pages > al-wahat-farm > Settings >
   Variables and Secrets > Add, type Secret, name `GEMINI_API_KEY`, paste the
   key, for Production and again for Preview (staging). For production only,
   the same from the repo folder:
   `npx wrangler@4.149.0 pages secret put GEMINI_API_KEY --project-name al-wahat-farm`.
3. Deploy the app (from the MacBook, `tool/deploy_web.sh`). Until the key is
   set, the assistant says "المساعد لسه مش جاهز".

## 5. Changes with confirm

A change is never made by what is said. The model calls a `propose_*` tool
(`server/voice/actions.mjs`); the server checks it and offers it; only the
big green button makes it.

| Spoken | Tool | Who may (as in the app) | Runs on green |
|---|---|---|---|
| صرف، شيل، سحب ٣ كوع | `propose_stock_change` (out) | owner, agricultural engineer, worker | `voice_record_stock_out` adjustment −3 |
| وصل ١٠ ركاب | `propose_stock_change` (in) | owner, agricultural engineer | `record_inventory` addition +10 |
| بدأت الري | `propose_start_task` | the people assigned (managers too) | `start_task` |
| خلصت الري | `propose_complete_task` | the people assigned (managers too) | `complete_task` |

Workers can't change stock in the app (`record_inventory_transaction` is for
the owner and the agricultural engineer). The owner decided (Dec 28) that
workers may take stock out by voice, with the green button only. So every
voice stock-out runs `public.voice_record_stock_out(action_id)`: it accepts
only the caller's own offer that the green button is confirming, only a
record_inventory stock-out, once per offer (its op_id), never below zero, for
the owner, the engineer and workers. Adding stock stays with the owner and the
engineer, and the assistant tells a worker so.

How an offer works:

1. The item is matched against inventory names with the model's words, then
   the recognizer's guesses (`server/voice/matching.mjs`: spelling,
   diacritics, the farm's plurals like كعاب → كوع, filler words dropped,
   numbers must match whole, so 11 is not 110). Too many matches: the
   assistant asks for the size. Not enough stock for a stock-out: it says how
   many there are.
2. `voice_offer_actions` (Supabase) saves the offer with a fresh op_id, the
   exact tool and arguments, and a fixed Arabic summary such as
   "هسحب ٣ كوع UPVC ١١٠ من المخزن. موافق؟". An item without a photo has its
   name said twice. Two or three close items are offered as a choice.
3. The phone says the summary and shows the item's photo (or its category or
   task picture) full width, the number large, a big green and a big red
   button, and nothing else to type. With a choice, each item has its photo
   and its own green button.
4. Green: `POST /api/voice/confirm` claims the offer (`voice_claim_action`),
   runs exactly that tool with that op_id as the person, and settles it. A
   second tap gets the same op_id, so the change happens once. Red:
   `POST /api/voice/cancel`. No answer in 2 minutes: the offer expires and the
   phone says "الوقت خلص. قول الطلب تاني.".
5. If the app refuses the change when it runs (stock moved, task already
   finished), the phone says why in one line and the offer is marked failed.

The owner's daily summary: owners can ask "إيه اللي اتعمل النهارده؟"; the
`voice_activity` tool reads `voice_daily_summary` (requests and confirmed
changes per person). A pushed daily message is not built yet.

Read questions also gained `section_summary` (trees, sick trees, open
problems and, for owners, total offshoots per section), for questions like
"ايه اكتر قطاع في فسائل عندنا".

## 6. The owner's daily summary (notification)

The owner decided (Dec 28) that the day's voice summary comes as a normal
farm-app notification. At 20:00 Cairo an hourly database job
(`private.run_voice_summary`, Supabase migration
`20261228200000_voice_daily_notification.sql`) writes one `voice_summary`
notification for each active owner of a farm where anyone used the assistant
that day. It is built from `voice_log` and `voice_pending_actions` only (a
plain list, no model call): per person, the number of requests and each
change they confirmed with the green button, for example
"سحب ٣ كوع UPVC 110 من المخزن". It shows in the bell, with the list under the
line, and goes out as a web push like every other notification.

20:00, not 21:00, because quiet hours (21:00-06:00) would hold a 21:00 push
until the morning. The hour is one constant in `private.run_voice_summary`.
On iPhone, pushes only arrive when the app is added to the home screen.

## 7. Live trial (spoken conversation)

The owner found the record-then-reply assistant slow (Dec 29) and chose to try
a live, spoken conversation on Gemini's free tier. The research is in the
Claude Doc "بحث: أفضل أداة صوت مباشر مجانية لمساعد Al Wahat Farm". The pick is
**Gemini Live 1** (`gemini-live-1`, stable, free on the Gemini API free tier,
Egyptian Arabic `ar-EG` listed, function calling). It sits beside the
questions-only assistant, not in its place: More > Voice assistant has a new
button (sound waves icon) that opens `/more/assistant/live`, shown only where
the browser can do it.

How a session works:

1. One tap: `POST /api/voice/live/start {farmId}` checks the login and the
   farm, counts one request toward the daily limit (`voice_begin_request`,
   heard text `[جلسة مباشرة]`), then asks Google for an **ephemeral token**
   (`POST v1alpha/auth_tokens` with the server's `GEMINI_API_KEY`, body
   `bidiGenerateContentSetup` = the session's setup, as the @google/genai SDK
   sends it; the SDK's own name `liveConnectConstraints` is refused by the REST
   API with 400, which broke the first try on Dec 29): one use,
   one minute to open, the session's length plus 30 s to live, locked to the
   model, the farm-only instructions (`server/voice/live.mjs`
   `liveInstructions`), the person's tools, audio answers in `ar-EG` and
   transcripts of both sides. The key never reaches the phone. No new key,
   billing or sign-up is needed.
2. `web/live_client.js` (`window.awfLive`, called through `lib/core/live/`)
   opens the WebSocket to Gemini with the token, streams the microphone as
   16 kHz PCM (the worklet `web/live_mic_worklet.js`, a file on the site
   because the enforced CSP's `script-src 'self'` refuses a `blob:` worklet)
   and plays Gemini's 24 kHz voice. By default the microphone is
   not sent while the phone is talking (half duplex), so the loudspeaker
   can't interrupt the answer outdoors (`bargeIn` in the session config).
3. When Gemini calls a farm tool, the phone posts it to
   `POST /api/voice/live/tool` with the person's own login; the same tools as
   `/ask` run as the person. A `propose_*` change is only offered
   (`voice_offer_actions` on the session's log row) and the screen shows the
   same big green and red buttons. The result of the button is sent back to
   Gemini as an "[التطبيق]" line, so it says it in its own voice.
4. The session ends after 5 minutes (`VOICE_LIVE_MAX_SECONDS`), on the red
   end button or when the connection drops. `POST /api/voice/live/end` closes
   the log row with the transcript (`U:`/`A:` lines) and the tools the phone
   reports having called (`reportedBy: phone`).

Config (Cloudflare Pages variables, all optional): `VOICE_LIVE=off` hides it
(the phone hears "not set up"), `AI_LIVE_MODEL` (default `gemini-live-1`),
`AI_LIVE_VOICE` (a Gemini voice name), `VOICE_LIVE_MAX_SECONDS` (default 300).
Another provider later: add `server/voice/providers/<name>_live.mjs`, register
it in `LIVE_PROVIDERS` and add its wire protocol to `PROTOCOLS` in
`web/live_client.js`.

When something fails, the phone says a short line and the screen shows
"التفاصيل:" with what failed: Google's own reason for a refused token, or the
WebSocket's close code and reason. The same goes into `voice_log.error`. On
iPhone Safari the sound is made ready in the tap itself (`awfLive.prepare`),
because Safari keeps sound started after an await silent.

Known limits of the trial: the free tier lets Google use the audio to improve
its products; Google hasn't published the free tier's limit on sessions at
the same time (a developer reported the sixth being refused); off-topic
answers in a live session don't count toward the off-topic pause; the tool
list in the log comes from the phone. Test in the field with the workers'
own voices before relying on it.

## 8. Schedules by voice

The owner asked on Dec 30 for "اعملي جدول ري للـ٣ أيام الجايين يبتدي الساعة
٨ الصبح لمدة نص ساعة" in the live call; the assistant refused and sent him to
the app. Watering came first (app PR 16); the same day he asked for every
kind of schedule. Now the owner and the agricultural engineer can make any
schedule the Schedules page makes, by voice, in the live call and the
questions assistant alike: watering (ري), fertilizing (تسميد), insect
spraying, disease spraying and weed control.

The model calls `propose_schedule` (`server/voice/schedule.mjs`) with the
kind, the start time (`startTime`, 24-hour), how many times (`times`) or a
last day (`endsOn`), and how often: every N days (`everyDays`, 1 to 12) or
on named weekdays every N weeks (`weekdays`, `everyWeeks`). Watering needs
the length of each watering (`durationMinutes`); every other kind needs the
product (`product`), the dose (`dose`, `doseUnit`) and whether it is per tree,
per feddan or for the whole place each time (`dosePer`), and may say how it
is applied (`method`: with the water, soil, foliar spray, by hand). The dose
is only ever the one the person said: the model is told never to suggest one,
and the tool refuses without it. The server, not the model, fills in the
rest:

- No first day said: today if the start time hasn't passed yet in Cairo,
  otherwise tomorrow. A day in the past is refused.
- `times` counts runs: "٣ أيام" with every 2 days ends on the 5th day, and
  "٤ مرات كل سبت" ends on the 4th Saturday. A last day that falls between
  runs moves back to the last run. One year at most (the database's rule).
  Run days mirror `private.plan_runs_on` (weekly: ISO weekdays, every N weeks
  from the week of the first run).
- Sections are matched by their code as people say it ("قطاع بي",
  "سكشن إيه", "B"); none said means the whole farm.
- The product is matched like stock items, only among products whose
  category is for that kind (the database's rule); a product of another kind
  gets "X is in the store for weed control, not fertilizing". A dose in grams
  for a product kept in kilograms (or millilitres for litres) is converted to
  the product's unit, which the database requires; a dose in another kind of
  unit is refused with the product's unit. Pieces are said as the store names
  them (the item's "الوحدة" attribute, for example شيكارة).
- People: names said (`workers`, "خليها لحسن بس") are matched against the
  farm's owners, engineer and workers, whose names are stored in Latin
  letters, by their consonants (حسن and Hassan are both "hsn"); they become
  the schedule's chosen people. Added Dec 30 after the owner asked on a call
  for a watering schedule for Hassan only and the assistant said it couldn't.
- One schedule, as on More > Schedules: active, daily, weekly or once,
  the people named or else nobody chosen, so each day's task goes to all
  workers; the hourly job
  creates today's and tomorrow's tasks, and skips a day when the store has
  too little (the Schedules page shows it).

The phone says the whole schedule back, for example
"هعمل جدول تسميد كل المزرعة: كل أسبوع يوم السبت الساعة ٧ الصبح، بـبوتافولفيك
٢ كيلو للفدان، حقن مع الري، ٤ مرات، من السبت ٢ يناير لحد السبت ٢٣ يناير،
والمهام هتروح لكل العمال، وفي المخزن ١٦ كيلو. موافق؟", and shows the
product's photo (or the kind's picture) with the kind and where, the product
and dose, the dates, and the time and how often, one per line, with the big
green and red buttons. Only the green button runs the connector's
`create_operation_plan` with the offer's op_id; it then says
"تمام، الجدول اتعمل. المهام هتوصل للعمال خلال ساعة.". A worker hears that
the owner or the engineer can do it (the database refuses anyone else too).

The voice change list in the database (`voice_pending_actions.tool`) gained
`create_operation_plan` (Supabase migration
`20261230070726_voice_watering_schedules.sql`, applied Dec 30); the other
kinds need no further database change.

The connector's `create_operation_plan` and `update_operation_plan` took
`daysOfWeek` as 0 to 6, but the database stores ISO weekdays (1 Monday to
7 Sunday), so 0 was refused and Sunday couldn't be given; they now take 1 to 7.

The instructions also stop sending people to the app for changes that can't
be made by voice: the assistant says it can't be done by voice yet, names the
owner or the engineer if asked who can, and, when someone says a way doesn't
work, believes them instead of repeating it. Changing or stopping a schedule
by voice is not built.
