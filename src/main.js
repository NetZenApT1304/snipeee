// Aces High VR: wires the 3D world, the player profile, the app controller,
// the in-world menu and table panels, and the input (mouse or VR controllers).

import * as THREE from 'three';
import { createWorld, FELT_Y, PLAYER_Z } from './vr/world.js';
import { buildRoom } from './vr/room.js';
import { TableView } from './vr/tableView.js';
import { Input } from './vr/input.js';
import { Sfx } from './vr/audio.js';
import { Profile } from './shared/profile.js';
import { App } from './app.js';
import { createMenu } from './ui/menu.js';
import { createActionBar, createHud, createOverlay, overlayVisible } from './ui/tablePanels.js';

const { renderer, scene, camera, rig } = createWorld(document.getElementById('app'));
const room = buildRoom(scene, { renderer });
const profile = new Profile();
const view = new TableView(scene, { fourColor: () => profile.setting('FourColor') });
const sfx = new Sfx();
view.onDeal = () => sfx.play('card');
const app = new App({ profile, view, sfx });

// Panels float in the room, turned to face the seated player.
const EYE = new THREE.Vector3(0, 1.38, PLAYER_Z + 0.1);
function place(panel, x, y, z) {
  panel.mesh.position.set(x, y, z);
  const d = EYE.clone().sub(panel.mesh.position);
  const yaw = Math.atan2(d.x, d.z);
  const pitch = -Math.asin(d.y / d.length());
  panel.mesh.rotation.set(pitch, yaw, 0, 'YXZ');
  scene.add(panel.mesh);
}

const menu = createMenu(app);
const actionBar = createActionBar(app);
const hud = createHud(app);
const overlay = createOverlay(app);
place(menu, 0, 1.38, 0.3);
place(actionBar, 0, 0.9, 0.98);
place(hud, -0.98, 1.0, 1.12);
place(overlay, 0, 1.55, 0.25);
const panels = [menu, actionBar, hud, overlay];

const input = new Input({ renderer, camera, rig });
for (const p of panels) input.addPanel(p);
input.onFirstGesture = () => sfx.unlock();
input.onPress = () => sfx.play('click');

let lastMode = null;
function sync() {
  const table = app.mode === 'table';
  menu.mesh.visible = !table;
  actionBar.mesh.visible = table;
  hud.mesh.visible = table;
  overlay.mesh.visible = overlayVisible(app);
  if (app.mode !== lastMode) {
    lastMode = app.mode;
    input.pitch = table ? -0.36 : -0.02;
    input.yaw = 0;
  }
  for (const p of panels) p.invalidate();
}
app.onChange(sync);
sync();

// Desktop keyboard shortcuts while seated.
window.addEventListener('keydown', (e) => {
  if (app.mode !== 'table') return;
  const l = app.session?.legal();
  const k = e.key.toLowerCase();
  if (!l) return;
  if (k === 'f') app.act('fold');
  else if (k === 'c' || k === ' ') app.act(l.check ? 'check' : 'call');
  else if (k === 'r' || k === 'enter') app.act('raise');
  else if (k === 'a') {
    app.setRaise(l.maxRaiseTo);
    app.act(l.raise ? 'raise' : 'call');
  } else if (k === 'arrowup' || k === '=') app.setRaise(app.raiseTo + app.session.game.bigBlind);
  else if (k === 'arrowdown' || k === '-') app.setRaise(app.raiseTo - app.session.game.bigBlind);
  else return;
  e.preventDefault();
});

renderer.xr.addEventListener('sessionstart', () => {
  sfx.unlock();
  // Standalone headsets: render the edges of the view at lower resolution.
  renderer.xr.setFoveation?.(1);
  document.body.classList.add('in-vr');
});
renderer.xr.addEventListener('sessionend', () => document.body.classList.remove('in-vr'));

const clock = new THREE.Clock();
renderer.setAnimationLoop(() => {
  const dt = Math.min(clock.getDelta(), 0.1);
  const t = clock.elapsedTime;
  input.update();
  app.tick();
  for (const p of panels) p.update(t);
  view.update(dt);
  room.update(dt, t);
  renderer.render(scene, camera);
});

// Handy for debugging from the console.
window.vrPoker = { app, profile, view, scene, sfx, renderer, input, FELT_Y };
