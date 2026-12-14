// Pointing at UI panels with the mouse (desktop) or VR controllers / hands (WebXR).
// Desktop: drag empty space to look around, click or drag widgets.
// VR: point the laser, pull the trigger (or pinch); hold the trigger to drag sliders.

import * as THREE from 'three';
import { DESKTOP_CAM } from './world.js';

export class Input {
  constructor({ renderer, camera, rig }) {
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
    this.onPress = null; // haptics / click sound hook
    this.setupMouse(renderer.domElement);
    this.controllers = [0, 1].map((i) => this.setupController(i, rig));
  }

  addPanel(panel) {
    this.panels.push(panel);
  }

  visibleMeshes() {
    return this.panels.filter((p) => isVisible(p.mesh)).map((p) => p.mesh);
  }

  gesture() {
    if (this.onFirstGesture) {
      this.onFirstGesture();
      this.onFirstGesture = null;
    }
  }

  /** Nearest panel hit along the current ray, with the widget under it. */
  pick(meshes = this.visibleMeshes()) {
    const hits = this.raycaster.intersectObjects(meshes, false);
    for (const h of hits) {
      const panel = h.object.userData.panel;
      return { panel, uv: h.uv, point: h.point, distance: h.distance, region: panel.hitTest(h.uv) };
    }
    return null;
  }

  // ---- desktop ---------------------------------------------------------------------
  setupMouse(el) {
    let down = null;
    const setMouse = (e) => {
      this.mouse.set((e.clientX / el.clientWidth) * 2 - 1, -(e.clientY / el.clientHeight) * 2 + 1);
      this.mouseActive = true;
    };
    el.addEventListener('pointermove', (e) => {
      setMouse(e);
      if (!down) return;
      if (down.panel) {
        this.raycaster.setFromCamera(this.mouse, this.camera);
        const h = this.pick([down.panel.mesh]);
        if (h) down.panel.pointerMove(h.uv);
        return;
      }
      const dx = e.clientX - down.x;
      const dy = e.clientY - down.y;
      if (Math.abs(dx) + Math.abs(dy) > 4) down.dragging = true;
      if (down.dragging) {
        this.yaw = down.yaw - dx * 0.004;
        this.pitch = THREE.MathUtils.clamp(down.pitch - dy * 0.004, -1.2, 0.6);
      }
    });
    el.addEventListener('pointerdown', (e) => {
      this.gesture();
      setMouse(e);
      el.setPointerCapture(e.pointerId);
      down = { x: e.clientX, y: e.clientY, yaw: this.yaw, pitch: this.pitch, dragging: false, panel: null };
      if (this.renderer.xr.isPresenting) return;
      this.raycaster.setFromCamera(this.mouse, this.camera);
      const h = this.pick();
      if (h?.region && h.panel.pointerDown(h.uv)) {
        down.panel = h.panel;
        this.onPress?.();
      }
    });
    el.addEventListener('pointerup', (e) => {
      down?.panel?.pointerUp();
      down = null;
      el.releasePointerCapture(e.pointerId);
    });
    el.addEventListener('pointerleave', () => {
      this.mouseActive = false;
    });
    el.addEventListener('wheel', (e) => {
      if (this.renderer.xr.isPresenting) return;
      this.raycaster.setFromCamera(this.mouse, this.camera);
      const h = this.pick();
      h?.panel.onWheel?.(Math.sign(e.deltaY), h.uv);
    });
  }

  // ---- VR controllers ------------------------------------------------------------------
  setupController(index, rig) {
    const controller = this.renderer.xr.getController(index);
    const line = new THREE.Line(
      new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(0, 0, 0), new THREE.Vector3(0, 0, -1)]),
      new THREE.LineBasicMaterial({ color: '#ffca4a', transparent: true, opacity: 0.85 }),
    );
    line.scale.z = 3;
    const cursor = new THREE.Mesh(new THREE.SphereGeometry(0.008, 12, 8), new THREE.MeshBasicMaterial({ color: '#ffffff' }));
    cursor.visible = false;
    controller.add(line);
    rig.add(cursor);
    const grip = this.renderer.xr.getControllerGrip(index);
    const body = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.022, 0.11, 12), new THREE.MeshStandardMaterial({ color: '#2c334e', roughness: 0.4 }));
    body.rotation.x = Math.PI / 2;
    grip.add(body);
    rig.add(controller, grip);

    const state = { controller, line, cursor, hit: null, connected: false, dragPanel: null, source: null };
    controller.addEventListener('connected', (e) => {
      state.connected = true;
      state.source = e.data;
      line.visible = e.data.targetRayMode !== 'gaze';
    });
    controller.addEventListener('disconnected', () => {
      state.connected = false;
      cursor.visible = false;
    });
    controller.addEventListener('selectstart', () => {
      this.gesture();
      if (state.hit?.region && state.hit.panel.pointerDown(state.hit.uv)) {
        state.dragPanel = state.hit.panel;
        this.pulse(state.source);
        this.onPress?.();
      }
    });
    controller.addEventListener('selectend', () => {
      state.dragPanel?.pointerUp();
      state.dragPanel = null;
    });
    return state;
  }

  pulse(source) {
    source?.gamepad?.hapticActuators?.[0]?.pulse?.(0.35, 35);
  }

  update() {
    const hovered = new Map();
    if (this.renderer.xr.isPresenting) {
      const origin = new THREE.Vector3();
      const dir = new THREE.Vector3();
      const rot = new THREE.Matrix4();
      for (const s of this.controllers) {
        if (!s.connected) {
          s.hit = null;
          continue;
        }
        s.controller.updateMatrixWorld();
        origin.setFromMatrixPosition(s.controller.matrixWorld);
        rot.extractRotation(s.controller.matrixWorld);
        dir.set(0, 0, -1).applyMatrix4(rot).normalize();
        this.raycaster.set(origin, dir);
        s.hit = this.pick();
        if (s.dragPanel) {
          const h = this.pick([s.dragPanel.mesh]);
          if (h) s.dragPanel.pointerMove(h.uv);
        }
        if (s.hit) {
          s.line.scale.z = s.hit.distance;
          s.cursor.visible = true;
          s.cursor.position.copy(this.rig.worldToLocal(s.hit.point.clone()));
          if (s.hit.region) hovered.set(s.hit.panel, s.hit.region.id);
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
        const h = this.pick();
        if (h?.region) hovered.set(h.panel, h.region.id);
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
