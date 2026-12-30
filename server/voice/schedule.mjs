// Watering schedules by voice (VOICE_ASSISTANT.md, "8. Watering schedules").
// "اعملي جدول ري للـ٣ أيام الجايين يبتدي الساعة ٨ الصبح لمدة نص ساعة"
// becomes one irrigation schedule (public.create_operation_plan), offered
// like every other voice change: the phone says the whole schedule back and
// only the big green button makes it. The schedule is the same as one made
// on the app's Schedules page (More > Schedules): active, whole farm or the
// sections said, tasks for all workers (nobody chosen), created by the
// hourly job for today and tomorrow.
//
// Who may: the owner and the agricultural engineer, as on the Schedules
// page (the database refuses anyone else too).

import { READ_TOOLS, ToolError } from '../mcp_tools.mjs';
import { normalizeArabic } from './matching.mjs';

const readTool = Object.fromEntries(READ_TOOLS.map((tool) => [tool.name, tool]));

const SCHEDULE_ROLES = new Set(['owner', 'agricultural_engineer']);

// The database's limits (private.assert_plan_schedule_dates, repeat_every).
export const MAX_SCHEDULE_DAYS = 366;
const MAX_EVERY = 12;

const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';
const ar = (value) => String(value).replace(/\d/g, (d) => ARABIC_DIGITS[Number(d)]);

const WEEKDAYS = ['الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت'];
const MONTHS = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

// --- Dates and times (plain calendar days, no time zone maths) -------------

const DATE = /^(\d{4})-(\d{2})-(\d{2})$/;

function parseDate(text) {
  const m = DATE.exec(typeof text === 'string' ? text.trim() : '');
  if (!m) return null;
  const day = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  return day.toISOString().slice(0, 10) === `${m[1]}-${m[2]}-${m[3]}` ? day : null;
}

const iso = (day) => day.toISOString().slice(0, 10);
const addDays = (day, n) => new Date(day.getTime() + n * 86_400_000);
const daysBetween = (a, b) => Math.round((b.getTime() - a.getTime()) / 86_400_000);

// The farm's date and clock time now, as "YYYY-MM-DD" and minutes after midnight.
export function farmNow(timezone, now = new Date()) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: timezone || 'Africa/Cairo',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
    })
      .formatToParts(now)
      .map((p) => [p.type, p.value]),
  );
  return {
    date: `${parts.year}-${parts.month}-${parts.day}`,
    minutes: Number(parts.hour) * 60 + Number(parts.minute),
  };
}

