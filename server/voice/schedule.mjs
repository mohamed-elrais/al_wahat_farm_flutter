// Schedules by voice (VOICE_ASSISTANT.md, "8. Schedules by voice"): every
// kind the app's Schedules page makes (watering, fertilizing, pest, disease
// and weed control). "اعملي جدول ري للـ٣ أيام الجايين يبتدي الساعة ٨ الصبح
// لمدة نص ساعة" or "تسميد كل سبت بـ Pota Fulvic ٢ لتر للفدان" becomes one
// schedule (public.create_operation_plan), offered like every other voice
// change: the phone says the whole schedule back, product and dose included,
// and only the big green button makes it. The schedule is the same as one
// made on the Schedules page (More > Schedules): active, whole farm or the
// sections said, tasks for the people named or else all workers, created by the
// hourly job for today and tomorrow. The dose is only ever the one the
// person said; the assistant never suggests one.
//
// Who may: the owner and the agricultural engineer, as on the Schedules
// page (the database refuses anyone else too).

import { READ_TOOLS, ToolError } from '../mcp_tools.mjs';
import { matchItems, normalizeArabic } from './matching.mjs';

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

// --- Kinds, products and doses ------------------------------------------------

// public.operation_plan_type, with how each is said and the task picture.
export const SCHEDULE_KINDS = {
  irrigation: { word: 'ري', name: 'ري' },
  fertilization: { word: 'تسميد', name: 'تسميد' },
  pest_control: { word: 'مكافحة حشرات', name: 'رش حشرات' },
  disease_control: { word: 'مكافحة أمراض', name: 'رش أمراض' },
  harmful_weed_control: { word: 'مكافحة حشائش', name: 'مكافحة حشائش' },
};

// public.inventory_unit: how each is said, and what it converts with.
const UNITS = {
  gram: { word: 'جرام', group: 'weight', factor: 1 },
  kilogram: { word: 'كيلو', group: 'weight', factor: 1000 },
  milliliter: { word: 'مللي', group: 'volume', factor: 1 },
  liter: { word: 'لتر', group: 'volume', factor: 1000 },
  piece: { word: 'حتة', group: 'piece', factor: 1 },
};

// public.application_rate_basis.
const PER = {
  tree: { basis: 'per_tree', word: 'للنخلة' },
  feddan: { basis: 'per_feddan', word: 'للفدان' },
  each_time: { basis: 'absolute', word: 'كل مرة للمكان كله' },
};

// public.fertilizer_application_method.
const METHODS = {
  fertigation: { value: 'fertigation', word: 'حقن مع الري' },
  soil_application: { value: 'soil_application', word: 'أرضي' },
  foliar_spray: { value: 'foliar_spray', word: 'رش على الخوص' },
  manual_application: { value: 'manual_application', word: 'يدوي' },
};

const amount = (value) => {
  const text = String(Number(Number(value).toFixed(3)));
  return text.replace(/\d/g, (d) => ARABIC_DIGITS[Number(d)]).replace('.', '٫');
};

async function findProduct(ctx, kind, words) {
  if (typeof words !== 'string' || !words.trim()) {
    throw new ToolError('Ask which product from the store to use.');
  }
  const data = await readTool.list_inventory.run(ctx, {
    farmId: ctx.farm.id,
    includeInactive: false,
    recentTransactions: 0,
  });
  const kindOf = new Map(data.categories.map((c) => [c.id, c.applies_to_operation ?? null]));
  const fitting = data.items.filter((i) => kindOf.get(i.category_id) === kind);
  const { matches, close } = matchItems(fitting, data.categories, [words], { max: 3 });
  if (!matches.length) {
    const elsewhere = matchItems(data.items, data.categories, [words], { max: 1 }).matches[0]?.item;
    const elsewhereKind = elsewhere ? kindOf.get(elsewhere.category_id) : null;
    if (elsewhere && elsewhereKind && SCHEDULE_KINDS[elsewhereKind]) {
      throw new ToolError(
        `${elsewhere.name} is in the store for ${SCHEDULE_KINDS[elsewhereKind].word}, not ${SCHEDULE_KINDS[kind].word}. Ask which product, or whether they meant a ${SCHEDULE_KINDS[elsewhereKind].word} schedule.`,
      );
    }
    throw new ToolError(
      `No ${SCHEDULE_KINDS[kind].word} product in the store matches "${words}". ` +
        (fitting.length ? `The ${SCHEDULE_KINDS[kind].word} products are: ${fitting.map((i) => i.name).join(' | ')}. ` : '') +
        'Ask which one.',
    );
  }
  if (close > 1) {
    throw new ToolError(`More than one product matches "${words}": ${matches.map((m) => m.item.name).join(' | ')}. Ask which one.`);
  }
  return matches[0].item;
}

