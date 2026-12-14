// Pointing at UI panels with the mouse (desktop) or VR controllers / hands (WebXR).
// Desktop: drag to look around, click buttons. VR: point the laser, pull the trigger (or pinch).

import * as THREE from 'three';
import { DESKTOP_CAM } from './world.js';

export class Input {
  constructor({ renderer, camera, rig, scene }) {
    this.renderer = renderer;
    this.camera = camera;
    this.rig = rig;
    this.raycaster = new THREE.Raycaster();
    this.panels = [];
    this.mouse = new THREE.Vector2(-10, -10);
    this.mouseActive = false;
    this.yaw = 0;
    this.pitch = -0.36;
    this.onFirstGesture = null;

    this.setupMouse(renderer.domElement);
    this.controllers = [0, 1].map((i) => this.setupController(i, rig));
  }

  addPanel(panel) {
    this.panels.push(panel);
  }

  visibleMeshes() {
    return this.panels.filter((p) => p.mesh.visible && isVisible(p.mesh)).map((p) => p.mesh);
  }

  gesture() {
    if (this.onFirstGesture) {
      this.onFirstGesture();
      this.onFirstGesture = null;
    }
  }

  setupMouse(el) {
    let down = null;
    el.addEventListener('pointermove', (e) => {
      this.mouse.set((e.clientX / el.clientWidth) * 2 - 1, -(e.clientY / el.clientHeight) * 2 + 1);
      this.mouseActive = true;
      if (down) {
        const dx = e.clientX - down.x;
        const dy = e.clientY - down.y;
        if (Math.abs(dx) + Math.abs(dy) > 4) down.dragging = true;
        if (down.dragging) {
          this.yaw = down.yaw - dx * 0.004;
          this.pitch = THREE.MathUtils.clamp(down.pitch - dy * 0.004, -1.2, 0.6);
        }
      }
    });
    el.addEventListener('pointerdown', (e) => {
      this.gesture();
      down = { x: e.clientX, y: e.clientY, yaw: this.yaw, pitch: this.pitch, dragging: false };
      el.setPointerCapture(e.pointerId);
    });
    el.addEventListener('pointerup', (e) => {
      if (down && !down.dragging) this.clickFromCamera();
      down = null;
      el.releasePointerCapture(e.pointerId);
    });
    el.addEventListener('pointerleave', () => {
      this.mouseActive = false;
    });
  }

  setupController(index, rig) {
    const controller = this.renderer.xr.getController(index);
    const lineGeo = new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(0, 0, 0), new THREE.Vector3(0, 0, -1)]);
    const line = new THREE.Line(lineGeo, new THREE.LineBasicMaterial({ color: '#ffd36b', transparent: true, opacity: 0.8 }));
    line.scale.z = 3;
    const cursor = new THREE.Mesh(new THREE.SphereGeometry(0.008, 12, 8), new THREE.MeshBasicMaterial({ color: '#ffffff' }));
    cursor.visible = false;
    controller.add(line);
    rig.add(cursor);
    // A tiny visible "controller" so players see where their hands are.
    const grip = this.renderer.xr.getControllerGrip(index);
    const body = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.022, 0.11, 12), new THREE.MeshStandardMaterial({ color: '#30384d', roughness: 0.4 }));
    body.rotation.x = Math.PI / 2;
    grip.add(body);
    rig.add(controller, grip);

    const state = { controller, line, cursor, hit: null, connected: false };
    controller.addEventListener('connected', (e) => {
      state.connected = true;
      line.visible = e.data.targetRayMode !== 'gaze';
    });
    controller.addEventListener('disconnected', () => {
      state.connected = false;
      cursor.visible = false;
    });
    controller.addEventListener('selectstart', () => {
      this.gesture();
      if (state.hit) {
        state.hit.panel.click(state.hit.uv);
        this.pulse(controller);
      }
    });
    return state;
  }

  pulse(controller) {
    const session = this.renderer.xr.getSession();
    if (!session) return;
    for (const src of session.inputSources) {
      if (src.gamepad?.hapticActuators?.[0]) src.gamepad.hapticActuators[0].pulse?.(0.4, 40);
    }
  }

  castFrom(origin, direction) {
    this.raycaster.set(origin, direction);
    const hits = this.raycaster.intersectObjects(this.visibleMeshes(), false);
    for (const h of hits) {
      const panel = h.object.userData.panel;
      const button = panel.hitTest(h.uv);
      return { panel, uv: h.uv, point: h.point, distance: h.distance, button };
    }
    return null;
  }

  clickFromCamera() {
    if (this.renderer.xr.isPresenting) return;
    this.raycaster.setFromCamera(this.mouse, this.camera);
    const hits = this.raycaster.intersectObjects(this.visibleMeshes(), false);
    if (hits[0]) hits[0].object.userData.panel.click(hits[0].uv);
  }

  update() {
    const hovered = new Map(); // panel -> button id
    if (this.renderer.xr.isPresenting) {
      const origin = new THREE.Vector3();
      const dir = new THREE.Vector3();
      const tmp = new THREE.Matrix4();
      for (const s of this.controllers) {
        if (!s.connected) {
          s.hit = null;
          continue;
        }
        s.controller.updateMatrixWorld();
        origin.setFromMatrixPosition(s.controller.matrixWorld);
        tmp.extractRotation(s.controller.matrixWorld);
        dir.set(0, 0, -1).applyMatrix4(tmp).normalize();
        s.hit = this.castFrom(origin, dir);
        if (s.hit) {
          s.line.scale.z = s.hit.distance;
          s.cursor.visible = true;
          s.cursor.position.copy(this.rig.worldToLocal(s.hit.point.clone()));
          if (s.hit.button) hovered.set(s.hit.panel, s.hit.button.id);
        } else {
          s.line.scale.z = 3;
          s.cursor.visible = false;
        }
      }
    } else {
      this.camera.position.set(0, DESKTOP_CAM.y, DESKTOP_CAM.z);
      this.camera.rotation.set(this.pitch, this.yaw, 0, 'YXZ');
      if (this.mouseActive) {
        this.raycaster.setFromCamera(this.mouse, this.camera);
        const hits = this.raycaster.intersectObjects(this.visibleMeshes(), false);
        if (hits[0]) {
          const panel = hits[0].object.userData.panel;
          const b = panel.hitTest(hits[0].uv);
          if (b) hovered.set(panel, b.id);
        }
      }
      this.renderer.domElement.style.cursor = hovered.size ? 'pointer' : 'grab';
    }
    for (const p of this.panels) p.setHover(hovered.get(p) ?? null);
  }
}

function isVisible(obj) {
  for (let o = obj; o; o = o.parent) if (!o.visible) return false;
  return true;
}
