// Tiny synthesized sound effects (no audio files needed).

export class Sfx {
  constructor() {
    this.ctx = null;
    this.muted = false;
  }

  unlock() {
    if (!this.ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) this.ctx = new AC();
    }
    this.ctx?.resume?.();
  }

  noise(duration, { freq = 3000, q = 1, gain = 0.25 } = {}) {
    const ctx = this.ctx;
    if (!ctx || this.muted) return;
    const len = Math.floor(ctx.sampleRate * duration);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / len) ** 2;
    const src = ctx.createBufferSource();
    src.buffer = buf;
    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.value = freq;
    filter.Q.value = q;
    const g = ctx.createGain();
    g.gain.value = gain;
    src.connect(filter).connect(g).connect(ctx.destination);
    src.start();
  }

  tone(freq, duration, { type = 'sine', gain = 0.15, delay = 0 } = {}) {
    const ctx = this.ctx;
    if (!ctx || this.muted) return;
    const t = ctx.currentTime + delay;
    const osc = ctx.createOscillator();
    const g = ctx.createGain();
    osc.type = type;
    osc.frequency.value = freq;
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(gain, t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + duration);
    osc.connect(g).connect(ctx.destination);
    osc.start(t);
    osc.stop(t + duration + 0.05);
  }

  card() {
    this.noise(0.06, { freq: 2500, q: 0.8, gain: 0.2 });
  }

  chips() {
    for (let i = 0; i < 3; i++) setTimeout(() => this.noise(0.03, { freq: 5200 + i * 400, q: 4, gain: 0.25 }), i * 45);
  }

  check() {
    this.noise(0.05, { freq: 300, q: 1, gain: 0.5 });
    setTimeout(() => this.noise(0.05, { freq: 300, q: 1, gain: 0.5 }), 110);
  }

  turn() {
    this.tone(880, 0.18, { gain: 0.08 });
  }

  win() {
    [523, 659, 784, 1047].forEach((f, i) => this.tone(f, 0.35, { type: 'triangle', gain: 0.1, delay: i * 0.09 }));
  }

  coin() {
    this.tone(988, 0.08, { type: 'square', gain: 0.05 });
    this.tone(1319, 0.25, { type: 'square', gain: 0.05, delay: 0.08 });
  }
}
