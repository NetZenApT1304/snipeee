// Synthesized sound effects (no audio files): sfx.play('chips'), etc.

export class Sfx {
  constructor() {
    this.ctx = null;
    this.muted = false;
    this.last = {};
  }

  unlock() {
    if (!this.ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) this.ctx = new AC();
    }
    this.ctx?.resume?.();
  }

  play(name) {
    if (!this.ctx || this.muted) return;
    // Avoid stacking the same sound many times in one frame.
    const now = this.ctx.currentTime;
    if (this.last[name] && now - this.last[name] < 0.04) return;
    this.last[name] = now;
    SOUNDS[name]?.(this);
  }

  noise(duration, { freq = 3000, q = 1, gain = 0.25, delay = 0, type = 'bandpass' } = {}) {
    const ctx = this.ctx;
    const len = Math.floor(ctx.sampleRate * duration);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / len) ** 2;
    const src = ctx.createBufferSource();
    src.buffer = buf;
    const filter = ctx.createBiquadFilter();
    filter.type = type;
    filter.frequency.value = freq;
    filter.Q.value = q;
    const g = ctx.createGain();
    g.gain.value = gain;
    src.connect(filter).connect(g).connect(ctx.destination);
    src.start(ctx.currentTime + delay);
  }

  tone(freq, duration, { type = 'sine', gain = 0.15, delay = 0, slide = 0 } = {}) {
    const ctx = this.ctx;
    const t = ctx.currentTime + delay;
    const osc = ctx.createOscillator();
    const g = ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    if (slide) osc.frequency.exponentialRampToValueAtTime(freq * slide, t + duration);
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(gain, t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + duration);
    osc.connect(g).connect(ctx.destination);
    osc.start(t);
    osc.stop(t + duration + 0.05);
  }

  arp(notes, step, opts) {
    notes.forEach((f, i) => this.tone(f, opts.duration ?? 0.3, { ...opts, delay: (opts.delay ?? 0) + i * step }));
  }
}

const chipClack = (s, n = 3, gain = 0.25) => {
  for (let i = 0; i < n; i++) s.noise(0.03, { freq: 5000 + i * 450, q: 4, gain, delay: i * 0.045 });
};

const SOUNDS = {
  click: (s) => s.tone(1400, 0.05, { type: 'triangle', gain: 0.06 }),
  tick: (s) => s.tone(1800, 0.04, { type: 'square', gain: 0.04 }),
  card: (s) => s.noise(0.06, { freq: 2500, q: 0.8, gain: 0.2 }),
  shuffle: (s) => {
    for (let i = 0; i < 8; i++) s.noise(0.05, { freq: 2200 + Math.random() * 800, q: 0.8, gain: 0.14, delay: i * 0.035 });
  },
  chips: (s) => chipClack(s),
  pot: (s) => chipClack(s, 6, 0.2),
  check: (s) => {
    s.noise(0.05, { freq: 300, q: 1, gain: 0.5 });
    s.noise(0.05, { freq: 300, q: 1, gain: 0.5, delay: 0.11 });
  },
  fold: (s) => s.noise(0.12, { freq: 1500, q: 0.6, gain: 0.18 }),
  allin: (s) => {
    chipClack(s, 8, 0.25);
    s.tone(196, 0.5, { type: 'sawtooth', gain: 0.06, slide: 2 });
  },
  turn: (s) => s.arp([880, 1175], 0.09, { gain: 0.08, duration: 0.18 }),
  coins: (s) => s.arp([988, 1319, 1568, 1976], 0.06, { type: 'square', gain: 0.04, duration: 0.2 }),
  win: (s) => s.arp([523, 659, 784, 1047, 1319], 0.08, { type: 'triangle', gain: 0.1, duration: 0.4 }),
  levelup: (s) => s.arp([523, 659, 784, 1047, 784, 1047, 1319, 1568], 0.07, { type: 'triangle', gain: 0.09, duration: 0.35 }),
  unlock: (s) => {
    s.arp([392, 523, 659, 784, 1047, 1319], 0.08, { type: 'sine', gain: 0.1, duration: 0.6 });
    s.noise(1.2, { freq: 8000, q: 0.5, gain: 0.04, type: 'highpass', delay: 0.3 });
  },
  purchase: (s) => {
    chipClack(s, 4, 0.2);
    s.arp([1047, 1568], 0.08, { type: 'square', gain: 0.04, duration: 0.25, delay: 0.15 });
  },
  equip: (s) => s.arp([660, 990], 0.06, { type: 'triangle', gain: 0.08, duration: 0.15 }),
  matchfound: (s) => s.arp([440, 554, 659, 880], 0.1, { type: 'sawtooth', gain: 0.05, duration: 0.35 }),
  emote: (s) => s.tone(700, 0.18, { type: 'sine', gain: 0.08, slide: 1.6 }),
  blinds: (s) => s.arp([392, 392, 587], 0.14, { type: 'square', gain: 0.05, duration: 0.18 }),
  bust: (s) => s.arp([392, 330, 262, 196], 0.14, { type: 'triangle', gain: 0.1, duration: 0.4 }),
  champion: (s) => {
    s.arp([523, 659, 784, 1047, 784, 1047, 1319, 1568, 2093], 0.09, { type: 'triangle', gain: 0.1, duration: 0.5 });
    chipClack(s, 10, 0.15);
  },
};
