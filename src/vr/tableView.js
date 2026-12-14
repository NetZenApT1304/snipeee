// Everything on and around the 6-max table: felt, cards, chips, avatars,
// nameplates (frames, titles, ranks), emotes, win effects, banners and timers.
// render(snapshot) sets targets; update(dt) animates toward them.

import * as THREE from 'three';
import { FELT_Y } from './world.js';
import { cardFaceTexture, cardBackTexture, chipMaterials, DENOMS, drawFelt, glyphTexture, CanvasSprite } from './textures.js';
import { cardToString, sameCard } from '../poker/cards.js';
import { getItem, DEFAULTS } from '../shared/catalog.js';
import { Config } from '../shared/config.js';
import { commas, short, ordinal } from '../shared/format.js';
import { C, rr, drawAvatar, drawFrameRing, FONT, alpha, goldText } from '../ui/art.js';

const RX = 1.25;
const RZ = 0.78;
const SEATS = Config.MaxSeats;
const CARD_W = 0.09;
const CARD_H = 0.126;
const CHIP_R = 0.019;
const CHIP_H = 0.0036;
const DECK_POS = new THREE.Vector3(0, FELT_Y + 0.02, -0.5);
const POT_POS = new THREE.Vector3(0, FELT_Y, -0.22);
const SKIN = ['#f1c27d', '#e0ac69', '#c68642', '#8d5524', '#ffdbac'];

// Seat 0 (you) at the front; seats 1..5 spread around the far side.
export function seatAngle(i) {
  if (i === 0) return 0;
  const spread = 0.74;
  const start = Math.PI * (1 - spread);
  return start + ((i - 1) / (SEATS - 2)) * Math.PI * 2 * spread;
}
function seatPoint(i, scale, y = FELT_Y) {
  const a = seatAngle(i);
  return new THREE.Vector3(-Math.sin(a) * RX * scale, y, Math.cos(a) * RZ * scale);
}
function seatTangent(i) {
  const a = seatAngle(i);
  return new THREE.Vector3(Math.cos(a), 0, Math.sin(a));
}

function actionText(a) {
  if (!a) return '';
  return { fold: 'FOLD', check: 'CHECK', call: `CALL ${short(a.amount)}`, raise: `RAISE ${short(a.amount)}`, allin: 'ALL IN!', blind: `BLIND ${short(a.amount)}` }[a.type] ?? '';
}

