// Renderer, camera rig, lights and the room around the table.

import * as THREE from 'three';
import { VRButton } from 'three/examples/jsm/webxr/VRButton.js';

export const FELT_Y = 0.78;
export const PLAYER_Z = 1.3;
export const DESKTOP_EYE_Y = 1.32;
// On desktop the camera sits a little behind the VR seat position for a wider view.
export const DESKTOP_CAM = { y: 1.42, z: 0.28 };

export function createWorld(container) {
  const renderer = new THREE.WebGLRenderer({ antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.1;
  renderer.xr.enabled = true;
  renderer.xr.setReferenceSpaceType('local-floor');
  container.appendChild(renderer.domElement);

  const vrButton = VRButton.createButton(renderer);
  document.body.appendChild(vrButton);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color('#0b0d16');
  scene.fog = new THREE.Fog('#0b0d16', 6, 16);

  // The rig is where the player sits; in VR the headset pose is applied to the camera inside it.
  const rig = new THREE.Group();
  rig.position.set(0, 0, PLAYER_Z);
  scene.add(rig);
  const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.03, 60);
  camera.position.set(0, DESKTOP_CAM.y, DESKTOP_CAM.z);
  camera.rotation.order = 'YXZ';
  camera.rotation.x = -0.42;
  rig.add(camera);

  // Lights
  scene.add(new THREE.HemisphereLight('#c9d4ff', '#2a1d12', 0.55));
  const lamp = new THREE.SpotLight('#ffe2b0', 28, 7, Math.PI / 4.2, 0.5, 1.2);
  lamp.position.set(0, 3.0, 0);
  lamp.target.position.set(0, FELT_Y, 0);
  scene.add(lamp, lamp.target);
  const fill = new THREE.DirectionalLight('#8fa6ff', 0.35);
  fill.position.set(-2, 3, 3);
  scene.add(fill);

  // Lamp shade over the table
  const shade = new THREE.Mesh(
    new THREE.ConeGeometry(0.5, 0.28, 32, 1, true),
    new THREE.MeshStandardMaterial({ color: '#1d3b2a', side: THREE.DoubleSide, roughness: 0.6, metalness: 0.2 }),
  );
  shade.position.set(0, 2.55, 0);
  const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.08, 16, 8), new THREE.MeshBasicMaterial({ color: '#fff3d6' }));
  bulb.position.set(0, 2.45, 0);
  const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.006, 0.006, 1.5), new THREE.MeshBasicMaterial({ color: '#111' }));
  cord.position.set(0, 3.4, 0);
  scene.add(shade, bulb, cord);

  // Floor: carpet with a subtle radial pattern.
  const carpet = document.createElement('canvas');
  carpet.width = carpet.height = 512;
  const cx = carpet.getContext('2d');
  const g = cx.createRadialGradient(256, 256, 20, 256, 256, 256);
  g.addColorStop(0, '#5a1d26');
  g.addColorStop(1, '#1c0a10');
  cx.fillStyle = g;
  cx.fillRect(0, 0, 512, 512);
  cx.strokeStyle = 'rgba(255, 200, 120, 0.12)';
  cx.lineWidth = 3;
  for (let r = 40; r < 256; r += 36) {
    cx.beginPath();
    cx.arc(256, 256, r, 0, Math.PI * 2);
    cx.stroke();
  }
  const carpetTex = new THREE.CanvasTexture(carpet);
  carpetTex.colorSpace = THREE.SRGBColorSpace;
  const floor = new THREE.Mesh(new THREE.CircleGeometry(7, 64), new THREE.MeshStandardMaterial({ map: carpetTex, roughness: 0.95 }));
  floor.rotation.x = -Math.PI / 2;
  scene.add(floor);

  // Distant pillars with warm sconces for atmosphere.
  const pillarMat = new THREE.MeshStandardMaterial({ color: '#2a2230', roughness: 0.8 });
  const sconceMat = new THREE.MeshBasicMaterial({ color: '#ffc46b' });
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
    const pillar = new THREE.Mesh(new THREE.CylinderGeometry(0.25, 0.3, 4, 16), pillarMat);
    pillar.position.set(Math.cos(a) * 6, 2, Math.sin(a) * 6);
    const sconce = new THREE.Mesh(new THREE.SphereGeometry(0.09, 12, 8), sconceMat);
    sconce.position.set(Math.cos(a) * 5.7, 2.1, Math.sin(a) * 5.7);
    const glow = new THREE.PointLight('#ffb35c', 1.2, 3.5, 2);
    glow.position.copy(sconce.position);
    scene.add(pillar, sconce, glow);
  }

  window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
  });

  return { renderer, scene, camera, rig };
}
