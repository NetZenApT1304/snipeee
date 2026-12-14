// The in-world menu: one 1600x900 canvas (the Roblox UI's design size) on a
// 1.6 m x 0.9 m panel. Top bar, Home, Casual, Competitive, Shop, Profile,
// Rankings, plus Daily / Settings / Results / Confirm modals and toasts.

import { Panel } from '../vr/panel.js';
import { C, rr, shade, alpha, goldText, rays, drawCardFace, drawEmblem, drawAvatar, drawFrameRing } from './art.js';
import { drawPreview } from './previews.js';
import { Config, getStake, xpForLevel } from '../shared/config.js';
import { CATEGORIES, BY_CATEGORY, RARITIES, getItem, ITEM_LIST } from '../shared/catalog.js';
import { getRank, ratingDelta, TIERS } from '../shared/ranks.js';
import { getLeaderboard } from '../shared/leaderboard.js';
import { commas, short, time, ordinal } from '../shared/format.js';

const W = 1600;
const H = 900;
const TOP = 84;
const CHIP = Config.CurrencyIcon;

export function createMenu(app) {
  const panel = new Panel({ width: 1.6, height: 0.9, ppm: 1000, background: false, draw: (p) => drawMenu(p, app) });
  panel.onWheel = (dir) => {
    if (app.screen === 'leaderboard') app.lbPage = Math.max(0, Math.min(3, (app.lbPage ?? 0) + dir));
    else if (app.screen === 'shop') app.shop.page = Math.max(0, app.shop.page + dir);
    panel.invalidate();
  };
  return panel;
}

// ============================================================================ frame
function drawMenu(p, app) {
  const { ctx } = p;
  const t = p.time;
  // Background: deep navy with slow gold rays, like the Roblox art.
  ctx.fillStyle = 'rgba(0,0,0,0)';
  rr(ctx, 0, 0, W, H, 30);
  ctx.save();
  ctx.clip();
  const bg = ctx.createRadialGradient(W * 0.6, H * 0.35, 60, W * 0.5, H * 0.5, W * 0.75);
  bg.addColorStop(0, '#2a2660');
  bg.addColorStop(0.55, '#141632');
  bg.addColorStop(1, '#0a0c18');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, W, H);
  rays(ctx, W * 0.62, H * 0.32, W, 28, 'rgba(255, 214, 120, 0.035)', t * 0.02);
  ctx.restore();
  ctx.strokeStyle = alpha(C.Gold, 0.35);
  ctx.lineWidth = 4;
  rr(ctx, 2, 2, W - 4, H - 4, 30);
  ctx.stroke();

  p.animated = false;
  const screens = { home: drawHome, casual: drawCasual, competitive: drawCompetitive, shop: drawShop, profile: drawProfile, leaderboard: drawLeaderboard };
  (screens[app.screen] ?? drawHome)(p, app);
  drawTopBar(p, app);
  if (app.modal) drawModal(p, app);
  drawToasts(p, app, TOP + 14);
}

function drawTopBar(p, app) {
  const prof = app.profile;
  const d = prof.data;
  p.rect(0, 0, W, TOP, 'rgba(8,10,20,0.72)', 0);
  p.ctx.fillStyle = alpha(C.Gold, 0.25);
  p.ctx.fillRect(0, TOP - 2, W, 2);
  if (app.screen !== 'home') {
    p.button('back', 22, 16, 150, 52, '◀  HOME', { size: 22, color: C.Panel3, onClick: () => app.go('home') });
    const titles = { casual: 'CASUAL', competitive: 'COMPETITIVE', shop: 'SHOP', profile: 'PROFILE', leaderboard: 'RANKINGS' };
    goldText(p.ctx, titles[app.screen] ?? '', 196, 60, 38);
  } else {
    goldText(p.ctx, 'ACES HIGH', 28, 58, 36);
    p.text('POKER CLUB', 268, 44, { size: 18, color: C.TextDim, weight: 800 });
  }
  // Level + XP
  const lx = 760;
  p.ctx.fillStyle = C.Blue;
  p.ctx.beginPath();
  p.ctx.arc(lx + 24, 42, 24, 0, Math.PI * 2);
  p.ctx.fill();
  p.text(d.Level, lx + 24, 43, { size: 22, align: 'center', weight: 900 });
  p.text(`LEVEL ${d.Level}`, lx + 58, 30, { size: 16, color: C.TextDim, weight: 800 });
  p.bar(lx + 58, 46, 170, 12, d.XP / xpForLevel(d.Level), C.Blue);
  p.text(`${commas(d.XP)} / ${commas(xpForLevel(d.Level))} XP`, lx + 58, 70, { size: 13, color: C.TextMuted });
  // Rank
  const rank = prof.rank;
  const rx = 1010;
  drawEmblem(p.ctx, TIERS[rank.TierIndex], rx + 24, 42, 48);
  p.text(rank.Display, rx + 56, 32, { size: 20, weight: 900, color: rank.Color });
  p.text(`${commas(d.Rating)} RP`, rx + 56, 58, { size: 16, color: C.TextDim });
  p.hit('rank', rx, 10, 200, 64, () => app.go('competitive'));
  // Chips
  const cx = 1220;
  p.rect(cx, 18, 290, 48, 'rgba(0,0,0,0.45)', 24, alpha(C.Gold, 0.5), 2);
  p.text(`${CHIP} ${commas(d.Chips)}`, cx + 145, 43, { size: 26, weight: 900, color: C.Gold, align: 'center' });
  p.button('settings', 1524, 18, 56, 48, '⚙', { size: 28, color: C.Panel3, onClick: () => app.openModal({ type: 'settings' }) });
}

function drawToasts(p, app, y) {
  app.toasts.forEach((tst, i) => {
    const colors = { gold: C.Gold, error: C.Red, purple: C.Purple, info: C.Blue };
    const c = colors[tst.kind] ?? C.Blue;
    const w = Math.min(1000, p.measure(tst.text, 26, 800) + 80);
    const x = (W - w) / 2;
    const yy = y + i * 66;
    p.rect(x, yy, w, 56, 'rgba(10,12,22,0.95)', 28, c, 3);
    p.text(tst.text, W / 2, yy + 29, { size: 26, weight: 800, align: 'center', color: tst.kind === 'error' ? '#ff9aa0' : C.Text, maxWidth: w - 40 });
  });
}

