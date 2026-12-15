// Stylised but detailed people for the poker room: seated players and a
// standing bartender. Built from primitives (no model files), with:
//   - a face: eyes with irises, pupils and catch-lights, blinking lids, brows,
//     nose, ears, lips that smile, frown or open
//   - hair styles, facial hair, hats, glasses, outfits (suit, vest, hoodie,
//     tee, leather jacket), watch and chain
//   - arms driven by two-bone IK so hands can rest on the rail, push chips,
//     peek at cards, tap to check, flick a fold, celebrate or hold the chin
//   - idle life: breathing, blinking, glancing, fidgeting
//
// Local space: origin on the floor under the chair, +Z faces the table.

import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { bakeChildren } from './bake.js';

const SKIN = ['#f6d3b3', '#eec19a', '#e0ac7e', '#c68b5e', '#a46a43', '#7d4b2c', '#5a341e', '#f1c9a5'];
const HAIR = ['#1b1410', '#3a2516', '#6b4a2b', '#a8793f', '#d8b36a', '#8f8f8f', '#d9d4cc', '#7a2416', '#151515'];
const IRIS = ['#3c2a1a', '#4a6b8a', '#3d6b3d', '#6b4a2a', '#2a2a3a', '#5a7a9a'];
const UP = new THREE.Vector3(0, 1, 0);

// Shared geometries (built once).
const G = {
  sphere: new THREE.SphereGeometry(1, 24, 16),
  sphereLo: new THREE.SphereGeometry(1, 12, 8),
  cyl: new THREE.CylinderGeometry(1, 1, 1, 14),
  cylTaper: new THREE.CylinderGeometry(0.85, 1, 1, 14),
};

function hashString(s) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function rngFrom(seed) {
  let s = seed || 1;
  return () => {
    s ^= s << 13;
    s ^= s >>> 17;
    s ^= s << 5;
    return ((s >>> 0) % 100000) / 100000;
  };
}

const pick = (rng, arr) => arr[Math.floor(rng() * arr.length)];

