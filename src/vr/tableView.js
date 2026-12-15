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
import { Avatar, lookFor } from './avatar.js';
import { buildPokerTable } from './tableModel.js';
import { bakeChildren } from './bake.js';
import { leatherTexture, woodTexture, noiseTexture, deckEdgeTexture } from './proceduralTextures.js';

const RX = 1.25;
const RZ = 0.78;
const SEATS = Config.MaxSeats;
const CARD_W = 0.09;
const CARD_H = 0.126;
const CHIP_R = 0.019;
const CHIP_H = 0.0036;
const DECK_POS = new THREE.Vector3(0.34, FELT_Y + 0.03, -0.36);
const POT_POS = new THREE.Vector3(0, FELT_Y, -0.22);
const BOARD_CENTER = new THREE.Vector3(0, FELT_Y + 0.05, 0.02);
const YOUR_HEAD = new THREE.Vector3(0, 1.3, 1.35);
const ACTION_GESTURE = { bet: 'bet', raise: 'raise', call: 'call', allin: 'allin', check: 'check', fold: 'fold' };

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
/** Point on the rail for a seat, and the outward normal there. */
function railPoint(i, out = 0.07) {
  const a = seatAngle(i);
  const ex = -Math.sin(a);
  const ez = Math.cos(a);
  const n = new THREE.Vector3(ex / RX, 0, ez / RZ).normalize();
  return { p: new THREE.Vector3(ex * (RX + out), FELT_Y, ez * (RZ + out)), n };
}
/** Where a seated player's chair goes, facing the middle of the table. */
function chairPlacement(i) {
  const { p, n } = railPoint(i);
  return { pos: p.clone().addScaledVector(n, 0.44).setY(0), rotY: Math.atan2(-n.x, -n.z) };
}