// The said dose in the product's own unit (the database stores the rate in
// the item's unit): 500 جرام of a product counted in kilograms is 0.5.
function doseInItemUnit(item, dose, saidUnit) {
  const said = UNITS[saidUnit];
  const own = UNITS[item.unit];
  if (!said) throw new ToolError(`Ask the dose with its unit (${UNITS[item.unit]?.word ?? item.unit}).`);
  if (!own) throw new ToolError(`${item.name} has no unit a dose can use.`);
  if (said.group !== own.group) {
    throw new ToolError(`${item.name} is counted in ${item.unit} in the store, so a dose in ${saidUnit} can't be used. Ask the dose in ${item.unit}.`);
  }
  return Number(((dose * said.factor) / own.factor).toFixed(3));
}

// --- Run days (the database's private.plan_runs_on) --------------------------

const WEEKDAY_KEYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
// ISO weekday (1 Monday ... 7 Sunday), as the database stores days_of_week.
const isoDay = (day) => day.getUTCDay() || 7;
const mondayOf = (day) => addDays(day, -(isoDay(day) - 1));

export function runDays({ scheduleType, start, end, days = [], every = 1, limit = 400 }) {
  const out = [];
  if (scheduleType === 'once') return [start];
  let firstRun = start;
  if (scheduleType === 'weekly') {
    const offsets = days.map((d) => (d - isoDay(start) + 7) % 7);
    firstRun = addDays(start, Math.min(...offsets));
  }
  for (let day = start; day <= end && out.length < limit; day = addDays(day, 1)) {
    const runs =
      scheduleType === 'daily'
        ? daysBetween(start, day) % every === 0
        : days.includes(isoDay(day)) && (daysBetween(mondayOf(firstRun), mondayOf(day)) / 7) % every === 0;
    if (runs) out.push(day);
  }
  return out;
}

function spokenWeekly(days, every) {
  const names = [...days].sort((a, b) => ((a % 7) - (b % 7))).map((d) => WEEKDAYS[d % 7]);
  const list = names.length === 1 ? `يوم ${names[0]}` : `أيام ${names.slice(0, -1).join(' و')} و${names.at(-1)}`;
  if (every === 1) return `كل أسبوع ${list}`;
  if (every === 2) return `كل أسبوعين ${list}`;
  return `كل ${ar(every)} أسابيع ${list}`;
}

// --- Who gets the tasks ------------------------------------------------------

// People's names are stored in Latin letters ("Hassan Al-Hawara") and said in
// Arabic ("حسن"), so both are reduced to their consonants: حسن and Hassan are
// both "hsn", ابراهيم and Ibrahim "brhm".
const AR_SOUNDS = {
  'ب': 'b', 'ت': 't', 'ث': 's', 'ج': 'g', 'ح': 'h', 'خ': 'kh', 'د': 'd', 'ذ': 'z',
  'ر': 'r', 'ز': 'z', 'س': 's', 'ش': 'sh', 'ص': 's', 'ض': 'd', 'ط': 't', 'ظ': 'z',
  'غ': 'gh', 'ف': 'f', 'ق': 'k', 'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n', 'ه': 'h',
};

export function nameSkeleton(word) {
  const text = normalizeArabic(word).replace(/\s+/g, '');
  if (!text) return '';
  if (/[\u0600-\u06ff]/.test(text)) {
    return [...text]
      .map((c, i) => (i === 0 && c === 'ي' ? 'y' : i === 0 && c === 'و' ? 'w' : AR_SOUNDS[c] ?? ''))
      .join('')
      .replace(/(.)\1+/g, '$1');
  }
  return text
    .replace(/ph/g, 'f')
    .replace(/[cq]/g, 'k')
    .replace(/j/g, 'g')
    .replace(/x/g, 'ks')
    .replace(/[^a-z]/g, '')
    .replace(/^([yw])|[aeiouyw]/g, (m, first) => first ?? '')
    .replace(/(.)\1+/g, '$1');
}

const ASSIGNABLE_ROLES = new Set(['owner', 'agricultural_engineer', 'worker']);

export function matchPeople(members, word) {
  const said = nameSkeleton(word);
  const plain = normalizeArabic(word);
  if (!said && !plain) return [];
  return members.filter((m) => {
    const full = String(m.name ?? '');
    const parts = full.split(/[\s-]+/).filter(Boolean);
    return (
      normalizeArabic(full) === plain ||
      parts.some((p) => normalizeArabic(p) === plain) ||
      (said.length >= 2 && (nameSkeleton(full) === said || parts.some((p) => nameSkeleton(p) === said)))
    );
  });
}

