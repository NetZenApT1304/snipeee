// In-world UI panels: lobby (tables / shop / stats), action bar, and table HUD.

import * as THREE from 'three';
import { Panel, THEME } from './vr/panel.js';
import { TABLES, SHOP_ITEMS } from './economy/catalog.js';
import { formatChips, DAILY_BONUS, RESCUE_AMOUNT } from './economy/wallet.js';
import { HUMAN } from './app.js';
import { PLAYER_Z, DESKTOP_EYE_Y } from './vr/world.js';

const EYE = new THREE.Vector3(0, DESKTOP_EYE_Y, PLAYER_Z);

/** Turn a panel to face the seated player's eye without rolling it. */
function faceEye(mesh) {
  const d = EYE.clone().sub(mesh.position);
  const yaw = Math.atan2(d.x, d.z);
  const pitch = -Math.atan2(d.y, Math.hypot(d.x, d.z));
  mesh.rotation.set(pitch, yaw, 0, 'YXZ');
}

function fmtDuration(ms) {
  const s = Math.ceil(ms / 1000);
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  if (h > 0) return `${h}h ${m}m`;
  return `${m}m ${s % 60}s`;
}

export function createUI({ app, wallet, scene, sfx }) {
  // ---------------------------------------------------------------- Lobby
  const lobby = new Panel({
    width: 1.1,
    height: 0.64,
    ppm: 1200,
    draw(p) {
      const W = p.W;
      p.text('♠ VR HOLD’EM', 40, 60, { size: 54, bold: true, color: THEME.gold });
      p.text('Bank', W - 520, 42, { size: 26, color: THEME.dim });
      p.text(`${formatChips(wallet.chips)} chips`, W - 520, 84, { size: 44, bold: true, color: THEME.gold });

      const dailyIn = wallet.dailyAvailableIn();
      p.button('daily', W - 250, 26, 210, 90, dailyIn ? 'Daily bonus' : `+${formatChips(DAILY_BONUS)}`, {
        enabled: dailyIn === 0,
        color: THEME.green,
        size: 28,
        sublabel: dailyIn ? `in ${fmtDuration(dailyIn)}` : 'Claim daily!',
        onClick: () => app.claimDaily(),
      });

      const tabs = [
        ['tables', 'Tables'],
        ['shop', 'Shop'],
        ['stats', 'Stats'],
      ];
      tabs.forEach(([id, label], i) => {
        p.button(`tab-${id}`, 40 + i * 200, 140, 185, 64, label, {
          color: app.lobbyTab === id ? THEME.blue : THEME.button,
          onClick: () => {
            app.lobbyTab = id;
            p.invalidate();
          },
        });
      });

      const top = 230;
      if (app.lobbyTab === 'tables') drawTables(p, top);
      else if (app.lobbyTab === 'shop') drawShop(p, top);
      else drawStats(p, top);

      if (app.toast) p.text(app.toast.text, W / 2, p.H - 34, { size: 30, align: 'center', color: app.toast.color ?? THEME.text, bold: true });
    },
  });

  function drawTables(p, top) {
    const cw = 390;
    const gap = 25;
    TABLES.forEach((t, i) => {
      const x = 40 + i * (cw + gap);
      p.rect(x, top, cw, 380, 'rgba(255,255,255,0.05)', 20);
      p.text(t.name, x + 24, top + 45, { size: 36, bold: true });
      p.text(`Blinds ${formatChips(t.smallBlind)} / ${formatChips(t.bigBlind)}`, x + 24, top + 100, { size: 28, color: THEME.dim });
      p.text(`Buy-in ${formatChips(t.minBuyIn)} – ${formatChips(t.maxBuyIn)}`, x + 24, top + 145, { size: 28, color: THEME.dim });
      p.text(`${t.bots} opponents`, x + 24, top + 190, { size: 28, color: THEME.dim });
      const amt = wallet.buyInAmount(t);
      p.button(`join-${t.id}`, x + 24, top + 250, cw - 48, 100, amt ? 'Sit down' : 'Locked', {
        enabled: amt > 0,
        color: THEME.green,
        size: 34,
        sublabel: amt ? `Buy in ${formatChips(amt)}` : `Need ${formatChips(t.minBuyIn)}`,
        onClick: () => app.joinTable(t.id),
      });
    });
    if (wallet.rescueAvailable()) {
      p.button('rescue', 40, top + 395, 500, 70, `Broke? Get ${formatChips(RESCUE_AMOUNT)} free chips`, { color: '#8a5a12', size: 28, onClick: () => app.claimRescue() });
    } else if (wallet.chips < TABLES[0].minBuyIn && !wallet.state.seated) {
      p.text(`Free chips available in ${fmtDuration(wallet.rescueAvailableIn())}`, 40, top + 430, { size: 28, color: THEME.dim });
    }
  }

  function drawShop(p, top) {
    const groups = [
      ['felt', 'Table felt'],
      ['back', 'Card backs'],
    ];
    groups.forEach(([cat, label], gi) => {
      const y = top + gi * 215;
      p.text(label, 40, y + 18, { size: 28, color: THEME.dim, bold: true });
      SHOP_ITEMS.filter((it) => it.category === cat).forEach((it, i) => {
        const x = 40 + i * 248;
        const ty = y + 42;
        p.rect(x, ty, 232, 160, 'rgba(255,255,255,0.05)', 16);
        p.rect(x + 14, ty + 14, 56, 56, it.color, 10);
        if (it.accent) p.rect(x + 30, ty + 30, 24, 24, it.accent, 4);
        p.text(it.name, x + 82, ty + 30, { size: 24, bold: true, maxWidth: 140 });
        p.text(it.price ? formatChips(it.price) : 'Free', x + 82, ty + 60, { size: 22, color: THEME.gold });
        const owned = wallet.owns(it.id);
        const equipped = wallet.state.equipped[cat] === it.id;
        if (equipped) p.button(`eq-${it.id}`, x + 14, ty + 90, 204, 56, 'Equipped', { enabled: false, size: 24 });
        else if (owned) p.button(`eq-${it.id}`, x + 14, ty + 90, 204, 56, 'Equip', { color: THEME.blue, size: 24, onClick: () => app.equip(it.id) });
        else
          p.button(`buy-${it.id}`, x + 14, ty + 90, 204, 56, 'Buy', {
            enabled: wallet.chips >= it.price,
            color: THEME.green,
            size: 24,
            onClick: () => app.buy(it.id),
          });
      });
    });
  }

  function drawStats(p, top) {
    const s = wallet.state.stats;
    const rows = [
      ['Net worth', formatChips(wallet.netWorth)],
      ['Peak chips', formatChips(s.peakChips)],
      ['Hands played', s.handsPlayed.toLocaleString()],
      ['Hands won', `${s.handsWon.toLocaleString()}${s.handsPlayed ? ` (${Math.round((100 * s.handsWon) / s.handsPlayed)}%)` : ''}`],
      ['Biggest pot won', formatChips(s.biggestPot)],
      ['Items owned', `${wallet.state.owned.length} / ${SHOP_ITEMS.length}`],
    ];
    rows.forEach(([k, v], i) => {
      const y = top + 30 + i * 62;
      p.text(k, 60, y, { size: 32, color: THEME.dim });
      p.text(v, 640, y, { size: 34, bold: true, color: THEME.gold });
    });
  }

  lobby.mesh.position.set(0, 1.22, 0.3);
  faceEye(lobby.mesh);
  scene.add(lobby.mesh);

  // ---------------------------------------------------------------- Action bar
  const actions = new Panel({
    width: 0.58,
    height: 0.27,
    ppm: 1600,
    draw(p) {
      const W = p.W;
      const g = app.game;
      if (!g) return;
      const me = g.players[HUMAN];

      if (app.awaitingRebuy) {
        p.text('You’re out of chips!', W / 2, 70, { size: 46, bold: true, align: 'center', color: THEME.red });
        p.text(`Bank: ${formatChips(wallet.chips)}`, W / 2, 130, { size: 32, align: 'center', color: THEME.dim });
        p.button('rebuy', 40, 200, W / 2 - 60, 180, 'Rebuy', { color: THEME.green, size: 44, enabled: wallet.chips > 0, sublabel: formatChips(Math.min(app.table.maxBuyIn, wallet.chips)), onClick: () => app.rebuy() });
        p.button('leave2', W / 2 + 20, 200, W / 2 - 60, 180, 'Leave table', { color: THEME.button, size: 44, onClick: () => app.leaveTable() });
        return;
      }

      const l = app.legal();
      const hand = app.humanHandName();
      if (l) {
        p.text(l.toCall ? `Your turn · ${formatChips(l.toCall)} to call` : 'Your turn', 34, 50, { size: 38, bold: true, color: THEME.gold });
      } else {
        const actor = g.toAct >= 0 ? g.players[g.toAct] : null;
        const msg = !me.inHand ? 'Waiting for next hand…' : me.folded ? 'You folded' : actor ? `${actor.name} is thinking…` : '…';
        p.text(msg, 34, 50, { size: 34, color: THEME.dim });
      }
      if (hand) p.text(hand, W - 34, 50, { size: 34, bold: true, align: 'right', color: '#9fe3ff' });

      // Raise controls
      const ry = 100;
      const enabledRaise = !!l?.raise;
      p.button('minus', 34, ry, 90, 90, '−', { enabled: enabledRaise, size: 56, onClick: () => app.nudgeRaise(-1) });
      p.rect(134, ry, 250, 90, 'rgba(0,0,0,0.35)', 14);
      p.text(enabledRaise ? formatChips(app.raiseTo) : '—', 259, ry + 45, { size: 42, bold: true, align: 'center', color: enabledRaise ? THEME.gold : '#555d70' });
      p.button('plus', 394, ry, 90, 90, '+', { enabled: enabledRaise, size: 56, onClick: () => app.nudgeRaise(1) });
      p.button('half', 504, ry, 115, 90, '½ Pot', { enabled: enabledRaise, size: 28, onClick: () => app.potRaise(0.5) });
      p.button('pot', 629, ry, 105, 90, 'Pot', { enabled: enabledRaise, size: 28, onClick: () => app.potRaise(1) });
      p.button('max', 744, ry, 118, 90, 'All-in', { enabled: enabledRaise, size: 28, color: '#7a2330', onClick: () => app.setRaise(l.maxRaiseTo) });

      // Main actions
      const by = 215;
      const bw = (W - 34 * 2 - 20 * 2) / 3;
      const bh = 160;
      p.button('fold', 34, by, bw, bh, 'Fold', { enabled: !!l, color: THEME.red, size: 46, onClick: () => app.humanAct('fold') });
      p.button('call', 34 + bw + 20, by, bw, bh, l?.check ? 'Check' : 'Call', {
        enabled: !!l,
        color: THEME.blue,
        size: 46,
        sublabel: l?.call ? formatChips(l.toCall) + (l.toCall >= me.stack ? ' (all-in)' : '') : undefined,
        onClick: () => app.humanAct(l?.check ? 'check' : 'call'),
      });
      const allIn = enabledRaise && app.raiseTo >= l.maxRaiseTo;
      p.button('raise', 34 + (bw + 20) * 2, by, bw, bh, allIn ? 'All in' : l?.currentBet ? 'Raise' : 'Bet', {
        enabled: enabledRaise,
        color: THEME.green,
        size: 46,
        sublabel: enabledRaise ? `to ${formatChips(app.raiseTo)}` : undefined,
        onClick: () => app.humanAct('raise'),
      });
    },
  });
  actions.mesh.position.set(0.46, 0.95, 0.8);
  faceEye(actions.mesh);
  scene.add(actions.mesh);

  // ---------------------------------------------------------------- HUD
  const hud = new Panel({
    width: 0.5,
    height: 0.27,
    ppm: 1600,
    draw(p) {
      const W = p.W;
      const g = app.game;
      const t = app.table;
      if (!g || !t) return;
      const me = g.players[HUMAN];
      p.text(t.name, 30, 40, { size: 32, bold: true, color: THEME.gold });
      p.text(`Blinds ${formatChips(t.smallBlind)}/${formatChips(t.bigBlind)}`, W - 30, 40, { size: 26, align: 'right', color: THEME.dim });
      p.text('Stack', 30, 88, { size: 24, color: THEME.dim });
      p.text(formatChips(me.stack), 30, 124, { size: 38, bold: true });
      p.text('Bank', 300, 88, { size: 24, color: THEME.dim });
      p.text(formatChips(wallet.chips), 300, 124, { size: 38, bold: true });

      p.rect(24, 158, W - 48, 150, 'rgba(0,0,0,0.3)', 12);
      app.log.slice(-5).forEach((line, i) => p.text(line, 40, 180 + i * 28, { size: 22, color: i === Math.min(4, app.log.length - 1) ? THEME.text : THEME.dim, maxWidth: W - 80 }));

      const bw = (W - 30 * 2 - 15 * 2) / 3;
      p.button('leave', 30, 325, bw, 84, app.leaveAfterHand ? 'Leaving…' : 'Leave', {
        color: app.leaveAfterHand ? '#8a5a12' : THEME.button,
        size: 28,
        onClick: () => app.leaveTable(),
      });
      p.button('topup', 30 + bw + 15, 325, bw, 84, app.topUpPending ? 'Top-up set' : 'Top up', {
        enabled: me.stack < t.maxBuyIn && wallet.chips > 0,
        color: app.topUpPending ? '#8a5a12' : THEME.button,
        size: 28,
        onClick: () => app.toggleTopUp(),
      });
      p.button('sound', 30 + (bw + 15) * 2, 325, bw, 84, sfx.muted ? 'Sound off' : 'Sound on', {
        size: 28,
        onClick: () => {
          sfx.muted = !sfx.muted;
          p.invalidate();
        },
      });
      if (app.toast) {
        p.rect(24, 158, W - 48, 50, 'rgba(0,0,0,0.85)', 12);
        p.text(app.toast.text, W / 2, 183, { size: 24, bold: true, align: 'center', color: app.toast.color ?? THEME.text, maxWidth: W - 70 });
      }
    },
  });
  hud.mesh.position.set(-0.44, 0.95, 0.8);
  faceEye(hud.mesh);
  scene.add(hud.mesh);

  const panels = [lobby, actions, hud];
  const refresh = () => {
    lobby.mesh.visible = app.mode === 'lobby';
    actions.mesh.visible = hud.mesh.visible = app.mode === 'table';
    for (const p of panels) p.invalidate();
  };
  app.onChange(refresh);
  refresh();

  // Countdown timers in the lobby need a periodic redraw.
  setInterval(() => app.mode === 'lobby' && lobby.invalidate(), 1000);

  return { panels, lobby, actions, hud };
}
