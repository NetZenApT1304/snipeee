// Canvas 2D drawing shared by the 3D table textures and the in-world menus:
// cards, card backs, chips, avatar frames, rank emblems, the ACES HIGH logo.

import { rankChar, SUIT_SYMBOLS } from '../poker/cards.js';

export const FONT = '"Montserrat", "Gotham", system-ui, -apple-system, "Segoe UI", sans-serif';

export const C = {
  Bg: '#0a0c14',
  Bg2: '#121522',
  Panel: '#181c2c',
  Panel2: '#20253a',
  Panel3: '#2c334e',
  Stroke: '#3e4868',
  StrokeLight: '#606c96',
  Text: '#f2f4fa',
  TextDim: '#a0a8c0',
  TextMuted: '#69728c',
  Gold: '#ffca4a',
  GoldLight: '#ffe9a0',
  GoldDark: '#ba7c12',
  Green: '#3ac876',
  GreenDark: '#1c7846',
  Red: '#ec4852',
  RedDark: '#961e28',
  Blue: '#488eff',
  BlueDark: '#2450b4',
  Purple: '#a05cff',
  PurpleDark: '#5628aa',
  Cyan: '#3cdce6',
  Orange: '#ff9632',
  White: '#ffffff',
};

// Suit colours: two-colour or four-colour deck (♠ ♥ ♦ ♣ order: s h d c).
export const SUIT_COLORS = {
  two: { s: '#19191f', h: '#d62030', d: '#d62030', c: '#19191f' },
  four: { s: '#19191f', h: '#d62030', d: '#1e64dc', c: '#148c3c' },
};

