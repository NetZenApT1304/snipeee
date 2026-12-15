// Renderer, camera rig, lights and the room around the table.

import * as THREE from 'three';
import { VRButton } from 'three/examples/jsm/webxr/VRButton.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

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
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.xr.enabled = true;
  renderer.xr.setReferenceSpaceType('local-floor');
  container.appendChild(renderer.domElement);

  const vrButton = VRButton.createButton(renderer);
  document.body.appendChild(vrButton);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color('#0b0d16');
  scene.fog = new THREE.Fog('#0b0d16', 9, 22);

  // The rig is where the player sits; in VR the headset pose is applied to the camera inside it.
  const rig = new THREE.Group();
  rig.position.set(0, 0, PLAYER_Z);
  scene.add(rig);
  const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.03, 60);
  camera.position.set(0, DESKTOP_CAM.y, DESKTOP_CAM.z);
  camera.rotation.order = 'YXZ';
  camera.rotation.x = -0.42;
  rig.add(camera);

  // Soft image-based light so metal, chips and glass pick up reflections.
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = 0.22;
  scene.add(new THREE.HemisphereLight('#c9d4ff', '#2a1d12', 0.35));

  window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
  });

  return { renderer, scene, camera, rig };
}
