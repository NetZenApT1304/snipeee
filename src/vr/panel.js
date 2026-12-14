// A flat UI surface drawn with Canvas 2D and shown as a textured plane in 3D.
// Immediate mode: each redraw calls draw(panel), which paints and registers
// hit regions (buttons, sliders). Pointer input arrives as UV coordinates from a
// raycast (mouse on desktop, controller laser in VR).

import * as THREE from 'three';
import { rr, C, FONT, shade } from '../ui/art.js';

export class Panel {
  constructor({ width, height, ppm = 1000, draw, background = true, animated = false }) {
    this.width = width;
    this.height = height;
    this.canvas = document.createElement('canvas');
    this.canvas.width = Math.round(width * ppm);
    this.canvas.height = Math.round(height * ppm);
    this.ctx = this.canvas.getContext('2d');
    this.texture = new THREE.CanvasTexture(this.canvas);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.texture.anisotropy = 8;
    this.texture.generateMipmaps = true;
    this.texture.minFilter = THREE.LinearMipmapLinearFilter;
    this.mesh = new THREE.Mesh(new THREE.PlaneGeometry(width, height), new THREE.MeshBasicMaterial({ map: this.texture, transparent: true, depthWrite: false }));
    this.mesh.renderOrder = 10;
    this.mesh.userData.panel = this;
    this.drawFn = draw;
    this.background = background;
    this.animated = animated; // redraw every few frames (timers, spinning frames)
    this.regions = [];
    this.hoverId = null;
    this.drag = null;
    this.dirty = true;
    this.time = 0;
    this.lastAnim = 0;
  }

  get W() {
    return this.canvas.width;
  }
  get H() {
    return this.canvas.height;
  }

  invalidate() {
    this.dirty = true;
  }

  update(time) {
    this.time = time;
    if (this.animated && time - this.lastAnim > 1 / 15) {
      this.lastAnim = time;
      this.dirty = true;
    }
    if (!this.dirty || !this.mesh.visible) return;
    this.dirty = false;
    this.regions = [];
    const { ctx } = this;
    ctx.clearRect(0, 0, this.W, this.H);
    if (this.background) {
      ctx.fillStyle = 'rgba(16, 19, 32, 0.94)';
      rr(ctx, 3, 3, this.W - 6, this.H - 6, 26);
      ctx.fill();
      ctx.strokeStyle = C.Stroke;
      ctx.lineWidth = 4;
      ctx.stroke();
    }
    this.drawFn(this);
    this.texture.needsUpdate = true;
  }

  // ---- drawing helpers -----------------------------------------------------------
  font(size, weight = 700) {
    return `${weight} ${size}px ${FONT}`;
  }

  text(str, x, y, { size = 28, color = C.Text, align = 'left', weight = 700, baseline = 'middle', maxWidth } = {}) {
    const { ctx } = this;
    ctx.font = this.font(size, weight);
    ctx.fillStyle = color;
    ctx.textAlign = align;
    ctx.textBaseline = baseline;
    ctx.fillText(String(str), x, y, maxWidth);
  }

  measure(str, size, weight = 700) {
    this.ctx.font = this.font(size, weight);
    return this.ctx.measureText(String(str)).width;
  }

  rect(x, y, w, h, fill, r = 14, stroke = null, lw = 3) {
    const { ctx } = this;
    rr(ctx, x, y, w, h, r);
    if (fill) {
      ctx.fillStyle = fill;
      ctx.fill();
    }
    if (stroke) {
      ctx.strokeStyle = stroke;
      ctx.lineWidth = lw;
      ctx.stroke();
    }
  }

  pill(str, x, y, { size = 20, color = C.Text, bg = C.Panel3, align = 'left', padX = 14, h = size * 1.7 } = {}) {
    const w = this.measure(str, size, 800) + padX * 2;
    const left = align === 'center' ? x - w / 2 : align === 'right' ? x - w : x;
    this.rect(left, y - h / 2, w, h, bg, h / 2);
    this.text(str, left + w / 2, y + 1, { size, color, align: 'center', weight: 800 });
    return w;
  }

  bar(x, y, w, h, t, color, bg = 'rgba(0,0,0,0.4)') {
    this.rect(x, y, w, h, bg, h / 2);
    if (t > 0) this.rect(x, y, Math.max(h, w * Math.min(1, t)), h, color, h / 2);
  }

