// Merge the plain mesh children of a group into one mesh per material, in the
// group's own space. Animated children (listed in `keep`) and sub-groups are
// left alone. Cuts draw calls a lot for people and props made of many parts.

import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

export function bakeChildren(group, keep = new Set()) {
  const buckets = new Map();
  const merged = [];
  for (const o of [...group.children]) {
    if (!o.isMesh || o.isInstancedMesh || keep.has(o) || Array.isArray(o.material) || o.children.length) continue;
    o.updateMatrix();
    const g = o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone();
    if (!g.attributes.uv || !g.attributes.normal) continue;
    for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(k)) g.deleteAttribute(k);
    g.morphAttributes = {};
    g.clearGroups();
    g.applyMatrix4(o.matrix);
    const key = o.material.uuid + (o.castShadow ? 's' : '') + (o.receiveShadow ? 'r' : '');
    if (!buckets.has(key)) buckets.set(key, { material: o.material, cast: o.castShadow, receive: o.receiveShadow, geos: [] });
    buckets.get(key).geos.push(g);
    merged.push(o);
  }
  for (const o of merged) group.remove(o);
  for (const b of buckets.values()) {
    const geo = mergeGeometries(b.geos, false);
    for (const g of b.geos) g.dispose();
    if (!geo) continue;
    const m = new THREE.Mesh(geo, b.material);
    m.castShadow = b.cast;
    m.receiveShadow = b.receive;
    group.add(m);
  }
  return group;
}
