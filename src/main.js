import * as THREE from 'three';
import { createWorld } from './vr/world.js';
import { TableView } from './vr/tableView.js';
import { Input } from './vr/input.js';
import { Sfx } from './vr/audio.js';
import { Wallet } from './economy/wallet.js';
import { App } from './app.js';
import { createUI } from './ui.js';

const { renderer, scene, camera, rig } = createWorld(document.getElementById('app'));
const wallet = new Wallet();
const view = new TableView(scene);
const sfx = new Sfx();
const app = new App({ wallet, view, sfx });
const ui = createUI({ app, wallet, scene, sfx });
const input = new Input({ renderer, camera, rig, scene });
for (const p of ui.panels) input.addPanel(p);
input.onFirstGesture = () => sfx.unlock();

// Desktop: look further up in the lobby, down at the table while playing.
let lastMode = null;
app.onChange(() => {
  if (app.mode !== lastMode) {
    lastMode = app.mode;
    input.pitch = app.mode === 'lobby' ? -0.14 : -0.36;
    input.yaw = 0;
  }
});
app.changed();

// Desktop keyboard shortcuts.
window.addEventListener('keydown', (e) => {
  if (app.mode !== 'table') return;
  const k = e.key.toLowerCase();
  if (k === 'f') app.humanAct('fold');
  else if (k === 'c' || k === ' ') app.humanAct('call');
  else if (k === 'r' || k === 'enter') app.humanAct('raise');
  else if (k === 'a') app.setRaise(app.legal()?.maxRaiseTo ?? 0);
  else if (k === 'arrowup' || k === '=') app.nudgeRaise(1);
  else if (k === 'arrowdown' || k === '-') app.nudgeRaise(-1);
  else return;
  e.preventDefault();
});

renderer.xr.addEventListener('sessionstart', () => {
  sfx.unlock();
  document.body.classList.add('in-vr');
});
renderer.xr.addEventListener('sessionend', () => document.body.classList.remove('in-vr'));

const clock = new THREE.Clock();
renderer.setAnimationLoop(() => {
  const dt = Math.min(clock.getDelta(), 0.1);
  input.update();
  app.update(dt);
  for (const p of ui.panels) p.update();
  view.update(dt);
  renderer.render(scene, camera);
});

// Handy for debugging from the console.
window.vrPoker = { app, wallet, view, renderer };
