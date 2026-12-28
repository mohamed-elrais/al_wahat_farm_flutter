// Speech for the voice assistant (VOICE_ASSISTANT.md), called from Dart
// through lib/core/speech/speech_platform_web.dart as window.awfSpeech.
//
// Listening uses the browser's speech recognition (Chrome on Android sends
// the audio to Google and needs internet). Talking uses the phone's own
// voices (speechSynthesis). Every answer goes back to Dart as a JSON string,
// so Dart never handles browser objects.
(function () {
  var Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
  var active = null;

  function voiceList() {
    if (!('speechSynthesis' in window)) return [];
    return window.speechSynthesis.getVoices().map(function (voice) {
      return {
        name: voice.name,
        lang: voice.lang,
        local: voice.localService === true,
        isDefault: voice.default === true,
      };
    });
  }

  // Chrome fills the voice list late: wait for voiceschanged (at most 2 s).
  function voicesReady() {
    return new Promise(function (resolve) {
      if (!('speechSynthesis' in window)) return resolve([]);
      var now = voiceList();
      if (now.length) return resolve(now);
      var done = false;
      function finish() {
        if (done) return;
        done = true;
        resolve(voiceList());
      }
      window.speechSynthesis.addEventListener('voiceschanged', finish, { once: true });
      setTimeout(finish, 2000);
    });
  }

  function pickVoice(lang) {
    var voices = window.speechSynthesis.getVoices();
    var prefix = lang.slice(0, 2).toLowerCase();
    var exact = voices.filter(function (v) { return v.lang.toLowerCase() === lang.toLowerCase(); });
    if (exact.length) return exact[0];
    var same = voices.filter(function (v) { return v.lang.toLowerCase().indexOf(prefix) === 0; });
    return same.length ? same[0] : null;
  }

  window.awfSpeech = {
    // {"recognition": bool, "synthesis": bool}
    support: function () {
      return JSON.stringify({
        recognition: !!Recognition,
        synthesis: 'speechSynthesis' in window,
      });
    },

    // Resolves to a JSON string: {"voices": [{name, lang, local, isDefault}]}.
    voices: function () {
      return voicesReady().then(function (voices) {
        return JSON.stringify({ voices: voices });
      });
    },

    // Listens once. Must start from a tap. Resolves to a JSON string:
    // {"results": [{"transcript", "confidence"}]} with up to maxAlternatives
    // guesses, best first, or {"error": "<code>"} (no-speech, not-allowed,
    // network, aborted, audio-capture, unsupported, ...).
    listen: function (lang, maxAlternatives) {
      return new Promise(function (resolve) {
        if (!Recognition) return resolve(JSON.stringify({ error: 'unsupported' }));
        if (active) {
          try { active.abort(); } catch (_) {}
        }
        var recognition = new Recognition();
        active = recognition;
        recognition.lang = lang || 'ar-EG';
        recognition.continuous = false;
        recognition.interimResults = false;
        recognition.maxAlternatives = maxAlternatives || 3;
        var settled = false;
        function settle(value) {
          if (settled) return;
          settled = true;
          if (active === recognition) active = null;
          resolve(JSON.stringify(value));
        }
        recognition.onresult = function (event) {
          var results = [];
          var result = event.results[0];
          for (var i = 0; result && i < result.length; i++) {
            results.push({
              transcript: result[i].transcript,
              confidence: typeof result[i].confidence === 'number' ? result[i].confidence : null,
            });
          }
          settle({ results: results });
        };
        recognition.onerror = function (event) {
          settle({ error: event.error || 'unknown' });
        };
        recognition.onend = function () {
          settle({ error: 'no-speech' });
        };
        try {
          recognition.start();
        } catch (error) {
          settle({ error: 'start-failed' });
        }
      });
    },

    // Stops listening early; the heard words so far still come back.
    stop: function () {
      if (active) {
        try { active.stop(); } catch (_) {}
      }
    },

    // Speaks text with a voice for lang. Resolves to a JSON string:
    // {"ok": true, "voice": "<name>|null"} or {"error": "<code>"}.
    speak: function (text, lang, rate) {
      return new Promise(function (resolve) {
        if (!('speechSynthesis' in window)) {
          return resolve(JSON.stringify({ error: 'unsupported' }));
        }
        voicesReady().then(function () {
          var synth = window.speechSynthesis;
          synth.cancel();
          var utterance = new SpeechSynthesisUtterance(text);
          utterance.lang = lang || 'ar-EG';
          utterance.rate = rate || 1;
          var voice = pickVoice(utterance.lang);
          if (voice) utterance.voice = voice;
          var settled = false;
          function settle(value) {
            if (settled) return;
            settled = true;
            resolve(JSON.stringify(value));
          }
          utterance.onend = function () {
            settle({ ok: true, voice: voice ? voice.name : null });
          };
          utterance.onerror = function (event) {
            // 'interrupted' and 'canceled' come from cancel(): not a failure.
            var code = event.error || 'unknown';
            if (code === 'interrupted' || code === 'canceled') {
              settle({ ok: true, voice: voice ? voice.name : null, cancelled: true });
            } else {
              settle({ error: code });
            }
          };
          synth.speak(utterance);
        });
      });
    },

    cancelSpeech: function () {
      if ('speechSynthesis' in window) window.speechSynthesis.cancel();
    },
  };
})();
