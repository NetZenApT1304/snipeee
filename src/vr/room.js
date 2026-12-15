// The casino around the table. Everything static is merged by material at
// the end (bakeStatic) so the whole room costs a few dozen draw calls, which
// keeps it smooth on standalone headsets. Animated pieces (slot screens,
// neon flicker, dust, the bartender and the players at the other tables)
// are updated in update().

import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { carpetTexture, damaskTexture, woodTexture, marbleTexture, leatherTexture, ceilingTexture, posterTexture, slotScreen, neonTexture, noiseTexture, seeded, tex } from './proceduralTextures.js';
import { buildPokerTable } from './tableModel.js';
import { bakeChildren } from './bake.js';
import { Avatar, lookFor } from './avatar.js';
import { BOT_NAMES } from '../poker/bot.js';
import { FELT_Y } from './world.js';

const W = 8; // half width (x)
const BACK = -7.5;
const FRONT = 5.5;
const H = 4.2;

const std = (o) => new THREE.MeshStandardMaterial({ roughness: 0.7, ...o });

function box(w, h, d, material, x, y, z, parent, { ry = 0, rounded = 0 } = {}) {
  const g = rounded ? new RoundedBoxGeometry(w, h, d, 2, rounded) : new THREE.BoxGeometry(w, h, d);
  const m = new THREE.Mesh(g, material);
  m.position.set(x, y, z);
  m.rotation.y = ry;
  parent.add(m);
  return m;
}

