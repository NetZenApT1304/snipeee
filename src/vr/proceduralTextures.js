// Canvas-painted materials for the casino: carpet, wallpaper, wood, marble,
// leather, felt weave, posters, slot-machine screens and neon signs.
// Everything is generated at load time, so the game ships no image files.

import * as THREE from 'three';
import { drawCardFace, goldText, FONT, rays } from '../ui/art.js';

function canvas(w, h = w) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return c;
}

/** Deterministic pseudo-random generator so textures look the same every load. */
export function seeded(seed = 1) {
  let s = seed >>> 0 || 1;
  return () => {
    s ^= s << 13;
    s ^= s >>> 17;
    s ^= s << 5;
    return ((s >>> 0) % 100000) / 100000;
  };
}

export function tex(c, { repeat = [1, 1], color = true, aniso = 8 } = {}) {
  const t = new THREE.CanvasTexture(c);
  if (color) t.colorSpace = THREE.SRGBColorSpace;
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.set(repeat[0], repeat[1]);
  t.anisotropy = aniso;
  return t;
}

function speckle(ctx, w, h, n, rng, colors, size = [0.5, 1.5]) {
  for (let i = 0; i < n; i++) {
    ctx.fillStyle = colors[Math.floor(rng() * colors.length)];
    const s = size[0] + rng() * (size[1] - size[0]);
    ctx.fillRect(rng() * w, rng() * h, s, s);
  }
}