// ============================================================================ home
function drawHome(p, app) {
  const prof = app.profile;
  const d = prof.data;
  const { ctx } = p;
  const t = p.time;

  // Logo with fanned royal flush.
  goldText(ctx, 'ACES', 60, 222, 118);
  goldText(ctx, 'HIGH', 60, 332, 118);
  p.text('♠  P O K E R   C L U B  ♥', 64, 372, { size: 24, weight: 900, color: C.Text });
  const fan = [{ rank: 10, suit: 's' }, { rank: 11, suit: 's' }, { rank: 12, suit: 's' }, { rank: 13, suit: 's' }, { rank: 14, suit: 's' }];
  fan.forEach((c, i) => {
    ctx.save();
    ctx.translate(560, 330);
    ctx.rotate(-0.42 + i * 0.21 + Math.sin(t * 0.8 + i) * 0.01);
    ctx.shadowColor = 'rgba(0,0,0,0.5)';
    ctx.shadowBlur = 16;
    drawCardFace(ctx, c, -44, -190, 88, 124, prof.setting('FourColor'));
    ctx.restore();
  });

  // Profile chip
  const px = 50;
  const py = 400;
  p.rect(px, py, 650, 112, 'rgba(255,255,255,0.05)', 22, C.Stroke, 2);
  drawAvatar(ctx, px + 58, py + 56, 38, C.Blue, d.Name[0]?.toUpperCase() ?? 'Y');
  drawFrameRing(ctx, getItem(prof.equipped('Frame')), px + 58, py + 56, 42, t);
  p.text(d.Name, px + 118, py + 34, { size: 30, weight: 900 });
  titleText(p, getItem(prof.equipped('Title')), px + 118, py + 66, 20);
  p.text(`Level ${d.Level}`, px + 400, py + 34, { size: 20, color: C.TextDim, weight: 800 });
  p.bar(px + 400, py + 54, 220, 14, d.XP / xpForLevel(d.Level), C.Blue);
  p.text(`${commas(d.XP)} / ${commas(xpForLevel(d.Level))} XP`, px + 400, py + 86, { size: 15, color: C.TextMuted });
  p.hit('profchip', px, py, 650, 112, () => app.go('profile'));

  // Rank strip
  const rank = prof.rank;
  const ry = 528;
  p.rect(px, ry, 650, 84, 'rgba(255,255,255,0.05)', 22, alpha(rank.Color, 0.5), 2);
  drawEmblem(ctx, TIERS[rank.TierIndex], px + 50, ry + 42, 60);
  p.text(rank.Display, px + 98, ry + 30, { size: 28, weight: 900, color: rank.Color });
  p.text(rank.NextRP ? `${commas(d.Rating)} / ${commas(rank.NextRP)} RP` : `${commas(d.Rating)} RP  •  Top tier`, px + 98, ry + 60, { size: 18, color: C.TextDim });
  p.bar(px + 400, ry + 36, 220, 14, rank.Progress, rank.Color);
  p.hit('rankstrip', px, ry, 650, 84, () => app.go('competitive'));

  // Mode cards
  modeCard(p, 'casual', 740, 110, 400, 502, {
    color1: '#22a35e', color2: '#0b3d24', icon: '♣', title: 'CASUAL', sub: 'CASH GAMES',
    lines: [`Blinds from ${Config.CasualStakes[0].SmallBlind}/${Config.CasualStakes[0].BigBlind}`, '5 stakes  •  6-max', 'Cash out any time'],
    button: 'PLAY CASUAL', onClick: () => app.go('casual'),
  });
  modeCard(p, 'competitive', 1160, 110, 400, 502, {
    color1: '#7a3ae0', color2: '#2a1060', icon: '♛', title: 'COMPETITIVE', sub: 'RANKED SIT & GO',
    lines: [`Entry ${CHIP} ${commas(Config.Competitive.EntryFee)}`, '6 players  •  rising blinds', 'Top 3 paid  •  climb 7 tiers'],
    button: app.queue ? 'IN QUEUE…' : 'FIND MATCH', onClick: () => app.go('competitive'),
  });

  // Tiles
  const daily = prof.dailyInfo();
  const bailWait = prof.bailoutReadyIn();
  const broke = d.Chips < Config.Bailout.Threshold;
  const tiles = [
    { id: 'shop', icon: '🛍', title: 'SHOP', sub: 'Backs, felts & more', color: C.Gold, onClick: () => app.go('shop') },
    { id: 'profile', icon: '👤', title: 'PROFILE', sub: 'Stats & collection', color: C.Blue, onClick: () => app.go('profile') },
    { id: 'rankings', icon: '🏆', title: 'RANKINGS', sub: 'Top players', color: C.Purple, onClick: () => app.go('leaderboard') },
    { id: 'daily', icon: '📅', title: 'DAILY', sub: daily.CanClaim ? 'Claim now!' : `Day ${daily.Streak}  •  ${time(daily.NextResetIn)}`, color: C.Green, badge: daily.CanClaim, onClick: () => app.openModal({ type: 'daily' }) },
    {
      id: 'free', icon: CHIP, title: 'FREE CHIPS',
      sub: !broke ? `For wallets under ${Config.Bailout.Threshold}` : bailWait > 0 ? `Ready in ${time(bailWait)}` : 'Claim now!',
      color: C.Orange, badge: prof.canBailout(), enabled: prof.canBailout(), onClick: () => app.claimBailout(),
    },
  ];
  const tw = 288;
  tiles.forEach((tl, i) => {
    const x = 50 + i * (tw + 15);
    const y = 636;
    const enabled = tl.enabled ?? true;
    const hov = p.hit(`tile-${tl.id}`, x, y, tw, 150, tl.onClick, enabled);
    p.rect(x, y, tw, 150, hov ? 'rgba(255,255,255,0.12)' : 'rgba(255,255,255,0.06)', 22, hov ? tl.color : C.Stroke, hov ? 4 : 2);
    p.ctx.fillStyle = alpha(tl.color.startsWith('#') ? tl.color : '#ffffff', 0.18);
    p.ctx.beginPath();
    p.ctx.arc(x + 58, y + 75, 38, 0, Math.PI * 2);
    p.ctx.fill();
    p.text(tl.icon, x + 58, y + 77, { size: 36, align: 'center', color: tl.color });
    p.text(tl.title, x + 110, y + 62, { size: 26, weight: 900 });
    p.text(tl.sub, x + 110, y + 96, { size: 17, color: tl.badge ? C.Green : C.TextDim, maxWidth: tw - 120 });
    if (tl.badge) {
      p.ctx.fillStyle = C.Red;
      p.ctx.beginPath();
      p.ctx.arc(x + tw - 18, y + 18, 11, 0, Math.PI * 2);
      p.ctx.fill();
    }
  });

  // Tip
  p.rect(50, 810, 1500, 58, 'rgba(0,0,0,0.3)', 29);
  p.text('TIP', 80, 840, { size: 18, color: C.Gold, weight: 900 });
  p.text(Config.Tips[app.tipIndex], 130, 840, { size: 20, color: C.TextDim, maxWidth: 1300 });
  p.hit('tip', 50, 810, 1500, 58, () => app.nextTip());
}

function modeCard(p, id, x, y, w, h, o) {
  const { ctx } = p;
  const hov = p.hoverId === `mode-${id}` || p.hoverId === `modebtn-${id}`;
  p.hit(`mode-${id}`, x, y, w, h, o.onClick);
  ctx.save();
  rr(ctx, x, y, w, h, 28);
  ctx.clip();
  ctx.fillStyle = ctx.createLinearGradient(x, y, x, y + h);
  ctx.fillStyle.addColorStop(0, o.color1);
  ctx.fillStyle.addColorStop(1, o.color2);
  ctx.fill();
  rays(ctx, x + w / 2, y + 120, w, 18, 'rgba(255,255,255,0.05)', p.time * 0.05);
  ctx.restore();
  p.rect(x, y, w, h, null, 28, hov ? C.GoldLight : 'rgba(255,255,255,0.25)', hov ? 5 : 2);
  p.text(o.icon, x + w / 2, y + 112, { size: 110, align: 'center', color: 'rgba(255,255,255,0.92)' });
  goldText(ctx, o.title, x + w / 2, y + 240, 52, { align: 'center', colors: ['#ffffff', '#f2f2ff', '#cfd2ff'], outline: 'rgba(0,0,0,0.55)' });
  p.text(o.sub, x + w / 2, y + 278, { size: 22, align: 'center', weight: 900, color: 'rgba(255,255,255,0.8)' });
  o.lines.forEach((l, i) => p.text(l, x + w / 2, y + 326 + i * 32, { size: 20, align: 'center', color: 'rgba(255,255,255,0.75)' }));
  p.button(`modebtn-${id}`, x + 36, y + h - 92, w - 72, 66, o.button, { color: '#ffffff', textColor: o.color2, size: 28, onClick: o.onClick });
}

function titleText(p, item, x, y, size, align = 'left') {
  const d = item.Data;
  const { ctx } = p;
  ctx.font = p.font(size, 900);
  const w = ctx.measureText(d.Text).width;
  const left = align === 'center' ? x - w / 2 : x;
  const g = ctx.createLinearGradient(left, 0, left + w, 0);
  g.addColorStop(0, d.Color1);
  g.addColorStop(1, d.Color2);
  ctx.fillStyle = g;
  ctx.textAlign = 'left';
  ctx.textBaseline = 'middle';
  ctx.fillText(d.Text, left, y);
}