export function buildRoom(scene, { renderer } = {}) {
  const statics = new THREE.Group(); // merged at the end
  const live = new THREE.Group(); // animated / instanced, left as-is
  scene.add(statics, live);
  const updaters = [];
  const rng = seeded(99);

  // ---------------------------------------------------------------- materials
  const M = {
    carpet: std({ map: carpetTexture(), roughness: 0.95 }),
    wallpaper: std({ map: damaskTexture(), roughness: 0.9 }),
    wainscot: std({ map: woodTexture({ panel: true, seed: 4 }), roughness: 0.45 }),
    darkWood: std({ map: woodTexture({ base: '#3a1f10', dark: '#1e0e06', light: '#5a3420', seed: 9 }), roughness: 0.4 }),
    trim: std({ color: '#2a170c', roughness: 0.4 }),
    brass: std({ color: '#c6964a', metalness: 0.9, roughness: 0.28 }),
    chrome: std({ color: '#d8dde4', metalness: 1, roughness: 0.15 }),
    marble: std({ map: marbleTexture(), roughness: 0.18 }),
    greenMarble: std({ map: marbleTexture({ base: '#16362c', vein: 'rgba(200,230,210,0.35)', seed: 8 }), roughness: 0.15 }),
    ceiling: std({ map: ceilingTexture(), roughness: 0.9 }),
    velvet: std({ color: '#7a0f1e', roughness: 0.95 }),
    leather: std({ color: '#3b1414', roughness: 0.45 }),
    black: std({ color: '#0d0d10', roughness: 0.5 }),
    mirror: std({ color: '#7d8a99', metalness: 1, roughness: 0.06 }),
    warm: new THREE.MeshBasicMaterial({ color: '#ffd9a0' }),
  };
  M.carpet.map.repeat.set(6, 5);

  // ---------------------------------------------------------------- floor & ceiling
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(W * 2, FRONT - BACK), M.carpet);
  floor.rotation.x = -Math.PI / 2;
  floor.position.z = (FRONT + BACK) / 2;
  floor.receiveShadow = true;
  scene.add(floor); // kept separate: it receives the table's shadow
  const ceil = new THREE.Mesh(new THREE.PlaneGeometry(W * 2, FRONT - BACK), M.ceiling);
  ceil.rotation.x = Math.PI / 2;
  ceil.position.set(0, H, (FRONT + BACK) / 2);
  statics.add(ceil);
  // recessed downlights
  const disc = new THREE.CircleGeometry(0.09, 20);
  for (let x = -6; x <= 6; x += 3)
    for (let z = -6; z <= 4; z += 2.5) {
      if (Math.abs(x) < 1.5 && Math.abs(z) < 1.5) continue;
      const d = new THREE.Mesh(disc, M.warm);
      d.rotation.x = Math.PI / 2;
      d.position.set(x, H - 0.005, z);
      statics.add(d);
      const rim = new THREE.Mesh(new THREE.TorusGeometry(0.1, 0.012, 6, 20), M.brass);
      rim.rotation.x = Math.PI / 2;
      rim.position.set(x, H - 0.01, z);
      statics.add(rim);
    }
  // coffered dome ring over the main table
  for (const [r, y] of [
    [1.9, H - 0.06],
    [1.6, H - 0.12],
  ]) {
    const t = new THREE.Mesh(new THREE.TorusGeometry(r, 0.06, 8, 64), M.trim);
    t.rotation.x = Math.PI / 2;
    t.position.y = y;
    statics.add(t);
  }
  const domeGold = new THREE.Mesh(new THREE.TorusGeometry(1.75, 0.02, 6, 64), M.brass);
  domeGold.rotation.x = Math.PI / 2;
  domeGold.position.y = H - 0.09;
  statics.add(domeGold);

  // ---------------------------------------------------------------- walls
  function wall(length, x, z, ry) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    g.rotation.y = ry;
    const wains = M.wainscot.clone();
    wains.map = M.wainscot.map.clone();
    wains.map.repeat.set(length / 1.15, 1);
    wains.map.needsUpdate = true;
    const paper = M.wallpaper.clone();
    paper.map = M.wallpaper.map.clone();
    paper.map.repeat.set(length / 1.4, 2);
    paper.map.needsUpdate = true;
    const lower = new THREE.Mesh(new THREE.PlaneGeometry(length, 1.15), wains);
    lower.position.set(0, 0.575, 0);
    const upper = new THREE.Mesh(new THREE.PlaneGeometry(length, H - 1.15), paper);
    upper.position.set(0, 1.15 + (H - 1.15) / 2, 0);
    g.add(lower, upper);
    box(length, 0.14, 0.03, M.trim, 0, 0.07, 0.015, g); // baseboard
    box(length, 0.06, 0.05, M.trim, 0, 1.15, 0.025, g); // chair rail
    box(length, 0.015, 0.055, M.brass, 0, 1.12, 0.03, g);
    box(length, 0.2, 0.12, M.trim, 0, H - 0.1, 0.06, g); // crown
    box(length, 0.02, 0.13, M.brass, 0, H - 0.21, 0.065, g);
    box(length, 0.03, 0.04, M.trim, 0, H - 0.6, 0.02, g); // picture rail
    statics.add(g);
    return g;
  }
  const backWall = wall(W * 2, 0, BACK, 0);
  const frontWall = wall(W * 2, 0, FRONT, Math.PI);
  const leftWall = wall(FRONT - BACK, -W, (FRONT + BACK) / 2, Math.PI / 2);
  const rightWall = wall(FRONT - BACK, W, (FRONT + BACK) / 2, -Math.PI / 2);

  // pilasters along the side walls
  for (const w of [leftWall, rightWall]) {
    for (const lx of [-5.5, -1.5, 2.5, 6.0]) {
      box(0.36, H - 0.3, 0.08, M.greenMarble, lx, (H - 0.3) / 2, 0.04, w);
      box(0.46, 0.18, 0.12, M.brass, lx, H - 0.35, 0.06, w);
      box(0.46, 0.22, 0.12, M.trim, lx, 0.11, 0.06, w);
    }
  }

  // ---------------------------------------------------------------- posters & sconces
  function poster(wallGroup, lx, kind, w = 0.9, h = 1.24) {
    const frameW = 0.07;
    const art = new THREE.Mesh(new THREE.PlaneGeometry(w, h), std({ map: posterTexture(kind), roughness: 0.6 }));
    art.position.set(lx, 2.3, 0.05);
    wallGroup.add(art);
    for (const [fx, fy, fw, fh] of [
      [0, h / 2 + frameW / 2, w + frameW * 2, frameW],
      [0, -h / 2 - frameW / 2, w + frameW * 2, frameW],
      [-w / 2 - frameW / 2, 0, frameW, h],
      [w / 2 + frameW / 2, 0, frameW, h],
    ])
      box(fw, fh, 0.05, M.brass, lx + fx, 2.3 + fy, 0.05, wallGroup);
    // picture light
    box(0.5, 0.04, 0.05, M.brass, lx, 2.3 + h / 2 + 0.18, 0.12, wallGroup);
    const bar = box(0.42, 0.015, 0.02, M.warm, lx, 2.3 + h / 2 + 0.155, 0.14, wallGroup);
    bar.userData.noShadow = true;
  }
  poster(leftWall, 5.2, 'flush');
  poster(leftWall, -4.8, 'vintage');
  poster(rightWall, -4.3, 'ace');
  poster(rightWall, 4.4, 'chips');
  poster(frontWall, -4.5, 'vintage');
  poster(frontWall, 4.5, 'flush');

  const glass = new THREE.MeshStandardMaterial({ color: '#ffd7a0', emissive: '#ffb35c', emissiveIntensity: 1.4, roughness: 0.3 });
  function sconce(wallGroup, lx, y = 2.05) {
    box(0.12, 0.22, 0.03, M.brass, lx, y, 0.015, wallGroup, { rounded: 0.01 });
    const arm = new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.012, 0.16), M.brass);
    arm.rotation.x = Math.PI / 2;
    arm.position.set(lx, y, 0.09);
    const shade = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.08, 0.14, 16, 1, true), glass);
    shade.position.set(lx, y + 0.06, 0.17);
    wallGroup.add(arm, shade);
  }
  for (const lx of [-6.2, -2.4, 1.6, 6.2]) sconce(backWall, lx === -2.4 || lx === 1.6 ? lx * 2.2 : lx);
  for (const w of [leftWall, rightWall]) for (const lx of [-3.5, 0.5, 4.3]) sconce(w, lx);
  for (const lx of [-6.5, -2.2, 2.2, 6.5]) sconce(frontWall, lx);

  // ---------------------------------------------------------------- freestanding columns
  const colProf = [
    [0, 0],
    [0.34, 0],
    [0.34, 0.08],
    [0.28, 0.12],
    [0.3, 0.18],
    [0.24, 0.24],
    [0.22, 0.3],
    [0.2, H - 0.5],
    [0.24, H - 0.42],
    [0.22, H - 0.36],
    [0.32, H - 0.24],
    [0.34, H - 0.16],
    [0.34, H],
    [0, H],
  ].map(([r, y]) => new THREE.Vector2(r, y));
  const colGeo = new THREE.LatheGeometry(colProf, 32);
  for (const [x, z] of [
    [-3.8, -4.6],
    [3.8, -4.6],
    [-6.6, 3.6],
    [6.6, 3.6],
  ]) {
    const c = new THREE.Mesh(colGeo, M.marble);
    c.position.set(x, 0, z);
    c.castShadow = true;
    statics.add(c);
    for (const y of [0.18, H - 0.36, H - 0.2]) {
      const r = new THREE.Mesh(new THREE.TorusGeometry(y < 1 ? 0.3 : 0.25, 0.025, 8, 32), M.brass);
      r.rotation.x = Math.PI / 2;
      r.position.set(x, y, z);
      statics.add(r);
    }
  }

  // ---------------------------------------------------------------- the bar (back wall)
  const barZ = -5.9; // front face of the counter
  const barLen = 6.4;
  const panel = M.wainscot.clone();
  panel.map = M.wainscot.map.clone();
  panel.map.repeat.set(barLen / 0.9, 1);
  panel.map.needsUpdate = true;
  box(barLen, 1.04, 0.62, panel, 0, 0.52, barZ - 0.31, statics);
  box(barLen + 0.2, 0.06, 0.8, M.marble, 0, 1.07, barZ - 0.3, statics, { rounded: 0.02 });
  box(barLen + 0.22, 0.02, 0.82, M.brass, 0, 1.035, barZ - 0.3, statics);
  // brass foot rail on posts
  const footRail = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, barLen), M.brass);
  footRail.rotation.z = Math.PI / 2;
  footRail.position.set(0, 0.22, barZ + 0.16);
  statics.add(footRail);
  for (let x = -3; x <= 3; x += 1) {
    const post = new THREE.Mesh(new THREE.CylinderGeometry(0.015, 0.015, 0.22), M.brass);
    post.position.set(x, 0.11, barZ + 0.12);
    statics.add(post);
  }
  // back bar: cabinet, mirror, shelves, lights
  box(barLen, 0.95, 0.5, M.darkWood, 0, 0.475, BACK + 0.3, statics);
  box(barLen + 0.1, 0.05, 0.55, M.marble, 0, 0.97, BACK + 0.3, statics);
  const mirror = new THREE.Mesh(new THREE.PlaneGeometry(barLen - 0.4, 1.7), M.mirror);
  mirror.position.set(0, 1.95, BACK + 0.02);
  statics.add(mirror);
  for (const x of [-barLen / 2, barLen / 2]) box(0.25, 2.6, 0.35, M.darkWood, x, 1.3 + 0.95 / 2, BACK + 0.18, statics);
  const shelfY = [1.35, 1.8, 2.25];
  const shelfGlow = new THREE.MeshBasicMaterial({ color: '#ffb866' });
  for (const y of shelfY) {
    box(barLen - 0.3, 0.025, 0.28, std({ color: '#cfe6ff', transparent: true, opacity: 0.35, roughness: 0.05 }), 0, y, BACK + 0.16, statics);
    box(barLen - 0.3, 0.012, 0.02, shelfGlow, 0, y - 0.02, BACK + 0.29, statics);
  }
  // bottles (instanced, many colours)
  const bottleGeo = new THREE.LatheGeometry(
    [
      [0, 0],
      [0.036, 0],
      [0.04, 0.01],
      [0.04, 0.2],
      [0.03, 0.24],
      [0.014, 0.27],
      [0.013, 0.33],
      [0.016, 0.34],
      [0, 0.345],
    ].map(([r, y]) => new THREE.Vector2(r, y)),
    12,
  );
  const perShelf = 30;
  const bottles = new THREE.InstancedMesh(bottleGeo, std({ roughness: 0.08, metalness: 0.1, transparent: true, opacity: 0.88 }), perShelf * shelfY.length);
  const bottleCols = ['#6b3a0f', '#2f5a1a', '#a07020', '#e8e2d0', '#1a3a6a', '#7a1010', '#c4c0a0', '#3a1a08', '#8a5a10'];
  const mtx = new THREE.Matrix4();
  let bi = 0;
  for (const y of shelfY)
    for (let k = 0; k < perShelf; k++) {
      const x = -barLen / 2 + 0.3 + k * ((barLen - 0.6) / (perShelf - 1)) + (rng() - 0.5) * 0.04;
      const s = 0.8 + rng() * 0.45;
      mtx.compose(new THREE.Vector3(x, y + 0.013, BACK + 0.16 + (rng() - 0.5) * 0.08), new THREE.Quaternion(), new THREE.Vector3(s, s * (0.85 + rng() * 0.3), s));
      bottles.setMatrixAt(bi, mtx);
      bottles.setColorAt(bi, new THREE.Color(bottleCols[Math.floor(rng() * bottleCols.length)]));
      bi++;
    }
  live.add(bottles);
  // glasses on the counter + beer taps
  const glassGeo = new THREE.LatheGeometry([new THREE.Vector2(0, 0), new THREE.Vector2(0.03, 0), new THREE.Vector2(0.036, 0.1), new THREE.Vector2(0.033, 0.1), new THREE.Vector2(0.028, 0.006), new THREE.Vector2(0, 0.006)], 14);
  const glassMat = std({ color: '#e6f4ff', transparent: true, opacity: 0.3, roughness: 0.04 });
  for (let k = 0; k < 7; k++) {
    const gl = new THREE.Mesh(glassGeo, glassMat);
    gl.position.set(-2.6 + k * 0.85 + rng() * 0.2, 1.1, barZ - 0.45 + rng() * 0.15);
    live.add(gl);
  }
  for (let k = 0; k < 4; k++) {
    const x = 1.6 + k * 0.22;
    box(0.05, 0.36, 0.05, M.chrome, x, 1.28, barZ - 0.55, statics, { rounded: 0.015 });
    box(0.03, 0.12, 0.03, [M.black, M.velvet, M.brass, M.black][k], x, 1.52, barZ - 0.55, statics, { rounded: 0.01 });
  }
  // pendant globes over the bar
  const globeMat = new THREE.MeshStandardMaterial({ color: '#fff0d0', emissive: '#ffcf8a', emissiveIntensity: 1.2, roughness: 0.2 });
  for (let x = -2.4; x <= 2.4; x += 1.6) {
    const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.004, 0.004, 1.3), M.black);
    cord.position.set(x, H - 0.65, barZ - 0.3);
    const globe = new THREE.Mesh(new THREE.SphereGeometry(0.12, 20, 14), globeMat);
    globe.position.set(x, H - 1.35, barZ - 0.3);
    const cap = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.06, 0.06, 16), M.brass);
    cap.position.set(x, H - 1.24, barZ - 0.3);
    statics.add(cord, globe, cap);
  }
  // stools
  for (let k = 0; k < 6; k++) {
    const x = -2.7 + k * 1.08;
    const z = barZ + 0.55;
    const base = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.24, 0.04, 24), M.brass);
    base.position.set(x, 0.02, z);
    const post = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.7), M.chrome);
    post.position.set(x, 0.37, z);
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.17, 0.012, 6, 24), M.chrome);
    ring.rotation.x = Math.PI / 2;
    ring.position.set(x, 0.3, z);
    const seat = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.18, 0.09, 24), M.leather);
    seat.position.set(x, 0.75, z);
    const top = new THREE.Mesh(new THREE.SphereGeometry(0.2, 24, 8, 0, Math.PI * 2, 0, Math.PI / 2), M.leather);
    top.scale.y = 0.25;
    top.position.set(x, 0.79, z);
    for (const m of [base, post, ring, seat, top]) m.castShadow = true;
    statics.add(base, post, ring, seat, top);
  }
  // bartender
  const bartender = new Avatar({ ...lookFor('Bartender Vic', 'Solid', '#1a1a1a'), outfit: 'vest', hairStyle: 'slick', facial: 'mustache', hat: 'none', glasses: 'none', tie: '#111111' }, { standing: true, chair: false, prop: 'glass', detail: 'high' });
  bartender.root.position.set(0.6, 0, barZ - 0.95);
  live.add(bartender.root);
  updaters.push((dt) => bartender.update(dt));

  // neon signs
  const neonPink = new THREE.Mesh(
    new THREE.PlaneGeometry(3.4, 0.85),
    new THREE.MeshBasicMaterial({ map: neonTexture('ACES HIGH', '#ff3aa0', { sub: '★  COCKTAIL LOUNGE  ★' }), transparent: true, depthWrite: false, toneMapped: false, blending: THREE.AdditiveBlending }),
  );
  neonPink.position.set(0, 3.25, BACK + 0.06);
  live.add(neonPink);
  const neonLight = new THREE.PointLight('#ff3aa0', 3, 6, 2);
  neonLight.position.set(0, 3.1, BACK + 0.6);
  live.add(neonLight);
  const barLight = new THREE.PointLight('#ffb866', 4, 6, 2);
  barLight.position.set(0, 2.2, barZ - 0.2);
  live.add(barLight);
  updaters.push((dt, t) => {
    // the odd neon stutter
    const f = Math.sin(t * 37) > 0.995 || (t % 11 > 10.85 && Math.sin(t * 90) > 0) ? 0.35 : 1;
    neonPink.material.opacity = f;
    neonLight.intensity = 3 * f;
  });

  // ---------------------------------------------------------------- slot machines (left wall)
  const slotCabinets = ['#5a0f2a', '#1a2a6a', '#4a1a6a', '#0f4a3a', '#6a3a0a', '#5a0f2a'];
  const slots = [];
  const topperTexts = [
    ['777', '#ff3a3a'],
    ['JACKPOT', '#ffd23a'],
    ['DIAMONDS', '#3ad0ff'],
    ['LUCKY ★', '#ff7af0'],
    ['BIG WIN', '#3aff7a'],
    ['777', '#ffd23a'],
  ];
  for (let i = 0; i < 6; i++) {
    const g = new THREE.Group();
    g.position.set(-W + 0.55, 0, -3.6 + i * 1.15);
    g.rotation.y = Math.PI / 2;
    const cab = std({ color: slotCabinets[i], metalness: 0.5, roughness: 0.35 });
    box(0.72, 1.0, 0.62, cab, 0, 0.5, 0, g, { rounded: 0.04 }); // base
    box(0.72, 0.8, 0.42, cab, 0, 1.4, -0.1, g, { rounded: 0.04 }); // head
    box(0.76, 0.04, 0.66, M.chrome, 0, 1.0, 0.0, g);
    box(0.68, 0.18, 0.26, M.black, 0, 0.93, 0.22, g, { rounded: 0.02 }).rotation.x = -0.5; // button deck
    const screen = slotScreen(i * 31 + 5);
    const scr = new THREE.Mesh(new THREE.PlaneGeometry(0.54, 0.4), new THREE.MeshStandardMaterial({ map: screen.texture, emissive: '#ffffff', emissiveMap: screen.texture, emissiveIntensity: 0.9, roughness: 0.2 }));
    scr.position.set(0, 1.42, 0.115);
    g.add(scr);
    box(0.6, 0.46, 0.02, M.chrome, 0, 1.42, 0.1, g);
    const [txt, col] = topperTexts[i];
    const topper = new THREE.Mesh(new THREE.PlaneGeometry(0.7, 0.2), new THREE.MeshBasicMaterial({ map: neonTexture(txt, col, { w: 512, h: 160, size: 90 }), transparent: true, toneMapped: false }));
    topper.position.set(0, 1.93, 0.0);
    box(0.74, 0.24, 0.3, M.black, 0, 1.92, -0.17, g, { rounded: 0.03 });
    g.add(topper);
    // glowing buttons
    const btns = [];
    for (let k = 0; k < 4; k++) {
      const b = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.02, 16), new THREE.MeshBasicMaterial({ color: ['#ff3a3a', '#ffd23a', '#3aff7a', '#3ad0ff'][k], toneMapped: false }));
      b.position.set(-0.22 + k * 0.145, 0.99, 0.25);
      b.rotation.x = -0.5;
      g.add(b);
      btns.push(b);
    }
    // lever
    const lever = new THREE.Group();
    lever.position.set(0.4, 1.15, 0.0);
    const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.012, 0.4), M.chrome);
    rod.position.y = 0.2;
    const knob = new THREE.Mesh(new THREE.SphereGeometry(0.045, 16, 12), std({ color: '#d01818', roughness: 0.25 }));
    knob.position.y = 0.42;
    lever.add(rod, knob);
    const hub = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.06, 16), M.chrome);
    hub.rotation.z = Math.PI / 2;
    hub.position.set(0.38, 1.15, 0);
    g.add(lever, hub);
    // stool in front
    const st = new THREE.Mesh(new THREE.CylinderGeometry(0.19, 0.19, 0.08, 20), M.leather);
    st.position.set(0, 0.62, 0.65);
    const sp = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 0.6), M.chrome);
    sp.position.set(0, 0.3, 0.65);
    g.add(st, sp);
    bakeChildren(g, new Set([scr, ...btns]));
    live.add(g);
    slots.push({ screen, btns, lever, next: 1 + rng() * 6, pull: 0 });
  }
  const slotLight = new THREE.PointLight('#a060ff', 2.5, 5, 2);
  slotLight.position.set(-W + 1.5, 1.6, -0.6);
  live.add(slotLight);
  updaters.push((dt, t) => {
    for (const [i, s] of slots.entries()) {
      s.next -= dt;
      if (s.next <= 0) {
        s.next = 3 + Math.random() * 8;
        s.pull = 1;
      }
      if (s.pull > 0) {
        s.pull = Math.max(0, s.pull - dt * 1.2);
        s.lever.rotation.x = Math.sin((1 - s.pull) * Math.PI) * 0.9;
        if (Math.floor(t * 12) % 2 === 0) s.screen.spin();
      }
      s.btns.forEach((b, k) => (b.material.color.offsetHSL(0, 0, 0), (b.visible = Math.sin(t * 4 + k + i) > -0.6)));
    }
  });

  // ---------------------------------------------------------------- background tables (right side)
  const others = [];
  const feltNoise = noiseTexture(128, 5).texture;
  const bgTables = [
    { x: 5.0, z: -3.4, felt: '#1d4fa0', ry: 0.15 },
    { x: 5.0, z: 1.9, felt: '#7a1a2a', ry: -0.1 },
  ];
  const usedNames = new Set();
  for (const [ti, bt] of bgTables.entries()) {
    const RXb = 1.0;
    const RZb = 0.62;
    const tg = new THREE.Group();
    tg.position.set(bt.x, 0, bt.z);
    tg.rotation.y = Math.PI / 2 + bt.ry;
    const felt = std({ color: bt.felt, roughness: 0.95, bumpMap: feltNoise, bumpScale: 0.6 });
    const model = buildPokerTable({ RX: RXb, RZ: RZb, feltY: FELT_Y, felt, rail: std({ map: leatherTexture('#1e1410'), roughness: 0.5 }), wood: M.darkWood, accent: M.brass, detail: 'low' });
    tg.add(model.group);
    // a few cards and chips on the felt
    const back = std({ color: ti ? '#8a1a1a' : '#1a3a8a', roughness: 0.6 });
    for (let k = 0; k < 5; k++) {
      const c = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.001, 0.085), k < 3 ? std({ color: '#f4f1ea' }) : back);
      c.position.set(-0.16 + k * 0.075, FELT_Y + 0.002, 0);
      tg.add(c);
    }
    const chipCols = ['#d23a3a', '#2a5ad0', '#222', '#2a9a52', '#e8e8e8'];
    for (let k = 0; k < 6; k++) {
      const n = 3 + Math.floor(rng() * 8);
      const ch = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.0036 * n, 16), std({ color: chipCols[k % 5], roughness: 0.4 }));
      const a = (k / 6) * Math.PI * 2;
      ch.position.set(Math.cos(a) * RXb * 0.6, FELT_Y + 0.0018 * n, Math.sin(a) * RZb * 0.6);
      ch.castShadow = true;
      tg.add(ch);
    }
    bakeChildren(model.group);
    bakeChildren(tg);
    live.add(tg);
    // players
    const seats = [0.5, 1.6, 2.6, 3.7, 4.9].filter((_, k) => k !== (ti ? 1 : 3));
    const group = [];
    for (const a of seats) {
      let name;
      do name = BOT_NAMES[Math.floor(rng() * BOT_NAMES.length)];
      while (usedNames.has(name));
      usedNames.add(name);
      const style = ['Rock', 'TAG', 'LAG', 'Station', 'Maniac', 'Solid'][Math.floor(rng() * 6)];
      const col = ['#c0392b', '#2e86de', '#27ae60', '#8e44ad', '#f39c12', '#16a085', '#d35400'][Math.floor(rng() * 7)];
      const av = new Avatar(lookFor(name + '#bg', style, col), { detail: 'low' });
      const ex = Math.cos(a);
      const ez = Math.sin(a);
      const n = new THREE.Vector2(ex / RXb, ez / RZb).normalize();
      const px = ex * (RXb + 0.07) + n.x * 0.44;
      const pz = ez * (RZb + 0.07) + n.y * 0.44;
      av.root.position.set(px, 0, pz);
      av.root.rotation.y = Math.atan2(-n.x, -n.y);
      tg.add(av.root);
      // local spots
      tg.updateMatrixWorld(true);
      av.root.updateMatrixWorld(true);
      const toLocal = (x, y, z) => av.root.worldToLocal(tg.localToWorld(new THREE.Vector3(x, y, z)));
      av.setSpots({
        rest: toLocal(ex * (RXb + 0.07), FELT_Y + 0.07, ez * (RZb + 0.07)),
        cards: toLocal(ex * RXb * 0.72, FELT_Y + 0.01, ez * RZb * 0.72),
        bet: toLocal(ex * RXb * 0.5, FELT_Y + 0.01, ez * RZb * 0.5),
        stack: toLocal(ex * RXb * 0.82 + n.y * 0.15, FELT_Y + 0.02, ez * RZb * 0.82 - n.x * 0.15),
      });
      group.push(av);
    }
    // lamp over the table
    const shade = new THREE.Mesh(new THREE.ConeGeometry(0.42, 0.22, 24, 1, true), std({ color: '#163a28', side: THREE.DoubleSide, roughness: 0.5, emissive: '#0a2a18' }));
    shade.position.set(bt.x, 2.45, bt.z);
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.06, 12, 8), M.warm);
    bulb.position.set(bt.x, 2.38, bt.z);
    const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.005, 0.005, H - 2.55), M.black);
    cord.position.set(bt.x, (H + 2.55) / 2, bt.z);
    statics.add(shade, bulb, cord);
    const spot = new THREE.SpotLight('#ffe2b0', 16, 5, Math.PI / 4.5, 0.6, 1.3);
    spot.position.set(bt.x, 2.4, bt.z);
    spot.target.position.set(bt.x, 0, bt.z);
    live.add(spot, spot.target);
    others.push({ group, center: new THREE.Vector3(bt.x, FELT_Y + 0.3, bt.z), turn: 0, next: 1 + rng() * 2 });
  }
  updaters.push((dt) => {
    for (const tbl of others) {
      tbl.next -= dt;
      if (tbl.next <= 0) {
        // the "action" moves around the table; that player gestures, the rest watch
        tbl.turn = (tbl.turn + 1) % tbl.group.length;
        tbl.next = 1.6 + Math.random() * 2.4;
        const a = tbl.group[tbl.turn];
        const r = Math.random();
        a.play(r < 0.3 ? 'check' : r < 0.55 ? 'bet' : r < 0.75 ? 'fold' : r < 0.9 ? 'peek' : r < 0.97 ? 'call' : 'win');
        a.root.updateWorldMatrix(true, false);
        const head = a.root.localToWorld(new THREE.Vector3(0, 1.3, 0));
        for (const o of tbl.group) o.lookTarget = o === a ? tbl.center : head;
      }
      for (const a of tbl.group) a.update(dt);
    }
  });

  // velvet rope between the main table and the others
  const ropeMat = std({ color: '#9a1028', roughness: 0.9 });
  const posts = [-2.6, -0.9, 0.8, 2.5].map((z) => new THREE.Vector3(3.05, 0, z));
  for (const p of posts) {
    const base = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.15, 0.04, 20), M.brass);
    base.position.copy(p).setY(0.02);
    const post = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.03, 0.95, 12), M.brass);
    post.position.copy(p).setY(0.5);
    const knob = new THREE.Mesh(new THREE.SphereGeometry(0.045, 14, 10), M.brass);
    knob.position.copy(p).setY(1.0);
    statics.add(base, post, knob);
  }
  for (let i = 0; i < posts.length - 1; i++) {
    const a = posts[i].clone().setY(0.92);
    const b = posts[i + 1].clone().setY(0.92);
    const mid = a.clone().lerp(b, 0.5).setY(0.66);
    const curve = new THREE.QuadraticBezierCurve3(a, mid, b);
    statics.add(new THREE.Mesh(new THREE.TubeGeometry(curve, 20, 0.018, 8), ropeMat));
  }

  // ---------------------------------------------------------------- cashier cage (behind you)
  const cage = new THREE.Group();
  cage.position.set(0, 0, FRONT - 0.6);
  cage.rotation.y = Math.PI;
  box(3.2, 1.05, 0.5, M.darkWood, 0, 0.525, 0, cage);
  box(3.3, 0.05, 0.6, M.greenMarble, 0, 1.075, 0, cage);
  for (let x = -1.55; x <= 1.56; x += 0.1) {
    const bar = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.008, 1.25), M.brass);
    bar.position.set(x, 1.72, 0.0);
    cage.add(bar);
  }
  box(3.2, 0.12, 0.08, M.brass, 0, 2.38, 0, cage);
  const cashier = new THREE.Mesh(new THREE.PlaneGeometry(2.0, 0.5), new THREE.MeshBasicMaterial({ map: neonTexture('CASHIER', '#3ad0ff', { w: 1024, h: 256, size: 160 }), transparent: true, toneMapped: false, depthWrite: false }));
  cashier.position.set(0, 2.75, 0.02);
  cage.add(cashier);
  statics.add(cage);
  const cashierPerson = new Avatar({ ...lookFor('Cashier Rosa', 'Solid', '#1a2a4a'), outfit: 'vest', hat: 'visor', glasses: 'round', facial: 'none', hairStyle: 'bun', tie: '#8c1c1c' }, { standing: true, chair: false });
  cashierPerson.root.position.set(0.0, 0, FRONT - 0.2);
  cashierPerson.root.rotation.y = Math.PI;
  live.add(cashierPerson.root);
  updaters.push((dt) => cashierPerson.update(dt));
  const cashLight = new THREE.PointLight('#ffd9a0', 3, 5, 2);
  cashLight.position.set(0, 2.4, FRONT - 2.2);
  live.add(cashLight);
  // a lamp inside the cage and stacks of cash-out chips on the counter
  const cageLamp = new THREE.Mesh(new THREE.ConeGeometry(0.22, 0.16, 20, 1, true), std({ color: '#163a28', side: THREE.DoubleSide, emissive: '#0a2a18' }));
  cageLamp.position.set(0, 2.25, FRONT - 0.35);
  live.add(cageLamp);
  const rackCols = ['#d23a3a', '#2a5ad0', '#e8e8e8', '#222222', '#2a9a52'];
  for (let k = 0; k < 10; k++) {
    const ch = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.06, 16), std({ color: rackCols[k % 5], roughness: 0.4 }));
    ch.position.set(-0.5 + k * 0.045, 1.13, FRONT - 0.72);
    statics.add(ch);
  }
  // double doors
  for (const s of [-1, 1]) {
    const door = box(0.9, 2.4, 0.06, M.darkWood, 5.2 + s * 0.46, 1.2, FRONT - 0.04, statics);
    door.rotation.y = Math.PI;
    box(0.04, 0.5, 0.04, M.brass, 5.2 + s * 0.12, 1.15, FRONT - 0.1, statics);
  }
  box(2.1, 0.15, 0.1, M.trim, 5.2, 2.47, FRONT - 0.05, statics);
  const exit = new THREE.Mesh(new THREE.PlaneGeometry(0.6, 0.2), new THREE.MeshBasicMaterial({ map: neonTexture('EXIT', '#ff2a2a', { w: 512, h: 160, size: 110 }), transparent: true, toneMapped: false }));
  exit.position.set(5.2, 2.75, FRONT - 0.06);
  exit.rotation.y = Math.PI;
  statics.add(exit);

  // ---------------------------------------------------------------- plants
  const leafMat = std({ color: '#2f6a2a', roughness: 0.7, side: THREE.DoubleSide });
  const leafGeo = new THREE.PlaneGeometry(0.16, 0.7, 1, 4);
  {
    // curve the leaf plane
    const p = leafGeo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const y = p.getY(i) + 0.35;
      p.setZ(i, y * y * 0.6);
      p.setX(i, p.getX(i) * Math.sin((y / 0.7) * Math.PI));
    }
    leafGeo.translate(0, 0.35, 0);
    leafGeo.computeVertexNormals();
  }
  for (const [x, z] of [
    [-7.3, -6.8],
    [7.3, -6.8],
    [-7.3, 4.8],
    [7.3, 4.8],
    [-4.3, -6.2],
    [4.3, -6.2],
  ]) {
    const pot = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.2, 0.55, 20), M.brass);
    pot.position.set(x, 0.275, z);
    pot.castShadow = true;
    const soil = new THREE.Mesh(new THREE.CircleGeometry(0.26, 20), std({ color: '#2a1a10' }));
    soil.rotation.x = -Math.PI / 2;
    soil.position.set(x, 0.53, z);
    statics.add(pot, soil);
    for (let k = 0; k < 14; k++) {
      const leaf = new THREE.Mesh(leafGeo, leafMat);
      leaf.position.set(x, 0.5 + rng() * 0.1, z);
      leaf.rotation.set(-0.3 - rng() * 0.7, rng() * Math.PI * 2, 0, 'YXZ');
      leaf.scale.setScalar(0.9 + rng() * 0.7);
      statics.add(leaf);
    }
  }

  // ---------------------------------------------------------------- main table lamp, light shaft and dust
  const lampY = 2.5;
  const stained = document.createElement('canvas');
  stained.width = 512;
  stained.height = 128;
  {
    const c = stained.getContext('2d');
    const r = seeded(21);
    const cols = ['#2e7a3a', '#1f5a2a', '#3f8a3a', '#c89a3a', '#a8641a', '#246a4a'];
    for (let x = 0; x < 512; x += 32)
      for (let y = 0; y < 128; y += 32) {
        c.fillStyle = cols[Math.floor(r() * cols.length)];
        c.fillRect(x, y, 32, 32);
      }
    c.strokeStyle = '#1a1208';
    c.lineWidth = 3;
    for (let x = 0; x <= 512; x += 32) {
      c.beginPath();
      c.moveTo(x, 0);
      c.lineTo(x, 128);
      c.stroke();
    }
    for (let y = 0; y <= 128; y += 32) {
      c.beginPath();
      c.moveTo(0, y);
      c.lineTo(512, y);
      c.stroke();
    }
    c.fillStyle = '#d8a83a';
    c.fillRect(0, 104, 512, 24);
  }
  const stainedTex = tex(stained, { aniso: 4 });
  const shadeGeo = new THREE.LatheGeometry(
    [
      [0.06, 0.32],
      [0.18, 0.3],
      [0.36, 0.2],
      [0.5, 0.06],
      [0.56, 0],
      [0.56, -0.04],
    ].map(([r, y]) => new THREE.Vector2(r, y)),
    48,
  );
  const lampShade = new THREE.Mesh(shadeGeo, new THREE.MeshStandardMaterial({ map: stainedTex, emissive: '#ffffff', emissiveMap: stainedTex, emissiveIntensity: 0.35, side: THREE.DoubleSide, roughness: 0.35 }));
  lampShade.position.y = lampY;
  const lampCap = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.08, 0.06, 20), M.brass);
  lampCap.position.y = lampY + 0.34;
  const lampRim = new THREE.Mesh(new THREE.TorusGeometry(0.56, 0.012, 8, 48), M.brass);
  lampRim.rotation.x = Math.PI / 2;
  lampRim.position.y = lampY - 0.04;
  const lampBulb = new THREE.Mesh(new THREE.SphereGeometry(0.09, 16, 10), new THREE.MeshBasicMaterial({ color: '#fff3d6', toneMapped: false }));
  lampBulb.position.y = lampY + 0.08;
  live.add(lampShade, lampCap, lampRim, lampBulb);
  // chain
  const linkGeo = new THREE.TorusGeometry(0.018, 0.004, 6, 12);
  for (let y = lampY + 0.4, k = 0; y < H; y += 0.032, k++) {
    const l = new THREE.Mesh(linkGeo, M.brass);
    l.scale.y = 1.4;
    l.position.y = y;
    l.rotation.y = k % 2 ? Math.PI / 2 : 0;
    statics.add(l);
  }
  // light shaft
  const shaftCanvas = document.createElement('canvas');
  shaftCanvas.width = 4;
  shaftCanvas.height = 128;
  {
    const c = shaftCanvas.getContext('2d');
    const g = c.createLinearGradient(0, 0, 0, 128);
    g.addColorStop(0, 'rgba(255,230,180,0.0)');
    g.addColorStop(0.15, 'rgba(255,230,180,0.5)');
    g.addColorStop(1, 'rgba(255,230,180,1)');
    c.fillStyle = g;
    c.fillRect(0, 0, 4, 128);
  }
  const shaft = new THREE.Mesh(
    new THREE.CylinderGeometry(0.5, 1.45, lampY - FELT_Y - 0.05, 48, 1, true),
    new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(shaftCanvas), transparent: true, opacity: 0.022, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }),
  );
  shaft.position.y = (lampY + FELT_Y) / 2;
  shaft.renderOrder = 2;
  live.add(shaft);
  // dust motes drifting in the beam
  const N = 260;
  const dustPos = new Float32Array(N * 3);
  const dustVel = [];
  for (let i = 0; i < N; i++) {
    const y = FELT_Y + 0.15 + rng() * (lampY - FELT_Y - 0.3);
    const r = (0.5 + ((lampY - y) / (lampY - FELT_Y)) * 0.9) * Math.sqrt(rng());
    const a = rng() * Math.PI * 2;
    dustPos.set([Math.cos(a) * r, y, Math.sin(a) * r], i * 3);
    dustVel.push([(rng() - 0.5) * 0.02, (rng() - 0.5) * 0.01, (rng() - 0.5) * 0.02]);
  }
  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPos, 3));
  const dust = new THREE.Points(dustGeo, new THREE.PointsMaterial({ color: '#fff0cc', size: 0.0035, transparent: true, opacity: 0.45, depthWrite: false, blending: THREE.AdditiveBlending }));
  live.add(dust);
  updaters.push((dt, t) => {
    for (let i = 0; i < N; i++) {
      const v = dustVel[i];
      let x = dustPos[i * 3] + (v[0] + Math.sin(t * 0.3 + i) * 0.004) * dt;
      let y = dustPos[i * 3 + 1] + v[1] * dt;
      let z = dustPos[i * 3 + 2] + (v[2] + Math.cos(t * 0.27 + i) * 0.004) * dt;
      if (y > lampY - 0.15) y = FELT_Y + 0.15;
      if (y < FELT_Y + 0.1) y = lampY - 0.2;
      const maxR = 0.5 + ((lampY - y) / (lampY - FELT_Y)) * 0.9;
      if (x * x + z * z > maxR * maxR) {
        x *= -0.9;
        z *= -0.9;
      }
      dustPos[i * 3] = x;
      dustPos[i * 3 + 1] = y;
      dustPos[i * 3 + 2] = z;
    }
    dustGeo.attributes.position.needsUpdate = true;
    lampShade.material.emissiveIntensity = 0.33 + Math.sin(t * 50) * 0.005;
  });

  // the main light (casts the shadows of cards, chips and players)
  const lamp = new THREE.SpotLight('#ffe2b0', 30, 7, Math.PI / 3.6, 0.55, 1.2);
  lamp.position.set(0, lampY + 0.05, 0);
  lamp.target.position.set(0, FELT_Y, 0);
  lamp.castShadow = true;
  lamp.shadow.mapSize.set(2048, 2048);
  lamp.shadow.camera.near = 0.5;
  lamp.shadow.camera.far = 4;
  lamp.shadow.bias = -0.0004;
  lamp.shadow.normalBias = 0.015;
  lamp.shadow.radius = 4;
  scene.add(lamp, lamp.target);
  const fill = new THREE.DirectionalLight('#8fa6ff', 0.3);
  fill.position.set(-2, 3, 3);
  scene.add(fill);
  // warm wash from the sconces (a couple of real lights; the rest are emissive)
  for (const [x, z] of [
    [-6, -6.5],
    [6, -6.5],
  ]) {
    const p = new THREE.PointLight('#ffb35c', 2.2, 6, 2);
    p.position.set(x, 2.2, z);
    scene.add(p);
  }

  bakeStatic(statics);
  return {
    update(dt, t) {
      for (const u of updaters) u(dt, t);
    },
  };
}

