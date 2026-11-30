// 3D models made with Meshy (see art/README.md). The game versions live in
// assets/models/<id>.glb: one textured mesh each, centered, about 2 units tall
// or long, +y up. This small loader reads exactly that shape of file, so we
// don't need three.js's full GLTFLoader.
//
// Call loadModels() once at startup. After that, modelMesh(id, opts) returns a
// ready mesh, or null if that model failed to load (the game then keeps its
// simple placeholder shapes).

import * as THREE from 'three';

export const MODEL_IDS = [
  // racers and helper
  'robot', 'alien', 'ghost', 'cowboy', 'cowgirl', 'frankie', 'bride', 'angel-girl', 'angel-boy', 'chicken', 'banana', 'batsy',
  // vehicles
  'kart', 'bike', 'saucer',
  // items
  'rocket', 'shield', 'trex', 'lasso',
  // Creakwood Manor
  'manor', 'start-arch', 'jack-o-lantern', 'pumpkin-patch', 'armchair', 'chandelier', 'portrait', 'peekaboo-ghost',
  'cuckoo', 'attic-props', 'chimney', 'popping-grave', 'gravestones', 'spooky-tree', 'lantern-post', 'mausoleum', 'ghost-crowd',
];

const models = new Map(); // id -> { geometry, texture, size: Vector3 }
const matCache = new Map();

function parseGLB(buf) {
  const dv = new DataView(buf);
  if (dv.getUint32(0, true) !== 0x46546c67) throw new Error('not a glb');
  const jsonLen = dv.getUint32(12, true);
  const json = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 20, jsonLen)));
  const binStart = 20 + jsonLen + 8;
  const view = (i) => {
    const bv = json.bufferViews[i];
    return { offset: binStart + (bv.byteOffset || 0), length: bv.byteLength };
  };
  const accessor = (i, Type, n) => {
    const a = json.accessors[i];
    const v = view(a.bufferView);
    return new Type(buf.slice(v.offset + (a.byteOffset || 0), v.offset + (a.byteOffset || 0) + a.count * n * Type.BYTES_PER_ELEMENT));
  };
  const prim = json.meshes[0].primitives[0];
  const at = prim.attributes;
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(accessor(at.POSITION, Float32Array, 3), 3));
  g.setAttribute('normal', new THREE.BufferAttribute(accessor(at.NORMAL, Float32Array, 3), 3));
  g.setAttribute('uv', new THREE.BufferAttribute(accessor(at.TEXCOORD_0, Float32Array, 2), 2));
  const idxType = json.accessors[prim.indices].componentType === 5125 ? Uint32Array : Uint16Array;
  g.setIndex(new THREE.BufferAttribute(accessor(prim.indices, idxType, 1), 1));
  const img = json.images[0];
  const iv = view(img.bufferView);
  const blob = new Blob([new Uint8Array(buf, iv.offset, iv.length)], { type: img.mimeType });
  return { geometry: g, blob };
}

function loadImage(blob) {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(blob);
    const im = new Image();
    im.onload = () => { URL.revokeObjectURL(url); resolve(im); };
    im.onerror = () => { URL.revokeObjectURL(url); reject(new Error('texture failed')); };
    im.src = url;
  });
}

async function loadOne(id) {
  const res = await fetch(`assets/models/${id}.glb`);
  if (!res.ok) throw new Error(id + ': ' + res.status);
  const { geometry, blob } = parseGLB(await res.arrayBuffer());
  const tex = new THREE.Texture(await loadImage(blob));
  tex.flipY = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  tex.needsUpdate = true;
  geometry.computeBoundingBox();
  const size = new THREE.Vector3();
  geometry.boundingBox.getSize(size);
  models.set(id, { geometry, texture: tex, size });
}

// Loads every model; never throws. onProgress(done, total) for a loading bar.
export async function loadModels(onProgress) {
  let done = 0;
  await Promise.all(MODEL_IDS.map((id) => loadOne(id)
    .catch((e) => console.warn('model not loaded:', id, e.message))
    .finally(() => { done++; if (onProgress) onProgress(done, MODEL_IDS.length); })));
}

export function hasModel(id) { return models.has(id); }

// A material per model + tint, shared by every mesh that uses it.
function material(id, tint, extra) {
  const key = id + '|' + (tint || '') + '|' + (extra ? JSON.stringify(extra) : '');
  let m = matCache.get(key);
  if (!m) {
    m = new THREE.MeshStandardMaterial({ map: models.get(id).texture, roughness: 0.75, metalness: 0.05, ...(extra || {}) });
    if (tint) m.color.set(tint);
    matCache.set(key, m);
  }
  return m;
}

// opts:
//   height / length / width: scale so that the model is this tall (y) / long (z after turning) / wide
//   yaw: turn around y (radians) so the model faces +z
//   floor: true puts the bottom at y = 0 (default true)
//   tint: multiply the texture by a color (vehicles take the racer's color)
//   material: extra material settings (e.g. { transparent: true, opacity: 0.8 })
export function modelMesh(id, opts = {}) {
  const m = models.get(id);
  if (!m) return null;
  const mesh = new THREE.Mesh(m.geometry, material(id, opts.tint, opts.material));
  const yaw = opts.yaw || 0;
  const turned = Math.abs(Math.sin(yaw)) > 0.7; // x and z swap after a quarter turn
  const len = turned ? m.size.x : m.size.z, wid = turned ? m.size.z : m.size.x;
  let s = 1;
  if (opts.height) s = opts.height / m.size.y;
  else if (opts.length) s = opts.length / len;
  else if (opts.width) s = opts.width / wid;
  const holder = new THREE.Group();
  mesh.rotation.y = yaw;
  mesh.scale.setScalar(s);
  if (opts.floor !== false) mesh.position.y = -m.geometry.boundingBox.min.y * s;
  holder.add(mesh);
  holder.userData.mesh = mesh;
  holder.userData.scale = s;
  return holder;
}

// The raw geometry and material, for InstancedMesh (many copies in one draw call).
// Returns { geometry, material, size } with the geometry already scaled, turned
// and sitting on y = 0, or null.
export function modelForInstancing(id, opts = {}) {
  const m = models.get(id);
  if (!m) return null;
  const g = m.geometry.clone();
  const s = opts.height ? opts.height / m.size.y : (opts.scale || 1);
  if (opts.yaw) g.rotateY(opts.yaw);
  g.scale(s, s, s);
  g.computeBoundingBox();
  g.translate(0, -g.boundingBox.min.y, 0);
  return { geometry: g, material: material(id, opts.tint, opts.material), size: m.size.clone().multiplyScalar(s) };
}
