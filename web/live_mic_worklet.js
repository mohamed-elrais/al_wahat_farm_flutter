// The live voice assistant's microphone worklet (VOICE_ASSISTANT.md,
// "7. Live trial"), loaded by web/live_client.js with
// audioWorklet.addModule('live_mic_worklet.js'). It turns the microphone into
// 100 ms chunks of 16 kHz 16-bit PCM for the AI.
//
// It is a file on the site, not a blob: URL, because the site's enforced
// Content-Security-Policy only lets scripts (worklets included) come from the
// site itself (script-src 'self'). A blob: worklet was refused on iPhone with
// "SecurityError: Not allowed by CSP" (Dec 29).
var IN_RATE = 16000;
var CHUNK = IN_RATE / 10;

class AwfMic extends AudioWorkletProcessor {
  constructor() {
    super();
    this.ratio = sampleRate / IN_RATE;
    this.pos = 0;
    this.acc = 0;
    this.cnt = 0;
    this.out = new Int16Array(CHUNK);
    this.n = 0;
  }

  process(inputs) {
    var ch = inputs[0] && inputs[0][0];
    if (!ch) return true;
    for (var i = 0; i < ch.length; i++) {
      this.acc += ch[i];
      this.cnt += 1;
      this.pos += 1;
      if (this.pos >= this.ratio) {
        this.pos -= this.ratio;
        var v = Math.max(-1, Math.min(1, this.acc / this.cnt));
        this.acc = 0;
        this.cnt = 0;
        this.out[this.n++] = v < 0 ? v * 0x8000 : v * 0x7fff;
        if (this.n === this.out.length) {
          this.port.postMessage(this.out.buffer, [this.out.buffer]);
          this.out = new Int16Array(CHUNK);
          this.n = 0;
        }
      }
    }
    return true;
  }
}

registerProcessor('awf-mic', AwfMic);
