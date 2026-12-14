// Canvas-generated textures for the 3D table (cards, backs, chips, felt, labels).

import * as THREE from 'three';
import { rankChar } from '../poker/cards.js';
import { drawCardFace, drawCardBack, drawChipTop, shade, rr, FONT } from '../ui/art.js';

const CARD_W = 256;
const CARD_H = 358;
const faceCache = new Map();
const backCache = new Map();
const chipCache = new Map();
const glyphCache = new Map();

export function makeTexture(canvas) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  return tex;
}

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return c;
}

export function cardFaceTexture(card, fourColor = false) {
  const key = rankChar(card.rank) + card.suit + (fourColor ? '4' : '2');
  if (!faceCache.has(key)) {
    const c = canvas(CARD_W, CARD_H);
    drawCardFace(c.getContext('2d'), card, 0, 0, CARD_W, CARD_H, fourColor);
    faceCache.set(key, makeTexture(c));
  }
  return faceCache.get(key);
}

export function cardBackTexture(item) {
  if (!backCache.has(item.Id)) {
    const c = canvas(CARD_W, CARD_H);
    drawCardBack(c.getContext('2d'), item, 0, 0, CARD_W, CARD_H, 0.6);
    backCache.set(item.Id, makeTexture(c));
  }
  return backCache.get(item.Id);
}

// Five denominations per chip set: same design, shaded per value.
export const DENOMS = [
  { value: 10000, tint: -0.45 },
  { value: 1000, tint: -0.25 },
  { value: 100, tint: 0 },
  { value: 25, tint: 0.2 },
  { value: 5, tint: 0.4 },
  { value: 1, tint: 0.6 },
];

/** Materials [side, top, bottom] for a chip set + denomination. */
export function chipMaterials(item, denomIndex) {
  const key = `${item.Id}:${denomIndex}`;
  if (chipCache.has(key)) return chipCache.get(key);
  const d = item.Data;
  const tint = DENOMS[denomIndex].tint;
  const main = shade(d.Main, tint);
  const data = { ...d, Main: toHex(main) };
  const side = canvas(128, 16);
  let ctx = side.getContext('2d');
  ctx.fillStyle = main;
  ctx.fillRect(0, 0, 128, 16);
  ctx.fillStyle = d.Stripe;
  for (let i = 0; i < 6; i++) ctx.fillRect(i * 21.3 + 4, 0, 8, 16);
  const top = canvas(96, 96);
  ctx = top.getContext('2d');
  ctx.fillStyle = main;
  ctx.fillRect(0, 0, 96, 96);
  drawChipTop(ctx, data, 48, 48, 47);
  const emissive = d.Glow ? new THREE.Color(d.Stripe).multiplyScalar(0.35) : new THREE.Color(0);
  const sideMat = new THREE.MeshStandardMaterial({ map: makeTexture(side), roughness: 0.45, emissive });
  const topMat = new THREE.MeshStandardMaterial({ map: makeTexture(top), roughness: 0.45, emissive });
  const mats = [sideMat, topMat, topMat];
  chipCache.set(key, mats);
  return mats;
}

function toHex(rgb) {
  const m = rgb.match(/\d+/g).map(Number);
  return '#' + m.map((v) => v.toString(16).padStart(2, '0')).join('');
}

/** Felt top texture: radial gradient, betting line, logo. */
export function drawFelt(ctx, S, item) {
  const d = item.Data;
  const g = ctx.createRadialGradient(S / 2, S / 2, 30, S / 2, S / 2, S / 2);
  g.addColorStop(0, d.Color1);
  g.addColorStop(1, d.Color2);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, S, S);
  ctx.strokeStyle = d.Glow ?? 'rgba(255, 230, 160, 0.35)';
  ctx.globalAlpha = d.Glow ? 0.7 : 1;
  ctx.lineWidth = 5;
  ctx.beginPath();
  ctx.arc(S / 2, S / 2, S * 0.36, 0, Math.PI * 2);
  ctx.stroke();
  ctx.globalAlpha = 1;
  ctx.save();
  ctx.translate(S / 2, S / 2);
  ctx.rotate(-Math.PI / 2);
  ctx.fillStyle = 'rgba(255, 235, 170, 0.2)';
  ctx.font = `900 54px ${FONT}`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('ACES HIGH', 0, -S * 0.27);
  ctx.font = `800 22px ${FONT}`;
  ctx.fillText('♠  POKER CLUB  ♥', 0, -S * 0.225);
  ctx.restore();
}

/** Cached texture of a single glyph (win-effect particles). */
export function glyphTexture(symbol, color) {
  const key = symbol + color;
  if (!glyphCache.has(key)) {
    const c = canvas(96, 96);
    const ctx = c.getContext('2d');
    ctx.fillStyle = color;
    ctx.font = `72px ${FONT}, serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.shadowColor = color;
    ctx.shadowBlur = 10;
    ctx.fillText(symbol, 48, 52);
    glyphCache.set(key, makeTexture(c));
  }
  return glyphCache.get(key);
}

/** A sprite with a redrawable canvas (nameplates, banners, bubbles). */
export class CanvasSprite extends THREE.Sprite {
  constructor({ width, height, px = 512 }) {
    const c = canvas(px, Math.round((px * height) / width));
    const tex = makeTexture(c);
    super(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false }));
    this.canvas = c;
    this.ctx = c.getContext('2d');
    this.texture = tex;
    this.scale.set(width, height, 1);
    this.renderOrder = 5;
    this.key = null;
  }

  /** Redraw via fn(ctx, w, h) when key changes. */
  paint(key, fn) {
    if (key === this.key) return;
    this.key = key;
    this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    fn(this.ctx, this.canvas.width, this.canvas.height);
    this.texture.needsUpdate = true;
  }
}

export { rr };
