// In-world panels used while seated: the action bar in front of you, the table
// HUD (blinds, ranked level, emotes, hand log) to the left, and an overlay for
// toasts and confirmations above the table.

import { Panel } from '../vr/panel.js';
import { C, alpha } from '../ui/art.js';
import { commas, short, time } from '../shared/format.js';
import { Config } from '../shared/config.js';
import { drawConfirm } from './menu.js';

// ============================================================================ action bar
export function createActionBar(app) {
  return new Panel({ width: 1.1, height: 0.3, ppm: 1000, animated: true, draw: (p) => drawActionBar(p, app) });
}

function drawActionBar(p, app) {
  const s = app.session;
  if (!s) return;
  const W = p.W;
  const me = s.human;
  const l = s.legal();
  const helper = app.profile.setting('HandHelper') ? s.handName() : '';

  if (s.busted) {
    p.text("You're out of chips!", W / 2, 70, { size: 40, weight: 900, align: 'center', color: C.Red });
    p.text(`Wallet: ${commas(app.profile.chips)} chips`, W / 2, 120, { size: 24, color: C.TextDim, align: 'center' });
    p.button('rebuy', 200, 170, 340, 90, 'REBUY', { color: C.Green, size: 34, enabled: app.profile.chips > 0, onClick: () => addChips(app) });
    p.button('bust-leave', 560, 170, 340, 90, 'LEAVE TABLE', { color: C.Red, size: 34, onClick: () => app.requestLeave() });
    return;
  }

  if (me.sittingOut) {
    p.text("You're sitting out", W / 2, 80, { size: 40, weight: 900, align: 'center' });
    p.text('You keep your seat and stack. Come back any time.', W / 2, 128, { size: 22, color: C.TextDim, align: 'center' });
    p.button('back', 330, 170, 440, 90, "I'M BACK", { color: C.Green, size: 36, onClick: () => s.toggleSitOut() });
    return;
  }

  if (!l) {
    // Waiting: pre-action toggles + status.
    const snap = s.game;
    const who = snap.toAct >= 0 && snap.isBetting ? snap.players[snap.toAct] : null;
    const status = !me.inHand ? 'Waiting for the next hand…' : me.folded ? 'You folded.' : who ? (who.isHuman ? 'Your turn…' : `${who.name} is thinking…`) : '';
    p.text(status, 30, 44, { size: 26, weight: 800, color: C.TextDim });
    if (helper) p.pill(helper, W - 30, 44, { size: 22, color: C.Gold, bg: 'rgba(0,0,0,0.4)', align: 'right' });
    const canPre = me.inHand && !me.folded && !me.allIn && s.game.isBetting;
    const owed = s.game.currentBet - me.bet;
    const opts = [
      ['checkfold', 'CHECK / FOLD'],
      ['check', owed > 0 ? `CALL ${short(owed)}` : 'CHECK'],
      ['callany', 'CALL ANY'],
    ];
    opts.forEach(([id, label], i) => {
      const on = s.preAction === id;
      p.button(`pre-${id}`, 30 + i * 352, 110, 336, 150, (on ? '☑ ' : '☐ ') + label, {
        enabled: canPre,
        color: on ? C.BlueDark : C.Panel3,
        selected: on,
        size: 30,
        onClick: () => s.setPreAction(id === 'check' && owed > 0 ? 'callany' : id),
      });
    });
    return;
  }

  // Your turn.
  const left = s.timeLeft();
  const frac = left / s.turnTime;
  p.bar(30, 18, W - 60, 12, frac, left <= 5 ? C.Red : C.Gold);
  p.text(`YOUR TURN  •  ${Math.ceil(left)}s`, 30, 54, { size: 24, weight: 900, color: left <= 5 ? C.Red : C.Gold });
  if (helper) p.pill(helper, W - 30, 54, { size: 22, color: C.Gold, bg: 'rgba(0,0,0,0.4)', align: 'right' });

  if (l.raise) {
    const presets = [['min', 'MIN'], ['half', '½'], ['threeq', '¾'], ['pot', 'POT'], ['max', 'MAX']];
    presets.forEach(([k, label], i) => p.button(`preset-${k}`, 30 + i * 84, 84, 76, 50, label, { size: 22, onClick: () => app.raisePreset(k) }));
    const range = l.maxRaiseTo - l.minRaiseTo;
    const t = range > 0 ? (app.raiseTo - l.minRaiseTo) / range : 1;
    p.slider('raise', 490, 102, 400, 16, t, (v) => app.setRaise(l.minRaiseTo + v * range));
    p.text(commas(app.raiseTo), W - 30, 110, { size: 30, weight: 900, align: 'right', color: C.Gold });
  }

  const bw = 250;
  const gap = 13;
  const y = 160;
  const h = 116;
  const x = (i) => 30 + i * (bw + gap);
  const callLabel = l.check ? 'CHECK' : l.toCall >= me.stack ? 'CALL ALL IN' : 'CALL';
  const callSub = l.check ? '' : commas(Math.min(l.toCall, me.stack));
  const isBet = l.currentBet === 0;
  const allInRaise = app.raiseTo >= l.maxRaiseTo;
  p.button('fold', x(0), y, bw, h, 'FOLD', { color: C.RedDark, size: 36, sublabel: l.check ? 'free check available' : undefined, onClick: () => app.act('fold') });
  const confirmCall = app.confirmAllIn === 'call';
  p.button('call', x(1), y, bw, h, confirmCall ? 'CONFIRM' : callLabel, { color: confirmCall ? C.Red : C.GreenDark, size: 34, sublabel: confirmCall ? 'all in?' : callSub || undefined, onClick: () => app.act(l.check ? 'check' : 'call') });
  const confirmRaise = app.confirmAllIn === 'raise';
  p.button('raise', x(2), y, bw, h, confirmRaise ? 'CONFIRM' : allInRaise ? 'ALL IN' : isBet ? 'BET' : 'RAISE TO', {
    enabled: l.raise,
    color: confirmRaise ? C.Red : C.GoldDark,
    size: 34,
    sublabel: confirmRaise ? 'all in?' : l.raise ? commas(app.raiseTo) : undefined,
    onClick: () => app.act('raise'),
  });
  p.button('allin', x(3), y, bw, h, 'ALL IN', {
    enabled: l.raise || l.call,
    color: C.PurpleDark,
    size: 34,
    sublabel: commas(me.stack + me.bet),
    onClick: () => {
      if (l.raise) {
        app.setRaise(l.maxRaiseTo);
        app.act('raise');
      } else app.act('call');
    },
  });
}

