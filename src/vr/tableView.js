// Everything on and around the poker table: felt, cards, chips, avatars, labels.
// render(snapshot) sets targets; update(dt) animates toward them.

import * as THREE from 'three';
import { FELT_Y } from './world.js';
import { cardFaceTexture, cardBackTexture, chipMaterials, CHIP_DENOMS, LabelSprite } from './textures.js';
import { cardToString } from '../poker/cards.js';
import { formatChips } from '../economy/wallet.js';

const RX = 1.25;
const RZ = 0.78;
const CARD_W = 0.09;
const CARD_H = 0.126;
const CHIP_R = 0.019;
const CHIP_H = 0.0036;
const DECK_POS = new THREE.Vector3(0, FELT_Y + 0.02, -0.5);

const AVATAR_COLORS = ['#c0392b', '#2980b9', '#8e44ad', '#16a085', '#d35400', '#2c3e50', '#7f8c8d'];
const SKIN = ['#f1c27d', '#e0ac69', '#c68642', '#8d5524', '#ffdbac'];

// Seat 0 (you) is at the front; opponents are spread over the far arc of the table.
function seatAngle(i, n) {
  if (i === 0) return 0;
  const spread = n <= 4 ? 0.62 : 0.72; // fraction of the circle used by opponents
  const start = Math.PI * (1 - spread);
  return start + ((i - 1) / Math.max(1, n - 2)) * Math.PI * 2 * spread;
}

/** Point on the table ellipse for a seat (scale <1 is inside the rail). */
function seatPoint(i, n, scale, y = FELT_Y) {
  const a = seatAngle(i, n);
  return new THREE.Vector3(-Math.sin(a) * RX * scale, y, Math.cos(a) * RZ * scale);
}

function seatTangent(i, n) {
  const a = seatAngle(i, n);
  return new THREE.Vector3(Math.cos(a), 0, Math.sin(a));
}

function actionText(a) {
  if (!a) return '';
  switch (a.type) {
    case 'fold':
      return 'Fold';
    case 'check':
      return 'Check';
    case 'call':
      return `Call ${formatChips(a.amount)}`;
    case 'raise':
      return `Raise to ${formatChips(a.amount)}`;
    case 'allin':
      return 'ALL IN';
    case 'blind':
      return `Blind ${formatChips(a.amount)}`;
    default:
      return '';
  }
}

export class TableView {
  constructor(scene) {
    this.scene = scene;
    this.root = new THREE.Group();
    scene.add(this.root);
    this.slots = new Map();
    this.seats = [];
    this.chipGeo = new THREE.CylinderGeometry(CHIP_R, CHIP_R, CHIP_H, 24);
    this.chipMats = new Map(CHIP_DENOMS.map((d) => [d.value, chipMaterials(d.color)]));
    this.cardGeo = new THREE.PlaneGeometry(CARD_W, CARD_H);
    this.backMat = new THREE.MeshStandardMaterial({ roughness: 0.6 });
    this.time = 0;
    this.buildTable();

    this.potStack = this.makeStackHolder(new THREE.Vector3(0, FELT_Y, -0.22));
    this.potLabel = new LabelSprite({ width: 0.34, height: 0.09 });
    this.potLabel.position.set(0, FELT_Y + 0.17, -0.22);
    this.root.add(this.potLabel);
    this.potLabel.visible = false;

    this.dealerButton = new THREE.Mesh(
      new THREE.CylinderGeometry(0.03, 0.03, 0.008, 32),
      [new THREE.MeshStandardMaterial({ color: '#dddddd' }), this.makeDealerTopMat(), new THREE.MeshStandardMaterial({ color: '#dddddd' })],
    );
    this.dealerButton.visible = false;
    this.root.add(this.dealerButton);
    this.dealerTarget = new THREE.Vector3();

    this.turnRing = new THREE.Mesh(
      new THREE.TorusGeometry(0.13, 0.008, 8, 48),
      new THREE.MeshBasicMaterial({ color: '#ffd36b', transparent: true, opacity: 0.9 }),
    );
    this.turnRing.rotation.x = Math.PI / 2;
    this.turnRing.visible = false;
    this.root.add(this.turnRing);
  }

