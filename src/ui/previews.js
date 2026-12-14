// Item previews for the shop, profile loadout and rank rewards (Previews.lua).

import { drawCardBack, drawChipTop, drawFrameRing, drawAvatar, rr, shade, FONT } from './art.js';

export function drawPreview(ctx, item, x, y, w, h, t = 0, big = false) {
  const cx = x + w / 2;
  const cy = y + h / 2;
  const d = item.Data;
  ctx.save();
  switch (item.Category) {
    case 'CardBack': {
      const ch = Math.min(h * 0.78, w * 0.62);
      const cw = ch * 0.715;
      for (const [dx, rot] of [[-cw * 0.28, -0.16], [cw * 0.28, 0.1]]) {
        ctx.save();
        ctx.translate(cx + dx, cy + 4);
        ctx.rotate(rot);
        ctx.shadowColor = 'rgba(0,0,0,0.45)';
        ctx.shadowBlur = 14;
        drawCardBack(ctx, item, -cw / 2, -ch / 2, cw, ch, t);
        ctx.restore();
      }
      break;
    }
    case 'Felt': {
      const rx = w * 0.44;
      const ry = Math.min(h * 0.36, rx * 0.55);
      ctx.fillStyle = d.Rail;
      ctx.beginPath();
      ctx.ellipse(cx, cy, rx, ry, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = d.RailAccent;
      ctx.lineWidth = Math.max(2, rx * 0.025);
      ctx.stroke();
      const g = ctx.createRadialGradient(cx, cy, 4, cx, cy, rx * 0.9);
      g.addColorStop(0, d.Color1);
      g.addColorStop(1, d.Color2);
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.ellipse(cx, cy, rx * 0.86, ry * 0.8, 0, 0, Math.PI * 2);
      ctx.fill();
      if (d.Glow) {
        ctx.shadowColor = d.Glow;
        ctx.shadowBlur = 18 + Math.sin(t * 3) * 6;
        ctx.strokeStyle = d.Glow;
        ctx.lineWidth = 2;
        ctx.stroke();
      }
      ctx.strokeStyle = 'rgba(255,255,255,0.18)';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(cx, cy, rx * 0.6, ry * 0.52, 0, 0, Math.PI * 2);
      ctx.stroke();
      break;
    }
    case 'ChipSet': {
      const r = Math.min(w, h) * 0.17;
      const stacks = [[-r * 1.25, 6], [r * 1.25, 4], [0, 9]];
      for (const [dx, n] of stacks) {
        const base = cy + h * 0.28;
        const hh = r * 0.2;
        for (let i = 0; i < n; i++) {
          const yy = base - i * hh;
          ctx.fillStyle = i % 2 ? d.Main : shade(d.Main, -0.18);
          ctx.beginPath();
          ctx.ellipse(cx + dx, yy, r, r * 0.38, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.fillStyle = d.Stripe;
          for (const k of [-0.7, 0, 0.7]) ctx.fillRect(cx + dx + k * r - 3, yy - 2, 6, 4);
        }
        ctx.save();
        ctx.translate(cx + dx, base - n * hh);
        ctx.scale(1, 0.38);
        if (d.Glow) {
          ctx.shadowColor = d.Stripe;
          ctx.shadowBlur = 16;
        }
        drawChipTop(ctx, d, 0, 0, r);
        ctx.restore();
      }
      break;
    }
    case 'Frame': {
      const r = Math.min(w, h) * 0.3;
      drawAvatar(ctx, cx, cy + (d.Crown ? r * 0.15 : 0), r * 0.88, '#488eff', 'A');
      drawFrameRing(ctx, item, cx, cy + (d.Crown ? r * 0.15 : 0), r, t);
      break;
    }
    case 'Title': {
      const size = Math.min(w * 0.13, h * 0.2);
      ctx.font = `900 ${size}px ${FONT}`;
      const tw = ctx.measureText(d.Text).width;
      const pw = Math.min(w * 0.94, tw + size * 1.2);
      rr(ctx, cx - pw / 2, cy - size * 0.9, pw, size * 1.8, size * 0.9);
      ctx.fillStyle = 'rgba(0,0,0,0.45)';
      ctx.fill();
      const g = ctx.createLinearGradient(cx - tw / 2, 0, cx + tw / 2, 0);
      g.addColorStop(0, d.Color1);
      g.addColorStop(1, d.Color2);
      ctx.fillStyle = g;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(d.Text, cx, cy + 2, pw - size * 0.6);
      break;
    }
    case 'Emote': {
      const s = Math.min(w, h) * 0.36;
      const bob = Math.sin(t * 3) * s * 0.04;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.font = `${s}px serif`;
      ctx.fillText(d.Icon, cx, cy - s * 0.25 + bob);
      if (big || h > 120) {
        const fs = s * 0.3;
        ctx.font = `800 ${fs}px ${FONT}`;
        const tw = ctx.measureText(d.Text).width + fs * 1.4;
        rr(ctx, cx - tw / 2, cy + s * 0.42, tw, fs * 1.8, fs * 0.9);
        ctx.fillStyle = '#ffffff';
        ctx.fill();
        ctx.fillStyle = '#141830';
        ctx.fillText(d.Text, cx, cy + s * 0.42 + fs * 0.95);
      }
      break;
    }
    case 'WinEffect': {
      const n = big ? d.Count : Math.min(d.Count, 16);
      const spread = Math.min(w, h) * 0.45;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      for (let i = 0; i < n; i++) {
        const seed = Math.sin(i * 91.7) * 43758.5;
        const fr = seed - Math.floor(seed);
        let px;
        let py;
        if (d.Rain) {
          px = x + w * ((i * 0.618) % 1);
          py = y + ((fr * h + t * h * 0.35 * (0.6 + fr)) % h);
        } else {
          const a = (i / n) * Math.PI * 2 + t * 0.4;
          const rr_ = spread * (0.35 + 0.65 * ((fr + t * 0.25) % 1));
          px = cx + Math.cos(a) * rr_;
          py = cy + Math.sin(a) * rr_ * 0.8;
        }
        ctx.fillStyle = d.Colors[i % d.Colors.length];
        ctx.font = `${Math.min(w, h) * (0.08 + fr * 0.06)}px ${FONT}, serif`;
        ctx.fillText(d.Symbols[i % d.Symbols.length], px, py);
      }
      ctx.font = `900 ${Math.min(w, h) * 0.16}px ${FONT}`;
      ctx.fillStyle = '#ffca4a';
      ctx.fillText('WIN', cx, cy);
      break;
    }
  }
  ctx.restore();
}