/**
 * Merge every plain mesh under `group` into one mesh per material.
 * Turns hundreds of static parts into a handful of draw calls.
 */
function bakeStatic(group) {
  group.updateMatrixWorld(true);
  const buckets = new Map();
  const remove = [];
  group.traverse((o) => {
    if (!o.isMesh || o.isInstancedMesh || Array.isArray(o.material)) return;
    let g = o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone();
    if (!g.attributes.uv) return;
    for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(k)) g.deleteAttribute(k);
    g.applyMatrix4(o.matrixWorld);
    g.clearGroups();
    const key = o.material.uuid + (o.castShadow ? 's' : '');
    if (!buckets.has(key)) buckets.set(key, { material: o.material, cast: o.castShadow, geos: [] });
    buckets.get(key).geos.push(g);
    remove.push(o);
  });
  for (const o of remove) o.parent.remove(o);
  for (const { material, cast, geos } of buckets.values()) {
    const merged = mergeGeometries(geos, false);
    if (!merged) continue;
    const m = new THREE.Mesh(merged, material);
    m.castShadow = cast;
    m.receiveShadow = true;
    m.matrixAutoUpdate = false;
    group.add(m);
  }
  // groups left empty can go
  group.traverse((o) => {
    o.matrixAutoUpdate = false;
    o.updateMatrix();
  });
  // reset the root's own transform (geometry is already in world space)
  group.position.set(0, 0, 0);
  group.rotation.set(0, 0, 0);
  group.scale.set(1, 1, 1);
  group.updateMatrix();
}