// One painted eyeball per iris colour: sclera, iris ring, pupil and a catch-light.
// (SphereGeometry's front, +Z, sits at u = 0.25, v = 0.5.)
const eyeCache = new Map();
function eyeMaterial(iris) {
  if (!eyeCache.has(iris)) {
    const c = document.createElement('canvas');
    c.width = 256;
    c.height = 128;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#f4f2ee';
    ctx.fillRect(0, 0, 256, 128);
    const cx = 64;
    const cy = 64;
    const g = ctx.createRadialGradient(cx, cy, 4, cx, cy, 22);
    g.addColorStop(0, iris);
    g.addColorStop(0.75, iris);
    g.addColorStop(1, '#111');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(cx, cy, 22, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#050505';
    ctx.beginPath();
    ctx.arc(cx, cy, 9, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.arc(cx + 6, cy - 7, 4, 0, Math.PI * 2);
    ctx.fill();
    // faint veins / shading towards the back
    const sh = ctx.createLinearGradient(0, 0, 256, 0);
    sh.addColorStop(0, 'rgba(0,0,0,0)');
    sh.addColorStop(0.6, 'rgba(120,80,80,0.25)');
    sh.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = sh;
    ctx.fillRect(128, 0, 128, 128);
    const t = new THREE.CanvasTexture(c);
    t.colorSpace = THREE.SRGBColorSpace;
    eyeCache.set(iris, new THREE.MeshStandardMaterial({ map: t, roughness: 0.18 }));
  }
  return eyeCache.get(iris);
}

function mat(color, opts = {}) {
  return new THREE.MeshStandardMaterial({ color, roughness: 0.75, metalness: 0, ...opts });
}

function mesh(geo, material, { pos, scale, rot, shadow = true } = {}) {
  const m = new THREE.Mesh(geo, material);
  if (pos) m.position.set(...pos);
  if (scale) typeof scale === 'number' ? m.scale.setScalar(scale) : m.scale.set(...scale);
  if (rot) m.rotation.set(...rot);
  m.castShadow = shadow;
  return m;
}

/** Stretch a unit cylinder (height 1 along Y) between points a and b. */
function segment(m, a, b, radius) {
  const d = new THREE.Vector3().subVectors(b, a);
  const len = d.length();
  m.position.copy(a).addScaledVector(d, 0.5);
  m.quaternion.setFromUnitVectors(UP, d.divideScalar(len || 1));
  m.scale.set(radius, len, radius);
}

/** Two-bone IK: elbow position for shoulder S, target T, bone lengths a/b and a pole hint. */
function solveElbow(S, T, a, b, pole, out) {
  const d = new THREE.Vector3().subVectors(T, S);
  let dist = d.length();
  const maxReach = (a + b) * 0.999;
  if (dist > maxReach) {
    d.multiplyScalar(maxReach / dist);
    T.copy(S).add(d);
    dist = maxReach;
  }
  dist = Math.max(dist, Math.abs(a - b) + 0.01);
  const dir = d.normalize();
  const along = (a * a - b * b + dist * dist) / (2 * dist);
  const h = Math.sqrt(Math.max(0, a * a - along * along));
  const p = pole.clone().addScaledVector(dir, -pole.dot(dir)).normalize();
  return out.copy(S).addScaledVector(dir, along).addScaledVector(p, h);
}

const ease = (t) => (t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2);
const bump = (t) => Math.sin(Math.min(1, Math.max(0, t)) * Math.PI);

/** Pick a look from a name + play style. Same name, same person, every time. */
export function lookFor(name, style = '', color = '#488eff') {
  const rng = rngFrom(hashString(name) || 7);
  const base = {
    skin: pick(rng, SKIN),
    hair: pick(rng, HAIR),
    iris: pick(rng, IRIS),
    color,
    hairStyle: pick(rng, ['short', 'short', 'side', 'long', 'curly', 'buzz', 'bun', 'bald', 'slick']),
    facial: pick(rng, ['none', 'none', 'none', 'stubble', 'beard', 'mustache', 'goatee']),
    hat: 'none',
    glasses: 'none',
    outfit: pick(rng, ['suit', 'vest', 'hoodie', 'tee', 'leather', 'polo']),
    build: 0.92 + rng() * 0.2,
    tie: pick(rng, ['#8c1c1c', '#1c3a8c', '#d6a046', '#1a1a1a', '#2a6a3a']),
    watch: rng() < 0.6,
    chain: rng() < 0.3,
  };
  const styles = {
    Rock: { outfit: 'suit', glasses: rng() < 0.6 ? 'round' : 'none', hat: rng() < 0.4 ? 'fedora' : 'none', hair: rng() < 0.6 ? '#8f8f8f' : base.hair },
    TAG: { glasses: 'shades', outfit: rng() < 0.5 ? 'hoodie' : 'tee', hat: rng() < 0.5 ? 'cap' : 'none' },
    LAG: { outfit: rng() < 0.5 ? 'leather' : 'tee', hat: rng() < 0.3 ? 'beanie' : 'none', hairStyle: rng() < 0.3 ? 'mohawk' : base.hairStyle, chain: true },
    Station: { outfit: rng() < 0.5 ? 'polo' : 'tee', hat: rng() < 0.4 ? 'visor' : 'none' },
    Maniac: { hat: rng() < 0.6 ? 'cowboy' : 'none', outfit: 'vest', facial: rng() < 0.6 ? 'mustache' : base.facial, glasses: rng() < 0.4 ? 'shades' : 'none' },
    Solid: { outfit: rng() < 0.6 ? 'suit' : 'vest', hat: rng() < 0.3 ? 'visor' : 'none' },
  };
  const look = { ...base, ...(styles[style] ?? {}) };
  // Women & men alike: long hair / bun never wear a beard in this palette of looks.
  if (['long', 'bun'].includes(look.hairStyle) && rng() < 0.7) look.facial = 'none';
  return look;
}

export class Avatar {
  /**
   * @param {object} look   from lookFor()
   * @param {object} opts   { detail: 'high'|'low', standing: bool, chair: bool }
   */
  constructor(look, { detail = 'high', standing = false, chair = true, prop = null } = {}) {
    this.look = look;
    this.detail = detail;
    this.standing = standing;
    this.root = new THREE.Group();
    this.time = Math.random() * 10;
    this.actions = [];
    this.thinking = false;
    this.sittingOut = false;
    this.folded = false;
    this.mood = 0; // -1 sad .. 1 happy, decays to 0
    this.moodTarget = 0;
    this.lookTarget = null; // world-space Vector3
    this.headYaw = 0;
    this.headPitch = 0;
    this.nextBlink = 1 + Math.random() * 3;
    this.blink = 0;
    this.nextGlance = 2 + Math.random() * 4;
    this.glance = new THREE.Vector2();
    this.nextFidget = 6 + Math.random() * 10;
    this.spots = {
      rest: new THREE.Vector3(0, 0.86, 0.36),
      cards: new THREE.Vector3(0, 0.8, 0.62),
      bet: new THREE.Vector3(0, 0.8, 0.8),
      stack: new THREE.Vector3(0.2, 0.8, 0.55),
    };
    this.mats = {
      skin: mat(look.skin, { roughness: 0.62 }),
      lips: mat(new THREE.Color(look.skin).multiplyScalar(0.72).offsetHSL(0.0, 0.12, 0), { roughness: 0.5 }),
      hair: mat(look.hair, { roughness: 0.85 }),
      cloth: mat(look.color, { roughness: 0.82 }),
      shirt: mat('#f1f1ee', { roughness: 0.8 }),
      dark: mat('#17171c', { roughness: 0.7 }),
      eyeWhite: mat('#f7f7f4', { roughness: 0.25 }),
      iris: mat(look.iris, { roughness: 0.3 }),
      pupil: new THREE.MeshBasicMaterial({ color: '#050505' }),
      shine: new THREE.MeshBasicMaterial({ color: '#ffffff' }),
      gold: mat('#d6a046', { metalness: 0.9, roughness: 0.25 }),
      denim: mat('#2a3a5a', { roughness: 0.9 }),
      shoe: mat('#120e0c', { roughness: 0.35 }),
    };
    if (chair && !standing) this.buildChair();
    this.buildBody();
    this.buildHead();
    this.buildArms();
    this.prop = prop;
    if (prop === 'glass') {
      // a rocks glass held in the left hand (the bartender polishes it)
      const glass = new THREE.Mesh(
        new THREE.LatheGeometry([new THREE.Vector2(0, 0), new THREE.Vector2(0.034, 0), new THREE.Vector2(0.038, 0.09), new THREE.Vector2(0.035, 0.09), new THREE.Vector2(0.031, 0.008), new THREE.Vector2(0, 0.008)], 20),
        new THREE.MeshStandardMaterial({ color: '#dff2ff', transparent: true, opacity: 0.35, roughness: 0.05, metalness: 0.1 }),
      );
      glass.position.set(0, 0.03, 0.08);
      this.arms[0].hand.add(glass);
      const towel = mesh(new RoundedBoxGeometry(0.09, 0.02, 0.12, 2, 0.008), mat('#f2efe6', { roughness: 1 }), { pos: [0, 0.02, 0.07] });
      this.arms[1].hand.add(towel);
    }
    if (detail === 'low') this.root.traverse((o) => (o.castShadow = false));
    // Merge the parts that never move relative to each other.
    if (this.chair) bakeChildren(this.chair);
    bakeChildren(this.head, new Set(this.brows.map((b) => b.brow)));
    bakeChildren(this.torso, new Set([this.chest]));
    const armParts = new Set(this.arms.flatMap((a) => [a.upper, a.fore, a.elbow, a.cuff]));
    bakeChildren(this.root, armParts);
    this.update(0);
  }

  // ------------------------------------------------------------------ build
  buildChair() {
    const leather = mat('#3b1414', { roughness: 0.45 });
    const brass = mat('#b8893c', { metalness: 0.85, roughness: 0.3 });
    const wood = mat('#2a160c', { roughness: 0.5 });
    const c = new THREE.Group();
    const seat = mesh(new RoundedBoxGeometry(0.5, 0.1, 0.48, 3, 0.04), leather, { pos: [0, 0.47, -0.02] });
    seat.receiveShadow = true;
    const back = mesh(new RoundedBoxGeometry(0.5, 0.58, 0.09, 3, 0.04), leather, { pos: [0, 0.82, -0.25], rot: [-0.12, 0, 0] });
    // tufting buttons on the backrest
    if (this.detail === 'high') {
      const btnGeo = new THREE.SphereGeometry(0.009, 8, 6);
      for (let r = 0; r < 3; r++)
        for (let k = 0; k < 3; k++) {
          const b = mesh(btnGeo, brass, { pos: [-0.14 + k * 0.14, 0.68 + r * 0.14, -0.2 - (r * 0.14 - 0.14) * 0.12], shadow: false });
          c.add(b);
        }
    }
    const frame = mesh(new RoundedBoxGeometry(0.54, 0.05, 0.52, 2, 0.02), wood, { pos: [0, 0.4, -0.02] });
    // pedestal + 5-star base on casters
    const post = mesh(G.cyl, brass, { pos: [0, 0.2, -0.02], scale: [0.035, 0.36, 0.035] });
    c.add(seat, back, frame, post);
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      const leg = mesh(new THREE.BoxGeometry(0.04, 0.03, 0.3), wood, { pos: [Math.sin(a) * 0.14, 0.05, -0.02 + Math.cos(a) * 0.14], rot: [0, a, 0] });
      const wheel = mesh(G.sphereLo, mat('#111'), { pos: [Math.sin(a) * 0.28, 0.025, -0.02 + Math.cos(a) * 0.28], scale: 0.025 });
      c.add(leg, wheel);
    }
    // armrests
    for (const s of [-1, 1]) {
      const arm = mesh(new RoundedBoxGeometry(0.06, 0.05, 0.36, 2, 0.02), wood, { pos: [s * 0.27, 0.66, -0.05] });
      const strut = mesh(G.cyl, brass, { pos: [s * 0.27, 0.55, 0.05], scale: [0.012, 0.2, 0.012] });
      c.add(arm, strut);
    }
    this.chair = c;
    this.root.add(c);
  }

  buildBody() {
    const L = this.look;
    const M = this.mats;
    const b = L.build;
    const hipY = this.standing ? 0.98 : 0.56;
    this.hipY = hipY;
    // Torso (lathe profile = waist to shoulders), slightly flattened front-to-back.
    const prof = [
      [0.0, 0],
      [0.145, 0],
      [0.15, 0.06],
      [0.152, 0.16],
      [0.162, 0.28],
      [0.178, 0.4],
      [0.182, 0.46],
      [0.16, 0.52],
      [0.09, 0.56],
      [0.05, 0.575],
      [0.0, 0.58],
    ].map(([r, y]) => new THREE.Vector2(r * b, y));
    const torsoGeo = new THREE.LatheGeometry(prof, this.detail === 'high' ? 28 : 14);
    this.torso = new THREE.Group();
    this.torso.position.set(0, hipY, 0);
    this.root.add(this.torso);
    const outfit = L.outfit;
    const clothMat = outfit === 'leather' ? mat('#141414', { roughness: 0.4 }) : outfit === 'tee' || outfit === 'polo' || outfit === 'hoodie' ? M.cloth : outfit === 'vest' ? M.shirt : mat(new THREE.Color(L.color).multiplyScalar(0.45), { roughness: 0.7 });
    this.sleeveMat = outfit === 'vest' ? M.shirt : clothMat;
    const chest = mesh(torsoGeo, clothMat, { scale: [1, 1, 0.72] });
    this.chest = chest;
    this.torso.add(chest);
    const front = (geo, material, y, z = 0.127 * b, extra = {}) => {
      const m = mesh(geo, material, { pos: [0, y, z], shadow: false, ...extra });
      this.torso.add(m);
      return m;
    };
    // Outfit details on the chest.
    const vShape = (w, h) => {
      const s = new THREE.Shape();
      s.moveTo(-w / 2, 0);
      s.lineTo(w / 2, 0);
      s.lineTo(0, -h);
      s.closePath();
      return new THREE.ShapeGeometry(s);
    };
    if (outfit === 'suit' || outfit === 'leather') {
      front(vShape(0.13 * b, 0.2), outfit === 'leather' ? M.cloth : M.shirt, 0.53, 0.118 * b, { rot: [-0.25, 0, 0] });
      if (outfit === 'suit') {
        const tie = mat(L.tie, { roughness: 0.5 });
        front(new THREE.BoxGeometry(0.035, 0.17, 0.008), tie, 0.42, 0.13 * b, { rot: [-0.14, 0, 0] });
        front(new THREE.BoxGeometry(0.03, 0.025, 0.012), tie, 0.515, 0.118 * b);
        // lapels
        for (const s of [-1, 1]) front(new THREE.BoxGeometry(0.04, 0.2, 0.01), mat(new THREE.Color(L.color).multiplyScalar(0.3)), 0.44, 0.129 * b, { rot: [-0.2, 0, s * 0.35] }).position.setX(s * 0.05);
        // pocket square
        front(new THREE.BoxGeometry(0.03, 0.015, 0.006), mat(L.tie), 0.4, 0.133 * b).position.setX(-0.09);
      }
      for (let i = 0; i < 3 && outfit === 'suit'; i++) front(G.sphereLo, M.dark, 0.2 + i * 0.065, 0.124 * b, { scale: 0.006 });
      if (outfit === 'leather') for (const s of [-1, 1]) front(new THREE.BoxGeometry(0.008, 0.3, 0.012), mat('#555', { metalness: 0.8, roughness: 0.3 }), 0.3, 0.125 * b).position.setX(s * 0.03);
    } else if (outfit === 'vest') {
      // waistcoat over a white shirt: coloured panels + bow tie
      for (const s of [-1, 1]) {
        const p = front(new THREE.BoxGeometry(0.11 * b, 0.36, 0.012), M.cloth, 0.28, 0.122 * b, { rot: [0, s * 0.25, 0] });
        p.position.x = s * 0.065 * b;
      }
      for (let i = 0; i < 4; i++) front(G.sphereLo, M.gold, 0.14 + i * 0.06, 0.13 * b, { scale: 0.007 });
      const bow = mat(L.tie);
      for (const s of [-1, 1]) front(new THREE.ConeGeometry(0.02, 0.04, 4), bow, 0.535, 0.1 * b, { rot: [0, 0, (s * Math.PI) / 2] }).position.setX(s * 0.02);
    } else if (outfit === 'hoodie') {
      const hood = mesh(new THREE.TorusGeometry(0.085, 0.035, 10, 20), M.cloth, { pos: [0, 0.54, -0.035], rot: [Math.PI / 2 + 0.3, 0, 0] });
      this.torso.add(hood);
      for (const s of [-1, 1]) front(G.cyl, M.shirt, 0.46, 0.124 * b, { scale: [0.004, 0.1, 0.004] }).position.setX(s * 0.03);
      front(new THREE.BoxGeometry(0.2 * b, 0.09, 0.012), mat(new THREE.Color(L.color).multiplyScalar(0.8)), 0.12, 0.118 * b);
    } else if (outfit === 'polo') {
      front(vShape(0.07, 0.09), mat(new THREE.Color(L.color).multiplyScalar(0.7)), 0.545, 0.115 * b, { rot: [-0.3, 0, 0] });
      for (let i = 0; i < 2; i++) front(G.sphereLo, M.shirt, 0.46 + i * 0.03, 0.128 * b, { scale: 0.005 });
      const collar = mesh(new THREE.TorusGeometry(0.06, 0.014, 6, 18), M.cloth, { pos: [0, 0.555, 0.0], rot: [Math.PI / 2, 0, 0] });
      this.torso.add(collar);
    } else {
      // tee: crew neck
      const neck = mesh(new THREE.TorusGeometry(0.055, 0.01, 6, 18), mat(new THREE.Color(L.color).multiplyScalar(0.7)), { pos: [0, 0.56, 0.005], rot: [Math.PI / 2, 0, 0] });
      this.torso.add(neck);
    }
    if (L.chain) {
      const chain = mesh(new THREE.TorusGeometry(0.07, 0.004, 6, 24, Math.PI), M.gold, { pos: [0, 0.54, 0.03], rot: [Math.PI * 0.62, 0, Math.PI], shadow: false });
      this.torso.add(chain);
    }
    // Neck
    this.neck = mesh(G.cyl, M.skin, { pos: [0, 0.6, 0], scale: [0.048, 0.09, 0.048] });
    this.torso.add(this.neck);

    // Legs (static pose): thighs forward, shins down; trousers + shoes.
    const trousers = L.outfit === 'suit' ? mat(new THREE.Color(L.color).multiplyScalar(0.4)) : L.outfit === 'leather' || L.outfit === 'hoodie' || L.outfit === 'tee' ? M.denim : mat('#2a2a30');
    for (const s of [-1, 1]) {
      const hip = new THREE.Vector3(s * 0.085 * b, hipY + 0.02, 0);
      const knee = this.standing ? new THREE.Vector3(s * 0.09, 0.5, 0.02) : new THREE.Vector3(s * 0.1 * b, hipY + 0.03, 0.42);
      const ankle = this.standing ? new THREE.Vector3(s * 0.09, 0.08, 0) : new THREE.Vector3(s * 0.11 * b, 0.09, 0.47);
      const thigh = mesh(G.cylTaper, trousers);
      segment(thigh, hip, knee, 0.072 * b);
      const shin = mesh(G.cylTaper, trousers);
      segment(shin, knee, ankle, 0.055 * b);
      const kneeCap = mesh(G.sphereLo, trousers, { pos: knee.toArray(), scale: 0.06 * b });
      const shoe = mesh(new RoundedBoxGeometry(0.1, 0.07, 0.24, 2, 0.03), M.shoe, { pos: [ankle.x, 0.04, ankle.z + 0.06] });
      this.root.add(thigh, shin, kneeCap, shoe);
    }
    const pelvis = mesh(G.sphere, trousers, { pos: [0, hipY + 0.03, 0], scale: [0.16 * b, 0.07, 0.12] });
    this.root.add(pelvis);
  }

  buildHead() {
    const L = this.look;
    const M = this.mats;
    const hi = this.detail === 'high';
    const sg = hi ? G.sphere : G.sphereLo;
    this.head = new THREE.Group();
    this.head.position.set(0, 0.73, 0.01);
    this.torso.add(this.head);
    const h = this.head;
    // skull + jaw
    h.add(mesh(sg, M.skin, { scale: [0.092, 0.108, 0.1] }));
    h.add(mesh(sg, M.skin, { pos: [0, -0.05, 0.022], scale: [0.072, 0.06, 0.07] }));
    // ears
    for (const s of [-1, 1]) h.add(mesh(sg, M.skin, { pos: [s * 0.09, -0.005, -0.005], scale: [0.014, 0.028, 0.02] }));
    // nose
    h.add(mesh(sg, M.skin, { pos: [0, -0.012, 0.098], scale: [0.016, 0.024, 0.02] }));
    h.add(mesh(sg, M.skin, { pos: [0, -0.03, 0.1], scale: [0.02, 0.012, 0.014] }));
    // eyes
    this.eyes = [];
    for (const s of [-1, 1]) {
      const eye = new THREE.Group();
      eye.position.set(s * 0.034, 0.018, 0.078);
      const iris = mesh(sg, eyeMaterial(L.iris), { scale: 0.019, shadow: false });
      eye.add(iris);
      // upper lid: a skin shell that slides down to blink
      const lid = mesh(sg, M.skin, { pos: [0, 0.004, 0.002], scale: [0.0205, 0.006, 0.0205], shadow: false });
      eye.add(lid);
      h.add(eye);
      this.eyes.push({ eye, lid, iris });
    }
    // brows
    this.brows = [];
    for (const s of [-1, 1]) {
      const brow = mesh(new THREE.BoxGeometry(0.036, 0.0075, 0.01), M.hair, { pos: [s * 0.035, 0.047, 0.091], shadow: false });
      h.add(brow);
      this.brows.push({ brow, side: s });
    }
    // mouth: an arc of lip that flips for smile / frown, plus an inner mouth for laughs
    this.mouth = new THREE.Group();
    this.mouth.position.set(0, -0.058, 0.088);
    const lip = mesh(new THREE.TorusGeometry(0.022, 0.005, 6, 16, Math.PI), M.lips, { shadow: false });
    this.lip = lip;
    this.mouthOpen = mesh(G.sphereLo, mat('#3a1010'), { scale: [0.018, 0.001, 0.006], pos: [0, 0.004, -0.002], shadow: false });
    this.mouth.add(lip, this.mouthOpen);
    h.add(this.mouth);
    // hair
    const hairM = M.hair;
    const cap = (thetaLen, scale = [0.098, 0.113, 0.106], pos = [0, 0.006, -0.006]) => mesh(new THREE.SphereGeometry(1, hi ? 24 : 12, 12, 0, Math.PI * 2, 0, thetaLen), hairM, { pos, scale });
    switch (L.hairStyle) {
      case 'short':
        h.add(cap(Math.PI * 0.42));
        h.add(mesh(sg, hairM, { pos: [0, -0.005, -0.03], scale: [0.094, 0.09, 0.08] }));
        break;
      case 'side': {
        h.add(cap(Math.PI * 0.45));
        const part = mesh(sg, hairM, { pos: [-0.04, 0.085, 0.02], scale: [0.06, 0.03, 0.08], rot: [0, 0, 0.3] });
        h.add(part, mesh(sg, hairM, { pos: [0, -0.005, -0.03], scale: [0.094, 0.09, 0.08] }));
        break;
      }
      case 'slick':
        h.add(cap(Math.PI * 0.4, [0.097, 0.112, 0.108]));
        h.add(mesh(sg, hairM, { pos: [0, 0.0, -0.035], scale: [0.092, 0.095, 0.08] }));
        break;
      case 'buzz':
        h.add(cap(Math.PI * 0.4, [0.094, 0.11, 0.103]));
        break;
      case 'long':
        h.add(cap(Math.PI * 0.48));
        h.add(mesh(new RoundedBoxGeometry(0.19, 0.24, 0.06, 2, 0.025), hairM, { pos: [0, -0.07, -0.06] }));
        for (const s of [-1, 1]) h.add(mesh(new RoundedBoxGeometry(0.035, 0.2, 0.06, 2, 0.015), hairM, { pos: [s * 0.088, -0.06, 0.0] }));
        break;
      case 'bun':
        h.add(cap(Math.PI * 0.46));
        h.add(mesh(sg, hairM, { pos: [0, 0.07, -0.085], scale: 0.042 }));
        h.add(mesh(sg, hairM, { pos: [0, -0.005, -0.03], scale: [0.094, 0.09, 0.08] }));
        break;
      case 'curly': {
        const parts = [];
        const r = rngFrom(hashString(L.hair + L.skin));
        for (let i = 0; i < (hi ? 46 : 16); i++) {
          const th = r() * Math.PI * 0.5;
          const ph = r() * Math.PI * 2;
          const g = new THREE.SphereGeometry(0.022, 8, 6);
          g.translate(Math.sin(th) * Math.cos(ph) * 0.095, Math.cos(th) * 0.105 + 0.005, Math.sin(th) * Math.sin(ph) * 0.1 - 0.01);
          parts.push(g);
        }
        h.add(mesh(mergeGeometries(parts), hairM));
        break;
      }
      case 'mohawk':
        h.add(cap(Math.PI * 0.4, [0.093, 0.109, 0.102]));
        for (let i = 0; i < 6; i++) {
          const a = -0.9 + i * 0.4;
          h.add(mesh(new THREE.ConeGeometry(0.016, 0.07, 6), hairM, { pos: [0, Math.cos(a) * 0.115, Math.sin(a) * 0.11], rot: [a, 0, 0] }));
        }
        break;
      default:
        break; // bald
    }
    // facial hair
    if (L.facial === 'beard' || L.facial === 'stubble') {
      const beardMat = L.facial === 'stubble' ? mat(new THREE.Color(L.hair).lerp(new THREE.Color(L.skin), 0.55), { roughness: 0.95 }) : hairM;
      const beard = mesh(new THREE.SphereGeometry(1, 16, 10, 0, Math.PI * 2, Math.PI * 0.45, Math.PI * 0.55), beardMat, { pos: [0, -0.035, 0.012], scale: L.facial === 'stubble' ? [0.074, 0.075, 0.08] : [0.08, 0.09, 0.088] });
      h.add(beard);
    }
    if (L.facial === 'mustache' || L.facial === 'beard' || L.facial === 'goatee') {
      for (const s of [-1, 1]) h.add(mesh(new RoundedBoxGeometry(0.03, 0.01, 0.012, 1, 0.004), hairM, { pos: [s * 0.015, -0.042, 0.1], rot: [0, 0, -s * 0.25], shadow: false }));
    }
    if (L.facial === 'goatee') h.add(mesh(sg, hairM, { pos: [0, -0.095, 0.07], scale: [0.018, 0.025, 0.015] }));
    // hats
    const hatColor = pick(rngFrom(hashString(L.color)), ['#1a1a1a', '#3a2a1a', '#5a4630', '#20304a', '#6a1a1a']);
    const hatM = mat(hatColor, { roughness: 0.8 });
    switch (L.hat) {
      case 'fedora': {
        h.add(mesh(new THREE.CylinderGeometry(0.17, 0.17, 0.008, 28), hatM, { pos: [0, 0.07, 0], scale: [1, 1, 0.92], rot: [-0.06, 0, 0] }));
        h.add(mesh(new THREE.CylinderGeometry(0.085, 0.1, 0.1, 20), hatM, { pos: [0, 0.12, -0.005] }));
        h.add(mesh(new THREE.CylinderGeometry(0.1, 0.1, 0.022, 20), mat('#111'), { pos: [0, 0.085, -0.005], shadow: false }));
        break;
      }
      case 'cowboy': {
        const brim = new THREE.LatheGeometry([new THREE.Vector2(0.09, 0.012), new THREE.Vector2(0.15, 0.0), new THREE.Vector2(0.2, 0.03), new THREE.Vector2(0.205, 0.035)], 28);
        const b = mesh(brim, hatM, { pos: [0, 0.068, 0], scale: [1, 1, 0.85] });
        b.material = hatM.clone();
        b.material.side = THREE.DoubleSide;
        h.add(b, mesh(new THREE.CylinderGeometry(0.075, 0.1, 0.12, 20), hatM, { pos: [0, 0.13, -0.005] }));
        h.add(mesh(new THREE.CylinderGeometry(0.1, 0.1, 0.018, 20), mat('#d6a046', { metalness: 0.6 }), { pos: [0, 0.085, -0.005], shadow: false }));
        break;
      }
      case 'beanie':
        h.add(mesh(new THREE.SphereGeometry(1, 20, 12, 0, Math.PI * 2, 0, Math.PI * 0.5), M.cloth, { pos: [0, 0.03, -0.005], scale: [0.104, 0.12, 0.11] }));
        h.add(mesh(new THREE.TorusGeometry(0.1, 0.014, 8, 24), M.cloth, { pos: [0, 0.035, -0.005], rot: [Math.PI / 2, 0, 0] }));
        break;
      case 'cap':
        h.add(mesh(new THREE.SphereGeometry(1, 20, 12, 0, Math.PI * 2, 0, Math.PI * 0.5), M.cloth, { pos: [0, 0.025, -0.005], scale: [0.102, 0.105, 0.108] }));
        h.add(mesh(new THREE.CylinderGeometry(0.09, 0.09, 0.008, 20, 1, false, -Math.PI / 2, Math.PI), M.cloth, { pos: [0, 0.035, 0.07], rot: [0.12, 0, 0] }));
        break;
      case 'visor': {
        // the classic green dealer's visor
        const green = new THREE.MeshStandardMaterial({ color: '#1f9a5a', transparent: true, opacity: 0.75, roughness: 0.3, side: THREE.DoubleSide });
        h.add(mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.008, 24, 1, false, -Math.PI * 0.55, Math.PI * 1.1), green, { pos: [0, 0.055, 0.04], rot: [0.2, 0, 0], shadow: false }));
        h.add(mesh(new THREE.TorusGeometry(0.098, 0.008, 6, 28), mat('#1b1b1b'), { pos: [0, 0.055, -0.005], rot: [Math.PI / 2 - 0.12, 0, 0] }));
        break;
      }
      default:
        break;
    }
    // glasses
    if (L.glasses === 'shades') {
      const black = mat('#050505', { metalness: 0.6, roughness: 0.15 });
      for (const s of [-1, 1]) h.add(mesh(new RoundedBoxGeometry(0.042, 0.026, 0.008, 2, 0.006), black, { pos: [s * 0.035, 0.018, 0.1], shadow: false }));
      h.add(mesh(new THREE.BoxGeometry(0.03, 0.005, 0.005), black, { pos: [0, 0.026, 0.103], shadow: false }));
      for (const s of [-1, 1]) h.add(mesh(new THREE.BoxGeometry(0.004, 0.004, 0.09), black, { pos: [s * 0.088, 0.022, 0.055], shadow: false }));
    } else if (L.glasses === 'round') {
      const rim = M.gold;
      for (const s of [-1, 1]) {
        h.add(mesh(new THREE.TorusGeometry(0.019, 0.0025, 6, 18), rim, { pos: [s * 0.035, 0.018, 0.101], shadow: false }));
        h.add(mesh(new THREE.CircleGeometry(0.018, 16), new THREE.MeshStandardMaterial({ color: '#cfe6ff', transparent: true, opacity: 0.18, roughness: 0.05 }), { pos: [s * 0.035, 0.018, 0.1], shadow: false }));
        h.add(mesh(new THREE.BoxGeometry(0.003, 0.003, 0.09), rim, { pos: [s * 0.088, 0.022, 0.055], shadow: false }));
      }
      h.add(mesh(new THREE.TorusGeometry(0.008, 0.002, 4, 10, Math.PI), rim, { pos: [0, 0.02, 0.104], shadow: false }));
    }
  }

  buildArms() {
    const M = this.mats;
    const b = this.look.build;
    this.arms = [];
    const handGeo = (s) => {
      const palm = new RoundedBoxGeometry(0.075, 0.026, 0.08, 2, 0.01);
      palm.translate(0, 0, 0.04);
      const fingers = new RoundedBoxGeometry(0.07, 0.02, 0.06, 2, 0.009);
      fingers.translate(0, -0.004, 0.1);
      const thumb = new RoundedBoxGeometry(0.022, 0.02, 0.055, 1, 0.008);
      thumb.rotateY(-s * 0.6);
      thumb.translate(-s * 0.045, 0.002, 0.045);
      return mergeGeometries([palm, fingers, thumb]);
    };
    for (const s of [-1, 1]) {
      const upper = mesh(G.cylTaper, this.sleeveMat);
      const fore = mesh(G.cylTaper, this.sleeveMat);
      const shoulder = mesh(G.sphere, this.sleeveMat, { scale: 0.062 * b, pos: [s * 0.185 * b, 0.5, 0] });
      this.torso.add(shoulder); // fixed to the torso, merged with it below
      const elbow = mesh(G.sphereLo, this.sleeveMat, { scale: 0.047 * b });
      const cuff = mesh(G.cyl, this.look.outfit === 'suit' ? M.shirt : this.sleeveMat, { shadow: false });
      const hand = new THREE.Group();
      hand.add(mesh(handGeo(s), M.skin));
      if (s === -1 && this.look.watch) hand.add(mesh(new THREE.TorusGeometry(0.03, 0.007, 6, 16), M.gold, { pos: [0, 0, -0.01], shadow: false }));
      elbow.castShadow = false;
      cuff.castShadow = false;
      this.root.add(upper, fore, elbow, cuff, hand);
      this.arms.push({
        side: s,
        upper,
        fore,
        shoulder,
        elbow,
        cuff,
        hand,
        target: new THREE.Vector3(),
        smooth: new THREE.Vector3(s * 0.17, 0.86, 0.36),
        elbowPos: new THREE.Vector3(),
        a: 0.29 * b,
        b: 0.27 * b,
      });
    }
  }

  // ------------------------------------------------------------------ behaviour
  /** Queue a gesture: bet, raise, call, allin, check, fold, peek, win, lose, bust, emote. */
  play(kind) {
    const dur = { bet: 1.1, call: 1.0, raise: 1.2, allin: 1.6, check: 0.9, fold: 0.9, peek: 1.8, win: 2.4, lose: 1.8, bust: 2.6, emote: 1.4, fidget: 1.6 }[kind] ?? 1;
    // a new gesture replaces any running one (except a peek stays if just betting blinds)
    this.actions = [{ kind, t: 0, dur }];
    if (kind === 'win') this.moodTarget = 1;
    if (kind === 'lose' || kind === 'bust') this.moodTarget = -1;
    if (kind === 'fold') this.moodTarget = -0.3;
    if (kind === 'allin') this.moodTarget = 0.4;
  }

  setThinking(on) {
    this.thinking = on;
  }

  /** Where things are, in this avatar's local space (computed by the table). */
  setSpots(spots) {
    for (const k in spots) this.spots[k].copy(spots[k]);
  }

  update(dt) {
    this.time += dt;
    const t = this.time;
    const S = this.spots;
    // ---- base pose
    let lean = this.folded || this.sittingOut ? -0.1 : 0.04;
    let headPitchAdd = 0;
    let headYawAdd = 0;
    let headRoll = 0;
    const L = this.arms[0].target.copy(S.rest).add(new THREE.Vector3(-0.17, 0, 0));
    const R = this.arms[1].target.copy(S.rest).add(new THREE.Vector3(0.17, 0, 0));
    if (this.standing && this.prop === 'glass') {
      // polishing a glass: the right hand circles over the left
      const w = t * 2.6;
      L.set(-0.06, this.hipY + 0.17, 0.34);
      R.set(-0.01 + Math.cos(w) * 0.035, this.hipY + 0.25 + Math.sin(w) * 0.025, 0.36);
    } else if (this.standing) {
      // hands resting on the counter
      L.set(-0.2, this.hipY + 0.14, 0.38);
      R.set(0.2, this.hipY + 0.14 + Math.max(0, Math.sin(t * 0.7)) * 0.01, 0.38);
    }
    if (this.sittingOut) {
      // arms crossed
      L.set(0.1, this.hipY + 0.36, 0.17);
      R.set(-0.1, this.hipY + 0.33, 0.18);
    } else if (this.thinking && !this.actions.length) {
      // hand on chin, slight head tilt
      R.set(0.03, this.hipY + 0.62, 0.17);
      headRoll = 0.1;
      headPitchAdd = 0.08;
      lean = 0.1;
      L.copy(S.rest).add(new THREE.Vector3(-0.12, 0, 0.02));
    }
    // idle breathing
    const breath = Math.sin(t * 1.7);
    this.chest.scale.y = 1 + breath * 0.008;
    // ---- gestures
    const act = this.actions[0];
    let mouthOpen = 0;
    let browRaise = 0;
    if (act) {
      act.t += dt;
      const p = Math.min(1, act.t / act.dur);
      const k = bump(p);
      switch (act.kind) {
        case 'bet':
        case 'call':
        case 'raise': {
          // pick chips from the stack, slide them to the betting line
          const toStack = Math.min(1, p / 0.3);
          const toBet = Math.min(1, Math.max(0, (p - 0.3) / 0.35));
          const back = Math.max(0, (p - 0.7) / 0.3);
          R.lerp(S.stack, ease(toStack) * (1 - back));
          R.lerp(S.bet, ease(toBet) * (1 - back));
          R.y += Math.sin(toBet * Math.PI) * 0.04;
          lean = 0.04 + k * 0.2;
          headPitchAdd = k * 0.25;
          break;
        }
        case 'allin': {
          // both hands push the whole stack forward
          const push = ease(Math.min(1, p / 0.45)) * (1 - Math.max(0, (p - 0.75) / 0.25));
          L.lerp(new THREE.Vector3(S.bet.x - 0.1, S.bet.y + 0.02, S.bet.z), push);
          R.lerp(new THREE.Vector3(S.bet.x + 0.1, S.bet.y + 0.02, S.bet.z), push);
          lean = 0.04 + push * 0.32;
          headPitchAdd = push * 0.1;
          browRaise = -push * 0.8;
          break;
        }
        case 'check':
          // two knuckle taps on the rail
          R.copy(S.rest).add(new THREE.Vector3(0.08, Math.abs(Math.sin(p * Math.PI * 2)) * 0.05 * (1 - p), 0.06));
          break;
        case 'fold': {
          // flick cards towards the middle, shake the head slightly
          const f = ease(Math.min(1, p / 0.35)) * (1 - Math.max(0, (p - 0.5) / 0.5));
          R.lerp(S.cards, f);
          R.y += f * 0.05;
          headYawAdd = Math.sin(p * Math.PI * 4) * 0.12 * (1 - p);
          lean = 0.04 + f * 0.1;
          break;
        }
        case 'peek': {
          // cup the hole cards and lift a corner to look
          const c = ease(Math.min(1, p / 0.3)) * (1 - Math.max(0, (p - 0.75) / 0.25));
          L.lerp(new THREE.Vector3(S.cards.x - 0.07, S.cards.y + 0.03, S.cards.z - 0.04), c);
          R.lerp(new THREE.Vector3(S.cards.x + 0.06, S.cards.y + 0.04 + Math.sin(p * Math.PI) * 0.03, S.cards.z - 0.05), c);
          lean = 0.04 + c * 0.2;
          headPitchAdd = c * 0.45;
          break;
        }
        case 'win': {
          // arms up, then a fist pump
          const up = ease(Math.min(1, p / 0.25)) * (1 - Math.max(0, (p - 0.7) / 0.3));
          L.lerp(new THREE.Vector3(-0.28, this.hipY + 1.0, 0.12), up);
          R.lerp(new THREE.Vector3(0.28, this.hipY + 1.0 + Math.sin(p * 18) * 0.05, 0.12), up);
          lean = 0.04 - up * 0.12;
          headPitchAdd = -up * 0.25;
          mouthOpen = up;
          browRaise = up;
          break;
        }
        case 'lose': {
          const d = ease(Math.min(1, p / 0.3)) * (1 - Math.max(0, (p - 0.8) / 0.2));
          R.lerp(new THREE.Vector3(0.05, this.hipY + 0.72, 0.16), d); // hand to forehead
          lean = 0.04 - d * 0.12;
          headPitchAdd = d * 0.3;
          browRaise = d * 0.5;
          break;
        }
        case 'bust': {
          const d = ease(Math.min(1, p / 0.3));
          L.lerp(new THREE.Vector3(-0.08, this.hipY + 0.72, 0.15), d);
          R.lerp(new THREE.Vector3(0.08, this.hipY + 0.72, 0.15), d);
          lean = -d * 0.2;
          headPitchAdd = d * 0.4;
          break;
        }
        case 'emote':
          R.lerp(new THREE.Vector3(0.24, this.hipY + 0.78, 0.2), k);
          R.x += Math.sin(p * 20) * 0.03 * k;
          mouthOpen = k * 0.6;
          browRaise = k * 0.6;
          break;
        case 'fidget':
          // riffle chips beside the stack
          R.lerp(S.stack, ease(k));
          R.y += Math.abs(Math.sin(p * 30)) * 0.012 * k;
          break;
      }
      if (p >= 1) this.actions.shift();
    } else if (!this.thinking && !this.sittingOut && !this.folded) {
      this.nextFidget -= dt;
      if (this.nextFidget <= 0) {
        this.nextFidget = 8 + Math.random() * 14;
        this.play('fidget');
      }
    }

    // ---- mood (face) decays back to neutral
    this.mood += (this.moodTarget - this.mood) * Math.min(1, dt * 4);
    this.moodTarget *= Math.exp(-dt * 0.35);
    const m = this.mood;
    this.lip.rotation.z = m >= -0.15 ? Math.PI : 0; // smile vs frown
    this.lip.scale.set(1, 0.4 + Math.abs(m) * 0.9, 1);
    this.lip.position.y = m >= -0.15 ? 0.004 : -0.01;
    this.mouthOpen.scale.y = 0.001 + mouthOpen * 0.012;
    for (const { brow, side } of this.brows) {
      brow.position.y = 0.047 + browRaise * 0.006 + (this.thinking ? -0.002 : 0);
      brow.rotation.z = side * (m < -0.2 ? -0.25 : this.thinking ? 0.18 : browRaise < 0 ? 0.22 : 0);
    }

    // ---- blink
    this.nextBlink -= dt;
    if (this.nextBlink <= 0) {
      this.blink = 0.16;
      this.nextBlink = 2 + Math.random() * 4;
    }
    const closed = this.blink > 0 ? 1 : this.folded && this.sittingOut ? 0.6 : 0;
    this.blink = Math.max(0, this.blink - dt);
    for (const { lid } of this.eyes) {
      lid.scale.y = 0.006 + closed * 0.016;
      lid.position.y = 0.004 - closed * 0.003;
    }

    // ---- torso lean + head look
    this.torso.rotation.x += (lean - this.torso.rotation.x) * Math.min(1, dt * 6);
    this.torso.rotation.z = Math.sin(t * 0.6) * 0.01;
    let yaw = 0;
    let pitch = 0;
    if (this.lookTarget) {
      this.root.updateWorldMatrix(true, false);
      const local = this.root.worldToLocal(this.lookTarget.clone());
      const headPos = new THREE.Vector3(0, this.hipY + 0.73, 0);
      const d = local.sub(headPos);
      yaw = THREE.MathUtils.clamp(Math.atan2(d.x, d.z), -1.1, 1.1);
      pitch = THREE.MathUtils.clamp(-Math.atan2(d.y, Math.hypot(d.x, d.z)), -0.5, 0.6);
    }
    this.nextGlance -= dt;
    if (this.nextGlance <= 0) {
      this.nextGlance = 2 + Math.random() * 5;
      this.glance.set((Math.random() - 0.5) * 0.5, (Math.random() - 0.5) * 0.2);
    }
    this.glance.multiplyScalar(Math.exp(-dt * 0.8));
    const ty = yaw + headYawAdd + this.glance.x;
    const tp = pitch + headPitchAdd + this.glance.y;
    const k = Math.min(1, dt * 5);
    this.headYaw += (ty - this.headYaw) * k;
    this.headPitch += (tp - this.headPitch) * k;
    this.head.rotation.set(this.headPitch - this.torso.rotation.x * 0.6, this.headYaw, headRoll * 0.9, 'YXZ');
    // eyes lead the head a little
    for (const { iris } of this.eyes) {
      iris.rotation.y = THREE.MathUtils.clamp((ty - this.headYaw) * 0.8, -0.45, 0.45);
      iris.rotation.x = THREE.MathUtils.clamp((tp - this.headPitch) * 0.8, -0.3, 0.3);
    }

    // ---- arms (IK)
    this.torso.updateMatrix();
    for (const arm of this.arms) {
      arm.smooth.lerp(arm.target, Math.min(1, dt * 9));
      const sh = new THREE.Vector3(arm.side * 0.185 * this.look.build, 0.5, 0).applyMatrix4(this.torso.matrix);
      const T = arm.smooth.clone();
      const pole = new THREE.Vector3(arm.side * 0.9, -1, -0.5);
      const E = solveElbow(sh, T, arm.a, arm.b, pole, arm.elbowPos);
      segment(arm.upper, sh, E, 0.052 * this.look.build);
      segment(arm.fore, E, T, 0.042 * this.look.build);
      arm.elbow.position.copy(E);
      const dir = new THREE.Vector3().subVectors(T, E).normalize();
      const wrist = T.clone().addScaledVector(dir, -0.03);
      segment(arm.cuff, wrist, T.clone().addScaledVector(dir, -0.07), 0.046);
      arm.hand.position.copy(T);
      const look = new THREE.Matrix4().lookAt(T.clone().add(dir), T, UP);
      arm.hand.quaternion.setFromRotationMatrix(look);
    }
  }

  dispose() {
    this.root.traverse((o) => {
      if (o.isMesh && !Object.values(G).includes(o.geometry)) o.geometry.dispose();
    });
  }
}