async function findWorkers(ctx, words) {
  const wanted = (Array.isArray(words) ? words : [])
    .filter((w) => typeof w === 'string' && w.trim())
    .map((w) => w.trim())
    .slice(0, 20);
  if (!wanted.length) return [];
  const farms = await readTool.list_farms.run(ctx, {});
  const members = (farms.find((f) => f.id === ctx.farm.id)?.members ?? []).filter((m) => ASSIGNABLE_ROLES.has(m.role));
  const found = [];
  for (const word of wanted) {
    const matches = matchPeople(members, word);
    if (!matches.length) {
      throw new ToolError(
        `Nobody on the farm who can take tasks matches "${word}". They are: ${members.map((m) => m.name).join(' | ')}. Ask who, or give the name as listed.`,
      );
    }
    if (matches.length > 1) {
      throw new ToolError(`More than one person matches "${word}": ${matches.map((m) => m.name).join(' | ')}. Ask which one.`);
    }
    if (!found.some((f) => f.member.profileId === matches[0].profileId)) found.push({ word, member: matches[0] });
  }
  return found;
}

// How a person is said: the Arabic word that was said, else the first name.
const personLabel = ({ word, member }) =>
  /[\u0600-\u06ff]/.test(word) ? word : String(member.name ?? word).split(/\s+/)[0];

// --- The tool the model sees ---------------------------------------------------