/** Rounded playing card: separate front and back faces plus a thin white edge. */
function cardGeometries(w, h, r = 0.009) {
  const shape = new THREE.Shape();
  shape.moveTo(-w / 2 + r, -h / 2);
  shape.lineTo(w / 2 - r, -h / 2);
  shape.quadraticCurveTo(w / 2, -h / 2, w / 2, -h / 2 + r);
  shape.lineTo(w / 2, h / 2 - r);
  shape.quadraticCurveTo(w / 2, h / 2, w / 2 - r, h / 2);
  shape.lineTo(-w / 2 + r, h / 2);
  shape.quadraticCurveTo(-w / 2, h / 2, -w / 2, h / 2 - r);
  shape.lineTo(-w / 2, -h / 2 + r);
  shape.quadraticCurveTo(-w / 2, -h / 2, -w / 2 + r, -h / 2);
  const face = new THREE.ShapeGeometry(shape, 4);
  const uv = face.attributes.uv;
  const pos = face.attributes.position;
  for (let i = 0; i < uv.count; i++) uv.setXY(i, pos.getX(i) / w + 0.5, pos.getY(i) / h + 0.5);
  const T = 0.0006;
  const front = face.clone().translate(0, 0, T / 2 + 0.00002);
  const back = face.clone().rotateY(Math.PI).translate(0, 0, -T / 2 - 0.00002);
  const edge = new THREE.ExtrudeGeometry(shape, { depth: T, bevelEnabled: false, curveSegments: 4 }).translate(0, 0, -T / 2);
  return { front, back, edge };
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
    this.chipGeo = new THREE.CylinderGeometry(CHIP_R, CHIP_R, CHIP_H, 32);
    this.cardGeo = cardGeometries(CARD_W, CARD_H);
    this.cardEdgeMat = new THREE.MeshStandardMaterial({ color: '#f2efe8', roughness: 0.6 });
    this.buildTable();
    this.buildDeck();
    this.buildIdleChairs();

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
    dTop.width = dTop.height = 256;
    dc.fillStyle = '#f7f5ef';
    dc.fillRect(0, 0, 256, 256);
    dc.strokeStyle = '#c9a24a';
    dc.lineWidth = 10;
    dc.beginPath();
    dc.arc(128, 128, 112, 0, Math.PI * 2);
    dc.stroke();
    dc.fillStyle = '#111';
    dc.font = `900 120px ${FONT}`;
    dc.textAlign = 'center';
    dc.textBaseline = 'middle';
    dc.fillText('D', 128, 132);
    dc.font = `900 26px ${FONT}`;
    for (const [k, ch] of [...'DEALER'].entries()) {
      dc.save();
      dc.translate(128, 128);
      dc.rotate(-0.75 + k * 0.3);
      dc.fillText(ch, 0, -82);
      dc.restore();
    }
    const dTex = new THREE.CanvasTexture(dTop);
    dTex.colorSpace = THREE.SRGBColorSpace;
    const white = new THREE.MeshStandardMaterial({ color: '#e8e4da', roughness: 0.35 });
    this.dealerButton = new THREE.Mesh(new THREE.CylinderGeometry(0.036, 0.038, 0.012, 40), [white, new THREE.MeshStandardMaterial({ map: dTex, roughness: 0.3 }), white]);
    this.dealerButton.castShadow = true;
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
    // neutral-toned leather and inlay so the equipped felt can tint them
    this.railMat = new THREE.MeshStandardMaterial({ map: leatherTexture('#9a9a9a'), roughness: 0.42 });
    this.woodMat = new THREE.MeshStandardMaterial({ map: woodTexture({ base: '#4a2814', dark: '#24100a', light: '#6e4024', seed: 12 }), roughness: 0.32, metalness: 0.05 });
    this.accentMat = new THREE.MeshStandardMaterial({ color: '#c89650', roughness: 0.28, metalness: 0.85 });
    this.glowMat = new THREE.MeshBasicMaterial({ color: '#00f0ff', toneMapped: false });
    this.feltMat = new THREE.MeshStandardMaterial({ map: this.feltTex, roughness: 0.96, bumpMap: noiseTexture(256, 17).texture, bumpScale: 0.8 });
    const cups = [];
    for (let i = 0; i < SEATS; i++) {
      const a = seatAngle(i) + (i === 0 ? 0.28 : 0.2);
      cups.push({ x: -Math.sin(a) * (RX - 0.045), z: Math.cos(a) * (RZ - 0.045) });
    }
    const model = buildPokerTable({ RX, RZ, feltY: FELT_Y, felt: this.feltMat, rail: this.railMat, wood: this.woodMat, accent: this.accentMat, glow: this.glowMat, lip: new THREE.MeshStandardMaterial({ color: '#1a0e08', roughness: 0.8 }), cups });
    this.glow = model.glow;
    bakeChildren(model.group, new Set([model.glow, model.felt]));
    this.glowLight = new THREE.PointLight('#00f0ff', 0, 3, 2);
    this.glowLight.position.set(0, FELT_Y - 0.3, 0);
    this.root.add(model.group, this.glowLight);
    this.setFelt(getItem(DEFAULTS.Felt));
  }

  /** The deck sits on the felt; dealt cards fly from it. */
  buildDeck() {
    const edge = new THREE.MeshStandardMaterial({ map: deckEdgeTexture(), roughness: 0.7 });
    this.deckTop = new THREE.MeshStandardMaterial({ roughness: 0.5 });
    const deck = new THREE.Mesh(new THREE.BoxGeometry(CARD_W, 0.022, CARD_H), [edge, edge, this.deckTop, edge, edge, edge]);
    deck.position.set(DECK_POS.x, FELT_Y + 0.011, DECK_POS.z);
    deck.rotation.y = 0.35;
    deck.castShadow = true;
    this.deck = deck;
    this.root.add(deck);
    this.setDeckBack(getItem(DEFAULTS.CardBack));
  }

  setDeckBack(item) {
    if (this.deckBackId === item.Id) return;
    this.deckBackId = item.Id;
    this.deckTop.map = cardBackTexture(item);
    this.deckTop.needsUpdate = true;
  }

  /** Empty chairs around the table while you're in the menus. */
  buildIdleChairs() {
    this.idleChairs = new THREE.Group();
    for (let i = 1; i < SEATS; i++) this.idleChairs.add(this.makeChair(i));
    this.root.add(this.idleChairs);
  }

  makeChair(i) {
    const chair = Object.create(Avatar.prototype);
    chair.detail = 'high';
    chair.root = new THREE.Group();
    chair.buildChair();
    const { pos, rotY } = chairPlacement(i);
    chair.root.position.copy(pos);
    chair.root.rotation.y = rotY;
    return chair.root;
  }

  setFelt(item) {
    const d = item.Data;
    drawFelt(this.feltCanvas.getContext('2d'), this.feltCanvas.width, item);
    this.feltTex.needsUpdate = true;
    this.railMat.color.set(d.Rail).multiplyScalar(1.6);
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
    this.idleChairs.visible = false;
    if (!keepCards) for (const slot of this.slots.values()) slot.group.visible = false;
    session.game.players.forEach((p, i) => {
      const group = new THREE.Group();
      const seat = { group, avatar: null, person: null, plate: null, bubble: null, empty: p.empty, playerId: p.id, lastActionKey: null, peekAt: 0, holeKey: '', reacted: 0 };
      seat.betStack = this.makeStackHolder(seatPoint(i, 0.5), group);
      seat.stack = this.makeStackHolder(seatPoint(i, 0.84).add(seatTangent(i).multiplyScalar(i === 0 ? 0.24 : -0.2)), group);
      if (i !== 0) {
        const { pos, rotY } = chairPlacement(i);
        if (p.empty) {
          group.add(this.makeChair(i));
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
          seat.person = this.makePerson(i, p);
          seat.person.root.position.copy(pos);
          seat.person.root.rotation.y = rotY;
          group.add(seat.person.root);
          seat.avatar = seat.person.root;
          this.placeSpots(i, seat);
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

  /** A seated bot: detailed person + their avatar frame as a halo (crown for crowned frames). */
  makePerson(i, p) {
    const person = new Avatar(lookFor(p.name, p.meta?.style, p.meta?.color ?? '#488eff'));
    const frame = getItem(p.meta?.cosmetics?.Frame ?? DEFAULTS.Frame);
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.15, 0.003 + frame.Data.Thickness * 0.0014, 8, 56), new THREE.MeshBasicMaterial({ color: frame.Data.Colors[0], toneMapped: false }));
    ring.position.set(0, 0.02, -0.075);
    person.head.add(ring);
    person.frame = frame;
    person.ring = ring;
    if (frame.Data.Crown) {
      const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.075, 0.07, 0.05, 5, 1, true), new THREE.MeshStandardMaterial({ color: '#ffcf3a', metalness: 0.9, roughness: 0.2, side: THREE.DoubleSide }));
      crown.position.y = 0.13;
      person.head.add(crown);
    }
    return person;
  }

  /** Tell a seated person where their rail, cards, bet line and stack are (in their own space). */
  placeSpots(i, seat) {
    const root = seat.person.root;
    root.updateWorldMatrix(true, false);
    const local = (v) => root.worldToLocal(v.clone());
    const { p } = railPoint(i, 0.06);
    seat.person.setSpots({
      rest: local(p.setY(FELT_Y + 0.075)),
      cards: local(seatPoint(i, 0.74, FELT_Y + 0.012)),
      bet: local(seatPoint(i, 0.52, FELT_Y + 0.012)),
      stack: local(seat.stack.group.position.clone().setY(FELT_Y + 0.03)),
    });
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
    // One instanced mesh per denomination: a whole stack costs a few draw calls.
    const byDenom = new Map();
    columns.slice(0, 7).forEach((col, ci) => {
      if (!byDenom.has(col.di)) byDenom.set(col.di, []);
      const [ox, oz] = offsets[ci];
      for (let k = 0; k < col.count; k++) {
        // slightly messy stacks, like real ones
        const jitter = Math.sin(k * 7.1 + ci) * 0.0009;
        byDenom.get(col.di).push(new THREE.Matrix4().compose(
          new THREE.Vector3(ox * CHIP_R * 2.15 + jitter, CHIP_H * (k + 0.5) + 0.001, oz * CHIP_R * 2.15 + Math.cos(k * 5.3) * 0.0007),
          new THREE.Quaternion().setFromEuler(new THREE.Euler(0, k * 1.3, 0)),
          new THREE.Vector3(1, 1, 1),
        ));
      }
    });
    for (const [di, mats] of byDenom) {
      const inst = new THREE.InstancedMesh(this.chipGeo, chipMaterials(setItem, di), mats.length);
      mats.forEach((m, k) => inst.setMatrixAt(k, m));
      inst.castShadow = true;
      inst.receiveShadow = true;
      holder.group.add(inst);
    }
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
      const front = new THREE.Mesh(this.cardGeo.front, new THREE.MeshStandardMaterial({ roughness: 0.42 }));
      const back = new THREE.Mesh(this.cardGeo.back, new THREE.MeshStandardMaterial({ roughness: 0.42 }));
      const edge = new THREE.Mesh(this.cardGeo.edge, this.cardEdgeMat);
      for (const m of [front, back, edge]) m.castShadow = true;
      group.add(front, back, edge);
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
      if (seat.person) this.direct(i, seat, p, snap, prev);
    });
    if (session) this.setDeckBack(getItem(session.profile.equipped('CardBack') ?? DEFAULTS.CardBack));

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

  /** Drive a seated person from the table state: gestures, mood, gaze. */
  direct(i, seat, p, snap, prev) {
    const person = seat.person;
    const out = !!p.meta?.eliminated;
    person.folded = p.folded && p.inHand;
    person.sittingOut = !!p.sittingOut;
    person.setThinking(snap.toAct === i && ['preflop', 'flop', 'turn', 'river'].includes(snap.phase));
    // a fresh action from this player → matching gesture
    const a = p.lastAction;
    const key = a ? `${snap.handNumber}:${a.type}:${a.amount ?? 0}:${p.bet}` : null;
    if (key && key !== seat.lastActionKey) {
      seat.lastActionKey = key;
      const g = ACTION_GESTURE[a.type];
      if (g) person.play(g);
    }
    // newly dealt hole cards → look at them a moment later
    const holeKey = p.hole.length === 2 ? `${snap.handNumber}` : '';
    if (holeKey && holeKey !== seat.holeKey) {
      seat.holeKey = holeKey;
      seat.peekAt = this.time + 0.6 + i * 0.25 + Math.random() * 0.8;
    }
    // hand over → winners celebrate, showdown losers sag, the eliminated slump and leave
    const r = snap.results;
    if (snap.phase === 'complete' && r && seat.reacted !== snap.handNumber) {
      seat.reacted = snap.handNumber;
      if (r.winnings[i]) person.play('win');
      else if (out && !seat.busted) {
        // slump, then get up and leave an empty chair behind
        seat.busted = true;
        person.play('bust');
        setTimeout(() => {
          if (!this.seats.includes(seat)) return;
          person.root.visible = false;
          seat.group.add(this.makeChair(i));
        }, 2800);
      } else if (r.showdown && p.inHand && !p.folded) person.play('lose');
    }
  }

  /** Where every seated person should be looking right now. */
  updateGaze(snap) {
    if (!snap) return;
    let focus = BOARD_CENTER;
    const actor = snap.toAct;
    if (snap.phase === 'complete' && snap.results) {
      const w = Number(Object.keys(snap.results.winnings)[0]);
      focus = w === 0 ? YOUR_HEAD : this.headOf(w) ?? BOARD_CENTER;
    } else if (actor === 0) focus = YOUR_HEAD;
    else if (actor > 0) focus = this.headOf(actor) ?? BOARD_CENTER;
    this.seats.forEach((seat, i) => {
      if (!seat.person) return;
      if (i === actor && snap.phase !== 'complete') seat.person.lookTarget = seatPoint(i, 0.6, FELT_Y);
      else seat.person.lookTarget = focus;
    });
  }

  headOf(i) {
    const person = this.seats[i]?.person;
    if (!person) return null;
    return person.head.getWorldPosition(new THREE.Vector3());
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
      ctx.font = `900 96px ${FONT}`;
      const size = Math.min(96, Math.floor((96 * w * 0.86) / Math.max(1, ctx.measureText(b.title).width)));
      goldText(ctx, b.title, w / 2, h * 0.55, size, { align: 'center', colors: b.you ? undefined : ['#ffffff', '#e8ecff', '#b8c0e0'], outline: 'rgba(0,0,0,0.7)' });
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
    this.seats[seat]?.person?.play('emote');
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
    const origin = seat === 0 ? new THREE.Vector3(0, FELT_Y + 0.1, 0.45) : (this.headOf(seat) ?? seatPoint(seat, 1.2, 1.35));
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
    for (const s of this.seats) s.person?.dispose();
    this.seats = [];
    this.idleChairs.visible = true;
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
      const person = seat.person;
      if (person) {
        if (seat.peekAt && this.time >= seat.peekAt) {
          seat.peekAt = 0;
          if (!person.actions.length) person.play('peek');
        }
        person.update(dt);
        if (person.frame.Data.Spin) {
          const cols = person.frame.Data.Colors;
          person.ring.material.color.set(cols[Math.floor(this.time * 3) % cols.length]);
          person.ring.rotation.z += dt * 2;
        }
      }
      for (const b of [seat.bubble]) if (b?.visible && this.time > b.userData.until) b.visible = false;
      if (seat.plate && this.lastSnap && getItem(this.lastSnap.players[i]?.meta?.cosmetics?.Frame ?? DEFAULTS.Frame).Data.Spin) {
        this.paintPlate(i, this.lastSnap.players[i], this.lastSnap, this.lastSnap.results);
      }
    });
    if (this.youBubble.visible && this.time > this.youBubble.userData.until) this.youBubble.visible = false;
    this.updateGaze(this.lastSnap);
  }
}