export function rr(ctx, x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

export function vgrad(ctx, y0, y1, stops) {
  const g = ctx.createLinearGradient(0, y0, 0, y1);
  stops.forEach((c, i) => g.addColorStop(i / Math.max(1, stops.length - 1), c));
  return g;
}

export function shade(hex, amt) {
  // amt < 0 darkens, > 0 lightens (0..1)
  const n = parseInt(hex.slice(1), 16);
  let r = (n >> 16) & 255;
  let g = (n >> 8) & 255;
  let b = n & 255;
  const t = amt < 0 ? 0 : 255;
  const p = Math.abs(amt);
  r = Math.round((t - r) * p + r);
  g = Math.round((t - g) * p + g);
  b = Math.round((t - b) * p + b);
  return `rgb(${r},${g},${b})`;
}

export function alpha(hex, a) {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`;
}

// ------------------------------------------------------------------ cards
export function drawCardFace(ctx, card, x, y, w, h, fourColor = false) {
  ctx.save();
  ctx.translate(x, y);
  const s = w / 256;
  ctx.scale(s, s);
  const H = h / s;
  ctx.fillStyle = '#fbfaf6';
  rr(ctx, 0, 0, 256, H, 22);
  ctx.fill();
  ctx.strokeStyle = '#cfcabd';
  ctx.lineWidth = 4;
  ctx.stroke();
  ctx.fillStyle = (fourColor ? SUIT_COLORS.four : SUIT_COLORS.two)[card.suit];
  const rank = card.rank === 10 ? '10' : rankChar(card.rank);
  const sym = SUIT_SYMBOLS[card.suit];
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  const corner = () => {
    ctx.font = `900 ${rank === '10' ? 74 : 86}px ${FONT}`;
    ctx.fillText(rank, 50, 58);
    ctx.font = `72px serif`;
    ctx.fillText(sym, 50, 132);
  };
  corner();
  ctx.save();
  ctx.translate(256, H);
  ctx.rotate(Math.PI);
  corner();
  ctx.restore();
  if (card.rank >= 11 && card.rank <= 13) {
    // Face cards: big letter over the suit (no reliance on rare glyphs).
    ctx.globalAlpha = 0.16;
    ctx.font = `150px serif`;
    ctx.fillText(sym, 140, H / 2 + 20);
    ctx.globalAlpha = 1;
    ctx.font = `900 130px ${FONT}`;
    ctx.fillText(rank, 140, H / 2 + 6);
  } else {
    ctx.font = `${card.rank === 14 ? 190 : 160}px serif`;
    ctx.fillText(sym, 140, H / 2 + 12);
  }
  ctx.restore();
}

export function drawCardBack(ctx, item, x, y, w, h, t = 0) {
  const d = item.Data;
  ctx.save();
  ctx.translate(x, y);
  const s = w / 256;
  ctx.scale(s, s);
  const H = h / s;
  ctx.fillStyle = '#fbfaf6';
  rr(ctx, 0, 0, 256, H, 22);
  ctx.fill();
  const g = ctx.createLinearGradient(0, 0, 256, H);
  g.addColorStop(0, d.Color1);
  g.addColorStop(1, d.Color2);
  ctx.fillStyle = g;
  rr(ctx, 12, 12, 232, H - 24, 15);
  ctx.fill();
  ctx.save();
  rr(ctx, 12, 12, 232, H - 24, 15);
  ctx.clip();
  // diagonal stripes like the Roblox card backs
  ctx.strokeStyle = alpha('#ffffff', 0.1);
  ctx.lineWidth = 10;
  for (let i = -H; i < 256 + H; i += 26) {
    ctx.beginPath();
    ctx.moveTo(i, 0);
    ctx.lineTo(i + H, H);
    ctx.stroke();
  }
  // tiled pattern glyphs
  ctx.fillStyle = alpha(d.PatternColor.startsWith('#') ? d.PatternColor : '#ffffff', 0.28);
  ctx.font = `26px ${FONT}, serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  for (let yy = 34; yy < H; yy += 44)
    for (let xx = (yy / 44) % 2 ? 36 : 58; xx < 256; xx += 44) ctx.fillText(d.Pattern, xx, yy);
  if (d.Shimmer) {
    const p = ((t * 0.35) % 1.6) - 0.3;
    const sg = ctx.createLinearGradient(256 * p - 80, 0, 256 * p + 80, H);
    sg.addColorStop(0, 'rgba(255,255,255,0)');
    sg.addColorStop(0.5, 'rgba(255,255,255,0.35)');
    sg.addColorStop(1, 'rgba(255,255,255,0)');
    ctx.fillStyle = sg;
    ctx.fillRect(0, 0, 256, H);
  }
  ctx.restore();
  // centre medallion
  ctx.strokeStyle = d.Accent;
  ctx.lineWidth = 4;
  rr(ctx, 26, 26, 204, H - 52, 10);
  ctx.stroke();
  ctx.fillStyle = d.Color2;
  ctx.beginPath();
  ctx.arc(128, H / 2, 46, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();
  ctx.fillStyle = d.Accent;
  ctx.font = `56px ${FONT}, serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(d.Pattern, 128, H / 2 + 3);
  ctx.restore();
}

// ------------------------------------------------------------------ chips
export function drawChipTop(ctx, data, cx, cy, r) {
  ctx.save();
  ctx.fillStyle = data.Main;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = data.Stripe;
  for (let i = 0; i < 6; i++) {
    const a = (i / 6) * Math.PI * 2;
    ctx.beginPath();
    ctx.arc(cx, cy, r, a - 0.16, a + 0.16);
    ctx.arc(cx, cy, r * 0.72, a + 0.16, a - 0.16, true);
    ctx.closePath();
    ctx.fill();
  }
  ctx.fillStyle = data.Center;
  ctx.beginPath();
  ctx.arc(cx, cy, r * 0.56, 0, Math.PI * 2);
  ctx.fill();
  ctx.strokeStyle = data.Stripe;
  ctx.lineWidth = r * 0.06;
  ctx.setLineDash([r * 0.12, r * 0.1]);
  ctx.beginPath();
  ctx.arc(cx, cy, r * 0.46, 0, Math.PI * 2);
  ctx.stroke();
  ctx.restore();
}

/** A 2D side-on chip stack for menus. */
export function drawChipStack(ctx, data, cx, bottom, r, count) {
  const h = r * 0.22;
  for (let i = 0; i < count; i++) {
    const y = bottom - i * h;
    ctx.fillStyle = shade(data.Main, -0.25);
    ctx.beginPath();
    ctx.ellipse(cx, y, r, r * 0.38, 0, 0, Math.PI);
    ctx.lineTo(cx - r, y - h);
    ctx.ellipse(cx, y - h, r, r * 0.38, 0, Math.PI, 0, true);
    ctx.fill();
    ctx.fillStyle = data.Stripe;
    for (let k = -2; k <= 2; k++) ctx.fillRect(cx + k * r * 0.4 - r * 0.06, y - h + 2, r * 0.12, h - 2);
  }
  ctx.save();
  ctx.translate(cx, bottom - count * h);
  ctx.scale(1, 0.38);
  drawChipTop(ctx, data, 0, 0, r);
  ctx.restore();
}

// ------------------------------------------------------------------ frames, avatars, emblems
export function drawFrameRing(ctx, item, cx, cy, r, t = 0) {
  const d = item.Data;
  const thick = d.Thickness * (r / 40);
  ctx.save();
  const rot = d.Spin ? t * 1.6 : 0;
  if (d.Colors.length > 1) {
    const g = ctx.createConicGradient ? ctx.createConicGradient(rot, cx, cy) : null;
    if (g) {
      d.Colors.forEach((c, i) => g.addColorStop(i / d.Colors.length, c));
      g.addColorStop(1, d.Colors[0]);
      ctx.strokeStyle = g;
    } else ctx.strokeStyle = d.Colors[0];
  } else ctx.strokeStyle = d.Colors[0];
  ctx.lineWidth = thick;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.stroke();
  if (d.Crown) {
    ctx.fillStyle = d.Colors[0];
    ctx.font = `${r * 0.8}px serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('♛', cx, cy - r - r * 0.25);
  }
  ctx.restore();
}

export function drawAvatar(ctx, cx, cy, r, color, initial) {
  ctx.save();
  const g = ctx.createRadialGradient(cx - r * 0.3, cy - r * 0.3, r * 0.1, cx, cy, r);
  g.addColorStop(0, shade(color, 0.3));
  g.addColorStop(1, shade(color, -0.35));
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = '#ffffff';
  ctx.font = `900 ${r}px ${FONT}`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(initial, cx, cy + r * 0.06);
  ctx.restore();
}

/** Diamond rank emblem like the Roblox ranked art. */
export function drawEmblem(ctx, tier, cx, cy, size) {
  ctx.save();
  ctx.translate(cx, cy);
  ctx.rotate(Math.PI / 4);
  const s = size / Math.SQRT2;
  const g = ctx.createLinearGradient(-s / 2, -s / 2, s / 2, s / 2);
  g.addColorStop(0, tier.Color);
  g.addColorStop(1, tier.Color2);
  ctx.fillStyle = g;
  rr(ctx, -s / 2, -s / 2, s, s, s * 0.16);
  ctx.fill();
  ctx.strokeStyle = 'rgba(255,255,255,0.55)';
  ctx.lineWidth = size * 0.04;
  ctx.stroke();
  ctx.fillStyle = 'rgba(0,0,0,0.28)';
  rr(ctx, -s * 0.3, -s * 0.3, s * 0.6, s * 0.6, s * 0.1);
  ctx.fill();
  ctx.restore();
  ctx.fillStyle = '#ffffff';
  ctx.font = `${size * 0.32}px ${FONT}, serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(tier.Icon, cx, cy + size * 0.02);
}

/** Big gold outlined title text (the ACES HIGH logo style). */
export function goldText(ctx, text, x, y, size, { align = 'left', colors = ['#fff3b0', '#ffc93c', '#c27a10'], outline = '#3a2205' } = {}) {
  ctx.save();
  ctx.font = `900 ${size}px ${FONT}`;
  ctx.textAlign = align;
  ctx.textBaseline = 'alphabetic';
  ctx.lineJoin = 'round';
  ctx.lineWidth = size * 0.14;
  ctx.strokeStyle = outline;
  ctx.strokeText(text, x, y);
  ctx.fillStyle = vgrad(ctx, y - size * 0.8, y, colors);
  ctx.fillText(text, x, y);
  ctx.restore();
}

/** Sunburst rays (the Roblox thumbnails' background). */
export function rays(ctx, cx, cy, r, count, color, rot = 0) {
  ctx.save();
  ctx.fillStyle = color;
  for (let i = 0; i < count; i++) {
    const a = rot + (i / count) * Math.PI * 2;
    ctx.beginPath();
    ctx.moveTo(cx, cy);
    ctx.arc(cx, cy, r, a, a + Math.PI / count);
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}