export class TableView {
  constructor(scene, { fourColor = () => false } = {}) {
    this.scene = scene;
    this.fourColor = fourColor;
    this.root = new THREE.Group();
    scene.add(this.root);
    this.slots = new Map();
    this.seats = [];
    this.flying = [];
    this.particles = [];
    this.time = 0;
    this.session = null;
    this.lastSnap = null;
    this.chipGeo = new THREE.CylinderGeometry(CHIP_R, CHIP_R, CHIP_H, 24);
    this.cardGeo = new THREE.PlaneGeometry(CARD_W, CARD_H);
    this.buildTable();

    this.potStack = this.makeStackHolder(POT_POS);
    this.potLabel = new CanvasSprite({ width: 0.36, height: 0.09, px: 400 });
    this.potLabel.position.set(0, FELT_Y + 0.17, -0.22);
    this.potLabel.visible = false;
    this.root.add(this.potLabel);

    this.banner = new CanvasSprite({ width: 1.0, height: 0.28, px: 1000 });
    this.banner.position.set(0, FELT_Y + 0.5, -0.15);
    this.banner.visible = false;
    this.root.add(this.banner);

    this.youBubble = new CanvasSprite({ width: 0.34, height: 0.12, px: 400 });
    this.youBubble.position.set(0, FELT_Y + 0.28, 0.42);
    this.youBubble.visible = false;
    this.root.add(this.youBubble);

    const dTop = document.createElement('canvas');
    dTop.width = dTop.height = 128;
    const dc = dTop.getContext('2d');
    dc.fillStyle = '#f5f5f5';
    dc.fillRect(0, 0, 128, 128);
    dc.fillStyle = '#111';
    dc.font = `900 70px ${FONT}`;
    dc.textAlign = 'center';
    dc.textBaseline = 'middle';
    dc.fillText('D', 64, 68);
    const dTex = new THREE.CanvasTexture(dTop);
    dTex.colorSpace = THREE.SRGBColorSpace;
    const white = new THREE.MeshStandardMaterial({ color: '#dddddd' });
    this.dealerButton = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.008, 32), [white, new THREE.MeshStandardMaterial({ map: dTex }), white]);
    this.dealerButton.visible = false;
    this.dealerTarget = new THREE.Vector3();
    this.root.add(this.dealerButton);

    this.timerRing = new THREE.Mesh(new THREE.RingGeometry(0.115, 0.13, 48), new THREE.MeshBasicMaterial({ color: C.Gold, transparent: true, opacity: 0.95, side: THREE.DoubleSide }));
    this.timerRing.rotation.x = -Math.PI / 2;
    this.timerRing.visible = false;
    this.root.add(this.timerRing);
  }

  // ---------------------------------------------------------------- table
  buildTable() {
    const S = 1024;
    this.feltCanvas = document.createElement('canvas');
    this.feltCanvas.width = this.feltCanvas.height = S;
    this.feltTex = new THREE.CanvasTexture(this.feltCanvas);
    this.feltTex.colorSpace = THREE.SRGBColorSpace;
    this.feltTex.anisotropy = 8;
    this.railMat = new THREE.MeshStandardMaterial({ color: '#462819', roughness: 0.35 });
    this.woodMat = new THREE.MeshStandardMaterial({ color: '#3a2214', roughness: 0.45, metalness: 0.1 });
    this.accentMat = new THREE.MeshStandardMaterial({ color: '#c89650', roughness: 0.3, metalness: 0.6 });
    this.glowMat = new THREE.MeshBasicMaterial({ color: '#00f0ff', transparent: true, opacity: 0.9 });
    const feltMat = new THREE.MeshStandardMaterial({ map: this.feltTex, roughness: 0.95 });

    const felt = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 0.04, 96), [this.woodMat, feltMat, this.woodMat]);
    felt.scale.set(RX, 1, RZ);
    felt.position.y = FELT_Y - 0.02;
    const apron = new THREE.Mesh(new THREE.CylinderGeometry(1, 0.96, 0.1, 96), this.woodMat);
    apron.scale.set(RX + 0.05, 1, RZ + 0.05);
    apron.position.y = FELT_Y - 0.07;
    const rail = new THREE.Mesh(new THREE.TorusGeometry(1, 0.055, 16, 128), this.railMat);
    rail.rotation.x = Math.PI / 2;
    rail.scale.set(RX + 0.03, RZ + 0.03, 1);
    rail.position.y = FELT_Y + 0.01;
    const accent = new THREE.Mesh(new THREE.TorusGeometry(1, 0.006, 8, 128), this.accentMat);
    accent.rotation.x = Math.PI / 2;
    accent.scale.set(RX - 0.03, RZ - 0.03, 1);
    accent.position.y = FELT_Y + 0.035;
    this.glow = new THREE.Mesh(new THREE.TorusGeometry(1, 0.008, 8, 128), this.glowMat);
    this.glow.rotation.x = Math.PI / 2;
    this.glow.scale.set(RX + 0.09, RZ + 0.09, 1);
    this.glow.position.y = FELT_Y + 0.02;
    this.glowLight = new THREE.PointLight('#00f0ff', 0, 3, 2);
    this.glowLight.position.set(0, FELT_Y + 0.3, 0);
    const pedestal = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.4, FELT_Y - 0.1, 32), this.woodMat);
    pedestal.position.y = (FELT_Y - 0.1) / 2;
    this.root.add(felt, apron, rail, accent, this.glow, this.glowLight, pedestal);
    this.setFelt(getItem(DEFAULTS.Felt));
  }

  setFelt(item) {
    const d = item.Data;
    drawFelt(this.feltCanvas.getContext('2d'), this.feltCanvas.width, item);
    this.feltTex.needsUpdate = true;
    this.railMat.color.set(d.Rail);
    this.accentMat.color.set(d.RailAccent);
    this.glow.visible = !!d.Glow;
    if (d.Glow) {
      this.glowMat.color.set(d.Glow);
      this.glowLight.color.set(d.Glow);
    }
    this.glowLight.intensity = d.Glow ? 1.2 : 0;
  }

  refreshCards() {
    for (const slot of this.slots.values()) slot.cardKey = null;
    if (this.lastSnap) this.render(this.lastSnap, this.lastOpts);
  }

  // ---------------------------------------------------------------- seats
  setupSeats(session, keepCards = false) {
    this.session = session;
    for (const s of this.seats) this.root.remove(s.group);
    this.seats = [];
    if (!keepCards) for (const slot of this.slots.values()) slot.group.visible = false;
    session.game.players.forEach((p, i) => {
      const group = new THREE.Group();
      const seat = { group, avatar: null, plate: null, bubble: null, empty: p.empty, playerId: p.id };
      seat.betStack = this.makeStackHolder(seatPoint(i, 0.5), group);
      seat.stack = this.makeStackHolder(seatPoint(i, 0.84).add(seatTangent(i).multiplyScalar(i === 0 ? 0.24 : -0.2)), group);
      if (i !== 0) {
        const pos = seatPoint(i, 1.4, 0);
        if (p.empty) {
          const open = new CanvasSprite({ width: 0.34, height: 0.1, px: 340 });
          open.position.copy(seatPoint(i, 0.74, FELT_Y + 0.06));
          open.paint('open', (ctx, w, h) => {
            ctx.fillStyle = 'rgba(0,0,0,0.35)';
            rr(ctx, 4, 4, w - 8, h - 8, h / 2);
            ctx.fill();
            ctx.strokeStyle = 'rgba(255,255,255,0.25)';
            ctx.setLineDash([10, 8]);
            ctx.lineWidth = 3;
            ctx.stroke();
            ctx.fillStyle = 'rgba(255,255,255,0.55)';
            ctx.font = `900 34px ${FONT}`;
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillText('OPEN SEAT', w / 2, h / 2 + 2);
          });
          group.add(open);
        } else {
          seat.avatar = this.makeAvatar(i, p);
          seat.avatar.position.copy(pos);
          seat.avatar.rotation.y = Math.PI - seatAngle(i);
          group.add(seat.avatar);
          seat.plate = new CanvasSprite({ width: 0.74, height: 0.3, px: 620 });
          seat.plate.position.set(pos.x, 1.78, pos.z);
          group.add(seat.plate);
          seat.bubble = new CanvasSprite({ width: 0.4, height: 0.14, px: 400 });
          seat.bubble.position.set(pos.x, 2.0, pos.z);
          seat.bubble.visible = false;
          group.add(seat.bubble);
        }
      }
      this.root.add(group);
      this.seats.push(seat);
    });
    if (this.lastSnap) this.render(session.game.snapshot(), this.lastOpts);
  }

  makeAvatar(i, p) {
    const g = new THREE.Group();
    const color = p.meta.color ?? '#488eff';
    const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.17, 0.32, 6, 16), new THREE.MeshStandardMaterial({ color, roughness: 0.7 }));
    body.position.y = 0.98;
    body.scale.z = 0.75;
    const headMat = new THREE.MeshStandardMaterial({ color: SKIN[(p.name.length * 3 + i) % SKIN.length], roughness: 0.8 });
    const head = new THREE.Mesh(new THREE.SphereGeometry(0.115, 24, 16), headMat);
    head.position.y = 1.38;
    const eyeMat = new THREE.MeshBasicMaterial({ color: '#111' });
    for (const dx of [-0.04, 0.04]) {
      const eye = new THREE.Mesh(new THREE.SphereGeometry(0.015, 8, 6), eyeMat);
      eye.position.set(dx, 0.02, 0.105);
      head.add(eye);
    }
    const style = p.meta.style ?? '';
    if (['Rock', 'TAG', 'Solid'].includes(style)) {
      const shades = new THREE.Mesh(new THREE.BoxGeometry(0.15, 0.035, 0.02), new THREE.MeshStandardMaterial({ color: '#050505', metalness: 0.8, roughness: 0.2 }));
      shades.position.set(0, 0.025, 0.105);
      head.add(shades);
    } else {
      const cap = new THREE.Mesh(new THREE.SphereGeometry(0.12, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshStandardMaterial({ color: '#222' }));
      cap.position.y = 0.02;
      const visor = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.09, 0.01, 16, 1, false, -Math.PI / 2, Math.PI), new THREE.MeshStandardMaterial({ color, transparent: true, opacity: 0.85 }));
      visor.position.set(0, 0.03, 0.07);
      head.add(cap, visor);
    }
    // Avatar frame: a ring behind the head in the frame's colours (crown for Inferno).
    const frame = getItem(p.meta.cosmetics?.Frame ?? DEFAULTS.Frame);
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.17, 0.004 + frame.Data.Thickness * 0.0016, 8, 48), new THREE.MeshBasicMaterial({ color: frame.Data.Colors[0] }));
    ring.position.set(0, 1.38, -0.05);
    g.userData.ring = ring;
    g.userData.frame = frame;
    if (frame.Data.Crown) {
      const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.06, 0.06, 5, 1, true), new THREE.MeshStandardMaterial({ color: '#ffcf3a', metalness: 0.8, roughness: 0.25, side: THREE.DoubleSide }));
      crown.position.y = 0.14;
      head.add(crown);
    }
    const chairMat = new THREE.MeshStandardMaterial({ color: '#3a1f12', roughness: 0.6 });
    const seatMesh = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.06, 0.45), chairMat);
    seatMesh.position.y = 0.58;
    const back = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.6, 0.06), chairMat);
    back.position.set(0, 0.9, -0.24);
    const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.12, 0.56, 12), chairMat);
    leg.position.y = 0.28;
    g.add(body, head, ring, seatMesh, back, leg);
    g.userData.head = head;
    g.userData.mats = [body.material, headMat];
    return g;
  }

  // ---------------------------------------------------------------- chips
  makeStackHolder(pos, parent = this.root) {
    const group = new THREE.Group();
    group.position.copy(pos);
    parent.add(group);
    return { group, amount: -1, setId: null };
  }

  setStack(holder, amount, setItem) {
    if (holder.amount === amount && holder.setId === setItem.Id) return;
    holder.amount = amount;
    holder.setId = setItem.Id;
    holder.group.clear();
    if (amount <= 0) return;
    let rest = amount;
    const columns = [];
    DENOMS.forEach((d, di) => {
      let count = Math.floor(rest / d.value);
      rest -= count * d.value;
      while (count > 0) {
        const h = Math.min(count, 12);
        columns.push({ di, count: h });
        count -= h;
      }
    });
    const offsets = [[0, 0], [1, 0], [0.5, 0.87], [-0.5, 0.87], [-1, 0], [-0.5, -0.87], [0.5, -0.87]];
    columns.slice(0, 7).forEach((col, ci) => {
      const [ox, oz] = offsets[ci];
      const mats = chipMaterials(setItem, col.di);
      for (let k = 0; k < col.count; k++) {
        const chip = new THREE.Mesh(this.chipGeo, mats);
        chip.position.set(ox * CHIP_R * 2.15 + Math.sin(k * 7.1) * 0.0008, CHIP_H * (k + 0.5) + 0.001, oz * CHIP_R * 2.15);
        chip.rotation.y = k * 1.3;
        holder.group.add(chip);
      }
    });
  }

  /** Move a holder's chips to a world position (bets into the pot, pot to the winner). */
  flyChips(holder, to) {
    if (holder.group.children.length === 0) return;
    const g = new THREE.Group();
    const from = new THREE.Vector3();
    holder.group.getWorldPosition(from);
    g.position.copy(from);
    for (const c of [...holder.group.children]) g.add(c);
    holder.amount = 0;
    this.root.add(g);
    this.flying.push({ g, from, to: to.clone(), t: 0 });
  }

  chipSetFor(seat, snap) {
    const p = snap.players[seat];
    const id = seat === 0 ? this.session?.profile.equipped('ChipSet') : p?.meta?.cosmetics?.ChipSet;
    return getItem(id ?? DEFAULTS.ChipSet);
  }

  // ---------------------------------------------------------------- cards
  getSlot(key) {
    let slot = this.slots.get(key);
    if (!slot) {
      const group = new THREE.Group();
      const front = new THREE.Mesh(this.cardGeo, new THREE.MeshStandardMaterial({ roughness: 0.55 }));
      const back = new THREE.Mesh(this.cardGeo, new THREE.MeshStandardMaterial({ roughness: 0.55 }));
      back.rotation.y = Math.PI;
      group.add(front, back);
      group.visible = false;
      this.root.add(group);
      slot = { group, front, back, cardKey: null, backId: null, targetPos: new THREE.Vector3(), targetQuat: new THREE.Quaternion() };
      this.slots.set(key, slot);
    }
    return slot;
  }

  setCard(key, card, pos, euler, backItem, highlight = 0, scale = 1) {
    const slot = this.getSlot(key);
    slot.group.scale.setScalar(scale);
    if (!card) {
      slot.group.visible = false;
      slot.cardKey = null;
      return;
    }
    const four = this.fourColor();
    const k = cardToString(card) + (four ? '4' : '2');
    if (!slot.group.visible || slot.cardKey !== k) {
      const fresh = !slot.group.visible || slot.cardKey?.slice(0, 2) !== k.slice(0, 2);
      slot.cardKey = k;
      slot.front.material.map = cardFaceTexture(card, four);
      slot.front.material.needsUpdate = true;
      if (fresh) {
        slot.group.visible = true;
        slot.group.position.copy(DECK_POS);
        slot.group.quaternion.setFromEuler(new THREE.Euler(Math.PI / 2, 0, 0));
        this.onDeal?.();
      }
    }
    if (backItem && slot.backId !== backItem.Id) {
      slot.backId = backItem.Id;
      slot.back.material.map = cardBackTexture(backItem);
      slot.back.material.needsUpdate = true;
    }
    // Winner highlight: winning cards lift and glow; others dim.
    const lift = highlight > 0 ? 0.012 : 0;
    slot.targetPos.copy(pos).y += lift;
    slot.targetQuat.setFromEuler(euler);
    slot.front.material.emissive.set(highlight > 0 ? '#5a4200' : '#000000');
    slot.front.material.color.set(highlight < 0 ? '#777777' : '#ffffff');
  }

  hideAllCards() {
    for (const slot of this.slots.values()) {
      slot.group.visible = false;
      slot.cardKey = null;
    }
  }

  // ---------------------------------------------------------------- render a snapshot
  render(snap, opts = {}) {
    const { reveal = false } = opts;
    const prev = this.lastSnap;
    this.lastSnap = snap;
    this.lastOpts = opts;
    if (opts.session) this.session = opts.session;
    const session = this.session;
    const results = snap.results;
    const winningCards = reveal && session?.banner?.cards?.length ? session.banner.cards : null;
    const hl = (c) => (winningCards ? (winningCards.some((w) => sameCard(w, c)) ? 1 : -1) : 0);

    for (let k = 0; k < 5; k++) {
      const pos = new THREE.Vector3((k - 2) * (CARD_W * 1.35 + 0.016), FELT_Y + 0.002 + k * 0.0002, 0.02);
      const c = snap.board[k];
      this.setCard(`b${k}`, c, pos, new THREE.Euler(-Math.PI / 2, 0, 0), null, c ? hl(c) : 0, 1.35);
    }

    snap.players.forEach((p, i) => {
      const seat = this.seats[i];
      if (!seat) return;
      const live = p.inHand && !p.folded;
      const a = seatAngle(i);
      const t = seatTangent(i);
      const backItem = getItem(i === 0 ? session?.profile.equipped('CardBack') ?? DEFAULTS.CardBack : p.meta?.cosmetics?.CardBack ?? DEFAULTS.CardBack);
      for (let c = 0; c < 2; c++) {
        const key = `h${i}-${c}`;
        if (!live || !p.hole[c]) {
          this.setCard(key, null);
          continue;
        }
        if (i === 0) {
          const pos = new THREE.Vector3((c - 0.5) * 0.085, FELT_Y + 0.07, 0.5);
          this.setCard(key, p.hole[c], pos, new THREE.Euler(-0.75, 0, (0.5 - c) * 0.12, 'XYZ'), backItem, hl(p.hole[c]));
        } else {
          const pos = seatPoint(i, 0.74, FELT_Y + 0.003 + c * 0.0004).add(t.clone().multiplyScalar((c - 0.5) * 0.07));
          this.setCard(key, p.hole[c], pos, new THREE.Euler(reveal ? -Math.PI / 2 : Math.PI / 2, -a, (c - 0.5) * 0.15, 'YXZ'), backItem, reveal ? hl(p.hole[c]) : 0);
        }
      }

      // Bets fly into the pot when a street ends.
      const set = this.chipSetFor(i, snap);
      if (prev && seat.betStack.amount > 0 && p.bet === 0 && snap.handNumber === prev.handNumber) this.flyChips(seat.betStack, POT_POS);
      this.setStack(seat.betStack, p.bet, set);
      this.setStack(seat.stack, p.stack, set);

      if (seat.plate) this.paintPlate(i, p, snap, results);
      if (seat.avatar) {
        const dim = p.folded || p.meta?.eliminated || p.sittingOut;
        for (const m of seat.avatar.userData.mats) {
          m.transparent = dim;
          m.opacity = dim ? 0.45 : 1;
        }
      }
    });

    // Pot: at hand end it flies to the winner(s).
    const potSet = getItem(session?.profile.equipped('ChipSet') ?? DEFAULTS.ChipSet);
    if (snap.phase === 'complete' && results && this.potStack.amount > 0) {
      const winner = Number(Object.keys(results.winnings)[0]);
      this.flyChips(this.potStack, winner === 0 ? new THREE.Vector3(0.2, FELT_Y, 0.62) : seatPoint(winner, 0.84));
    }
    this.setStack(this.potStack, snap.phase === 'complete' ? 0 : snap.collectedPot, potSet);
    const potShown = snap.phase !== 'complete' && snap.pot > 0;
    this.potLabel.visible = potShown;
    if (potShown)
      this.potLabel.paint(`pot${snap.pot}`, (ctx, w, h) => {
        ctx.fillStyle = 'rgba(0,0,0,0.6)';
        rr(ctx, 4, 4, w - 8, h - 8, h / 2);
        ctx.fill();
        ctx.fillStyle = C.Gold;
        ctx.font = `900 46px ${FONT}`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(`POT ${commas(snap.pot)}`, w / 2, h / 2 + 2);
      });

    if (snap.dealer >= 0) {
      this.dealerButton.visible = true;
      this.dealerTarget.copy(seatPoint(snap.dealer, 0.64, FELT_Y + 0.004)).add(seatTangent(snap.dealer).multiplyScalar(-0.2));
      if (this.dealerButton.position.lengthSq() === 0) this.dealerButton.position.copy(this.dealerTarget);
    }
    this.toAct = snap.toAct;
    this.paintBanner(snap);
  }

  paintPlate(i, p, snap, results) {
    const seat = this.seats[i];
    const active = snap.toAct === i;
    const won = results?.winnings?.[i];
    const frame = getItem(p.meta?.cosmetics?.Frame ?? DEFAULTS.Frame);
    const title = getItem(p.meta?.cosmetics?.Title ?? DEFAULTS.Title);
    let status = actionText(p.lastAction);
    let statusColor = '#cfd8ea';
    if (won) {
      status = `WINS ${short(won)}${results.showdown && results.hands[i] ? ' • ' + results.hands[i].name : ''}`;
      statusColor = '#7dff9b';
    } else if (results?.showdown && p.inHand && !p.folded && results.hands[i]) status = results.hands[i].name;
    if (p.meta?.eliminated) [status, statusColor] = [`BUSTED • ${ordinal(p.meta.place)}`, '#ff8a8a'];
    else if (p.sittingOut) status = 'SITTING OUT';
    else if (p.lastAction?.type === 'allin') statusColor = '#ff7a7a';
    else if (p.folded) statusColor = '#8a90a0';
    const spin = frame.Data.Spin ? Math.floor(this.time * 8) : 0;
    const key = [p.name, p.stack, status, active, !!won, p.folded, spin, p.meta?.rank].join('|');
    seat.plate.paint(key, (ctx, w, h) => {
      ctx.fillStyle = p.folded || p.meta?.eliminated ? 'rgba(14,16,26,0.7)' : 'rgba(12,15,28,0.9)';
      rr(ctx, 6, 6, w - 12, h - 12, 34);
      ctx.fill();
      ctx.strokeStyle = won ? '#7dff9b' : active ? C.Gold : 'rgba(255,255,255,0.18)';
      ctx.lineWidth = active || won ? 8 : 3;
      ctx.stroke();
      drawAvatar(ctx, 96, h / 2, 62, p.meta?.color ?? C.Blue, p.name[0]?.toUpperCase() ?? '?');
      drawFrameRing(ctx, frame, 96, h / 2, 68, this.time);
      ctx.textAlign = 'left';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = C.Text;
      ctx.font = `900 48px ${FONT}`;
      ctx.fillText(p.name, 186, 50, w - 210);
      const d = title.Data;
      ctx.font = `800 30px ${FONT}`;
      const tw = ctx.measureText(d.Text).width;
      const g = ctx.createLinearGradient(186, 0, 186 + tw, 0);
      g.addColorStop(0, d.Color1);
      g.addColorStop(1, d.Color2);
      ctx.fillStyle = g;
      ctx.fillText(p.meta?.rank && this.session?.mode === 'ranked' ? `${d.Text}  •  ${p.meta.rank}` : d.Text, 186, 94, w - 210);
      ctx.fillStyle = C.Gold;
      ctx.font = `900 46px ${FONT}`;
      ctx.fillText(`◆ ${commas(p.stack)}`, 186, 140);
      ctx.fillStyle = statusColor;
      ctx.font = `900 36px ${FONT}`;
      ctx.fillText(status, 186, 192, w - 210);
    });
  }

  paintBanner(snap) {
    const b = this.session?.banner;
    const show = snap.phase === 'complete' && b;
    this.banner.visible = !!show;
    if (!show) return;
    this.banner.paint(`${b.title}|${b.sub}`, (ctx, w, h) => {
      const g = ctx.createLinearGradient(0, 0, w, 0);
      g.addColorStop(0, 'rgba(0,0,0,0)');
      g.addColorStop(0.2, b.you ? 'rgba(90,60,0,0.85)' : 'rgba(10,14,30,0.85)');
      g.addColorStop(0.8, b.you ? 'rgba(90,60,0,0.85)' : 'rgba(10,14,30,0.85)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = g;
      ctx.fillRect(0, 20, w, h - 40);
      goldText(ctx, b.title, w / 2, h * 0.55, 96, { align: 'center', colors: b.you ? undefined : ['#ffffff', '#e8ecff', '#b8c0e0'], outline: 'rgba(0,0,0,0.7)' });
      ctx.fillStyle = C.Text;
      ctx.font = `800 40px ${FONT}`;
      ctx.textAlign = 'center';
      ctx.fillText(b.sub, w / 2, h * 0.84);
    });
  }

  // ---------------------------------------------------------------- emotes & effects
  emote(seat, item) {
    const d = item.Data;
    const sprite = seat === 0 ? this.youBubble : this.seats[seat]?.bubble;
    if (!sprite) return;
    sprite.visible = true;
    sprite.userData.until = this.time + 3;
    sprite.userData.pop = 0;
    sprite.paint(item.Id + this.time, (ctx, w, h) => {
      ctx.fillStyle = '#ffffff';
      rr(ctx, 6, 6, w - 12, h - 30, 40);
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(w / 2 - 18, h - 26);
      ctx.lineTo(w / 2, h - 4);
      ctx.lineTo(w / 2 + 18, h - 26);
      ctx.fill();
      ctx.font = `64px serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(d.Icon, 70, (h - 24) / 2 + 4);
      ctx.fillStyle = '#141830';
      ctx.font = `900 40px ${FONT}`;
      ctx.textAlign = 'left';
      ctx.fillText(d.Text, 120, (h - 24) / 2 + 2, w - 140);
    });
  }

  winEffect(seat, item) {
    const d = item.Data;
    const origin = seat === 0 ? new THREE.Vector3(0, FELT_Y + 0.1, 0.45) : seatPoint(seat, 1.2, 1.35);
    const scale = d.Spread / 1000; // Roblox pixels -> metres (roughly)
    for (let i = 0; i < d.Count; i++) {
      const mat = new THREE.SpriteMaterial({ map: glyphTexture(d.Symbols[i % d.Symbols.length], d.Colors[i % d.Colors.length]), transparent: true, depthWrite: false });
      const s = new THREE.Sprite(mat);
      const size = (d.Rain ? 0.07 : 0.035) + Math.random() * 0.035;
      s.scale.set(size, size, 1);
      let vel;
      if (d.Rain) {
        s.position.set((Math.random() - 0.5) * 2.2, FELT_Y + 1.4 + Math.random() * 0.6, (Math.random() - 0.5) * 1.4);
        vel = new THREE.Vector3(0, -0.3 - Math.random() * 0.4, 0);
      } else {
        s.position.copy(origin);
        const a = Math.random() * Math.PI * 2;
        const up = 0.8 + Math.random() * 1.2;
        vel = new THREE.Vector3(Math.cos(a) * scale * 3, up * (0.6 + scale), Math.sin(a) * scale * 3);
      }
      this.root.add(s);
      this.particles.push({ s, vel, life: d.Rain ? 3.2 : 2.2, age: 0, gravity: d.Rain ? 0.2 : 2.4, spin: (Math.random() - 0.5) * 6 });
    }
  }

  clearTable() {
    this.hideAllCards();
    for (const s of this.seats) this.root.remove(s.group);
    this.seats = [];
    this.potStack.group.clear();
    this.potStack.amount = 0;
    this.potLabel.visible = false;
    this.banner.visible = false;
    this.youBubble.visible = false;
    this.dealerButton.visible = false;
    this.timerRing.visible = false;
    this.session = null;
    this.lastSnap = null;
    for (const f of this.flying) this.root.remove(f.g);
    this.flying = [];
  }

  update(dt) {
    this.time += dt;
    const k = 1 - Math.exp(-dt * 9);
    for (const slot of this.slots.values()) {
      if (!slot.group.visible) continue;
      slot.group.position.lerp(slot.targetPos, k);
      slot.group.quaternion.slerp(slot.targetQuat, k);
    }
    this.dealerButton.position.lerp(this.dealerTarget, k);

    // The session sets its banner just after the hand-end snapshot is drawn:
    // redraw once it appears so the winning five cards light up.
    const banner = this.session?.banner ?? null;
    if (banner !== this.lastBanner) {
      this.lastBanner = banner;
      if (this.lastSnap) this.render(this.lastSnap, this.lastOpts);
    }

    // Flying chips
    this.flying = this.flying.filter((f) => {
      f.t += dt / 0.45;
      const e = Math.min(1, f.t);
      f.g.position.lerpVectors(f.from, f.to, e * e * (3 - 2 * e));
      f.g.position.y += Math.sin(e * Math.PI) * 0.08;
      if (f.t >= 1) {
        this.root.remove(f.g);
        return false;
      }
      return true;
    });

    // Particles
    this.particles = this.particles.filter((pt) => {
      pt.age += dt;
      pt.vel.y -= pt.gravity * dt;
      pt.s.position.addScaledVector(pt.vel, dt);
      pt.s.material.rotation += pt.spin * dt;
      pt.s.material.opacity = Math.min(1, (pt.life - pt.age) * 2);
      if (pt.age >= pt.life) {
        this.root.remove(pt.s);
        pt.s.material.dispose();
        return false;
      }
      return true;
    });

    // Turn timer ring + nameplate refresh for spinning frames
    const s = this.session;
    if (s && this.toAct >= 0 && s.game.isBetting) {
      this.timerRing.visible = true;
      const human = this.toAct === 0;
      const p = human ? new THREE.Vector3(0, FELT_Y + 0.004, 0.52) : seatPoint(this.toAct, 0.74, FELT_Y + 0.004);
      this.timerRing.position.copy(p);
      const frac = human ? s.timeLeft() / s.turnTime : 1;
      const theta = Math.max(0.01, frac * Math.PI * 2);
      if (Math.abs((this.timerRing.userData.theta ?? 0) - theta) > 0.02) {
        this.timerRing.geometry.dispose();
        this.timerRing.geometry = new THREE.RingGeometry(0.115, 0.13, 48, 1, Math.PI / 2, theta);
        this.timerRing.userData.theta = theta;
      }
      this.timerRing.material.color.set(human && s.timeLeft() <= 5 ? C.Red : C.Gold);
      this.timerRing.material.opacity = human ? 0.95 : 0.55 + Math.sin(this.time * 6) * 0.3;
    } else this.timerRing.visible = false;

    this.seats.forEach((seat, i) => {
      if (seat.avatar) {
        seat.avatar.userData.head.position.y = 1.38 + Math.sin(this.time * 1.6 + i) * 0.006;
        if (seat.avatar.userData.frame.Data.Spin) {
          const cols = seat.avatar.userData.frame.Data.Colors;
          seat.avatar.userData.ring.material.color.set(cols[Math.floor(this.time * 3) % cols.length]);
        }
      }
      for (const b of [seat.bubble]) if (b?.visible && this.time > b.userData.until) b.visible = false;
      if (seat.plate && this.lastSnap && getItem(this.lastSnap.players[i]?.meta?.cosmetics?.Frame ?? DEFAULTS.Frame).Data.Spin) {
        this.paintPlate(i, this.lastSnap.players[i], this.lastSnap, this.lastSnap.results);
      }
    });
    if (this.youBubble.visible && this.time > this.youBubble.userData.until) this.youBubble.visible = false;
  }
}
