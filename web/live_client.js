// Live (real-time spoken) voice assistant, the trial (VOICE_ASSISTANT.md,
// "7. Live trial"), called from Dart through
// lib/core/live/live_platform_web.dart as window.awfLive.
//
// The farm server (POST /api/voice/live/start) gives a token for one session
// with the AI provider; this file then streams the microphone to the
// provider over a WebSocket and plays its voice back. When the model calls a
// farm tool, this file asks the farm server (POST /api/voice/live/tool) with
// the person's own login, so the app's rules apply, and sends the result
// back to the model. A change is only offered (an "offer" event): Dart shows
// the green and red buttons. At the end the transcript goes to
// POST /api/voice/live/end for the voice log. The AI key never reaches the
// phone. Events go to Dart as JSON strings, so Dart never handles browser
// objects.
//
// The wire protocol of each provider is in PROTOCOLS; only Gemini's Live API
// so far.
(function () {
  'use strict';

  var IN_RATE = 16000; // what the microphone is sent as (16-bit PCM)
  var OUT_RATE = 24000; // what the model's voice comes as (16-bit PCM)
  var START_TIMEOUT_MS = 15000;

  // Turns the microphone into 100 ms chunks of 16 kHz 16-bit PCM.
  var WORKLET =
    'class AwfMic extends AudioWorkletProcessor {' +
    '  constructor() { super(); this.ratio = sampleRate / ' + IN_RATE + '; this.pos = 0; this.acc = 0; this.cnt = 0;' +
    '    this.out = new Int16Array(' + IN_RATE / 10 + '); this.n = 0; }' +
    '  process(inputs) {' +
    '    var ch = inputs[0] && inputs[0][0];' +
    '    if (!ch) return true;' +
    '    for (var i = 0; i < ch.length; i++) {' +
    '      this.acc += ch[i]; this.cnt += 1; this.pos += 1;' +
    '      if (this.pos >= this.ratio) {' +
    '        this.pos -= this.ratio;' +
    '        var v = Math.max(-1, Math.min(1, this.acc / this.cnt)); this.acc = 0; this.cnt = 0;' +
    '        this.out[this.n++] = v < 0 ? v * 0x8000 : v * 0x7fff;' +
    '        if (this.n === this.out.length) {' +
    '          this.port.postMessage(this.out.buffer, [this.out.buffer]);' +
    '          this.out = new Int16Array(' + IN_RATE / 10 + '); this.n = 0;' +
    '        }' +
    '      }' +
    '    }' +
    '    return true;' +
    '  }' +
    '}' +
    "registerProcessor('awf-mic', AwfMic);";

  function toBase64(buffer) {
    var bytes = new Uint8Array(buffer);
    var text = '';
    for (var i = 0; i < bytes.length; i += 0x8000) {
      text += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    }
    return btoa(text);
  }

  function fromBase64(data) {
    var text = atob(data);
    var bytes = new Uint8Array(text.length);
    for (var i = 0; i < text.length; i++) bytes[i] = text.charCodeAt(i);
    return bytes.buffer;
  }

  // Gemini Live API (BidiGenerateContentConstrained with an ephemeral token).
  var PROTOCOLS = {
    gemini: {
      url: function (session) {
        return session.url + '?access_token=' + encodeURIComponent(session.token);
      },
      setup: function (session) {
        return { setup: session.setup };
      },
      audio: function (base64) {
        return { realtimeInput: { audio: { mimeType: 'audio/pcm;rate=' + IN_RATE, data: base64 } } };
      },
      text: function (text) {
        return { realtimeInput: { text: text } };
      },
      toolResponse: function (responses) {
        return {
          toolResponse: {
            functionResponses: responses.map(function (r) {
              return { id: r.id, name: r.name, response: r.response };
            }),
          },
        };
      },
      // One server message to neutral events.
      read: function (msg) {
        var events = [];
        if (msg.setupComplete) events.push({ kind: 'ready' });
        var content = msg.serverContent;
        if (content) {
          if (content.interrupted) events.push({ kind: 'interrupted' });
          var parts = (content.modelTurn && content.modelTurn.parts) || [];
          parts.forEach(function (part) {
            var inline = part.inlineData;
            if (inline && inline.data && /^audio\//.test(inline.mimeType || 'audio/pcm')) {
              var rate = /rate=(\d+)/.exec(inline.mimeType || '');
              events.push({ kind: 'audio', data: inline.data, rate: rate ? Number(rate[1]) : OUT_RATE });
            }
          });
          if (content.inputTranscription && content.inputTranscription.text) {
            events.push({ kind: 'heard', text: content.inputTranscription.text });
          }
          if (content.outputTranscription && content.outputTranscription.text) {
            events.push({ kind: 'said', text: content.outputTranscription.text });
          }
          if (content.turnComplete) events.push({ kind: 'turnComplete' });
        }
        if (msg.toolCall && msg.toolCall.functionCalls) {
          events.push({
            kind: 'tools',
            calls: msg.toolCall.functionCalls.map(function (call) {
              return { id: call.id, name: call.name, args: call.args || {} };
            }),
          });
        }
        if (msg.goAway) events.push({ kind: 'goAway' });
        return events;
      },
    },
  };

  var current = null;
  // An AudioContext made and resumed straight from the tap (prepare): iPhone
  // Safari keeps a context made after an await silent.
  var prepared = null;

  function support() {
    var ok =
      !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia) &&
      typeof window.WebSocket === 'function' &&
      typeof window.AudioWorkletNode === 'function' &&
      !!(window.AudioContext || window.webkitAudioContext);
    return JSON.stringify({ live: ok });
  }

  // Call straight from the tap, before anything is awaited.
  function prepare() {
    var Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return JSON.stringify({ ok: false });
    try {
      if (!prepared || prepared.state === 'closed') prepared = new Ctx();
      prepared.resume();
      return JSON.stringify({ ok: true });
    } catch (e) {
      return JSON.stringify({ ok: false, detail: String(e && e.message) });
    }
  }

  // config: {provider, session: {url, token, setup}, maxSeconds, toolUrl,
  // endUrl, accessToken, farmId, voiceLogId, bargeIn}. onEvent gets JSON
  // strings. Must run straight from a tap (microphone and sound).
  function start(configJson, onEvent) {
    if (current) stop('restart');
    var config;
    try {
      config = JSON.parse(configJson);
    } catch (e) {
      return Promise.resolve(JSON.stringify({ error: 'bad_config' }));
    }
    var protocol = PROTOCOLS[config.provider];
    if (!protocol) return Promise.resolve(JSON.stringify({ error: 'unsupported_provider' }));
    if (JSON.parse(support()).live !== true) return Promise.resolve(JSON.stringify({ error: 'unsupported' }));

    var Ctx = window.AudioContext || window.webkitAudioContext;
    var s = {
      config: config,
      protocol: protocol,
      emit: function (event) {
        try {
          onEvent(JSON.stringify(event));
        } catch (e) {
          /* Dart side gone */
        }
      },
      ctx: prepared && prepared.state !== 'closed' ? prepared : new Ctx(),
      ws: null,
      stream: null,
      mic: null,
      ready: false,
      ended: false,
      playing: [],
      playUntil: 0,
      heard: '',
      said: '',
      lastHeard: '',
      transcript: [],
      tools: [],
      timer: null,
    };
    prepared = null;
    current = s;
    s.ctx.resume();

    return new Promise(function (resolve) {
      var settled = false;
      function done(result) {
        if (settled) return;
        settled = true;
        resolve(JSON.stringify(result));
      }
      var startTimer = setTimeout(function () {
        done({ error: 'connect', detail: 'no answer from the AI in ' + START_TIMEOUT_MS / 1000 + ' s' });
        stop('connect');
      }, START_TIMEOUT_MS);

      navigator.mediaDevices
        .getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true, channelCount: 1 } })
        .then(function (stream) {
          if (s.ended) {
            stream.getTracks().forEach(function (t) { t.stop(); });
            return;
          }
          s.stream = stream;
          var url = URL.createObjectURL(new Blob([WORKLET], { type: 'application/javascript' }));
          return s.ctx.audioWorklet.addModule(url).then(function () {
            URL.revokeObjectURL(url);
            openSocket(s, function (ok, code, detail) {
              clearTimeout(startTimer);
              if (ok) {
                done({ ok: true });
              } else {
                done({ error: code || 'connect', detail: detail || null });
                stop(code || 'connect', detail);
              }
            });
          });
        })
        .catch(function (error) {
          clearTimeout(startTimer);
          var code = error && (error.name === 'NotAllowedError' || error.name === 'SecurityError') ? 'not-allowed' : 'audio';
          var detail = error ? String(error.name || '') + (error.message ? ': ' + error.message : '') : null;
          done({ error: code, detail: detail });
          stop(code, detail);
        });
    });
  }

  function send(s, message) {
    if (s.ws && s.ws.readyState === 1) s.ws.send(JSON.stringify(message));
  }

  function openSocket(s, onReady) {
    var ws = new WebSocket(s.protocol.url(s.config.session));
    s.ws = ws;
    var readyCalled = false;
    ws.onopen = function () {
      send(s, s.protocol.setup(s.config.session));
    };
    // The close event carries the reason (an error event carries none), so
    // failures are reported from onclose.
    ws.onerror = function () {};
    ws.onclose = function (event) {
      var detail = 'closed ' + (event && event.code) + (event && event.reason ? ': ' + String(event.reason).slice(0, 300) : '');
      if (!readyCalled) {
        readyCalled = true;
        onReady(false, 'connect', detail);
        return;
      }
      if (!s.ended) stop(event && event.code === 1000 ? 'closed' : 'connection_lost', detail);
    };
    ws.onmessage = function (event) {
      var data = event.data;
      var text = typeof data === 'string' ? Promise.resolve(data) : data && data.text ? data.text() : null;
      if (!text) return;
      text.then(function (raw) {
        var msg;
        try {
          msg = JSON.parse(raw);
        } catch (e) {
          return;
        }
        s.protocol.read(msg).forEach(function (ev) {
          if (ev.kind === 'ready' && !readyCalled) {
            readyCalled = true;
            startMic(s);
            s.timer = setTimeout(function () { stop('time'); }, Math.max(30, s.config.maxSeconds || 300) * 1000);
            s.emit({ type: 'state', state: 'listening' });
            onReady(true);
          } else {
            handle(s, ev);
          }
        });
      });
    };
  }

  function startMic(s) {
    var source = s.ctx.createMediaStreamSource(s.stream);
    var node = new AudioWorkletNode(s.ctx, 'awf-mic');
    node.port.onmessage = function (event) {
      if (!s.ready || s.ended) return;
      // Half duplex by default: while the phone talks, the microphone is not
      // sent, so the loudspeaker can't interrupt the answer outdoors.
      if (!s.config.bargeIn && s.ctx.currentTime < s.playUntil) return;
      send(s, s.protocol.audio(toBase64(event.data)));
    };
    source.connect(node);
    // Keep the node pulled without playing the microphone.
    var mute = s.ctx.createGain();
    mute.gain.value = 0;
    node.connect(mute);
    mute.connect(s.ctx.destination);
    s.mic = { source: source, node: node, mute: mute };
    s.ready = true;
  }

  function play(s, base64, rate) {
    var pcm = new Int16Array(fromBase64(base64));
    if (!pcm.length) return;
    var buffer = s.ctx.createBuffer(1, pcm.length, rate || OUT_RATE);
    var channel = buffer.getChannelData(0);
    for (var i = 0; i < pcm.length; i++) channel[i] = pcm[i] / 0x8000;
    var node = s.ctx.createBufferSource();
    node.buffer = buffer;
    node.connect(s.ctx.destination);
    var at = Math.max(s.ctx.currentTime + 0.05, s.playUntil);
    node.start(at);
    s.playUntil = at + buffer.duration;
    s.playing.push(node);
    node.onended = function () {
      s.playing = s.playing.filter(function (n) { return n !== node; });
      if (!s.playing.length && !s.ended) s.emit({ type: 'state', state: 'listening' });
    };
    s.emit({ type: 'state', state: 'speaking' });
  }

  function stopPlayback(s) {
    s.playing.forEach(function (node) {
      try { node.stop(); } catch (e) { /* already stopped */ }
    });
    s.playing = [];
    s.playUntil = 0;
  }

  function flush(s) {
    if (s.heard.trim()) {
      s.lastHeard = s.heard.trim();
      s.transcript.push({ role: 'user', text: s.lastHeard });
      s.emit({ type: 'heard', text: s.lastHeard, final: true });
    }
    if (s.said.trim()) {
      s.transcript.push({ role: 'assistant', text: s.said.trim() });
      s.emit({ type: 'said', text: s.said.trim(), final: true });
    }
    s.heard = '';
    s.said = '';
  }

  function handle(s, ev) {
    if (ev.kind === 'audio') {
      play(s, ev.data, ev.rate);
    } else if (ev.kind === 'interrupted') {
      stopPlayback(s);
    } else if (ev.kind === 'heard') {
      s.heard += ev.text;
      s.emit({ type: 'heard', text: s.heard.trim(), final: false });
    } else if (ev.kind === 'said') {
      if (s.heard.trim()) {
        s.lastHeard = s.heard.trim();
        s.transcript.push({ role: 'user', text: s.lastHeard });
        s.emit({ type: 'heard', text: s.lastHeard, final: true });
        s.heard = '';
      }
      s.said += ev.text;
      s.emit({ type: 'said', text: s.said.trim(), final: false });
    } else if (ev.kind === 'turnComplete') {
      flush(s);
    } else if (ev.kind === 'tools') {
      runTools(s, ev.calls);
    } else if (ev.kind === 'goAway') {
      // The provider is about to close the connection: end cleanly.
      setTimeout(function () { stop('time'); }, 5000);
    }
  }

  function runTools(s, calls) {
    if (s.heard.trim()) {
      s.lastHeard = s.heard.trim();
      s.transcript.push({ role: 'user', text: s.lastHeard });
      s.emit({ type: 'heard', text: s.lastHeard, final: true });
      s.heard = '';
    }
    s.emit({ type: 'state', state: 'thinking' });
    Promise.all(
      calls.map(function (call) {
        return fetch(s.config.toolUrl, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + s.config.accessToken },
          body: JSON.stringify({
            farmId: s.config.farmId,
            voiceLogId: s.config.voiceLogId,
            name: call.name,
            args: call.args,
            heard: s.lastHeard ? [s.lastHeard] : [],
          }),
        })
          .then(function (response) {
            return response.ok ? response.json() : { result: { error: 'The farm server refused (' + response.status + ')' } };
          })
          .catch(function () {
            return { result: { error: 'The farm server could not be reached' } };
          })
          .then(function (answer) {
            var result = answer && answer.result ? answer.result : { error: 'No answer' };
            s.tools.push({ tool: call.name, ok: !result.error });
            if (answer && answer.outcome === 'confirm' && answer.actions) {
              s.emit({ type: 'offer', answer: answer.answer || '', actions: answer.actions, expiresAt: answer.expiresAt || null });
            }
            return { id: call.id, name: call.name, response: result };
          });
      }),
    ).then(function (responses) {
      if (!s.ended) send(s, s.protocol.toolResponse(responses));
    });
  }

  // Tells the model what the app did (after the green or red button), so it
  // can say it. The instructions say "[التطبيق]" lines come from the app.
  function notify(text) {
    var s = current;
    if (!s || s.ended || !text) return;
    send(s, s.protocol.text('[التطبيق] ' + String(text).slice(0, 500)));
  }

  function stop(reason, detail) {
    var s = current;
    if (!s || s.ended) return;
    s.ended = true;
    current = null;
    flush(s);
    clearTimeout(s.timer);
    stopPlayback(s);
    try { if (s.ws) s.ws.close(1000); } catch (e) { /* closed */ }
    if (s.stream) s.stream.getTracks().forEach(function (t) { t.stop(); });
    try { if (s.mic) { s.mic.source.disconnect(); s.mic.node.disconnect(); } } catch (e) { /* gone */ }
    try { s.ctx.close(); } catch (e) { /* closed */ }
    if (s.config.endUrl && s.config.voiceLogId) {
      var failed = reason && reason !== 'user' && reason !== 'time' && reason !== 'closed' && reason !== 'restart';
      fetch(s.config.endUrl, {
        method: 'POST',
        keepalive: true,
        headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + s.config.accessToken },
        body: JSON.stringify({
          voiceLogId: s.config.voiceLogId,
          transcript: s.transcript.slice(-40),
          tools: s.tools.slice(-40),
          error: failed ? String(reason) + (detail ? ': ' + String(detail).slice(0, 150) : '') : null,
        }),
      }).catch(function () { /* the log row stays open */ });
    }
    s.emit({ type: 'ended', reason: reason || 'user', detail: detail || null });
  }

  window.awfLive = {
    support: support,
    prepare: prepare,
    start: start,
    stop: function () { stop('user'); },
    notify: notify,
  };
})();