// ---------------------------------------------------------------- floor
/** Casino carpet: burgundy field with a gold lattice, medallions and suit motifs. */
export function carpetTexture() {
  const S = 1024;
  const c = canvas(S);
  const ctx = c.getContext('2d');
  const rng = seeded(7);
  ctx.fillStyle = '#4a0f1c';
  ctx.fillRect(0, 0, S, S);
  speckle(ctx, S, S, 26000, rng, ['#5c1424', '#3a0a14', '#541220', '#2e0810'], [1, 2.5]);
  const cell = S / 4;
  ctx.lineWidth = 5;
  for (let i = 0; i <= 4; i++) {
    for (let j = 0; j <= 4; j++) {
      const x = i * cell;
      const y = j * cell;
      // diamond lattice
      ctx.strokeStyle = 'rgba(214, 160, 70, 0.55)';
      ctx.beginPath();
      ctx.moveTo(x, y - cell / 2);
      ctx.lineTo(x + cell / 2, y);
      ctx.lineTo(x, y + cell / 2);
      ctx.lineTo(x - cell / 2, y);
      ctx.closePath();
      ctx.stroke();
      // medallion
      ctx.fillStyle = '#0f4a4a';
      ctx.beginPath();
      ctx.arc(x, y, cell * 0.16, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = '#d6a046';
      ctx.lineWidth = 4;
      ctx.stroke();
      for (let k = 0; k < 8; k++) {
        const a = (k / 8) * Math.PI * 2;
        ctx.fillStyle = k % 2 ? '#c9954a' : '#1d7070';
        ctx.beginPath();
        ctx.ellipse(x + Math.cos(a) * cell * 0.24, y + Math.sin(a) * cell * 0.24, cell * 0.05, cell * 0.02, a, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.lineWidth = 5;
      // suit in the middle of each lattice diamond
      ctx.fillStyle = 'rgba(232, 180, 90, 0.5)';
      ctx.font = `${cell * 0.16}px serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('♠♥♦♣'[(i + j * 3) % 4], x + cell / 2, y + cell / 2);
    }
  }
  // dots along lattice
  ctx.fillStyle = 'rgba(30, 120, 120, 0.8)';
  for (let i = 0; i < 4; i++)
    for (let j = 0; j < 4; j++) {
      ctx.beginPath();
      ctx.arc(i * cell + cell / 4, j * cell + cell / 4, 6, 0, Math.PI * 2);
      ctx.arc(i * cell + (cell * 3) / 4, j * cell + (cell * 3) / 4, 6, 0, Math.PI * 2);
      ctx.fill();
    }
  // fibre noise on top
  ctx.globalAlpha = 0.25;
  speckle(ctx, S, S, 40000, rng, ['#000', '#fff3', '#0006'], [1, 2]);
  ctx.globalAlpha = 1;
  return tex(c, { repeat: [5, 5] });
}

// ---------------------------------------------------------------- walls
/** Damask wallpaper: deep emerald with a tone-on-tone gold ornament. */
export function damaskTexture(base = '#123326', ink = 'rgba(200, 168, 90, 0.22)') {
  const S = 512;
  const c = canvas(S);
  const ctx = c.getContext('2d');
  const rng = seeded(11);
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, S, S);
  speckle(ctx, S, S, 9000, rng, ['rgba(255,255,255,0.03)', 'rgba(0,0,0,0.08)']);
  const motif = (cx, cy, s) => {
    ctx.save();
    ctx.translate(cx, cy);
    ctx.fillStyle = ink;
    for (const flip of [1, -1]) {
      ctx.save();
      ctx.scale(flip, 1);
      ctx.beginPath();
      ctx.moveTo(0, -s);
      ctx.bezierCurveTo(s * 0.5, -s * 0.8, s * 0.65, -s * 0.2, s * 0.25, 0);
      ctx.bezierCurveTo(s * 0.7, s * 0.2, s * 0.55, s * 0.75, 0, s);
      ctx.lineTo(0, s * 0.7);
      ctx.bezierCurveTo(s * 0.3, s * 0.5, s * 0.35, s * 0.2, 0, s * 0.1);
      ctx.bezierCurveTo(s * 0.35, -s * 0.2, s * 0.25, -s * 0.6, 0, -s * 0.7);
      ctx.fill();
      // curling leaves
      ctx.beginPath();
      ctx.ellipse(s * 0.55, -s * 0.55, s * 0.18, s * 0.07, -0.7, 0, Math.PI * 2);
      ctx.ellipse(s * 0.55, s * 0.55, s * 0.18, s * 0.07, 0.7, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }
    ctx.beginPath();
    ctx.arc(0, 0, s * 0.08, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  };
  motif(S / 2, S / 2, S * 0.3);
  motif(0, 0, S * 0.3);
  motif(S, 0, S * 0.3);
  motif(0, S, S * 0.3);
  motif(S, S, S * 0.3);
  // pinstripes
  ctx.strokeStyle = 'rgba(200, 168, 90, 0.08)';
  ctx.lineWidth = 2;
  for (let x = S / 8; x < S; x += S / 4) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, S);
    ctx.stroke();
  }
  return tex(c, { repeat: [10, 3] });
}

/** Wood grain. `panel` adds a raised-panel frame (wainscoting). */
export function woodTexture({ base = '#4a2a16', dark = '#2c160a', light = '#6a4026', panel = false, seed = 3, size = 512 } = {}) {
  const S = size;
  const c = canvas(S);
  const ctx = c.getContext('2d');
  const rng = seeded(seed);
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, S, S);
  // long grain lines with gentle waves
  for (let i = 0; i < 160; i++) {
    const y0 = rng() * S;
    const amp = 2 + rng() * 6;
    const freq = 0.004 + rng() * 0.01;
    const ph = rng() * 10;
    ctx.strokeStyle = rng() < 0.5 ? dark : light;
    ctx.globalAlpha = 0.08 + rng() * 0.22;
    ctx.lineWidth = 0.6 + rng() * 2.2;
    ctx.beginPath();
    for (let x = 0; x <= S; x += 8) {
      const y = y0 + Math.sin(x * freq + ph) * amp + Math.sin(x * freq * 3.1 + ph) * amp * 0.3;
      if (x === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.stroke();
  }
  // knots
  for (let i = 0; i < 3; i++) {
    const x = rng() * S;
    const y = rng() * S;
    for (let r = 3; r < 26; r += 3) {
      ctx.strokeStyle = dark;
      ctx.globalAlpha = 0.18;
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.ellipse(x, y, r * 2.4, r, 0, 0, Math.PI * 2);
      ctx.stroke();
    }
  }
  ctx.globalAlpha = 1;
  if (panel) {
    const m = S * 0.1;
    const shadeEdge = (x, y, w, h, top, bottom) => {
      ctx.fillStyle = top;
      ctx.fillRect(x, y, w, 6);
      ctx.fillRect(x, y, 6, h);
      ctx.fillStyle = bottom;
      ctx.fillRect(x, y + h - 6, w, 6);
      ctx.fillRect(x + w - 6, y, 6, h);
    };
    shadeEdge(m, m, S - 2 * m, S - 2 * m, 'rgba(0,0,0,0.45)', 'rgba(255,220,170,0.18)');
    shadeEdge(m + 14, m + 14, S - 2 * m - 28, S - 2 * m - 28, 'rgba(255,220,170,0.16)', 'rgba(0,0,0,0.4)');
    ctx.strokeStyle = 'rgba(214, 170, 90, 0.35)';
    ctx.lineWidth = 3;
    ctx.strokeRect(m + 30, m + 30, S - 2 * m - 60, S - 2 * m - 60);
  }
  return tex(c);
}

/** Veined marble (columns, bar top). */
export function marbleTexture({ base = '#efe9df', vein = 'rgba(90, 80, 70, 0.35)', seed = 5 } = {}) {
  const S = 512;
  const c = canvas(S);
  const ctx = c.getContext('2d');
  const rng = seeded(seed);
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, S, S);
  speckle(ctx, S, S, 12000, rng, ['rgba(0,0,0,0.04)', 'rgba(255,255,255,0.08)'], [1, 3]);
  for (let v = 0; v < 14; v++) {
    let x = rng() * S;
    let y = rng() * S;
    let a = rng() * Math.PI * 2;
    ctx.strokeStyle = vein;
    ctx.lineWidth = 0.5 + rng() * 2.5;
    ctx.beginPath();
    ctx.moveTo(x, y);
    for (let i = 0; i < 90; i++) {
      a += (rng() - 0.5) * 0.7;
      x += Math.cos(a) * 7;
      y += Math.sin(a) * 7;
      ctx.lineTo(x, y);
    }
    ctx.stroke();
  }
  return tex(c);
}

/** Padded leather with two lines of stitching along the length (u axis). */
export function leatherTexture(base = '#2a1610') {
  const W = 256;
  const H = 128;
  const c = canvas(W, H);
  const ctx = c.getContext('2d');
  const rng = seeded(13);
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, W, H);
  speckle(ctx, W, H, 6000, rng, ['rgba(255,255,255,0.05)', 'rgba(0,0,0,0.25)'], [0.5, 1.8]);
  // fine creases
  for (let i = 0; i < 50; i++) {
    ctx.strokeStyle = 'rgba(0,0,0,0.18)';
    ctx.lineWidth = 0.6;
    const x = rng() * W;
    const y = rng() * H;
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(x + (rng() - 0.5) * 18, y + (rng() - 0.5) * 6);
    ctx.stroke();
  }
  // stitching (v ~ 0.16 and 0.34 sit either side of the top of a tube)
  ctx.strokeStyle = 'rgba(226, 196, 140, 0.85)';
  ctx.lineWidth = 2;
  for (const v of [0.12, 0.38]) {
    const y = H * (1 - v);
    for (let x = 2; x < W; x += 12) {
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + 6, y);
      ctx.stroke();
    }
  }
  return tex(c, { repeat: [60, 1] });
}

/** Tileable noise for felt weave (used as a bump map and painted onto the felt). */
export function noiseTexture(size = 256, seed = 17) {
  const c = canvas(size);
  const ctx = c.getContext('2d');
  const img = ctx.createImageData(size, size);
  const rng = seeded(seed);
  for (let i = 0; i < size * size; i++) {
    const x = i % size;
    const y = Math.floor(i / size);
    const weave = ((x + y) % 4 < 2 ? 18 : -18) + ((x - y + 400) % 6 < 3 ? 10 : -10);
    const v = 128 + weave + (rng() - 0.5) * 70;
    img.data[i * 4] = img.data[i * 4 + 1] = img.data[i * 4 + 2] = v;
    img.data[i * 4 + 3] = 255;
  }
  ctx.putImageData(img, 0, 0);
  return { canvas: c, texture: tex(c, { color: false, repeat: [14, 14] }) };
}

/** Coffered ceiling tile. */
export function ceilingTexture() {
  const S = 256;
  const c = canvas(S);
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#16121a';
  ctx.fillRect(0, 0, S, S);
  const g = ctx.createLinearGradient(0, 0, S, S);
  g.addColorStop(0, '#221b26');
  g.addColorStop(1, '#0c0a10');
  ctx.fillStyle = g;
  ctx.fillRect(22, 22, S - 44, S - 44);
  ctx.strokeStyle = 'rgba(200, 160, 90, 0.35)';
  ctx.lineWidth = 3;
  ctx.strokeRect(30, 30, S - 60, S - 60);
  ctx.strokeStyle = 'rgba(0,0,0,0.6)';
  ctx.lineWidth = 8;
  ctx.strokeRect(4, 4, S - 8, S - 8);
  return tex(c, { repeat: [8, 8] });
}

// ---------------------------------------------------------------- decor
/** Framed poster art for the walls. kind: 'flush' | 'ace' | 'vintage' | 'chips' */
export function posterTexture(kind) {
  const W = 512;
  const H = 704;
  const c = canvas(W, H);
  const ctx = c.getContext('2d');
  if (kind === 'flush') {
    const g = ctx.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0, '#2a1240');
    g.addColorStop(1, '#0c0618');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, H);
    rays(ctx, W / 2, H * 0.55, W, 24, 'rgba(255, 210, 120, 0.06)', 0);
    const cards = [10, 11, 12, 13, 14];
    cards.forEach((r, i) => {
      ctx.save();
      ctx.translate(W / 2, H * 0.78);
      ctx.rotate(-0.5 + i * 0.25);
      drawCardFace(ctx, { rank: r, suit: 'h' }, -62, -330, 124, 174);
      ctx.restore();
    });
    goldText(ctx, 'ROYAL', W / 2, 110, 86, { align: 'center' });
    goldText(ctx, 'FLUSH', W / 2, 196, 86, { align: 'center' });
  } else if (kind === 'ace') {
    ctx.fillStyle = '#efe6d2';
    ctx.fillRect(0, 0, W, H);
    ctx.strokeStyle = '#1a1a1a';
    ctx.lineWidth = 6;
    ctx.strokeRect(24, 24, W - 48, H - 48);
    ctx.lineWidth = 2;
    ctx.strokeRect(38, 38, W - 76, H - 76);
    ctx.fillStyle = '#111';
    ctx.font = `${W * 0.62}px serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('♠', W / 2, H * 0.5);
    ctx.font = `900 64px Georgia, serif`;
    ctx.fillText('A', 80, 100);
    ctx.save();
    ctx.translate(W - 80, H - 100);
    ctx.rotate(Math.PI);
    ctx.fillText('A', 0, 0);
    ctx.restore();
    ctx.font = `italic 700 30px Georgia, serif`;
    ctx.fillText('The Ace of Spades', W / 2, H - 80);
  } else if (kind === 'vintage') {
    ctx.fillStyle = '#8c1c1c';
    ctx.fillRect(0, 0, W, H);
    rays(ctx, W / 2, H * 0.42, W * 1.2, 30, 'rgba(255, 220, 140, 0.12)', 0.1);
    ctx.fillStyle = '#f3e1b0';
    ctx.beginPath();
    ctx.arc(W / 2, H * 0.42, W * 0.3, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#8c1c1c';
    ctx.font = `${W * 0.34}px serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('♦', W / 2, H * 0.43);
    ctx.fillStyle = '#f3e1b0';
    ctx.font = `900 58px Georgia, serif`;
    ctx.fillText('LAS VEGAS', W / 2, H * 0.78);
    ctx.font = `700 26px Georgia, serif`;
    ctx.fillText('★  HIGH STAKES SINCE 1952  ★', W / 2, H * 0.86);
    ctx.font = `700 30px Georgia, serif`;
    ctx.fillText('ACES HIGH CLUB', W / 2, 70);
  } else {
    const g = ctx.createRadialGradient(W / 2, H / 2, 40, W / 2, H / 2, H * 0.7);
    g.addColorStop(0, '#174a40');
    g.addColorStop(1, '#06140f');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, H);
    const cols = ['#d23a3a', '#2a5ad0', '#e8e8e8', '#222', '#2a9a52'];
    for (let s = 0; s < 5; s++) {
      for (let k = 0; k < 6 + s; k++) {
        const x = 90 + s * 84;
        const y = H * 0.7 - k * 16;
        ctx.fillStyle = cols[s];
        ctx.beginPath();
        ctx.ellipse(x, y, 36, 12, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = 'rgba(255,255,255,0.6)';
        ctx.setLineDash([6, 8]);
        ctx.lineWidth = 3;
        ctx.stroke();
        ctx.setLineDash([]);
      }
    }
    goldText(ctx, 'ALL IN', W / 2, 150, 100, { align: 'center' });
  }
  return tex(c, { aniso: 4 });
}

const SLOT_SYMBOLS = [
  ['7', '#ff3a3a'],
  ['BAR', '#ffffff'],
  ['♦', '#3ad0ff'],
  ['★', '#ffd23a'],
  ['♣', '#3aff7a'],
  ['A', '#ff7af0'],
];

/** Slot machine screen with three reels. Returns {texture, spin(rng)}. */
export function slotScreen(seed) {
  const W = 256;
  const H = 192;
  const c = canvas(W, H);
  const ctx = c.getContext('2d');
  const t = tex(c, { aniso: 2 });
  const rng = seeded(seed);
  const draw = (offset = 0) => {
    const g = ctx.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0, '#1a0a3a');
    g.addColorStop(1, '#3a0a5a');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, H);
    for (let r = 0; r < 3; r++) {
      const x = 14 + r * 80;
      ctx.fillStyle = '#f5f0e6';
      ctx.fillRect(x, 30, 68, 120);
      for (let k = -1; k <= 1; k++) {
        const [sym, col] = SLOT_SYMBOLS[Math.floor(rng() * SLOT_SYMBOLS.length)];
        ctx.fillStyle = col === '#ffffff' ? '#222' : col;
        ctx.font = `900 ${sym.length > 1 ? 24 : 40}px ${FONT}`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(sym, x + 34, 90 + k * 44 + offset);
      }
      const sh = ctx.createLinearGradient(0, 30, 0, 150);
      sh.addColorStop(0, 'rgba(0,0,0,0.55)');
      sh.addColorStop(0.3, 'rgba(0,0,0,0)');
      sh.addColorStop(0.7, 'rgba(0,0,0,0)');
      sh.addColorStop(1, 'rgba(0,0,0,0.55)');
      ctx.fillStyle = sh;
      ctx.fillRect(x, 30, 68, 120);
    }
    ctx.strokeStyle = '#ff3a3a';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.moveTo(8, 90);
    ctx.lineTo(W - 8, 90);
    ctx.stroke();
    ctx.fillStyle = '#ffd23a';
    ctx.font = `900 20px ${FONT}`;
    ctx.textAlign = 'center';
    ctx.fillText('★ JACKPOT ★', W / 2, 16);
    ctx.fillText(`${(Math.floor(rng() * 90000) + 10000).toLocaleString()}`, W / 2, 176);
    t.needsUpdate = true;
  };
  draw();
  return { texture: t, spin: () => draw((rng() - 0.5) * 20) };
}

/** Neon sign texture: glowing outlined text. */
export function neonTexture(text, color, { w = 1024, h = 256, size = 150, sub } = {}) {
  const c = canvas(w, h);
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, w, h);
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = `900 ${size}px ${FONT}`;
  for (const [blur, alpha] of [
    [60, 0.7],
    [30, 0.9],
    [12, 1],
  ]) {
    ctx.shadowColor = color;
    ctx.shadowBlur = blur;
    ctx.globalAlpha = alpha;
    ctx.strokeStyle = color;
    ctx.lineWidth = 10;
    ctx.strokeText(text, w / 2, sub ? h * 0.42 : h / 2);
  }
  ctx.globalAlpha = 1;
  ctx.shadowBlur = 0;
  ctx.strokeStyle = '#ffffff';
  ctx.lineWidth = 3;
  ctx.strokeText(text, w / 2, sub ? h * 0.42 : h / 2);
  if (sub) {
    ctx.font = `800 ${size * 0.3}px ${FONT}`;
    ctx.shadowColor = color;
    ctx.shadowBlur = 20;
    ctx.fillStyle = '#ffffff';
    ctx.fillText(sub, w / 2, h * 0.84);
  }
  const t = tex(c, { aniso: 4 });
  t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping;
  return t;
}

/** Bottle label colours etc. use plain materials; this gives the card-deck edge. */
export function deckEdgeTexture() {
  const c = canvas(64, 64);
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#f4f1ea';
  ctx.fillRect(0, 0, 64, 64);
  ctx.fillStyle = 'rgba(0,0,0,0.18)';
  for (let y = 0; y < 64; y += 2) ctx.fillRect(0, y, 64, 1);
  return tex(c, { aniso: 2 });
}