  makeDealerTopMat() {
    const c = document.createElement('canvas');
    c.width = c.height = 128;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#f5f5f5';
    ctx.fillRect(0, 0, 128, 128);
    ctx.fillStyle = '#111';
    ctx.font = 'bold 72px Georgia, serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('D', 64, 68);
    const t = new THREE.CanvasTexture(c);
    t.colorSpace = THREE.SRGBColorSpace;
    return new THREE.MeshStandardMaterial({ map: t });
  }

  buildTable() {
    const wood = new THREE.MeshStandardMaterial({ color: '#4a2a17', roughness: 0.45, metalness: 0.1 });
    this.feltCanvas = document.createElement('canvas');
    this.feltCanvas.width = this.feltCanvas.height = 1024;
    this.feltTex = new THREE.CanvasTexture(this.feltCanvas);
    this.feltTex.colorSpace = THREE.SRGBColorSpace;
    this.feltTex.anisotropy = 8;
    const feltMat = new THREE.MeshStandardMaterial({ map: this.feltTex, roughness: 0.95 });

    const felt = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 0.04, 96), [wood, feltMat, wood]);
    felt.scale.set(RX, 1, RZ);
    felt.position.y = FELT_Y - 0.02;
    const apron = new THREE.Mesh(new THREE.CylinderGeometry(1, 0.96, 0.1, 96), wood);
    apron.scale.set(RX + 0.05, 1, RZ + 0.05);
    apron.position.y = FELT_Y - 0.07;
    const rail = new THREE.Mesh(
      new THREE.TorusGeometry(1, 0.055, 16, 128),
      new THREE.MeshStandardMaterial({ color: '#1a1210', roughness: 0.35, metalness: 0.05 }),
    );
    rail.rotation.x = Math.PI / 2;
    rail.scale.set(RX + 0.03, RZ + 0.03, 1);
    rail.position.y = FELT_Y + 0.01;
    const pedestal = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.4, FELT_Y - 0.1, 32), wood);
    pedestal.position.y = (FELT_Y - 0.1) / 2;
    this.root.add(felt, apron, rail, pedestal);
    this.setFelt('#1f6b3a');
  }

  setFelt(color) {
    const ctx = this.feltCanvas.getContext('2d');
    const S = 1024;
    const base = new THREE.Color(color);
    const light = base.clone().offsetHSL(0, 0, 0.07).getStyle();
    const g = ctx.createRadialGradient(S / 2, S / 2, 40, S / 2, S / 2, S / 2);
    g.addColorStop(0, light);
    g.addColorStop(1, color);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, S, S);
    ctx.strokeStyle = 'rgba(255, 230, 160, 0.35)';
    ctx.lineWidth = 5;
    ctx.beginPath();
    ctx.arc(S / 2, S / 2, S * 0.36, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = 'rgba(255, 230, 160, 0.22)';
    ctx.font = 'bold 44px Georgia, serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    // The cylinder cap's UV maps canvas "up" to the far side of the table.
    ctx.save();
    ctx.translate(S / 2, S / 2);
    ctx.rotate(-Math.PI / 2);
    ctx.fillText('VR HOLD’EM', 0, -S * 0.27);
    ctx.font = '26px Georgia, serif';
    ctx.fillText('— no limit —', 0, -S * 0.22);
    ctx.restore();
    this.feltTex.needsUpdate = true;
  }

  setCardBack(item) {
    this.backMat.map = cardBackTexture(item);
    this.backMat.needsUpdate = true;
  }

  // ---- Seats & avatars -----------------------------------------------------
  setupSeats(players) {
    for (const s of this.seats) {
      this.root.remove(s.group);
      this.root.remove(s.betStack.group);
      this.root.remove(s.stack.group);
    }
    this.seats = [];
    for (const slot of this.slots.values()) slot.group.visible = false;
    const n = players.length;
    players.forEach((p, i) => {
      const group = new THREE.Group();
      const seat = { group, avatar: null, label: null, playerId: null };
      if (!p.isHuman) {
        seat.avatar = this.makeAvatar(i);
        const pos = seatPoint(i, n, 1.38, 0);
        seat.avatar.position.copy(pos);
        seat.avatar.rotation.y = Math.PI - seatAngle(i, n);
        group.add(seat.avatar);
        seat.label = new LabelSprite({ width: 0.58, height: 0.22 });
        seat.label.position.set(pos.x, 1.7, pos.z);
        group.add(seat.label);
      }
      seat.betStack = this.makeStackHolder(seatPoint(i, n, 0.52));
      const stackPos = seatPoint(i, n, 0.84).add(seatTangent(i, n).multiplyScalar(p.isHuman ? 0.22 : -0.2));
      seat.stack = this.makeStackHolder(stackPos);
      this.root.add(group);
      this.seats.push(seat);
    });
  }

  makeAvatar(i) {
    const g = new THREE.Group();
    const color = AVATAR_COLORS[i % AVATAR_COLORS.length];
    const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.17, 0.32, 6, 16), new THREE.MeshStandardMaterial({ color, roughness: 0.7 }));
    body.position.y = 0.98;
    body.scale.z = 0.75;
    const head = new THREE.Mesh(
      new THREE.SphereGeometry(0.115, 24, 16),
      new THREE.MeshStandardMaterial({ color: SKIN[(i * 3) % SKIN.length], roughness: 0.8 }),
    );
    head.position.y = 1.38;
    const eyeMat = new THREE.MeshBasicMaterial({ color: '#111' });
    for (const dx of [-0.04, 0.04]) {
      const eye = new THREE.Mesh(new THREE.SphereGeometry(0.015, 8, 6), eyeMat);
      eye.position.set(dx, 0.02, 0.105);
      head.add(eye);
    }
    // Shades for some, a visor cap for others.
    if (i % 2 === 0) {
      const shades = new THREE.Mesh(new THREE.BoxGeometry(0.15, 0.035, 0.02), new THREE.MeshStandardMaterial({ color: '#050505', metalness: 0.8, roughness: 0.2 }));
      shades.position.set(0, 0.025, 0.105);
      head.add(shades);
    } else {
      const cap = new THREE.Mesh(new THREE.SphereGeometry(0.12, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshStandardMaterial({ color: '#222' }));
      cap.position.y = 0.02;
      const visor = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.09, 0.01, 16, 1, false, -Math.PI / 2, Math.PI), new THREE.MeshStandardMaterial({ color: '#2e7d32', transparent: true, opacity: 0.85 }));
      visor.position.set(0, 0.03, 0.07);
      head.add(cap, visor);
    }
    const chairMat = new THREE.MeshStandardMaterial({ color: '#3a1f12', roughness: 0.6 });
    const seat = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.06, 0.45), chairMat);
    seat.position.y = 0.58;
    const back = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.6, 0.06), chairMat);
    back.position.set(0, 0.9, -0.24);
    const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.12, 0.56, 12), chairMat);
    leg.position.y = 0.28;
    g.add(body, head, seat, back, leg);
    g.userData.head = head;
    return g;
  }

  // ---- Chips ---------------------------------------------------------------
  makeStackHolder(pos) {
    const group = new THREE.Group();
    group.position.copy(pos);
    this.root.add(group);
    return { group, amount: -1 };
  }

  setStack(holder, amount) {
    if (holder.amount === amount) return;
    holder.amount = amount;
    holder.group.clear();
    if (amount <= 0) return;
    let rest = amount;
    const columns = [];
    for (const d of CHIP_DENOMS) {
      let count = Math.floor(rest / d.value);
      rest -= count * d.value;
      while (count > 0) {
        const h = Math.min(count, 12);
        columns.push({ denom: d.value, count: h });
        count -= h;
      }
    }
    const shown = columns.slice(0, 7);
    const offsets = [[0, 0], [1, 0], [0.5, 0.87], [-0.5, 0.87], [-1, 0], [-0.5, -0.87], [0.5, -0.87]];
    shown.forEach((col, ci) => {
      const [ox, oz] = offsets[ci];
      for (let k = 0; k < col.count; k++) {
        const chip = new THREE.Mesh(this.chipGeo, this.chipMats.get(col.denom));
        chip.position.set(ox * CHIP_R * 2.15 + (Math.sin(k * 7.1) * 0.0008), CHIP_H * (k + 0.5) + 0.001, oz * CHIP_R * 2.15);
        chip.rotation.y = k * 1.3;
        holder.group.add(chip);
      }
    });
  }

  // ---- Cards ---------------------------------------------------------------
  getSlot(key) {
    let slot = this.slots.get(key);
    if (!slot) {
      const group = new THREE.Group();
      const front = new THREE.Mesh(this.cardGeo, new THREE.MeshStandardMaterial({ roughness: 0.55 }));
      const back = new THREE.Mesh(this.cardGeo, this.backMat);
      back.rotation.y = Math.PI;
      group.add(front, back);
      group.visible = false;
      this.root.add(group);
      slot = { group, front, cardKey: null, targetPos: new THREE.Vector3(), targetQuat: new THREE.Quaternion() };
      this.slots.set(key, slot);
    }
    return slot;
  }

  setCard(key, card, pos, euler) {
    const slot = this.getSlot(key);
    if (!card) {
      slot.group.visible = false;
      slot.cardKey = null;
      return;
    }
    const k = cardToString(card);
    if (!slot.group.visible || slot.cardKey !== k) {
      slot.cardKey = k;
      slot.front.material.map = cardFaceTexture(card);
      slot.front.material.needsUpdate = true;
      slot.group.visible = true;
      slot.group.position.copy(DECK_POS);
      slot.group.quaternion.setFromEuler(new THREE.Euler(Math.PI / 2, 0, 0));
      this.onDeal?.();
    }
    slot.targetPos.copy(pos);
    slot.targetQuat.setFromEuler(euler);
  }

  hideAllCards() {
    for (const slot of this.slots.values()) {
      slot.group.visible = false;
      slot.cardKey = null;
    }
  }

  // ---- Render a game snapshot -----------------------------------------------
  render(snap, { reveal = false, humanSeat = 0, handDescriptions = {} } = {}) {
    const n = snap.players.length;
    for (let k = 0; k < 5; k++) {
      const pos = new THREE.Vector3((k - 2) * (CARD_W + 0.014), FELT_Y + 0.002 + k * 0.0002, -0.01);
      this.setCard(`b${k}`, snap.board[k], pos, new THREE.Euler(-Math.PI / 2, 0, 0));
    }

    const winners = snap.results ? new Set(Object.keys(snap.results.winnings).map(Number)) : new Set();
    snap.players.forEach((p, i) => {
      const seat = this.seats[i];
      const live = p.inHand && !p.folded;
      const a = seatAngle(i, n);
      const t = seatTangent(i, n);
      for (let c = 0; c < 2; c++) {
        const key = `h${i}-${c}`;
        if (!live || !p.hole[c]) {
          this.setCard(key, null);
          continue;
        }
        if (i === humanSeat) {
          const pos = new THREE.Vector3((c - 0.5) * 0.085, FELT_Y + 0.07, 0.5);
          this.setCard(key, p.hole[c], pos, new THREE.Euler(-0.75, 0, (0.5 - c) * 0.12, 'XYZ'));
        } else {
          const faceUp = reveal;
          const pos = seatPoint(i, n, 0.74, FELT_Y + 0.003 + c * 0.0004).add(t.clone().multiplyScalar((c - 0.5) * 0.07));
          this.setCard(key, p.hole[c], pos, new THREE.Euler(faceUp ? -Math.PI / 2 : Math.PI / 2, -a, (c - 0.5) * 0.15, 'YXZ'));
        }
      }

      this.setStack(seat.betStack, p.bet);
      this.setStack(seat.stack, p.stack);

      if (seat.label) {
        const won = snap.results?.winnings[i];
        const lines = [{ text: p.name, size: 40, bold: true }];
        lines.push({ text: formatChips(p.stack), size: 34, color: '#ffd36b' });
        let sub = actionText(p.lastAction);
        let subColor = '#cfd8ea';
        if (won) {
          sub = `Wins ${formatChips(won)}${handDescriptions[i] ? ' · ' + handDescriptions[i] : ''}`;
          subColor = '#7dff9b';
        } else if (reveal && live && handDescriptions[i]) sub = handDescriptions[i];
        else if (!p.inHand) sub = p.stack > 0 ? 'Sitting out' : 'Busted';
        if (p.folded) subColor = '#8a90a0';
        if (p.lastAction?.type === 'allin') subColor = '#ff7a7a';
        lines.push({ text: sub || ' ', size: 30, color: subColor });
        const active = snap.toAct === i;
        seat.label.draw(lines, {
          bg: p.folded ? 'rgba(20,20,26,0.65)' : 'rgba(10,14,26,0.85)',
          border: winners.has(i) ? '#7dff9b' : active ? '#ffd36b' : 'rgba(255,255,255,0.15)',
        });
        seat.avatar.userData.head.material.transparent = p.folded;
        seat.avatar.userData.head.material.opacity = p.folded ? 0.5 : 1;
      }
    });

    this.setStack(this.potStack, snap.phase === 'complete' ? 0 : snap.collectedPot);
    const potShown = snap.phase !== 'complete' && snap.pot > 0;
    this.potLabel.visible = potShown;
    if (potShown) this.potLabel.draw([{ text: `Pot ${formatChips(snap.pot)}`, size: 44, bold: true, color: '#ffd36b' }], { bg: 'rgba(0,0,0,0.55)' });

    if (snap.dealer >= 0) {
      this.dealerButton.visible = true;
      this.dealerTarget.copy(seatPoint(snap.dealer, n, 0.64, FELT_Y + 0.004)).add(seatTangent(snap.dealer, n).multiplyScalar(-0.2));
      if (this.dealerButton.position.lengthSq() === 0) this.dealerButton.position.copy(this.dealerTarget);
    }

    if (snap.toAct >= 0) {
      this.turnRing.visible = true;
      const p = snap.toAct === humanSeat ? new THREE.Vector3(0, FELT_Y + 0.004, 0.52) : seatPoint(snap.toAct, n, 0.74, FELT_Y + 0.004);
      this.turnRing.position.copy(p);
    } else this.turnRing.visible = false;
  }

  clearTable() {
    this.hideAllCards();
    for (const s of this.seats) {
      this.root.remove(s.group);
      this.root.remove(s.betStack.group);
      this.root.remove(s.stack.group);
    }
    this.seats = [];
    this.setStack(this.potStack, 0);
    this.potLabel.visible = false;
    this.dealerButton.visible = false;
    this.turnRing.visible = false;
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
    if (this.turnRing.visible) {
      const s = 1 + Math.sin(this.time * 5) * 0.06;
      this.turnRing.scale.set(s, s, s);
      this.turnRing.material.opacity = 0.6 + Math.sin(this.time * 5) * 0.3;
    }
    // Idle "breathing" for avatars.
    this.seats.forEach((s, i) => {
      if (s.avatar) s.avatar.userData.head.position.y = 1.38 + Math.sin(this.time * 1.6 + i) * 0.006;
    });
  }
}
