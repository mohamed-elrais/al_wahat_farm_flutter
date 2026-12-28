// Matching what a person said against the farm's inventory names
// (VOICE_ASSISTANT.md). Speech recognition gives up to 3 guesses and workers
// use the farm's own words, so matching is forgiving about Arabic spelling,
// plurals and filler words, but strict about numbers (110 is not 1100).

// Arabic made comparable (as lib/core/speech/speech_service.dart): no
// diacritics or tatweel, one alef, ة as ه, ى as ي, Arabic-Indic digits as 0-9.
export function normalizeArabic(text) {
  return String(text ?? '')
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (d) => String(d.charCodeAt(0) - 0x06f0))
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[\u0622\u0623\u0625\u0671]/g, '\u0627')
    .replace(/\u0629/g, '\u0647')
    .replace(/\u0649/g, '\u064A')
    .replace(/[×x*]/g, ' ')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim();
}

// Plurals and spellings the farm uses, mapped to the word in item names.
export const FARM_WORDS = new Map([
  ['كعاب', 'كوع'],
  ['اكواع', 'كوع'],
  ['كيعان', 'كوع'],
  ['ركايب', 'ركاب'],
  ['ركابات', 'ركاب'],
  ['بدايات', 'بدايه'],
  ['نضاره', 'نظاره'],
  ['نضارات', 'نظاره'],
  ['نظارات', 'نظاره'],
  ['اكياس', 'كيس'],
  ['تيهات', 'تيه'],
  ['تيات', 'تيه'],
  ['مسلوبات', 'مسلوب'],
  ['يو بي في سي', 'upvc'],
  ['يوبي في سي', 'upvc'],
  ['بي في سي', 'pvc'],
]);

// Question and filler words that never name an item.
const STOPWORDS = new Set(
  [
    'كم', 'كام', 'عدد', 'عندنا', 'عندي', 'عندك', 'فيه', 'في', 'فى', 'من', 'على', 'علي',
    'الى', 'الي', 'ايه', 'هو', 'هي', 'ده', 'دي', 'دا', 'لسه', 'فاضل', 'فاضله', 'باقي',
    'موجود', 'موجوده', 'المخزن', 'مخزن', 'شيل', 'اشيل', 'هات', 'خد', 'اسحب', 'سحب',
    'صرف', 'اصرف', 'ضيف', 'زود', 'حط', 'دخل', 'وصل', 'وصلت', 'جه', 'جت', 'و', 'يا',
    'لو', 'سمحت', 'بتاع', 'بتاعه', 'بتوع', 'اللي', 'الي', 'مللي', 'ملي', 'مم', 'بوصه',
    'قطعه', 'قطع', 'حته', 'حتت', 'تاني', 'كمان', 'النهارده', 'دلوقتي',
  ].map((w) => normalizeArabic(w)),
);

// The words of a phrase that can name an item: normalized, farm words
// mapped, the article ال dropped, filler removed.
export function searchTokens(phrase) {
  let text = ` ${normalizeArabic(phrase)} `;
  for (const [from, to] of FARM_WORDS) {
    text = text.replaceAll(` ${normalizeArabic(from)} `, ` ${to} `);
  }
  return [
    ...new Set(
      text
        .trim()
        .split(' ')
        .filter((word) => !STOPWORDS.has(word))
        .map((word) => (word.length > 3 && word.startsWith('ال') ? word.slice(2) : word))
        .map((word) => FARM_WORDS.get(word) ?? word)
        .filter((word) => word && !STOPWORDS.has(word) && (word.length >= 2 || /^\d+$/.test(word))),
    ),
  ];
}

function haystack(item, categoryName) {
  const words = normalizeArabic(
    [
      item.name,
      item.description,
      categoryName,
      ...Object.entries(item.attributes ?? {}).flat().map(String),
    ].join(' '),
  )
    .split(' ')
    .map((word) => (word.length > 3 && word.startsWith('ال') ? word.slice(2) : word));
  return { words: new Set(words), text: ` ${words.join(' ')} ` };
}

function scoreItem(tokens, hay) {
  let hits = 0;
  for (const token of tokens) {
    if (/^\d+$/.test(token)) {
      // Numbers must match a whole number in the name.
      if (hay.words.has(token)) hits += 1;
    } else if (hay.words.has(token) || hay.text.includes(token)) {
      hits += 1;
    }
  }
  return tokens.length ? hits / tokens.length : 0;
}

// Items that match the first phrase that matches anything, best first.
// phrases: what the model asked for, then the recognizer's guesses.
// Returns { phrase, tokens, close, matches: [{ item, score }] }: matches
// holds the best item and any within 0.15 of it, at most `max` (close counts
// them all), and only scores of at least 0.5.
export function matchItems(items, categories, phrases, { max = 3 } = {}) {
  const categoryNames = new Map(categories.map((c) => [c.id, c.name]));
  const hays = items.map((item) => ({ item, hay: haystack(item, categoryNames.get(item.category_id)) }));
  for (const phrase of phrases.filter((p) => typeof p === 'string' && p.trim())) {
    const tokens = searchTokens(phrase);
    if (!tokens.length) continue;
    const scored = hays
      .map(({ item, hay }) => ({ item, score: scoreItem(tokens, hay) }))
      .filter((s) => s.score >= 0.5)
      .sort((a, b) => b.score - a.score || String(a.item.name).localeCompare(String(b.item.name), 'ar'));
    if (!scored.length) continue;
    const best = scored[0].score;
    const close = scored.filter((s) => s.score >= best - 0.15);
    return { phrase, tokens, close: close.length, matches: close.slice(0, max) };
  }
  return { phrase: null, tokens: [], close: 0, matches: [] };
}
