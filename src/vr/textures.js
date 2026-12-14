import * as THREE from 'three';
import { rankChar, SUIT_SYMBOLS } from '../poker/cards.js';

const CARD_W = 256;
const CARD_H = 358;
const faceCache = new Map();
const backCache = new Map();

function roundRect(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

function makeTexture(canvas) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  return tex;
}

export function cardFaceTexture(card) {
  const key = rankChar(card.rank) + card.suit;
  if (faceCache.has(key)) return faceCache.get(key);
  const c = document.createElement('canvas');
  c.width = CARD_W;
  c.height = CARD_H;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#fbfaf5';
  roundRect(ctx, 0, 0, CARD_W, CARD_H, 22);
  ctx.fill();
  ctx.strokeStyle = '#c9c5b8';
  ctx.lineWidth = 4;
  ctx.stroke();

  const red = card.suit === 'h' || card.suit === 'd';
  ctx.fillStyle = red ? '#c8102e' : '#141414';
  const rank = card.rank === 10 ? '10' : rankChar(card.rank);
  const sym = SUIT_SYMBOLS[card.suit];
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';

  // Large corner indices so cards are readable in VR at arm's length.
  ctx.font = 'bold 84px Georgia, serif';
  ctx.fillText(rank, 52, 58);
  ctx.font = '70px serif';
  ctx.fillText(sym, 52, 132);

  ctx.save();
  ctx.translate(CARD_W, CARD_H);
  ctx.rotate(Math.PI);
  ctx.font = 'bold 84px Georgia, serif';
  ctx.fillText(rank, 52, 58);
  ctx.font = '70px serif';
  ctx.fillText(sym, 52, 132);
  ctx.restore();

  ctx.font = '170px serif';
  ctx.fillText(sym, CARD_W / 2 + 22, CARD_H / 2 + 10);

  const tex = makeTexture(c);
  faceCache.set(key, tex);
  return tex;
}

export function cardBackTexture(item) {
  if (backCache.has(item.id)) return backCache.get(item.id);
  const c = document.createElement('canvas');
  c.width = CARD_W;
  c.height = CARD_H;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#fbfaf5';
  roundRect(ctx, 0, 0, CARD_W, CARD_H, 22);
  ctx.fill();
  ctx.fillStyle = item.color;
  roundRect(ctx, 14, 14, CARD_W - 28, CARD_H - 28, 14);
  ctx.fill();
  ctx.save();
  roundRect(ctx, 14, 14, CARD_W - 28, CARD_H - 28, 14);
  ctx.clip();
  ctx.strokeStyle = item.accent;
  ctx.globalAlpha = 0.55;
  ctx.lineWidth = 3;
  if (item.id === 'back-neon') {
    for (let x = 14; x < CARD_W; x += 24) {
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, CARD_H);
      ctx.stroke();
    }
    for (let y = 14; y < CARD_H; y += 24) {
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(CARD_W, y);
      ctx.stroke();
    }
  } else {
    for (let i = -CARD_H; i < CARD_W + CARD_H; i += 22) {
      ctx.beginPath();
      ctx.moveTo(i, 0);
      ctx.lineTo(i + CARD_H, CARD_H);
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(i, CARD_H);
      ctx.lineTo(i + CARD_H, 0);
      ctx.stroke();
    }
  }
  ctx.restore();
  ctx.globalAlpha = 1;
  ctx.fillStyle = item.accent;
  ctx.font = 'bold 64px Georgia, serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('♠', CARD_W / 2, CARD_H / 2);
  const tex = makeTexture(c);
  backCache.set(item.id, tex);
  return tex;
}

export const CHIP_DENOMS = [
  { value: 5000, color: '#e2701d' },
  { value: 1000, color: '#e8c21c' },
  { value: 500, color: '#7b3fb5' },
  { value: 100, color: '#1b1b1b' },
  { value: 25, color: '#1f8a3e' },
  { value: 5, color: '#c4202c' },
  { value: 1, color: '#e9e9e9' },
];

export function chipMaterials(color) {
  // Side: colored band with white "edge spots"; top: colored face with a ring.
  const side = document.createElement('canvas');
  side.width = 128;
  side.height = 16;
  let ctx = side.getContext('2d');
  ctx.fillStyle = color;
  ctx.fillRect(0, 0, 128, 16);
  ctx.fillStyle = '#ffffff';
  for (let i = 0; i < 6; i++) ctx.fillRect(i * 21.3 + 4, 0, 8, 16);

  const top = document.createElement('canvas');
  top.width = top.height = 64;
  ctx = top.getContext('2d');
  ctx.fillStyle = color;
  ctx.fillRect(0, 0, 64, 64);
  ctx.strokeStyle = '#ffffff';
  ctx.lineWidth = 5;
  ctx.setLineDash([7, 6]);
  ctx.beginPath();
  ctx.arc(32, 32, 27, 0, Math.PI * 2);
  ctx.stroke();
  ctx.setLineDash([]);
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.arc(32, 32, 16, 0, Math.PI * 2);
  ctx.stroke();

  const sideMat = new THREE.MeshStandardMaterial({ map: makeTexture(side), roughness: 0.5 });
  const topMat = new THREE.MeshStandardMaterial({ map: makeTexture(top), roughness: 0.5 });
  return [sideMat, topMat, topMat];
}

/** A sprite whose text can be redrawn. */
export class LabelSprite extends THREE.Sprite {
  constructor({ width = 0.42, height = 0.15, px = 512 } = {}) {
    const canvas = document.createElement('canvas');
    canvas.width = px;
    canvas.height = Math.round((px * height) / width);
    const tex = makeTexture(canvas);
    super(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false }));
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.texture = tex;
    this.scale.set(width, height, 1);
    this.key = null;
  }

  /** lines: [{ text, color, size, bold }]; style: { bg, border } */
  draw(lines, style = {}) {
    const key = JSON.stringify([lines, style]);
    if (key === this.key) return;
    this.key = key;
    const { ctx, canvas } = this;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    if (style.bg) {
      ctx.fillStyle = style.bg;
      roundRect(ctx, 4, 4, canvas.width - 8, canvas.height - 8, 26);
      ctx.fill();
      if (style.border) {
        ctx.strokeStyle = style.border;
        ctx.lineWidth = 6;
        ctx.stroke();
      }
    }
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const totalH = lines.reduce((s, l) => s + (l.size ?? 40) * 1.2, 0);
    let y = (canvas.height - totalH) / 2;
    for (const l of lines) {
      const size = l.size ?? 40;
      ctx.font = `${l.bold ? 'bold ' : ''}${size}px system-ui, sans-serif`;
      ctx.fillStyle = l.color ?? '#ffffff';
      y += size * 0.6;
      ctx.fillText(l.text, canvas.width / 2, y);
      y += size * 0.6;
    }
    this.texture.needsUpdate = true;
  }
}

export { roundRect };
