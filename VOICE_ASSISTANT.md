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