// "8", "8:30", "08:30", "20:00" -> minutes after midnight.
function parseTime(text) {
  const m = /^(\d{1,2})(?::(\d{2}))?$/.exec(typeof text === 'string' ? text.trim() : String(text ?? ''));
  if (!m) return null;
  const hour = Number(m[1]);
  const minute = Number(m[2] ?? 0);
  if (hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}

const pad = (n) => String(n).padStart(2, '0');
const clock = (minutes) => `${pad(Math.floor(minutes / 60))}:${pad(minutes % 60)}`;

// How a time is said: "٨ الصبح", "٨ ونص الصبح", "٤ العصر", "٨ بالليل".
export function spokenTime(minutes) {
  const hour24 = Math.floor(minutes / 60);
  const minute = minutes % 60;
  let hour = hour24 % 12 || 12;
  let part;
  if (hour24 >= 5 && hour24 < 12) part = 'الصبح';
  else if (hour24 >= 12 && hour24 < 15) part = 'الضهر';
  else if (hour24 >= 15 && hour24 < 18) part = 'العصر';
  else part = 'بالليل';
  let words;
  if (minute === 0) words = ar(hour);
  else if (minute === 30) words = `${ar(hour)} ونص`;
  else if (minute === 15) words = `${ar(hour)} وربع`;
  else words = `${ar(hour)} و${ar(minute)} دقيقة`;
  return `${words} ${part}`;
}

// "نص ساعة", "ساعة", "ساعة ونص", "ساعتين", "٤٠ دقيقة".
export function spokenDuration(minutes) {
  const named = { 15: 'ربع ساعة', 30: 'نص ساعة', 60: 'ساعة', 90: 'ساعة ونص', 120: 'ساعتين' };
  if (named[minutes]) return named[minutes];
  if (minutes % 60 === 0) return `${ar(minutes / 60)} ساعات`;
  return `${ar(minutes)} دقيقة`;
}

// "الخميس ٣١ ديسمبر".
export function spokenDate(day) {
  return `${WEEKDAYS[day.getUTCDay()]} ${ar(day.getUTCDate())} ${MONTHS[day.getUTCMonth()]}`;
}

function spokenPattern(every) {
  if (every === 1) return 'كل يوم';
  if (every === 2) return 'يوم آه ويوم لأ';
  return `كل ${ar(every)} أيام`;
}

function spokenCount(n) {
  if (n === 1) return 'مرة واحدة';
  if (n === 2) return 'مرتين';
  return `${ar(n)} مرات`;
}

// --- Sections ----------------------------------------------------------------

// The farm's sections are coded with Latin letters (Section A, B, ...), and
// people say them in Arabic: "قطاع ب", "قطاع بي", "سكشن إيه". Letter names
// and Arabic letters map to the Latin code.
const LETTER_WORDS = new Map(
  Object.entries({
    A: ['ا', 'ايه', 'اي ايه', 'a'],
    B: ['ب', 'بي', 'b'],
    C: ['س', 'سي', 'c'],
    D: ['د', 'دي', 'd'],
    E: ['اي', 'e'],
    F: ['ف', 'اف', 'f'],
    G: ['ج', 'جي', 'g'],
    H: ['ه', 'اتش', 'h'],
    I: ['اي اي', 'i'],
    J: ['جيه', 'j'],
    K: ['ك', 'كيه', 'k'],
    L: ['ل', 'ال', 'l'],
    M: ['م', 'ام', 'm'],
    N: ['ن', 'ان', 'n'],
    O: ['او', 'o'],
    P: ['بيه', 'p'],
    Q: ['ق', 'كيو', 'q'],
    R: ['ر', 'ار', 'r'],
    S: ['اس', 's'],
    T: ['ت', 'تي', 't'],
  }).flatMap(([code, words]) => words.map((w) => [normalizeArabic(w), code])),
);
const SECTION_WORDS = /^(قطاع|القطاع|قطعه|حوض|سكشن|section)\s+/;

function sectionKey(text) {
  return normalizeArabic(text).replace(SECTION_WORDS, '').trim();
}

export function matchSection(sections, word) {
  const key = sectionKey(word);
  if (!key) return [];
  const code = LETTER_WORDS.get(key) ?? key.toUpperCase();
  const exact = sections.filter(
    (s) => String(s.code ?? '').toUpperCase() === code || sectionKey(s.name ?? '') === key,
  );
  if (exact.length) return exact;
  return sections.filter((s) => {
    const name = sectionKey(s.name ?? '');
    return name && key.length >= 3 && (name.includes(key) || key.includes(name));
  });
}

// How a section is said: "قطاع A".
export const sectionLabel = (s) => (s.code ? `قطاع ${s.code}` : s.name);

async function findSections(ctx, words) {
  const wanted = (Array.isArray(words) ? words : [])
    .filter((w) => typeof w === 'string' && w.trim())
    .map((w) => w.trim())
    .slice(0, 20);
  if (!wanted.length) return [];
  const rows = await readTool.list_sections.run(ctx, { farmId: ctx.farm.id, includeInactive: false });
  const found = [];
  for (const word of wanted) {
    const matches = matchSection(rows, word);
    if (!matches.length) {
      throw new ToolError(
        `No section matches "${word}". The sections are: ${rows.map(sectionLabel).join(' | ')}. Ask which section, or the whole farm.`,
      );
    }
    if (matches.length > 1) {
      throw new ToolError(`More than one section matches "${word}": ${matches.map(sectionLabel).join(' | ')}. Ask which one.`);
    }
    if (!found.some((s) => s.id === matches[0].id)) found.push(matches[0]);
  }
  return found;
}

// --- The tool the model sees ---------------------------------------------------

export const WATERING_SCHEDULE_TOOL = {
  name: 'propose_watering_schedule',
  description:
    'Make a watering (irrigation, ري) schedule that creates the daily watering tasks for the workers, for example "اعملي جدول ري للـ٣ أيام الجايين يبتدي الساعة ٨ الصبح لمدة نص ساعة" = times 3, startTime "08:00", durationMinutes 30. Nothing is made until the person presses the green button. Give startsOn only when a day was said (بكرة = tomorrow\'s date); without it the schedule starts today if the time has not passed yet, otherwise tomorrow. Leave sections empty for the whole farm. If the time or the length of each watering was not said, ask for it first.',
  parameters: {
    type: 'object',
    properties: {
      times: {
        type: 'integer',
        description: 'How many waterings (the number of days said, "٣ أيام" = 3). Give this or endsOn.',
      },
      endsOn: { type: 'string', description: 'Last day, YYYY-MM-DD, when an end day was said instead of a number' },
      startsOn: { type: 'string', description: 'First day, YYYY-MM-DD, only when said' },
      startTime: { type: 'string', description: 'Start time, 24-hour HH:MM, "٨ الصبح" = "08:00", "٤ العصر" = "16:00"' },
      durationMinutes: { type: 'integer', description: 'Length of each watering in minutes, "نص ساعة" = 30' },
      everyDays: {
        type: 'integer',
        description: 'Water every how many days: 1 every day (default), 2 every other day (يوم آه ويوم لأ), 3 every 3 days',
      },
      sections: {
        type: 'array',
        items: { type: 'string' },
        description: 'Section names or codes as said, only when some sections were named; empty for the whole farm',
      },
    },
    required: ['startTime', 'durationMinutes'],
  },
  async propose(ctx, args) {
    if (!SCHEDULE_ROLES.has(ctx.role)) {
      throw new ToolError(
        ctx.role === 'observer_owner'
          ? 'This account can look at the farm but not change it.'
          : 'Only the owner or the agricultural engineer can make watering schedules. Say they can ask the owner or the engineer.',
      );
    }
    const startMinutes = parseTime(args.startTime);
    if (startMinutes == null) throw new ToolError('Ask what time the watering starts.');
    const duration = Number(args.durationMinutes);
    if (!Number.isInteger(duration) || duration < 1 || duration > 1440) {
      throw new ToolError('Ask how long each watering lasts, in minutes or hours.');
    }
    const every = args.everyDays == null ? 1 : Number(args.everyDays);
    if (!Number.isInteger(every) || every < 1 || every > MAX_EVERY) {
      throw new ToolError(`A schedule can repeat every 1 to ${MAX_EVERY} days. Ask how often.`);
    }

    const now = farmNow(ctx.farm.timezone, ctx.now);
    const today = parseDate(now.date);
    let start;
    if (args.startsOn != null && args.startsOn !== '') {
      start = parseDate(args.startsOn);
      if (!start) throw new ToolError('Ask which day the watering starts.');
      if (start < today) throw new ToolError('That start day has passed. Ask which day to start.');
    } else {
      start = startMinutes > now.minutes ? today : addDays(today, 1);
    }

    let end;
    if (args.endsOn != null && args.endsOn !== '') {
      end = parseDate(args.endsOn);
      if (!end || end < start) throw new ToolError('The last day must be on or after the first day. Ask for the last day.');
    } else {
      const times = Number(args.times);
      if (!Number.isInteger(times) || times < 1) {
        throw new ToolError('Ask for how many days to water, or until which day.');
      }
      end = addDays(start, (times - 1) * every);
    }
    if (daysBetween(start, end) > MAX_SCHEDULE_DAYS - 1) {
      throw new ToolError('A schedule can run for one year at most. Ask for a shorter one.');
    }
    // Waterings that fall between start and end, every N days from the start.
    const count = Math.floor(daysBetween(start, end) / every) + 1;
    end = addDays(start, (count - 1) * every);

    const sections = await findSections(ctx, args.sections);
    const where = sections.length ? sections.map(sectionLabel).join(' و') : 'كل المزرعة';
    const dates =
      count === 1
        ? `يوم ${spokenDate(start)}`
        : `من ${spokenDate(start)} لحد ${spokenDate(end)}`;
    const summary =
      `هعمل جدول ري ${where}: ${count === 1 ? '' : `${spokenPattern(every)} `}الساعة ${spokenTime(startMinutes)} ` +
      `لمدة ${spokenDuration(duration)}، ${spokenCount(count)}، ${dates}، والمهام هتروح لكل العمال. موافق؟`;

    const title = `ري ${sections.length ? sections.map(sectionLabel).join(' و') : 'كل المزرعة'} - ${clock(startMinutes)}`;
    return [
      {
        tool: 'create_operation_plan',
        args: {
          farmId: ctx.farm.id,
          operationType: 'irrigation',
          title: title.slice(0, 200),
          scheduleType: count === 1 ? 'once' : 'daily',
          startsOn: iso(start),
          endsOn: iso(end),
          scheduledStartTime: `${clock(startMinutes)}:00`,
          plannedDurationMinutes: duration,
          repeatEvery: count === 1 ? 1 : every,
          status: 'active',
          description: 'اتعمل بالمساعد الصوتي.',
          targets: sections.length ? sections.map((s) => ({ sectionId: s.id })) : [{}],
          defaultAssigneeProfileIds: [],
          taskGrouping: 'per_target',
        },
        summary,
        targetId: null,
        card: {
          kind: 'watering_schedule',
          title:
            `${where}\n` +
            `${count === 1 ? spokenDate(start) : `${spokenDate(start)} ← ${spokenDate(end)}`}\n` +
            `${ar(clock(startMinutes))} · ${spokenDuration(duration)}${count === 1 ? '' : ` · ${spokenPattern(every)}`}`,
          quantity: null,
          taskType: 'irrigation',
          photoUrl: null,
        },
      },
    ];
  },
};