export const SCHEDULE_TOOL = {
  name: 'propose_schedule',
  description:
    'Make a schedule that creates the tasks for the workers on its days: watering (ري, kind irrigation), fertilizing (تسميد, fertilization), insect spraying (رش حشرات, pest_control), disease spraying (رش أمراض/فطريات, disease_control) or weed control (حشائش, harmful_weed_control). Example: "اعملي جدول ري للـ٣ أيام الجايين يبتدي الساعة ٨ الصبح لمدة نص ساعة" = kind irrigation, times 3, startTime "08:00", durationMinutes 30. Every kind but watering needs the product from the store and the dose the person said with its unit and whether it is per tree, per feddan or for the whole place each time; never suggest a dose, ask for it. Nothing is made until the person presses the green button. Give startsOn only when a day was said (بكرة = tomorrow\'s date); without it the schedule starts today if the time has not passed yet, otherwise tomorrow. Leave sections empty for the whole farm. If something needed was not said, ask for it first.',
  parameters: {
    type: 'object',
    properties: {
      kind: { type: 'string', enum: Object.keys(SCHEDULE_KINDS), description: 'irrigation when not said' },
      times: { type: 'integer', description: 'How many times in all ("٣ أيام" = 3, "٤ مرات" = 4). Give this or endsOn.' },
      endsOn: { type: 'string', description: 'Last day, YYYY-MM-DD, when an end day was said instead of a number' },
      startsOn: { type: 'string', description: 'First day, YYYY-MM-DD, only when said' },
      startTime: { type: 'string', description: 'Start time, 24-hour HH:MM, "٨ الصبح" = "08:00", "٤ العصر" = "16:00"' },
      durationMinutes: { type: 'integer', description: 'How long each time takes in minutes, "نص ساعة" = 30. Needed for watering.' },
      everyDays: { type: 'integer', description: 'Every how many days: 1 every day (default), 2 every other day (يوم آه ويوم لأ)' },
      weekdays: {
        type: 'array',
        items: { type: 'string', enum: WEEKDAY_KEYS },
        description: 'Days of the week, only for a weekly schedule ("كل سبت" = ["saturday"])',
      },
      everyWeeks: { type: 'integer', description: 'With weekdays: every how many weeks, 1 (default) or 2 (كل أسبوعين)' },
      sections: {
        type: 'array',
        items: { type: 'string' },
        description: 'Section names or codes as said, only when some sections were named; empty for the whole farm',
      },
      workers: {
        type: 'array',
        items: { type: 'string' },
        description: 'Only when the person said who does it ("خليها لحسن بس"): the names as said. Empty means all workers. To change who on a schedule just offered, call this tool again with the same details and these names.',
      },
      product: { type: 'string', description: 'Not for watering: the product name as said' },
      dose: { type: 'number', description: 'Not for watering: the amount as said' },
      doseUnit: { type: 'string', enum: Object.keys(UNITS), description: 'Not for watering: the unit said with the dose' },
      dosePer: {
        type: 'string',
        enum: Object.keys(PER),
        description: 'Not for watering: per tree (للنخلة), per feddan (للفدان), or each_time for the whole place each time',
      },
      method: {
        type: 'string',
        enum: Object.keys(METHODS),
        description: 'Not for watering, only when said: with the irrigation water (حقن، مع الري), soil (أرضي، تكبيش), foliar spray (رش على الخوص) or by hand (يدوي)',
      },
    },
    required: ['startTime'],
  },
  async propose(ctx, args) {
    if (!SCHEDULE_ROLES.has(ctx.role)) {
      throw new ToolError(
        ctx.role === 'observer_owner'
          ? 'This account can look at the farm but not change it.'
          : 'Only the owner or the agricultural engineer can make schedules. Say they can ask the owner or the engineer.',
      );
    }
    const kind = args.kind == null || args.kind === '' ? 'irrigation' : args.kind;
    if (!SCHEDULE_KINDS[kind]) throw new ToolError('Ask what the schedule is for: watering, fertilizing, spraying or weeds.');
    const word = SCHEDULE_KINDS[kind].word;

    const startMinutes = parseTime(args.startTime);
    if (startMinutes == null) throw new ToolError('Ask what time it starts.');
    let duration = null;
    if (args.durationMinutes != null && args.durationMinutes !== '') {
      duration = Number(args.durationMinutes);
      if (!Number.isInteger(duration) || duration < 1 || duration > 1440) {
        throw new ToolError('Ask how long each time takes, in minutes or hours.');
      }
    } else if (kind === 'irrigation') {
      throw new ToolError('Ask how long each watering lasts, in minutes or hours.');
    }

    // How often: weekly on named days, or every N days.
    const weekdays = Array.isArray(args.weekdays) ? args.weekdays : [];
    const days = [...new Set(weekdays.map((w) => WEEKDAY_KEYS.indexOf(w)).filter((d) => d >= 0).map((d) => d || 7))];
    if (weekdays.length && days.length !== new Set(weekdays).size) throw new ToolError('Ask which days of the week.');
    const weekly = days.length > 0;
    const everyRaw = weekly ? args.everyWeeks : args.everyDays;
    const every = everyRaw == null || everyRaw === '' ? 1 : Number(everyRaw);
    if (!Number.isInteger(every) || every < 1 || every > MAX_EVERY) {
      throw new ToolError(`A schedule can repeat every 1 to ${MAX_EVERY} ${weekly ? 'weeks' : 'days'}. Ask how often.`);
    }

    const now = farmNow(ctx.farm.timezone, ctx.now);
    const today = parseDate(now.date);
    let start;
    if (args.startsOn != null && args.startsOn !== '') {
      start = parseDate(args.startsOn);
      if (!start) throw new ToolError('Ask which day it starts.');
      if (start < today) throw new ToolError('That start day has passed. Ask which day to start.');
    } else {
      start = startMinutes > now.minutes ? today : addDays(today, 1);
    }

    const times = args.times == null || args.times === '' ? null : Number(args.times);
    let end;
    let runs;
    const yearEnd = addDays(start, MAX_SCHEDULE_DAYS - 1);
    if (args.endsOn != null && args.endsOn !== '') {
      end = parseDate(args.endsOn);
      if (!end || end < start) throw new ToolError('The last day must be on or after the first day. Ask for the last day.');
      if (end > yearEnd) throw new ToolError('A schedule can run for one year at most. Ask for a shorter one.');
      runs = runDays({ scheduleType: weekly ? 'weekly' : 'daily', start, end, days, every });
    } else {
      if (!Number.isInteger(times) || times < 1) {
        throw new ToolError('Ask how many times in all, or until which day.');
      }
      runs = runDays({ scheduleType: weekly ? 'weekly' : 'daily', start, end: yearEnd, days, every, limit: times });
      if (runs.length < times) throw new ToolError('A schedule can run for one year at most. Ask for a shorter one.');
    }
    if (!runs.length) throw new ToolError('No day falls between the first and the last day. Ask for other days.');
    const count = runs.length;
    const first = runs[0];
    const last = runs.at(-1);
    const scheduleType = count === 1 ? 'once' : weekly ? 'weekly' : 'daily';

    // The product and the dose (all but watering).
    let product = null;
    let rate = null;
    let per = null;
    let method = null;
    if (kind !== 'irrigation') {
      product = await findProduct(ctx, kind, args.product);
      const dose = Number(args.dose);
      if (!Number.isFinite(dose) || dose <= 0 || dose > 1_000_000) {
        throw new ToolError(`Ask the dose of ${product.name} the person wants; never suggest one.`);
      }
      if (!args.doseUnit) throw new ToolError(`Ask the dose's unit (${UNITS[product.unit]?.word ?? product.unit}).`);
      per = PER[args.dosePer];
      if (!per) throw new ToolError('Ask whether the dose is per tree, per feddan, or for the whole place each time.');
      rate = doseInItemUnit(product, dose, args.doseUnit);
      if (!(rate > 0)) throw new ToolError('The dose is too small to record. Ask again.');
      if (args.method != null && args.method !== '') {
        method = METHODS[args.method];
        if (!method) throw new ToolError('Ask how it is applied: with the water, soil, spray or by hand.');
      }
    } else if (args.product) {
      throw new ToolError('A watering schedule has no product. If they want fertilizer with the water, make a fertilizing schedule.');
    }

    const sections = await findSections(ctx, args.sections);
    const workers = await findWorkers(ctx, args.workers);
    const who = workers.length ? workers.map(personLabel).join(' و') : 'كل العمال';
    const where = sections.length ? sections.map(sectionLabel).join(' و') : 'كل المزرعة';
    const dates = count === 1 ? `يوم ${spokenDate(first)}` : `من ${spokenDate(first)} لحد ${spokenDate(last)}`;
    const pattern =
      count === 1 ? '' : `${weekly ? spokenWeekly(days, every) : spokenPattern(every)} `;
    const lasts = duration ? ` لمدة ${spokenDuration(duration)}` : '';
    // Bags and boxes are said as the store names them ("شيكارة", "كيس").
    const pieceWord = typeof product?.attributes?.['الوحدة'] === 'string' ? product.attributes['الوحدة'].trim() : '';
    const unitWord = product ? (product.unit === 'piece' && pieceWord ? pieceWord : UNITS[product.unit].word) : '';
    const doseWords = product
      ? `، بـ${product.name} ${amount(rate)} ${unitWord} ${per.word}${method ? `، ${method.word}` : ''}`
      : '';
    const stockWords = product ? `، وفي المخزن ${amount(Number(product.quantity) || 0)} ${unitWord}` : '';
    const summary =
      `هعمل جدول ${word} ${where}: ${pattern}الساعة ${spokenTime(startMinutes)}${lasts}${doseWords}، ` +
      `${spokenCount(count)}، ${dates}، والمهام هتروح ل${who}${stockWords}. موافق؟`;

    const title = `${SCHEDULE_KINDS[kind].name}${product ? ` ${product.name}` : ''} - ${where} - ${clock(startMinutes)}`;
    let photoUrl = null;
    if (product?.image_path && ctx.photoLinks) {
      photoUrl = (await ctx.photoLinks([product.image_path]))[product.image_path] ?? null;
    }
    return [
      {
        tool: 'create_operation_plan',
        args: {
          farmId: ctx.farm.id,
          operationType: kind,
          title: title.slice(0, 200),
          scheduleType,
          startsOn: iso(first),
          endsOn: iso(last),
          scheduledStartTime: `${clock(startMinutes)}:00`,
          ...(duration ? { plannedDurationMinutes: duration } : {}),
          ...(scheduleType === 'weekly' ? { daysOfWeek: days.sort((a, b) => a - b) } : {}),
          repeatEvery: count === 1 ? 1 : every,
          status: 'active',
          description: 'اتعمل بالمساعد الصوتي.',
          targets: sections.length ? sections.map((s) => ({ sectionId: s.id })) : [{}],
          ...(product
            ? {
                inventoryItemId: product.id,
                applicationRate: rate,
                rateBasis: per.basis,
                rateUnit: product.unit,
                ...(method ? { applicationMethod: method.value } : {}),
              }
            : {}),
          defaultAssigneeProfileIds: workers.map((w) => w.member.profileId),
          taskGrouping: 'per_target',
        },
        summary,
        targetId: product?.id ?? null,
        card: {
          kind: 'schedule',
          title:
            `${SCHEDULE_KINDS[kind].name} ${where}\n` +
            (product ? `${product.name}: ${amount(rate)} ${unitWord} ${per.word}\n` : '') +
            `${count === 1 ? spokenDate(first) : `${spokenDate(first)} ← ${spokenDate(last)}`}\n` +
            `${ar(clock(startMinutes))}${duration ? ` · ${spokenDuration(duration)}` : ''}${count === 1 ? '' : ` · ${weekly ? spokenWeekly(days, every) : spokenPattern(every)}`}` +
            (workers.length ? `\n${who}` : ''),
          quantity: null,
          taskType: kind,
          photoUrl,
        },
      },
    ];
  },
};