// ============================================================================ casual
function drawCasual(p, app) {
  const prof = app.profile;
  const d = prof.data;
  p.text("No-Limit Texas Hold'em cash games  •  6-max  •  cash out any time", 40, 118, { size: 20, color: C.TextDim });
  Config.CasualStakes.forEach((s, i) => {
    const x = 40;
    const y = 146 + i * 140;
    const locked = d.Level < s.UnlockLevel;
    const sel = app.casual.stakeId === s.Id;
    const hov = p.hit(`stake-${s.Id}`, x, y, 700, 126, () => app.selectStake(s.Id));
    p.rect(x, y, 700, 126, sel ? alpha(s.Color, 0.22) : hov ? 'rgba(255,255,255,0.09)' : 'rgba(255,255,255,0.05)', 20, sel ? s.Color : C.Stroke, sel ? 4 : 2);
    p.ctx.fillStyle = locked ? '#3a3f52' : s.Color;
    p.ctx.beginPath();
    p.ctx.arc(x + 64, y + 63, 42, 0, Math.PI * 2);
    p.ctx.fill();
    p.text(locked ? '🔒' : s.Icon, x + 64, y + 66, { size: 44, align: 'center', color: '#fff' });
    p.text(s.Name, x + 126, y + 38, { size: 30, weight: 900, color: locked ? C.TextMuted : C.Text });
    p.text(s.Description, x + 126, y + 72, { size: 18, color: C.TextDim, maxWidth: 360 });
    p.text(`Blinds ${commas(s.SmallBlind)}/${commas(s.BigBlind)}`, x + 126, y + 104, { size: 18, color: s.Color, weight: 800 });
    p.text(`Buy-in ${short(s.MinBuyIn)} – ${short(s.MaxBuyIn)}`, x + 680, y + 40, { size: 20, align: 'right', weight: 800 });
    if (locked) p.pill(`Lv ${s.UnlockLevel}`, x + 680, y + 90, { align: 'right', bg: C.RedDark, size: 18 });
    else if (d.Chips < s.MinBuyIn) p.pill('Need chips', x + 680, y + 90, { align: 'right', bg: '#5a3a10', size: 18 });
  });

  // Detail
  const s = getStake(app.casual.stakeId);
  const x = 780;
  const y = 112;
  const w = 780;
  const locked = d.Level < s.UnlockLevel;
  const maxAff = Math.max(s.MinBuyIn, app.maxAffordable(s));
  const canAfford = d.Chips >= s.MinBuyIn;
  p.rect(x, y, w, 700, 'rgba(255,255,255,0.05)', 24, alpha(s.Color, 0.6), 3);
  p.text(s.Icon, x + 60, y + 64, { size: 64, align: 'center', color: s.Color });
  p.text(s.Name, x + 110, y + 52, { size: 40, weight: 900 });
  p.text(`No-Limit  •  6-max  •  Blinds ${commas(s.SmallBlind)}/${commas(s.BigBlind)}`, x + 110, y + 90, { size: 20, color: C.TextDim });

  // stage: felt oval + chip stack
  const { ctx } = p;
  ctx.save();
  ctx.translate(x + w / 2, y + 230);
  ctx.scale(1, 0.42);
  ctx.fillStyle = '#4a2a17';
  ctx.beginPath();
  ctx.arc(0, 0, 250, 0, Math.PI * 2);
  ctx.fill();
  const felt = getItem(prof.equipped('Felt')).Data;
  const fg = ctx.createRadialGradient(0, 0, 20, 0, 0, 230);
  fg.addColorStop(0, felt.Color1);
  fg.addColorStop(1, felt.Color2);
  ctx.fillStyle = fg;
  ctx.beginPath();
  ctx.arc(0, 0, 230, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
  const amount = app.casual.amount;
  const frac = (amount - s.MinBuyIn) / Math.max(1, s.MaxBuyIn - s.MinBuyIn);
  const chipData = getItem(prof.equipped('ChipSet')).Data;
  import_drawStacks(ctx, chipData, x + w / 2, y + 250, frac);
  p.text(`${CHIP} ${commas(amount)}`, x + w / 2, y + 322, { size: 44, weight: 900, align: 'center', color: C.Gold });
  const bb = Math.floor(amount / s.BigBlind);
  const depth = bb < 40 ? ['SHORT STACK', C.Orange] : bb <= 110 ? ['STANDARD', C.Green] : ['DEEP STACK', C.Cyan];
  p.pill(`${bb} BIG BLINDS`, x + w / 2 - 10, y + 370, { align: 'right', bg: alpha(s.Color, 0.35), size: 18 });
  p.pill(depth[0], x + w / 2 + 10, y + 370, { bg: depth[1], color: '#10131f', size: 18 });

  // slider
  const sx = x + 60;
  const sw = w - 120;
  p.slider('buyin', sx, y + 420, sw, 16, (amount - s.MinBuyIn) / Math.max(1, maxAff - s.MinBuyIn), (v) => app.setBuyIn(s.MinBuyIn + v * (maxAff - s.MinBuyIn)), { color: s.Color, enabled: canAfford && !locked });
  p.text(`MIN  ${commas(s.MinBuyIn)}`, sx, y + 462, { size: 16, color: C.TextDim });
  p.text(`MAX  ${commas(maxAff)}`, sx + sw, y + 462, { size: 16, color: C.TextDim, align: 'right' });
  const presets = [['MIN', s.MinBuyIn], ['50 BB', s.BigBlind * 50], ['100 BB', s.BigBlind * 100], ['MAX', maxAff]].map(([l, v]) => [l, Math.min(maxAff, Math.max(s.MinBuyIn, v))]);
  const pw = (sw - 30) / 4;
  presets.forEach(([l, v], i) =>
    p.button(`preset-${i}`, sx + i * (pw + 10), y + 486, pw, 50, l, { size: 20, color: amount === v ? s.Color : C.Panel3, enabled: canAfford && !locked, onClick: () => app.setBuyIn(v) }),
  );
  p.text(`Wallet  ${CHIP} ${commas(d.Chips)}   →   ${CHIP} ${commas(Math.max(0, d.Chips - amount))} after buy-in`, x + w / 2, y + 566, { size: 18, color: C.TextDim, align: 'center' });
  if (locked) p.button('sit', sx, y + 596, sw, 80, `REACH LEVEL ${s.UnlockLevel}`, { enabled: false, size: 28, sublabel: `You're level ${d.Level}` });
  else if (!canAfford) p.button('sit', sx, y + 596, sw, 80, 'NOT ENOUGH CHIPS', { enabled: false, size: 28, sublabel: `You need at least ${commas(s.MinBuyIn)} chips for ${s.Name}.` });
  else p.button('sit', sx, y + 596, sw * 0.62, 80, `SIT DOWN  •  ${CHIP} ${commas(amount)}`, { color: C.Green, size: 28, onClick: () => app.sitDown() });
  if (!locked && canAfford) p.button('quick', sx + sw * 0.62 + 14, y + 596, sw * 0.38 - 14, 80, '⚡ QUICK PLAY', { color: C.Gold, textColor: '#2a1a00', size: 24, onClick: () => app.quickPlay() });
}

function import_drawStacks(ctx, chipData, cx, base, frac) {
  const n = 3 + Math.round(frac * 4);
  for (let i = 0; i < n; i++) {
    const count = 4 + ((i * 7) % 5) + Math.round(frac * 6);
    drawChipStackSimple(ctx, chipData, cx - (n - 1) * 26 + i * 52, base, 22, count);
  }
}

function drawChipStackSimple(ctx, data, cx, bottom, r, count) {
  const h = 5;
  for (let i = 0; i < count; i++) {
    const y = bottom - i * h;
    ctx.fillStyle = i % 2 ? data.Main : shade(data.Main, -0.15);
    ctx.beginPath();
    ctx.ellipse(cx, y, r, r * 0.38, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = data.Stripe;
    ctx.fillRect(cx - 3, y - 2, 6, 4);
    ctx.fillRect(cx - r + 3, y - 2, 5, 3);
    ctx.fillRect(cx + r - 8, y - 2, 5, 3);
  }
  ctx.fillStyle = data.Center;
  ctx.beginPath();
  ctx.ellipse(cx, bottom - count * h, r * 0.55, r * 0.2, 0, 0, Math.PI * 2);
  ctx.fill();
}

// ============================================================================ competitive
function drawCompetitive(p, app) {
  const prof = app.profile;
  const d = prof.data;
  const CC = Config.Competitive;
  const rank = prof.rank;
  const tier = TIERS[rank.TierIndex];
  p.text('Ranked Sit & Go  •  6 players  •  climb the ladder', 40, 118, { size: 20, color: C.TextDim });

  // Rank card
  const x = 40;
  const y = 146;
  p.rect(x, y, 560, 330, alpha(tier.Color2, 0.35), 24, alpha(tier.Color, 0.7), 3);
  drawEmblem(p.ctx, tier, x + 130, y + 150, 170);
  p.text('COMPETITIVE RANK', x + 250, y + 60, { size: 18, color: C.TextDim, weight: 900 });
  p.text(rank.Display, x + 250, y + 104, { size: 40, weight: 900, color: rank.Color });
  p.text(rank.NextRP ? `${commas(d.Rating)} / ${commas(rank.NextRP)} RP` : `${commas(d.Rating)} RP`, x + 250, y + 148, { size: 22 });
  p.bar(x + 250, y + 172, 270, 16, rank.Progress, rank.Color);
  p.text(rank.NextRP ? `${rank.NextRP - d.Rating} RP to next division` : "You've reached the top tier. Legendary.", x + 250, y + 210, { size: 16, color: C.TextDim, maxWidth: 290 });
  p.text(`Peak  ${getRank(d.PeakRating).Display}  •  ${commas(d.PeakRating)} RP`, x + 30, y + 300, { size: 18, color: C.TextDim });

  // Entry / prizes / RP by finish
  const bx = 620;
  p.rect(bx, y, 400, 330, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('ENTRY FEE', bx + 28, y + 40, { size: 18, color: C.TextDim, weight: 900 });
  p.text(`${CHIP} ${commas(CC.EntryFee)}`, bx + 28, y + 80, { size: 36, weight: 900, color: C.Gold });
  p.text('Same starting stack for all', bx + 28, y + 114, { size: 16, color: C.TextDim });
  p.text('PRIZES', bx + 28, y + 160, { size: 18, color: C.TextDim, weight: 900 });
  ['1st', '2nd', '3rd'].forEach((pl, i) => {
    p.text(pl, bx + 28, y + 198 + i * 36, { size: 22, weight: 900, color: [C.Gold, '#d6dde8', '#d08a52'][i] });
    p.text(`${CHIP} ${commas(Math.floor(CC.EntryFee * CC.Payouts[i]))}`, bx + 100, y + 198 + i * 36, { size: 22, weight: 800 });
  });
  p.text(`Every ${CC.LevelDuration}s the blinds go up`, bx + 28, y + 308, { size: 16, color: C.TextDim });

  const rx = 1040;
  p.rect(rx, y, 520, 330, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('RP BY FINISH', rx + 28, y + 40, { size: 18, color: C.TextDim, weight: 900 });
  p.text(`at ${rank.Tier}`, rx + 492, y + 40, { size: 16, color: rank.Color, align: 'right', weight: 800 });
  CC.RatingByPlace.forEach((_, i) => {
    const delta = ratingDelta(d.Rating, i + 1, CC.RatingByPlace);
    const yy = y + 86 + i * 40;
    p.text(ordinal(i + 1), rx + 40, yy, { size: 22, weight: 900 });
    const bw = Math.abs(delta) * 4;
    p.rect(delta >= 0 ? rx + 260 : rx + 260 - bw, yy - 12, bw, 24, delta >= 0 ? C.Green : C.Red, 6);
    p.text(`${delta > 0 ? '+' : ''}${delta}`, delta >= 0 ? rx + 270 + bw : rx + 250 - bw, yy, { size: 20, weight: 900, align: delta >= 0 ? 'left' : 'right', color: delta >= 0 ? C.Green : C.Red });
  });
  if (rank.TierIndex === 0) p.text('Bronze loss protection: half RP losses', rx + 28, y + 318, { size: 15, color: C.TextDim });

  // Find match / queue
  const q = app.queueInfo();
  const fy = 496;
  if (q) {
    p.animated = true;
    p.rect(40, fy, 980, 150, alpha(C.Purple, 0.25), 24, C.Purple, 3);
    const spin = p.time * 4;
    p.ctx.strokeStyle = C.GoldLight;
    p.ctx.lineWidth = 8;
    p.ctx.beginPath();
    p.ctx.arc(120, fy + 75, 36, spin, spin + 4.2);
    p.ctx.stroke();
    p.text(q.filling ? 'Filling empty seats with ranked bots...' : 'SEARCHING FOR PLAYERS', 190, fy + 52, { size: 28, weight: 900 });
    p.text(`${time(q.elapsed)}  •  Bots fill empty seats after ${Math.ceil(q.fillIn)}s`, 190, fy + 96, { size: 20, color: C.TextDim });
    p.button('cancelq', 800, fy + 40, 190, 70, 'CANCEL', { color: C.RedDark, size: 24, onClick: () => app.cancelQueue() });
  } else {
    const can = d.Chips >= CC.EntryFee;
    p.button('find', 40, fy, 980, 150, 'FIND MATCH', {
      color: C.Purple, size: 48, enabled: can,
      sublabel: can ? `Entry ${CHIP} ${commas(CC.EntryFee)}  •  Top 3 paid  •  +${ratingDelta(d.Rating, 1, CC.RatingByPlace)} RP for 1st` : `Entry costs ${commas(CC.EntryFee)} chips.`,
      onClick: () => app.findMatch(),
    });
  }

  // Rank rewards: exclusives unlock by tier
  const ex = ITEM_LIST.filter((i) => i.Exclusive);
  p.rect(40, 666, 980, 210, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('RANK REWARDS  •  exclusives unlock at your peak rank', 64, 700, { size: 18, color: C.TextDim, weight: 900 });
  ex.forEach((item, i) => {
    const ix = 60 + i * 120;
    const owned = prof.owns(item.Id);
    const tierInfo = TIERS.find((tt) => tt.Name === item.UnlockTier);
    p.rect(ix, 722, 108, 140, owned ? alpha(tierInfo.Color, 0.25) : 'rgba(0,0,0,0.3)', 14, owned ? tierInfo.Color : C.Stroke, 2);
    drawPreview(p.ctx, item, ix + 6, 728, 96, 84, p.time, false);
    if (!owned) {
      p.rect(ix, 722, 108, 140, 'rgba(10,12,22,0.55)', 14);
      p.text('🔒', ix + 54, 770, { size: 28, align: 'center' });
    }
    p.text(item.UnlockTier, ix + 54, 830, { size: 16, align: 'center', weight: 900, color: tierInfo.Color });
    p.text(item.Name, ix + 54, 850, { size: 12, align: 'center', color: C.TextDim, maxWidth: 100 });
    p.hit(`ex-${item.Id}`, ix, 722, 108, 140, () => {
      app.screen = 'shop';
      app.shop = { cat: item.Category, page: 1, selected: item.Id, confirming: false };
      app.changed();
    });
  });

  // Recent matches
  const mx = 1040;
  p.rect(mx, 496, 520, 380, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('RECENT MATCHES', mx + 28, 530, { size: 18, color: C.TextDim, weight: 900 });
  const hist = d.MatchHistory;
  if (!hist.length) {
    p.text('No ranked matches yet', mx + 260, 650, { size: 24, align: 'center', weight: 800 });
    p.text('Your results and RP changes will show up here.', mx + 260, 690, { size: 17, align: 'center', color: C.TextDim });
  }
  hist.slice(0, 7).forEach((m, i) => {
    const yy = 572 + i * 43;
    const col = m.Place === 1 ? C.Gold : m.Place <= 3 ? C.Green : C.TextDim;
    p.text(ordinal(m.Place), mx + 36, yy, { size: 22, weight: 900, color: col });
    p.text(`${m.Hands} hands`, mx + 110, yy, { size: 17, color: C.TextDim });
    p.text(m.Payout ? `+${commas(m.Payout)}` : '—', mx + 330, yy, { size: 18, align: 'right', color: m.Payout ? C.Gold : C.TextMuted, weight: 800 });
    p.text(`${m.Delta >= 0 ? '+' : ''}${m.Delta} RP`, mx + 490, yy, { size: 18, align: 'right', weight: 900, color: m.Delta >= 0 ? C.Green : C.Red });
  });
}

// ============================================================================ shop
const PER_PAGE = 8;
function shopItems(app) {
  const prof = app.profile;
  if (app.shop.cat === 'Featured') return prof.featured().map(getItem);
  if (app.shop.cat === 'Exclusives') return ITEM_LIST.filter((i) => i.Exclusive);
  return BY_CATEGORY[app.shop.cat];
}

function drawShop(p, app) {
  const prof = app.profile;
  const s = app.shop;
  p.animated = true; // previews shimmer / spin
  // Sidebar
  const cats = [{ Id: 'Featured', Name: 'Featured', Icon: '★' }, ...CATEGORIES, { Id: 'Exclusives', Name: 'Exclusives', Icon: '◆' }];
  cats.forEach((c, i) => {
    p.button(`cat-${c.Id}`, 24, 104 + i * 72, 250, 62, c.Name, { icon: c.Icon, size: 21, color: s.cat === c.Id ? (c.Id === 'Featured' ? C.GoldDark : c.Id === 'Exclusives' ? C.PurpleDark : C.BlueDark) : C.Panel2, onClick: () => app.shopCategory(c.Id) });
  });
  const col = prof.collection();
  p.text('IN YOUR COLLECTION', 30, 850, { size: 15, color: C.TextDim, weight: 900 });
  p.bar(30, 866, 240, 12, col.owned / col.total, C.Gold);
  p.text(`${col.owned}/${col.total}`, 270, 850, { size: 15, align: 'right', weight: 800 });

  // Header
  const gx = 296;
  const header = s.cat === 'Featured' ? 'Four hand-picked items at 30% off. A new selection every day.' : s.cat === 'Exclusives' ? 'Ranked exclusives  •  unlock by reaching a tier  •  never sold for chips' : CATEGORIES.find((c) => c.Id === s.cat).Blurb;
  p.text(header, gx, 118, { size: 19, color: C.TextDim, maxWidth: 800 });
  if (s.cat === 'Featured') p.pill(`NEW DEALS IN ${time(prof.featuredEndsIn())}`, gx + 790, 118, { align: 'right', bg: C.GoldDark, size: 16 });

  // Grid
  const items = shopItems(app);
  const pages = Math.max(1, Math.ceil(items.length / PER_PAGE));
  s.page = Math.min(s.page, pages - 1);
  const pageItems = items.slice(s.page * PER_PAGE, s.page * PER_PAGE + PER_PAGE);
  const featured = prof.featured();
  const tw = 190;
  const th = 330;
  pageItems.forEach((item, i) => {
    const x = gx + (i % 4) * (tw + 13);
    const y = 148 + Math.floor(i / 4) * (th + 14);
    const rar = RARITIES[item.Rarity];
    const sel = s.selected === item.Id;
    const hov = p.hit(`item-${item.Id}`, x, y, tw, th, () => app.shopSelect(item.Id));
    const owned = prof.owns(item.Id);
    p.rect(x, y, tw, th, hov || sel ? alpha(rar.Color, 0.18) : 'rgba(255,255,255,0.05)', 18, sel ? C.Gold : rar.Color, sel ? 5 : 2);
    p.ctx.save();
    rr(p.ctx, x + 8, y + 8, tw - 16, 190, 12);
    p.ctx.clip();
    p.ctx.fillStyle = p.ctx.createLinearGradient(0, y, 0, y + 200);
    p.ctx.fillStyle.addColorStop(0, alpha(rar.Color, 0.35));
    p.ctx.fillStyle.addColorStop(1, 'rgba(0,0,0,0.3)');
    p.ctx.fillRect(x, y, tw, 200);
    drawPreview(p.ctx, item, x + 8, y + 8, tw - 16, 190, p.time, false);
    p.ctx.restore();
    p.pill(item.Exclusive ? '◆ EXCLUSIVE' : item.Rarity.toUpperCase(), x + 14, y + 26, { bg: item.Exclusive ? C.GreenDark : rar.Color, color: '#10131f', size: 13, padX: 9 });
    if (featured.includes(item.Id) && !owned) p.pill('-30%', x + tw - 12, y + 26, { align: 'right', bg: C.Red, size: 13, padX: 8 });
    p.text(item.Name, x + 14, y + 222, { size: 20, weight: 900, maxWidth: tw - 24 });
    p.text(CATEGORIES.find((c) => c.Id === item.Category).Name.replace(/s$/, ''), x + 14, y + 248, { size: 15, color: C.TextDim });
    const equipped = prof.equipped(item.Category) === item.Id;
    let status;
    let sc = C.Gold;
    if (equipped) [status, sc] = ['EQUIPPED', C.Green];
    else if (owned) [status, sc] = ['OWNED', C.TextDim];
    else if (item.Exclusive) [status, sc] = [`🔒 Reach ${item.UnlockTier}`, TIERS.find((t) => t.Name === item.UnlockTier).Color];
    else status = `${CHIP} ${commas(prof.priceOf(item.Id))}`;
    p.rect(x + 10, y + th - 60, tw - 20, 48, 'rgba(0,0,0,0.35)', 12);
    p.text(status, x + tw / 2, y + th - 35, { size: 19, weight: 900, color: sc, align: 'center', maxWidth: tw - 30 });
  });
  if (pages > 1) {
    p.button('pgprev', gx, 830, 120, 52, '◀', { size: 26, enabled: s.page > 0, onClick: () => ((s.page -= 1), app.changed()) });
    p.text(`${s.page + 1} / ${pages}`, gx + 400, 856, { size: 20, align: 'center', color: C.TextDim });
    p.button('pgnext', gx + 680, 830, 120, 52, '▶', { size: 26, enabled: s.page < pages - 1, onClick: () => ((s.page += 1), app.changed()) });
  }

  // Detail
  drawShopDetail(p, app, getItem(s.selected) ?? pageItems[0]);
}

function drawShopDetail(p, app, item) {
  if (!item) return;
  const prof = app.profile;
  const x = 1120;
  const y = 104;
  const w = 456;
  const rar = RARITIES[item.Rarity];
  p.rect(x, y, w, 776, 'rgba(255,255,255,0.05)', 24, rar.Color, 3);
  p.ctx.save();
  rr(p.ctx, x + 14, y + 14, w - 28, 330, 18);
  p.ctx.clip();
  const g = p.ctx.createRadialGradient(x + w / 2, y + 170, 10, x + w / 2, y + 170, 300);
  g.addColorStop(0, alpha(rar.Color, 0.45));
  g.addColorStop(1, 'rgba(0,0,0,0.4)');
  p.ctx.fillStyle = g;
  p.ctx.fillRect(x, y, w, 360);
  drawPreview(p.ctx, item, x + 14, y + 14, w - 28, 330, p.time, true);
  p.ctx.restore();
  p.pill(item.Exclusive ? '◆ RANKED EXCLUSIVE' : item.Rarity.toUpperCase(), x + 28, y + 372, { bg: item.Exclusive ? C.GreenDark : rar.Color, color: '#10131f', size: 16 });
  p.text(item.Name, x + 28, y + 418, { size: 34, weight: 900, maxWidth: w - 56 });
  const cat = CATEGORIES.find((c) => c.Id === item.Category);
  p.text(cat.Name.replace(/s$/, ''), x + 28, y + 452, { size: 18, color: C.TextDim });
  wrap(p, item.Description, x + 28, y + 490, w - 56, 20, C.Text);

  const owned = prof.owns(item.Id);
  const equipped = prof.equipped(item.Category) === item.Id;
  const by = y + 676;
  if (owned) {
    p.text(equipped ? 'In use right now. Pick another item to swap it out.' : cat.Equippable ? 'Equip it any time. Switching is free.' : 'Always available to use at the table.', x + 28, by - 30, { size: 16, color: C.TextDim, maxWidth: w - 56 });
    if (cat.Equippable) p.button('equip', x + 28, by, w - 56, 76, equipped ? 'EQUIPPED' : 'EQUIP', { enabled: !equipped, color: C.Blue, size: 30, onClick: () => app.equip(item.Id) });
    else p.button('owned', x + 28, by, w - 56, 76, 'OWNED', { enabled: false, size: 30 });
  } else if (item.Exclusive) {
    const tier = TIERS.find((t) => t.Name === item.UnlockTier);
    drawEmblem(p.ctx, tier, x + 70, by + 38, 64);
    p.text(`Reach ${item.UnlockTier} in ranked`, x + 120, by + 24, { size: 22, weight: 900, color: tier.Color });
    p.text(`Your peak: ${getRank(prof.data.PeakRating).Display}`, x + 120, by + 56, { size: 17, color: C.TextDim });
  } else {
    const price = prof.priceOf(item.Id);
    const short_ = price - prof.chips;
    p.text(short_ > 0 ? `Need ${commas(short_)} more  •  Play some hands or claim your daily reward to earn chips.` : app.shop.confirming ? 'Click again to confirm.' : "You'll be asked to confirm.", x + 28, by - 30, { size: 16, color: short_ > 0 ? '#ff9aa0' : C.TextDim, maxWidth: w - 56 });
    p.button('buy', x + 28, by, w - 56, 76, app.shop.confirming ? `CONFIRM  ${CHIP} ${commas(price)}` : `BUY FOR  ${CHIP} ${commas(price)}`, {
      enabled: short_ <= 0, color: app.shop.confirming ? C.Orange : C.Green, size: 28, onClick: () => app.buy(item.Id),
    });
  }
}

function wrap(p, text, x, y, maxW, size, color) {
  const words = text.split(' ');
  let line = '';
  let yy = y;
  for (const w of words) {
    const test = line ? line + ' ' + w : w;
    if (p.measure(test, size, 600) > maxW && line) {
      p.text(line, x, yy, { size, color, weight: 600 });
      line = w;
      yy += size * 1.35;
    } else line = test;
  }
  if (line) p.text(line, x, yy, { size, color, weight: 600 });
}

// ============================================================================ profile
function drawProfile(p, app) {
  const prof = app.profile;
  const d = prof.data;
  const st = d.Stats;
  p.text('Your poker career at a glance', 40, 118, { size: 20, color: C.TextDim });
  // Identity card
  p.rect(40, 146, 460, 730, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.animated = true;
  drawAvatar(p.ctx, 270, 270, 80, C.Blue, d.Name[0]?.toUpperCase() ?? 'Y');
  drawFrameRing(p.ctx, getItem(prof.equipped('Frame')), 270, 270, 88, p.time);
  p.text(d.Name, 270, 400, { size: 38, weight: 900, align: 'center' });
  titleText(p, getItem(prof.equipped('Title')), 270, 440, 24, 'center');
  p.text(`LEVEL ${d.Level}`, 80, 500, { size: 18, color: C.TextDim, weight: 900 });
  p.bar(80, 518, 380, 16, d.XP / xpForLevel(d.Level), C.Blue);
  p.text(`${commas(d.XP)} / ${commas(xpForLevel(d.Level))} XP`, 460, 500, { size: 16, align: 'right', color: C.TextDim });
  p.text('CHIP BALANCE', 80, 580, { size: 18, color: C.TextDim, weight: 900 });
  p.text(`${CHIP} ${commas(d.Chips)}`, 80, 620, { size: 38, weight: 900, color: C.Gold });
  const rank = prof.rank;
  p.text('COMPETITIVE RANK', 80, 684, { size: 18, color: C.TextDim, weight: 900 });
  drawEmblem(p.ctx, TIERS[rank.TierIndex], 120, 750, 76);
  p.text(rank.Display, 176, 736, { size: 28, weight: 900, color: rank.Color });
  p.text(`${commas(d.Rating)} RP  •  peak ${commas(d.PeakRating)}`, 176, 770, { size: 17, color: C.TextDim });
  p.text(rank.NextRP ? '' : 'Top tier reached', 176, 800, { size: 16, color: C.Gold });

  // Stats grid
  const net = st.TotalWinnings - st.TotalLosses;
  const stats = [
    ['HANDS PLAYED', commas(st.HandsPlayed)], ['HANDS WON', commas(st.HandsWon)], ['WIN RATE', st.HandsPlayed ? `${Math.round((100 * st.HandsWon) / st.HandsPlayed)}%` : '—'],
    ['SHOWDOWNS', commas(st.ShowdownsWon)], ['BIGGEST POT', short(st.BiggestPot)], ['BEST HAND', st.BestHandName || '—'],
    ['ALL-INS WON', commas(st.AllInsWon)], ['CASH NET', `${net >= 0 ? '+' : ''}${short(net)}`], ['TOURNAMENTS', commas(st.TournamentsPlayed)],
    ['WINS', commas(st.TournamentsWon)], ['TOP 3', commas(st.Top3)], ['TOP 3 RATE', st.TournamentsPlayed ? `${Math.round((100 * st.Top3) / st.TournamentsPlayed)}%` : '—'],
  ];
  stats.forEach(([k, v], i) => {
    const x = 520 + (i % 3) * 222;
    const y = 146 + Math.floor(i / 3) * 120;
    p.rect(x, y, 210, 108, 'rgba(255,255,255,0.05)', 18, C.Stroke, 2);
    p.text(k, x + 20, y + 32, { size: 16, color: C.TextDim, weight: 900 });
    p.text(v, x + 20, y + 74, { size: v.length > 10 ? 22 : 32, weight: 900, color: k === 'CASH NET' ? (net >= 0 ? C.Green : C.Red) : C.Text, maxWidth: 180 });
  });

  // Loadout
  const lx = 1200;
  p.rect(lx, 146, 360, 730, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('EQUIPPED LOADOUT', lx + 24, 182, { size: 18, color: C.TextDim, weight: 900 });
  ['CardBack', 'Felt', 'ChipSet', 'Frame', 'Title', 'WinEffect'].forEach((cat, i) => {
    const item = getItem(prof.equipped(cat));
    const x = lx + 20 + (i % 2) * 165;
    const y = 206 + Math.floor(i / 2) * 178;
    p.rect(x, y, 155, 166, alpha(RARITIES[item.Rarity].Color, 0.12), 14, RARITIES[item.Rarity].Color, 2);
    p.ctx.save();
    rr(p.ctx, x + 4, y + 4, 147, 110, 10);
    p.ctx.clip();
    drawPreview(p.ctx, item, x + 4, y + 4, 147, 110, p.time, false);
    p.ctx.restore();
    p.text(item.Name, x + 78, y + 132, { size: 16, weight: 900, align: 'center', maxWidth: 145 });
    p.text(CATEGORIES.find((c) => c.Id === cat).Name.replace(/s$/, ''), x + 78, y + 152, { size: 13, color: C.TextDim, align: 'center' });
  });
  p.button('customize', lx + 20, 800, 320, 62, 'CUSTOMIZE', { color: C.GoldDark, size: 24, onClick: () => app.go('shop') });
  const col = prof.collection();
  p.text(`Owned ${col.owned} / ${col.total}`, 520 + 333, 646, { size: 22, weight: 900, align: 'center' });
  p.bar(520, 668, 666, 16, col.owned / col.total, C.Gold);
  // Recent matches mini list
  p.text('RECENT MATCHES', 520, 724, { size: 16, color: C.TextDim, weight: 900 });
  d.MatchHistory.slice(0, 6).forEach((m, i) => {
    const x = 520 + i * 112;
    p.rect(x, 744, 102, 120, 'rgba(255,255,255,0.05)', 14, m.Place <= 3 ? C.Gold : C.Stroke, 2);
    p.text(ordinal(m.Place), x + 51, 790, { size: 30, weight: 900, align: 'center', color: m.Place === 1 ? C.Gold : C.Text });
    p.text(`${m.Delta >= 0 ? '+' : ''}${m.Delta} RP`, x + 51, 834, { size: 16, weight: 900, align: 'center', color: m.Delta >= 0 ? C.Green : C.Red });
  });
  if (!d.MatchHistory.length) p.text('Play a ranked match to see your results here.', 520, 790, { size: 18, color: C.TextMuted });
}

// ============================================================================ leaderboard
function drawLeaderboard(p, app) {
  const prof = app.profile;
  const d = prof.data;
  const kind = app.board;
  p.text('The best players in the club', 40, 118, { size: 20, color: C.TextDim });
  p.button('lb-rating', 40, 146, 220, 60, 'RANKED', { color: kind === 'Rating' ? C.PurpleDark : C.Panel2, size: 22, onClick: () => ((app.board = 'Rating'), (app.lbPage = 0), app.changed()) });
  p.button('lb-chips', 270, 146, 220, 60, 'CHIPS', { color: kind === 'Chips' ? C.GoldDark : C.Panel2, size: 22, onClick: () => ((app.board = 'Chips'), (app.lbPage = 0), app.changed()) });
  p.text(kind === 'Rating' ? 'Top 50 players by competitive rating' : 'Top 50 players by chip balance', 510, 176, { size: 18, color: C.TextDim });
  const lb = getLeaderboard(kind, { name: `${d.Name} (you)`, rating: d.Rating, chips: d.Chips });
  const page = app.lbPage ?? 0;
  const rows = lb.top.slice(page * 12, page * 12 + 12);
  p.rect(40, 220, 1000, 656, 'rgba(255,255,255,0.05)', 24, C.Stroke, 2);
  p.text('POSITION', 70, 250, { size: 15, color: C.TextDim, weight: 900 });
  p.text('PLAYER', 200, 250, { size: 15, color: C.TextDim, weight: 900 });
  p.text(kind === 'Rating' ? 'TIER' : '', 640, 250, { size: 15, color: C.TextDim, weight: 900 });
  p.text(kind === 'Rating' ? 'RATING' : 'CHIPS', 1010, 250, { size: 15, color: C.TextDim, weight: 900, align: 'right' });
  rows.forEach((e, i) => {
    const y = 270 + i * 46;
    if (e.you) p.rect(52, y, 976, 42, alpha(C.Gold, 0.18), 10, C.Gold, 2);
    const medal = ['#ffca4a', '#d6dde8', '#d08a52'][e.rank - 1];
    p.text(`#${e.rank}`, 70, y + 22, { size: 22, weight: 900, color: medal ?? C.Text });
    p.text(e.name, 200, y + 22, { size: 22, weight: e.you ? 900 : 700, maxWidth: 420 });
    if (e.bot) p.pill('BOT', 200 + Math.min(420, p.measure(e.name, 22)) + 12, y + 22, { size: 12, bg: C.Panel3, color: C.TextDim, padX: 8 });
    if (kind === 'Rating') p.text(e.rankName, 640, y + 22, { size: 19, color: getRank(e.rating).Color, weight: 800 });
    p.text(kind === 'Rating' ? `${commas(e.value)} RP` : `${CHIP} ${short(e.value)}`, 1010, y + 22, { size: 22, weight: 900, align: 'right', color: kind === 'Rating' ? C.Text : C.Gold });
  });
  p.button('lbup', 1052, 220, 60, 60, '▲', { size: 22, enabled: page > 0, onClick: () => ((app.lbPage = page - 1), app.changed()) });
  p.button('lbdown', 1052, 816, 60, 60, '▼', { size: 22, enabled: page < 3, onClick: () => ((app.lbPage = page + 1), app.changed()) });
  p.text(`${page + 1}/4`, 1082, 548, { size: 18, align: 'center', color: C.TextDim });

  // Your standing
  const you = lb.you;
  const x = 1130;
  p.rect(x, 146, 430, 730, 'rgba(255,255,255,0.05)', 24, C.Gold, 2);
  p.text('YOUR STANDING', x + 28, 184, { size: 18, color: C.TextDim, weight: 900 });
  goldText(p.ctx, `#${you.rank}`, x + 215, 320, 110, { align: 'center' });
  p.text(kind === 'Rating' ? `${commas(d.Rating)} RP` : `${CHIP} ${commas(d.Chips)}`, x + 215, 372, { size: 30, weight: 900, align: 'center' });
  if (kind === 'Rating') p.text(prof.rank.Display, x + 215, 412, { size: 22, weight: 800, align: 'center', color: prof.rank.Color });
  p.text(you.rank <= 50 ? (you.rank <= 3 ? 'TOP OF THE LADDER' : 'TOP 50') : "You're not in the top 50 yet. Keep playing to climb!", x + 215, 470, { size: you.rank <= 50 ? 22 : 17, weight: 900, align: 'center', color: you.rank <= 50 ? C.Gold : C.TextDim, maxWidth: 380 });
  const above = lb.top[you.rank - 2] ?? (you.rank > 50 ? lb.top[49] : null);
  if (above) {
    p.text('NEXT TARGET', x + 28, 540, { size: 18, color: C.TextDim, weight: 900 });
    p.text(above.name, x + 28, 580, { size: 24, weight: 900 });
    const gap = above.value - you.value + 1;
    p.text(kind === 'Rating' ? `${gap} RP to pass` : `${commas(gap)} chips to pass`, x + 28, 616, { size: 20, color: C.Gold });
  }
  p.text(kind === 'Rating' ? 'Play a ranked match to get on the board' : 'Win chips to climb the board', x + 28, 700, { size: 17, color: C.TextDim, maxWidth: 380 });
  p.text('Bots fill the board until VR multiplayer arrives.', x + 28, 840, { size: 15, color: C.TextMuted, maxWidth: 380 });
}

// ============================================================================ modals
function drawModal(p, app) {
  const m = app.modal;
  p.rect(0, 0, W, H, 'rgba(4,6,12,0.72)', 30);
  p.hit('modal-bg', 0, 0, W, H, null); // swallow clicks behind the modal
  if (m.type === 'daily') drawDaily(p, app);
  else if (m.type === 'settings') drawSettings(p, app);
  else if (m.type === 'results') drawResults(p, app, m);
  else if (m.type === 'confirm') drawConfirm(p, app, m, W / 2, H / 2);
}

function box(p, w, h, color = C.Gold) {
  const x = (W - w) / 2;
  const y = (H - h) / 2;
  p.rect(x, y, w, h, '#141830', 28, color, 4);
  return { x, y };
}

function drawDaily(p, app) {
  const prof = app.profile;
  const info = prof.dailyInfo();
  const { x, y } = box(p, 1180, 560);
  goldText(p.ctx, 'DAILY REWARD', W / 2, y + 86, 56, { align: 'center' });
  p.text(info.StreakBroken && info.CanClaim ? 'STREAK RESET  •  Claim today to keep it going!' : info.CanClaim ? (info.NextStreak === 1 && info.Streak === 7 ? 'NEW WEEK!' : 'Claim today to keep it going!') : "Today's reward is in the bag.", W / 2, y + 130, { size: 22, color: C.TextDim, align: 'center' });
  Config.DailyRewards.forEach((amt, i) => {
    const day = i + 1;
    const tx = x + 40 + i * 160;
    const ty = y + 170;
    const claimed = info.CanClaim ? day < info.NextStreak : day <= info.Streak;
    const today = info.CanClaim && day === info.NextStreak;
    const tomorrow = !info.CanClaim && day === (info.Streak % 7) + 1;
    p.rect(tx, ty, 146, 200, today ? alpha(C.Gold, 0.3) : claimed ? alpha(C.Green, 0.18) : 'rgba(255,255,255,0.05)', 18, today ? C.Gold : claimed ? C.Green : C.Stroke, today ? 4 : 2);
    p.text(day === 7 ? 'DAY 7 ★' : `DAY ${day}`, tx + 73, ty + 32, { size: 18, weight: 900, align: 'center', color: C.TextDim });
    drawChipStackSimple(p.ctx, getItem(prof.equipped('ChipSet')).Data, tx + 73, ty + 120, 26, 3 + i * 2);
    p.text(`${CHIP} ${commas(amt)}`, tx + 73, ty + 150, { size: 22, weight: 900, align: 'center', color: C.Gold });
    p.text(claimed ? 'CLAIMED' : today ? 'TODAY' : tomorrow ? 'TOMORROW' : '', tx + 73, ty + 182, { size: 15, weight: 900, align: 'center', color: claimed ? C.Green : today ? C.Gold : C.TextDim });
  });
  if (info.CanClaim) p.button('claim', W / 2 - 250, y + 400, 500, 80, `CLAIM DAY ${info.NextStreak}`, { color: C.Green, size: 32, sublabel: `+${commas(Config.DailyRewards[info.NextStreak - 1])} chips`, onClick: () => app.claimDaily() });
  else p.button('claimed', W / 2 - 250, y + 400, 500, 80, 'COME BACK TOMORROW', { enabled: false, size: 28, sublabel: `Next reward in ${time(info.NextResetIn)}` });
  p.button('close', x + 1180 - 70, y + 16, 54, 54, '✕', { size: 24, onClick: () => app.closeModal() });
  p.text(`Biggest reward on day 7: ${commas(Config.DailyRewards[6])} chips`, W / 2, y + 524, { size: 17, color: C.TextDim, align: 'center' });
}

function drawSettings(p, app) {
  const prof = app.profile;
  const { x, y } = box(p, 760, 640, C.Stroke);
  goldText(p.ctx, 'SETTINGS', W / 2, y + 74, 48, { align: 'center' });
  const rows = [
    ['AUDIO', null],
    ['Sound', 'Sound effects', 'Chips, cards, dealer and button sounds.'],
    ['INTERFACE', null],
    ['FourColor', 'Four-colour deck', 'Each suit gets its own colour so ♦ and ♣ stand out.'],
    ['HandHelper', 'Hand strength helper', "Shows the hand you're holding while you play."],
    ['FastAnimations', 'Faster animations', 'Speeds up menu and table transitions.'],
    ['ConfirmAllIn', 'Confirm all-in', 'Click twice before shoving your whole stack.'],
  ];
  let yy = y + 118;
  for (const [key, label, desc] of rows) {
    if (!label) {
      p.text(key, x + 50, yy + 14, { size: 16, color: C.Gold, weight: 900 });
      yy += 38;
      continue;
    }
    const on = prof.setting(key);
    p.text(label, x + 50, yy + 22, { size: 24, weight: 800 });
    p.text(desc, x + 50, yy + 52, { size: 16, color: C.TextDim });
    const tx = x + 760 - 150;
    p.hit(`set-${key}`, tx - 10, yy, 120, 70, () => app.toggleSetting(key));
    p.rect(tx, yy + 18, 96, 44, on ? C.Green : C.Panel3, 22);
    p.ctx.fillStyle = '#fff';
    p.ctx.beginPath();
    p.ctx.arc(on ? tx + 74 : tx + 22, yy + 40, 17, 0, Math.PI * 2);
    p.ctx.fill();
    yy += 84;
  }
  p.button('done', W / 2 - 150, y + 640 - 92, 300, 66, 'DONE', { color: C.Blue, size: 26, onClick: () => app.closeModal() });
}

function drawResults(p, app, m) {
  const r = m.result;
  p.animated = true;
  const k = Math.min(1, (app.now() - m.shownAt) / 1.6); // count-up
  const title = r.place === 1 ? 'CHAMPION!' : r.place === 2 ? 'RUNNER-UP' : r.place === 3 ? 'THIRD PLACE' : 'ELIMINATED';
  const color = r.place === 1 ? C.Gold : r.place <= 3 ? C.Green : C.Red;
  const { x, y } = box(p, 1240, 700, color);
  rays(p.ctx, W / 2, y + 150, 500, 22, alpha(color, 0.06), p.time * 0.2);
  p.text(r.place <= 3 ? 'RANKED SIT & GO  •  IN THE MONEY' : 'RANKED SIT & GO', W / 2, y + 50, { size: 20, color: C.TextDim, align: 'center', weight: 900 });
  goldText(p.ctx, title, W / 2, y + 130, 72, { align: 'center', colors: r.place === 1 ? undefined : r.place <= 3 ? ['#d6ffe6', '#4ee08a', '#1c7846'] : ['#ffd0d4', '#ec4852', '#7a1018'] });
  p.text(`${ordinal(r.place)} of ${r.entrants}  •  ${r.hands} hands  •  ${time(r.duration)}`, W / 2, y + 176, { size: 22, align: 'center' });

  // Prize / RP / XP
  const cols = [
    ['PRIZE', r.payout ? `${CHIP} ${commas(Math.round(r.payout * k))}` : '—', r.payout ? `Net ${r.payout - r.entryFee >= 0 ? '+' : ''}${commas(r.payout - r.entryFee)} after entry` : `Entry ${commas(r.entryFee)}`, C.Gold],
    ['RANK POINTS', `${r.delta >= 0 ? '+' : ''}${Math.round(r.delta * k)} RP`, `${commas(Math.round(r.ratingBefore + r.delta * k))} RP`, r.delta >= 0 ? C.Green : C.Red],
    ['EXPERIENCE', `+${Math.round(r.xp * k)} XP`, `Level ${app.profile.level}`, C.Blue],
  ];
  cols.forEach(([label, big, sub, c], i) => {
    const cx = x + 60 + i * 290;
    p.rect(cx, y + 214, 270, 160, 'rgba(255,255,255,0.05)', 18, alpha(c, 0.6), 2);
    p.text(label, cx + 135, y + 248, { size: 17, color: C.TextDim, weight: 900, align: 'center' });
    p.text(big, cx + 135, y + 300, { size: 38, color: c, weight: 900, align: 'center' });
    p.text(sub, cx + 135, y + 344, { size: 16, color: C.TextDim, align: 'center' });
  });
  // Rank change
  const after = getRank(r.ratingAfter);
  p.rect(x + 60, y + 394, 850, 100, r.tierChanged ? alpha(after.Color, 0.25) : 'rgba(255,255,255,0.05)', 18, r.tierChanged ? after.Color : C.Stroke, 2);
  drawEmblem(p.ctx, TIERS[after.TierIndex], x + 120, y + 444, 70);
  p.text('COMPETITIVE RANK', x + 170, y + 424, { size: 16, color: C.TextDim, weight: 900 });
  p.text(r.rankBefore === r.rankAfter ? r.rankAfter : `${r.rankBefore}  →  ${r.rankAfter}`, x + 170, y + 462, { size: 28, weight: 900, color: after.Color });
  if (r.tierChanged) p.pill(r.promoted ? 'PROMOTED!' : 'DEMOTED', x + 890, y + 444, { align: 'right', bg: r.promoted ? C.Green : C.Red, size: 20 });

  // Standings
  const sx = x + 940;
  p.rect(sx, y + 214, 240, 280, 'rgba(255,255,255,0.05)', 18, C.Stroke, 2);
  p.text('TABLE STANDINGS', sx + 120, y + 244, { size: 15, color: C.TextDim, weight: 900, align: 'center' });
  r.standings.forEach((s, i) => {
    const yy = y + 280 + i * 34;
    p.text(s.place ? ordinal(s.place) : '—', sx + 18, yy, { size: 18, weight: 900, color: s.you ? C.Gold : C.TextDim });
    p.text(s.name, sx + 70, yy, { size: 17, weight: s.you ? 900 : 600, color: s.you ? C.Gold : C.Text, maxWidth: 160 });
  });

  const can = app.profile.chips >= Config.Competitive.EntryFee;
  p.button('again', x + 60, y + 540, 560, 100, `PLAY AGAIN  •  ${CHIP} ${commas(Config.Competitive.EntryFee)}`, { color: C.Purple, size: 30, enabled: can, onClick: () => app.playAgain() });
  p.button('mainmenu', x + 640, y + 540, 540, 100, 'MAIN MENU', { color: C.Panel3, size: 30, onClick: () => ((app.modal = null), app.go('home')) });
}

export function drawConfirm(p, app, m, cx, cy) {
  const w = 760;
  const h = 300;
  const x = cx - w / 2;
  const y = cy - h / 2;
  p.rect(x, y, w, h, '#141830', 28, C.Red, 4);
  p.text(m.title, cx, y + 70, { size: 44, weight: 900, align: 'center' });
  p.text(m.body, cx, y + 130, { size: 22, color: C.TextDim, align: 'center', maxWidth: w - 60 });
  p.button('confirm-yes', x + 40, y + 190, 330, 76, m.yes, { color: C.Red, size: 28, onClick: () => ((app.modal = null), m.action(), app.changed()) });
  p.button('confirm-no', x + 390, y + 190, 330, 76, 'CANCEL', { color: C.Panel3, size: 28, onClick: () => app.closeModal() });
}
