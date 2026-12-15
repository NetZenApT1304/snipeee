// A casino poker table built from parts: felt (with weave), a raised wooden
// racetrack with a brass inlay and cup holders, a stitched leather armrest,
// a wooden apron with brass trim, an LED under-glow strip and a turned
// pedestal. Used for the main table and the background tables.

import * as THREE from 'three';

class EllipseCurve3 extends THREE.Curve {
  constructor(rx, rz) {
    super();
    this.rx = rx;
    this.rz = rz;
  }
  getPoint(t, target = new THREE.Vector3()) {
    const a = t * Math.PI * 2;
    return target.set(Math.cos(a) * this.rx, 0, Math.sin(a) * this.rz);
  }
}

function ellipseShape(rx, rz, holeRx, holeRz) {
  const s = new THREE.Shape();
  s.absellipse(0, 0, rx, rz, 0, Math.PI * 2, false, 0);
  if (holeRx) {
    const h = new THREE.Path();
    h.absellipse(0, 0, holeRx, holeRz, 0, Math.PI * 2, true, 0);
    s.holes.push(h);
  }
  return s;
}

/** Flat ring/ellipse lying on the XZ plane. uvMode 'fit' maps the bounds to 0..1, 'meters' keeps 1 uv = 1 m. */
function flat(shape, material, y, uvMode = 'meters', segments = 96) {
  const g = new THREE.ShapeGeometry(shape, segments);
  if (uvMode === 'fit') {
    g.computeBoundingBox();
    const bb = g.boundingBox;
    const uv = g.attributes.uv;
    const pos = g.attributes.position;
    for (let i = 0; i < uv.count; i++) uv.setXY(i, (pos.getX(i) - bb.min.x) / (bb.max.x - bb.min.x), (pos.getY(i) - bb.min.y) / (bb.max.y - bb.min.y));
  }
  g.rotateX(-Math.PI / 2);
  const m = new THREE.Mesh(g, material);
  m.position.y = y;
  m.receiveShadow = true;
  return m;
}

function tube(rx, rz, radius, material, y, radial = 16, segs = 200) {
  const m = new THREE.Mesh(new THREE.TubeGeometry(new EllipseCurve3(rx, rz), segs, radius, radial, true), material);
  m.position.y = y;
  return m;
}

/**
 * @param {object} o
 *   RX, RZ        half-size of the playing surface edge
 *   feltY         height of the felt
 *   felt, rail, wood, accent, glow  materials (glow optional)
 *   cups          array of {x, z} points for cup holders (optional)
 *   detail        'high' | 'low'
 */
export function buildPokerTable(o) {
  const { RX, RZ, feltY, detail = 'high' } = o;
  const hi = detail === 'high';
  const g = new THREE.Group();
  const inner = 0.1; // racetrack width
  const seg = hi ? 128 : 48;

  // Felt surface + a short wall where it meets the racetrack.
  const felt = flat(ellipseShape(RX - inner, RZ - inner), o.felt, feltY, 'fit', seg);
  const lipMat = (o.lip ?? o.wood).clone();
  lipMat.side = THREE.DoubleSide;
  const lip = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 0.016, seg, 1, true), lipMat);
  lip.scale.set(RX - inner, 1, RZ - inner);
  lip.position.y = feltY + 0.008;
  g.add(felt, lip);

  // Racetrack (wood) with a brass inlay line.
  const track = flat(ellipseShape(RX + 0.01, RZ + 0.01, RX - inner, RZ - inner), o.wood, feltY + 0.016, 'meters', seg);
  g.add(track);
  if (hi) g.add(flat(ellipseShape(RX - inner + 0.016, RZ - inner + 0.016, RX - inner + 0.01, RZ - inner + 0.01), o.accent, feltY + 0.0165, 'meters', seg));

  // Cup holders sunk into the racetrack.
  if (hi && o.cups) {
    const hole = new THREE.MeshStandardMaterial({ color: '#0a0806', roughness: 0.9 });
    for (const c of o.cups) {
      const d = new THREE.Mesh(new THREE.CircleGeometry(0.034, 24), hole);
      d.rotation.x = -Math.PI / 2;
      d.position.set(c.x, feltY + 0.0168, c.z);
      const ring = new THREE.Mesh(new THREE.TorusGeometry(0.036, 0.004, 6, 24), o.accent);
      ring.rotation.x = Math.PI / 2;
      ring.position.set(c.x, feltY + 0.017, c.z);
      g.add(d, ring);
    }
  }

  // Padded leather armrest (an elliptical tube, squashed a little).
  const rail = tube(RX + 0.07, RZ + 0.07, 0.068, o.rail, feltY + 0.035, hi ? 20 : 10, hi ? 240 : 80);
  rail.scale.y = 0.72;
  rail.castShadow = true;
  rail.receiveShadow = true;
  g.add(rail);

  // Apron + brass trim + under-glow.
  const apron = new THREE.Mesh(new THREE.CylinderGeometry(1, 0.96, 0.12, seg), o.wood);
  apron.scale.set(RX + 0.1, 1, RZ + 0.1);
  apron.position.y = feltY - 0.068; // top cap stays just under the felt
  apron.castShadow = true;
  g.add(apron);
  g.add(tube(RX + 0.1, RZ + 0.1, 0.007, o.accent, feltY + 0.015, 8, seg * 2));
  g.add(tube(RX + 0.06, RZ + 0.06, 0.007, o.accent, feltY - 0.124, 8, seg * 2));
  let glow = null;
  if (o.glow) {
    glow = tube(RX + 0.03, RZ + 0.03, 0.012, o.glow, feltY - 0.132, 8, seg * 2);
    g.add(glow);
  }

  // Turned pedestal: column with collars on a wide stepped foot.
  const prof = [
    [0.0, 0],
    [0.55, 0],
    [0.55, 0.03],
    [0.5, 0.05],
    [0.32, 0.08],
    [0.22, 0.14],
    [0.16, 0.2],
    [0.13, 0.3],
    [0.12, feltY - 0.35],
    [0.16, feltY - 0.3],
    [0.12, feltY - 0.26],
    [0.14, feltY - 0.16],
    [0.3, feltY - 0.12],
    [0.0, feltY - 0.12],
  ].map(([r, y]) => new THREE.Vector2(r * (hi ? 1 : 0.8), y));
  const ped = new THREE.Mesh(new THREE.LatheGeometry(prof, hi ? 48 : 16), o.wood);
  ped.castShadow = true;
  ped.receiveShadow = true;
  g.add(ped);
  for (const y of [0.04, 0.3, feltY - 0.3]) {
    const r = new THREE.Mesh(new THREE.TorusGeometry(y < 0.1 ? 0.52 : y < 0.4 ? 0.135 : 0.165, 0.01, 8, 40), o.accent);
    r.rotation.x = Math.PI / 2;
    r.position.y = y;
    g.add(r);
  }
  return { group: g, felt, rail, glow, track, apron };
}

export { EllipseCurve3 };