  /** Register a clickable region without drawing. */
  hit(id, x, y, w, h, onClick, enabled = true) {
    this.regions.push({ id, x, y, w, h, enabled, onClick });
    return enabled && this.hoverId === id;
  }

  button(id, x, y, w, h, label, { enabled = true, color = C.Panel3, size = 26, onClick, sublabel, textColor, radius = 14, selected = false, icon } = {}) {
    const hovered = this.hit(id, x, y, w, h, onClick, enabled);
    const base = enabled ? color : '#1a1f30';
    const { ctx } = this;
    rr(ctx, x, y, w, h, radius);
    const g = ctx.createLinearGradient(0, y, 0, y + h);
    g.addColorStop(0, enabled ? shade(base, hovered ? 0.22 : 0.08) : base);
    g.addColorStop(1, enabled ? shade(base, hovered ? 0 : -0.12) : base);
    ctx.fillStyle = g;
    ctx.fill();
    if (selected || hovered) {
      ctx.strokeStyle = selected ? C.Gold : 'rgba(255,255,255,0.7)';
      ctx.lineWidth = 4;
      ctx.stroke();
    }
    const tc = textColor ?? (enabled ? C.Text : '#4f5770');
    const lbl = icon ? `${icon}  ${label}` : label;
    if (sublabel) {
      this.text(lbl, x + w / 2, y + h * 0.4, { size, color: tc, align: 'center', weight: 900, maxWidth: w - 16 });
      this.text(sublabel, x + w / 2, y + h * 0.74, { size: size * 0.62, color: enabled ? 'rgba(255,255,255,0.85)' : tc, align: 'center', weight: 700, maxWidth: w - 16 });
    } else this.text(lbl, x + w / 2, y + h / 2 + 1, { size, color: tc, align: 'center', weight: 900, maxWidth: w - 16 });
    return hovered;
  }

  /** Horizontal slider; onChange receives 0..1. Drag with mouse or a held VR trigger. */
  slider(id, x, y, w, h, value, onChange, { color = C.Gold, enabled = true } = {}) {
    this.regions.push({ id, x: x - h, y: y - h, w: w + h * 2, h: h * 3, enabled, slider: { x, w, onChange } });
    const t = Math.min(1, Math.max(0, value));
    this.rect(x, y, w, h, 'rgba(0,0,0,0.45)', h / 2);
    this.rect(x, y, Math.max(h, w * t), h, enabled ? color : '#3a4058', h / 2);
    const kx = x + w * t;
    const { ctx } = this;
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.arc(kx, y + h / 2, h * 1.15, 0, Math.PI * 2);
    ctx.fill();
    if (this.hoverId === id || this.drag?.id === id) {
      ctx.strokeStyle = color;
      ctx.lineWidth = 5;
      ctx.stroke();
    }
  }

  // ---- pointer -------------------------------------------------------------------
  toPx(uv) {
    return { px: uv.x * this.W, py: (1 - uv.y) * this.H };
  }

  hitTest(uv) {
    const { px, py } = this.toPx(uv);
    for (let i = this.regions.length - 1; i >= 0; i--) {
      const b = this.regions[i];
      if (b.enabled && px >= b.x && px <= b.x + b.w && py >= b.y && py <= b.y + b.h) return b;
    }
    return null;
  }

  setHover(id) {
    if (id !== this.hoverId) {
      this.hoverId = id;
      this.invalidate();
    }
  }

  /** Pointer pressed. Returns true if it landed on something interactive. */
  pointerDown(uv) {
    const b = this.hitTest(uv);
    if (!b) return false;
    if (b.slider) {
      this.drag = { id: b.id, ...b.slider };
      this.pointerMove(uv);
      return true;
    }
    if (b.onClick) {
      b.onClick();
      this.invalidate();
    }
    return true;
  }

  pointerMove(uv) {
    if (!this.drag) return;
    const { px } = this.toPx(uv);
    this.drag.onChange(Math.min(1, Math.max(0, (px - this.drag.x) / this.drag.w)));
    this.invalidate();
  }

  pointerUp() {
    if (this.drag) {
      this.drag = null;
      this.invalidate();
    }
  }
}