function addChips(app) {
  const r = app.session?.addChips?.();
  if (!r) return;
  if (!r.Ok) app.toast(r.Error, 'error');
  else if (r.Pending) app.toast('Chips will be added after this hand.', 'info');
  else app.toast(`Added ${commas(r.Amount)} chips.`, 'gold');
}

// ============================================================================ HUD
export function createHud(app) {
  const panel = new Panel({ width: 0.56, height: 0.66, ppm: 1000, animated: true, draw: (p) => drawHud(p, app) });
  return panel;
}

function drawHud(p, app) {
  const s = app.session;
  if (!s) return;
  const W = p.W;
  const g = s.game;
  const ranked = s.mode === 'ranked';

  p.text(ranked ? 'RANKED SIT & GO' : s.name.toUpperCase(), 30, 46, { size: 30, weight: 900, color: ranked ? C.Purple : C.Gold, maxWidth: W - 60 });
  p.text(`Blinds ${commas(g.smallBlind)} / ${commas(g.bigBlind)}   •   Hand #${g.handNumber}`, 30, 86, { size: 22, color: C.TextDim });
  let y = 116;
  if (ranked) {
    const info = s.levelInfo();
    p.rect(24, y, W - 48, 128, 'rgba(0,0,0,0.3)', 16);
    p.text(`LEVEL ${info.level}`, 44, y + 32, { size: 24, weight: 900 });
    p.text(info.endsIn > 0 ? `Next: ${commas(info.nextSmall)}/${commas(info.nextBig)} in ${time(info.endsIn)}` : 'Final level', W - 44, y + 32, { size: 20, color: C.TextDim, align: 'right' });
    p.bar(44, y + 54, W - 88, 8, info.endsIn > 0 ? 1 - info.endsIn / Config.Competitive.LevelDuration : 1, C.Purple);
    p.text(`Players left: ${info.playersLeft}/${info.entrants}`, 44, y + 94, { size: 22, weight: 800 });
    p.text(`1st: ${commas(info.payouts[0])}`, W - 44, y + 94, { size: 22, weight: 800, color: C.Gold, align: 'right' });
    y += 144;
  } else {
    p.rect(24, y, W - 48, 70, 'rgba(0,0,0,0.3)', 16);
    p.text(`Stack ${commas(s.human.stack)}`, 44, y + 36, { size: 24, weight: 900, color: C.Gold });
    p.text(`Wallet ${commas(app.profile.chips)}`, W - 44, y + 36, { size: 22, color: C.TextDim, align: 'right' });
    y += 86;
  }

  // Buttons
  const bw = (W - 60 - 12) / 2;
  const toggleLog = () => ((app.history = !app.history), (app.emotePicker = false), app.changed());
  const toggleEmotes = () => ((app.emotePicker = !app.emotePicker), app.changed());
  p.button('leave', 24, y, bw, 64, ranked ? 'FORFEIT' : 'LEAVE', { color: C.RedDark, size: 26, onClick: () => app.requestLeave() });
  if (ranked) p.button('emotes', 36 + bw, y, bw, 64, 'EMOTES', { icon: '☺', size: 24, color: app.emotePicker ? C.BlueDark : C.Panel3, selected: app.emotePicker, onClick: toggleEmotes });
  else
    p.button('addchips', 36 + bw, y, bw, 64, s.addChipsPending ? 'ADDING…' : 'ADD CHIPS', {
      color: C.GreenDark,
      size: 24,
      enabled: !s.addChipsPending && s.human.stack < s.stake.MaxBuyIn,
      onClick: () => addChips(app),
    });
  y += 76;
  if (ranked) p.button('log', 24, y, W - 48, 56, app.history ? 'SHOW STANDINGS' : 'SHOW HAND LOG', { size: 22, onClick: toggleLog });
  else {
    p.button('emotes', 24, y, bw, 64, 'EMOTES', { icon: '☺', size: 24, color: app.emotePicker ? C.BlueDark : C.Panel3, selected: app.emotePicker, onClick: toggleEmotes });
    p.button('sitout', 36 + bw, y, bw, 64, s.human.sittingOut ? "I'M BACK" : 'SIT OUT', { size: 24, onClick: () => s.toggleSitOut() });
  }
  y += 84;

  if (app.emotePicker) {
    p.text('EMOTES', 30, y + 10, { size: 20, weight: 900, color: C.TextMuted });
    const emotes = s.ownedEmotes();
    const cw = (W - 60 - 12) / 2;
    emotes.slice(0, 10).forEach((e, i) => {
      const cx = 24 + (i % 2) * (cw + 12);
      const cy = y + 30 + Math.floor(i / 2) * 62;
      p.button(`emote-${e.Id}`, cx, cy, cw, 54, e.Data.Text, { icon: e.Data.Icon, size: 20, onClick: () => app.sendEmote(e.Id) });
    });
    return;
  }

  // Hand log (always shown at casual tables; toggled in ranked to make room).
  if (!ranked || app.history) {
    p.text('HAND LOG', 30, y + 10, { size: 20, weight: 900, color: C.TextMuted });
    const lines = s.log.slice(-Math.floor((p.H - y - 40) / 30));
    lines.forEach((line, i) => p.text(line, 30, y + 44 + i * 30, { size: 19, color: i === lines.length - 1 ? C.Text : C.TextDim, maxWidth: W - 60 }));
    return;
  }

  // Ranked: live standings.
  p.text('STANDINGS', 30, y + 10, { size: 20, weight: 900, color: C.TextMuted });
  const players = g.players
    .map((pl, i) => ({ pl, i }))
    .sort((a, b) => (a.pl.meta?.eliminated ? 1 : 0) - (b.pl.meta?.eliminated ? 1 : 0) || b.pl.stack - a.pl.stack);
  players.forEach(({ pl, i }, k) => {
    const yy = y + 34 + k * 40;
    const out = pl.meta?.eliminated;
    p.rect(24, yy, W - 48, 34, i === 0 ? alpha(C.Gold, 0.15) : 'rgba(0,0,0,0.25)', 10);
    p.text(out ? `${pl.meta.place}` : `${k + 1}`, 44, yy + 18, { size: 20, weight: 900, color: out ? C.TextMuted : C.Text });
    p.text(i === 0 ? 'You' : pl.name, 80, yy + 18, { size: 20, weight: 800, color: out ? C.TextMuted : C.Text, maxWidth: 280 });
    p.text(out ? 'OUT' : commas(pl.stack), W - 44, yy + 18, { size: 20, weight: 900, align: 'right', color: out ? C.Red : C.Gold });
  });
}

// ============================================================================ overlay (toasts + confirm)
export function createOverlay(app) {
  const panel = new Panel({ width: 1.0, height: 0.4, ppm: 1000, background: false, draw: (p) => drawOverlay(p, app) });
  return panel;
}

function drawOverlay(p, app) {
  const W = p.W;
  app.toasts.forEach((tst, i) => {
    const colors = { gold: C.Gold, error: C.Red, purple: C.Purple, info: C.Blue };
    const c = colors[tst.kind] ?? C.Blue;
    const w = Math.min(W - 20, p.measure(tst.text, 26, 800) + 80);
    const yy = 10 + i * 64;
    p.rect((W - w) / 2, yy, w, 54, 'rgba(10,12,22,0.95)', 27, c, 3);
    p.text(tst.text, W / 2, yy + 28, { size: 26, weight: 800, align: 'center', color: tst.kind === 'error' ? '#ff9aa0' : C.Text, maxWidth: w - 40 });
  });
  if (app.modal?.type === 'confirm') drawConfirm(p, app, app.modal, W / 2, p.H / 2 + 40);
}

export function overlayVisible(app) {
  return app.mode === 'table' && (app.toasts.length > 0 || app.modal?.type === 'confirm');
}
