// A flat UI panel drawn with Canvas 2D and shown as a textured plane in 3D.
// Immediate-mode: each redraw calls draw(), which registers buttons by rect.
// Pointer hits come in as UV coordinates from a raycast (mouse or VR controller).

import * as THREE from 'three';
import { roundRect } from './textures.js';

export const THEME = {
  bg: 'rgba(12, 16, 28, 0.92)',
  border: 'rgba(255, 215, 120, 0.55)',
  text: '#f3efe3',
  dim: '#9aa3b5',
  gold: '#ffd36b',
  green: '#3fbf6a',
  red: '#d9434f',
  blue: '#3f7fe0',
  button: '#2a3550',
  buttonHover: '#3b4b72',
  disabled: '#1b2133',
};

export class Panel {
  constructor({ width, height, ppm = 1000, draw }) {
    this.width = width;
    this.height = height;
    this.canvas = document.createElement('canvas');
    this.canvas.width = Math.round(width * ppm);
    this.canvas.height = Math.round(height * ppm);
    this.ctx = this.canvas.getContext('2d');
    this.texture = new THREE.CanvasTexture(this.canvas);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.texture.anisotropy = 8;
    this.mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(width, height),
      new THREE.MeshBasicMaterial({ map: this.texture, transparent: true, depthWrite: false }),
    );
    this.mesh.renderOrder = 10;
    this.mesh.userData.panel = this;
    this.drawFn = draw;
    this.buttons = [];
    this.hoverId = null;
    this.dirty = true;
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

  /** Redraw if something changed. Call once per frame. */
  update() {
    if (!this.dirty || !this.mesh.visible) return;
    this.dirty = false;
    this.buttons = [];
    const { ctx } = this;
    ctx.clearRect(0, 0, this.W, this.H);
    ctx.fillStyle = THEME.bg;
    roundRect(ctx, 3, 3, this.W - 6, this.H - 6, 28);
    ctx.fill();
    ctx.strokeStyle = THEME.border;
    ctx.lineWidth = 4;
    ctx.stroke();
    this.drawFn(this);
    this.texture.needsUpdate = true;
  }

  // ---- Drawing helpers -----------------------------------------------------
  text(str, x, y, { size = 32, color = THEME.text, align = 'left', bold = false, baseline = 'middle', maxWidth } = {}) {
    const { ctx } = this;
    ctx.font = `${bold ? 'bold ' : ''}${size}px system-ui, -apple-system, Segoe UI, sans-serif`;
    ctx.fillStyle = color;
    ctx.textAlign = align;
    ctx.textBaseline = baseline;
    ctx.fillText(str, x, y, maxWidth);
  }

  rect(x, y, w, h, color, r = 14) {
    this.ctx.fillStyle = color;
    roundRect(this.ctx, x, y, w, h, r);
    this.ctx.fill();
  }

  button(id, x, y, w, h, label, { enabled = true, color = THEME.button, size = 30, onClick, sublabel } = {}) {
    const hovered = enabled && this.hoverId === id;
    let fill = enabled ? color : THEME.disabled;
    this.rect(x, y, w, h, fill, 16);
    if (hovered) {
      this.ctx.strokeStyle = THEME.gold;
      this.ctx.lineWidth = 5;
      roundRect(this.ctx, x, y, w, h, 16);
      this.ctx.stroke();
      this.ctx.fillStyle = 'rgba(255,255,255,0.12)';
      this.ctx.fill();
    }
    const tc = enabled ? THEME.text : '#555d70';
    if (sublabel) {
      this.text(label, x + w / 2, y + h * 0.38, { size, color: tc, align: 'center', bold: true, maxWidth: w - 12 });
      this.text(sublabel, x + w / 2, y + h * 0.74, { size: size * 0.7, color: enabled ? THEME.gold : tc, align: 'center', maxWidth: w - 12 });
    } else {
      this.text(label, x + w / 2, y + h / 2, { size, color: tc, align: 'center', bold: true, maxWidth: w - 12 });
    }
    this.buttons.push({ id, x, y, w, h, enabled, onClick });
  }

  // ---- Pointer handling ----------------------------------------------------
  hitTest(uv) {
    const px = uv.x * this.W;
    const py = (1 - uv.y) * this.H;
    return this.buttons.find((b) => b.enabled && px >= b.x && px <= b.x + b.w && py >= b.y && py <= b.y + b.h) || null;
  }

  setHover(id) {
    if (id !== this.hoverId) {
      this.hoverId = id;
      this.invalidate();
    }
  }

  click(uv) {
    const b = this.hitTest(uv);
    if (b?.onClick) {
      b.onClick();
      this.invalidate();
      return true;
    }
    return false;
  }
}
