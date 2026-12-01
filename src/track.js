// Track: a closed loop described by control points. We turn the points into a
// smooth 3D curve, sample it every meter, and use the samples for everything:
// building the road, finding where a kart is, laps and AI.
//
// Points are [x, z] or [x, z, y, width] in meters (y = height of the road).
// Distances along the track ("d") are meters from the start line.
// Optional zone lists on the track def (all use d ranges):
//   bank:       [{from, to, deg}]        tilt the road into turns
//   gaps:       [{from, to, respawnAt}]   no road here (a jump); falling in = rescue
//   ramps:      [{at, minSpeed, vy}]      launch lip: guarantees a clean jump
//   interiors:  [{from, to, roofH, wallH, shoulder, style}]  indoor rooms (roof + tall walls)
//   rocking:    {from, to, deg, period}   a floor that rocks side to side
//   surfaces:   [{from, to, style}]       different road look (style is a key of def.styles)
//   safeBands:  [{from, to, half, c}]     lane CPU racers and the driving helper keep to
//   noBrake:    [{from, to}]              CPU racers / helper never brake here
// To add a new map, add a file in src/tracks/ and list it in src/tracks/index.js.

import * as THREE from 'three';
import { hasModel, modelMesh } from './models.js';

const smooth = (t) => t * t * (3 - 2 * t);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

export class Track {
  constructor(def) {
    this.def = def;
    this.time = 0; // race time, for moving road parts
    const P = def.points;
    const N = P.length;
    const W = P.map((p) => p[3] ?? def.width);
    const pts = P.map((p) => new THREE.Vector3(p[0], p[2] ?? 0, p[1]));
    this.curve = new THREE.CatmullRomCurve3(pts, true, 'centripetal');
    this.curve.arcLengthDivisions = 3000;
    this.length = this.curve.getLength();
    const n = Math.round(this.length);
    this.count = n;
    this.spacing = this.length / n;
    this.curbWidth = 1.2;

    const A = () => new Float32Array(n);
    this.px = A(); this.py = A(); this.pz = A();
    this.tx = A(); this.tz = A();
    this.hw = A(); this.wo = A();
    this.curv = A(); this.turn = A(); this.bank = A(); this.lift = A(); this.slope = A();
    this.indoor = new Uint8Array(n); this.gap = new Uint8Array(n); this.over = new Uint8Array(n);
    this.roofH = A();

    const v = new THREE.Vector3();
    for (let i = 0; i < n; i++) {
      const t = this.curve.getUtoTmapping(i / n);
      this.curve.getPoint(t, v);
      this.px[i] = v.x; this.py[i] = Math.max(0, v.y); this.pz[i] = v.z;
      const f = t * N, a = Math.floor(f) % N, b = (a + 1) % N, s = smooth(f - Math.floor(f));
      this.hw[i] = (W[a] * (1 - s) + W[b] * s) / 2;
    }
    for (let i = 0; i < n; i++) {
      const a = this.wrap(i - 1), b = this.wrap(i + 1);
      const dx = this.px[b] - this.px[a], dz = this.pz[b] - this.pz[a];
      const l = Math.hypot(dx, dz) || 1;
      this.tx[i] = dx / l; this.tz[i] = dz / l;
      this.slope[i] = (this.py[b] - this.py[a]) / (2 * this.spacing);
    }
    const k = 4;
    for (let i = 0; i < n; i++) {
      const a = this.wrap(i - k), b = this.wrap(i + k);
      const cross = this.tx[a] * this.tz[b] - this.tz[a] * this.tx[b];
      const dot = this.tx[a] * this.tx[b] + this.tz[a] * this.tz[b];
      const c = Math.atan2(cross, dot) / (2 * k * this.spacing);
      this.curv[i] = Math.abs(c);
      this.turn[i] = c; // > 0 turning right
    }

    // zones
    const shoulder = new Float32Array(n).fill(def.shoulder);
    for (const z of def.interiors || []) {
      this.forRange(z.from - 8, z.to + 8, (i, d) => {
        const inside = this.inRange(d, z.from, z.to);
        const e = inside ? 1 : smooth(clamp(1 - Math.min(Math.abs(d - z.from), Math.abs(d - z.to)) / 8, 0, 1));
        shoulder[i] = Math.min(shoulder[i], def.shoulder + ((z.shoulder ?? 2) - def.shoulder) * e);
        if (inside) { this.indoor[i] = 1; this.roofH[i] = z.roofH; }
      });
    }
    for (let i = 0; i < n; i++) this.wo[i] = this.hw[i] + shoulder[i];
    for (const g of def.gaps || []) this.forRange(g.from, g.to, (i) => { this.gap[i] = 1; });
    for (const b of def.bank || []) {
      const tn = Math.tan(b.deg * Math.PI / 180);
      this.forRange(b.from, b.to, (i, d) => {
        const ramp = smooth(clamp(Math.min(d - b.from, b.to - d) / 15, 0, 1));
        // average turn direction over a few meters so the tilt is smooth
        let c = 0; for (let o = -6; o <= 6; o++) c += this.turn[this.wrap(i + o)];
        this.bank[i] = tn * ramp * clamp(c / 13 * 45, -1, 1);
      });
    }
    // ground-level roads tilt around their low edge (so they never sink into the ground);
    // raised roads tilt around the middle
    for (let i = 0; i < n; i++) this.lift[i] = Math.abs(this.bank[i]) * this.wo[i] * clamp(1 - this.py[i] / 2, 0, 1);

    // "over": this part of the road passes above another part (a bridge / stacked deck)
    for (let i = 0; i < n; i++) {
      for (let j = 0; j < n; j += 2) {
        const along = Math.abs(i - j);
        if (Math.min(along, n - along) < 60) continue;
        if (this.py[j] > this.py[i] - 4) continue;
        const d = Math.hypot(this.px[i] - this.px[j], this.pz[i] - this.pz[j]);
        if (d < this.wo[i] + this.wo[j]) { this.over[i] = 1; break; }
      }
    }

    // kept for older code: the widest values
    this.halfWidth = def.width / 2;
    this.wallOffset = this.halfWidth + def.shoulder;
  }

  wrap(i) { const n = this.count; return ((i % n) + n) % n; }
  wrapDist(d) { const L = this.length; return ((d % L) + L) % L; }
  idx(dist) { return this.wrap(Math.round(dist / this.spacing)); }
  inRange(d, from, to) { d = this.wrapDist(d); return d >= from && d <= to; }
  forRange(from, to, cb) {
    for (let d = Math.floor(from); d <= to; d++) {
      const i = this.idx(d);
      cb(i, d);
    }
  }
  zoneAt(list, dist) {
    if (!list) return null;
    const d = this.wrapDist(dist);
    for (const z of list) if (d >= z.from && d <= z.to) return z;
    return null;
  }

  halfWidthAt(i) { return this.hw[this.wrap(i)]; }
  wallOffsetAt(i) { return this.wo[this.wrap(i)]; }

  rockAngle(dist) {
    const r = this.def.rocking;
    if (!r) return 0;
    const d = this.wrapDist(dist);
    if (d < r.from || d > r.to) return 0;
    const e = smooth(clamp(Math.min(d - r.from, r.to - d) / 4, 0, 1));
    return (r.deg * Math.PI / 180) * Math.sin(2 * Math.PI * this.time / r.period) * e;
  }

  // Height of the road at a distance along the track and sideways offset.
  // Returns -Infinity over a gap.
  groundAt(dist, lateral) {
    const f = this.wrapDist(dist) / this.spacing;
    const i0 = Math.floor(f), t = f - i0;
    const a = this.wrap(i0), b = this.wrap(i0 + 1);
    if (this.gap[a] && this.gap[b]) return -Infinity;
    const py = this.py[a] * (1 - t) + this.py[b] * t;
    const bank = this.bank[a] * (1 - t) + this.bank[b] * t;
    const lift = this.lift[a] * (1 - t) + this.lift[b] * t;
    let y = py + lift - bank * lateral;
    const rock = this.def.rocking ? this.rockAngle(dist) : 0;
    if (rock) y += Math.tan(rock) * lateral;
    return y;
  }

  // Height of the center line, even over a gap.
  centerY(dist) {
    const f = this.wrapDist(dist) / this.spacing;
    const i0 = Math.floor(f), t = f - i0;
    return this.py[this.wrap(i0)] * (1 - t) + this.py[this.wrap(i0 + 1)] * t;
  }

  // Point at a distance along the track, shifted sideways (+ = right).
  pointAt(dist, lateral = 0, out = {}) {
    const f = this.wrapDist(dist) / this.spacing;
    const i0 = Math.floor(f);
    const t = f - i0;
    const a = this.wrap(i0), b = this.wrap(i0 + 1);
    let tx = this.tx[a] * (1 - t) + this.tx[b] * t;
    let tz = this.tz[a] * (1 - t) + this.tz[b] * t;
    const l = Math.hypot(tx, tz) || 1; tx /= l; tz /= l;
    out.x = this.px[a] * (1 - t) + this.px[b] * t + -tz * lateral;
    out.z = this.pz[a] * (1 - t) + this.pz[b] * t + tx * lateral;
    const g = this.groundAt(dist, lateral);
    out.y = isFinite(g) ? g : this.centerY(dist);
    out.tx = tx; out.tz = tz;
    out.heading = Math.atan2(tx, tz);
    out.index = a;
    return out;
  }

  // Where is (x, z) relative to the track? hint = last known sample index.
  // Without a hint we search everywhere, preferring road near height y.
  project(x, z, hint = -1, y = null) {
    const n = this.count;
    let best = 0, bd = Infinity;
    const scan = (i) => {
      const dx = x - this.px[i], dz = z - this.pz[i];
      let d = dx * dx + dz * dz;
      if (y !== null) { const dy = y - this.py[i]; d += dy * dy * 4; }
      if (d < bd) { bd = d; best = i; }
    };
    if (hint < 0) { for (let i = 0; i < n; i++) scan(i); }
    else { for (let o = -40; o <= 40; o++) scan(this.wrap(hint + o)); }
    // refine on the neighbouring segment
    const nx = this.wrap(best + 1), pv = this.wrap(best - 1);
    const seg = (a, b) => {
      const ax = this.px[a], az = this.pz[a];
      const dx = this.px[b] - ax, dz = this.pz[b] - az;
      const l2 = dx * dx + dz * dz || 1;
      let t = ((x - ax) * dx + (z - az) * dz) / l2;
      t = Math.max(0, Math.min(1, t));
      const cx = ax + dx * t, cz = az + dz * t;
      return { t, d: (x - cx) ** 2 + (z - cz) ** 2 };
    };
    const sf = seg(best, nx), sb = seg(pv, best);
    let base = best, t = 0;
    if (sf.d <= sb.d) { base = best; t = sf.t; } else { base = pv; t = sb.t; }
    const b2 = this.wrap(base + 1);
    let tx = this.tx[base] * (1 - t) + this.tx[b2] * t;
    let tz = this.tz[base] * (1 - t) + this.tz[b2] * t;
    const l = Math.hypot(tx, tz) || 1; tx /= l; tz /= l;
    const cx = this.px[base] + (this.px[b2] - this.px[base]) * t;
    const cz = this.pz[base] + (this.pz[b2] - this.pz[base]) * t;
    let dist = (base + t) * this.spacing;
    if (dist >= this.length) dist -= this.length;
    return { index: best, dist, lateral: (x - cx) * -tz + (z - cz) * tx, tx, tz };
  }

  curvatureAhead(index, meters) {
    const steps = Math.round(meters / this.spacing);
    let m = 0;
    for (let i = 0; i < steps; i += 2) m = Math.max(m, this.curv[this.wrap(index + i)]);
    return m;
  }

  // Lane limits for CPU racers and the driving helper: {lo, hi} or null.
  safeLane(dist) {
    const b = this.zoneAt(this.def.safeBands, dist);
    if (!b) return null;
    let c = 0;
    if (typeof b.c === 'number') c = b.c;
    else if (Array.isArray(b.c)) {
      const d = this.wrapDist(dist), pts = b.c;
      if (d <= pts[0][0]) c = pts[0][1];
      else if (d >= pts[pts.length - 1][0]) c = pts[pts.length - 1][1];
      else for (let i = 0; i < pts.length - 1; i++) {
        if (d >= pts[i][0] && d <= pts[i + 1][0]) {
          const t = (d - pts[i][0]) / (pts[i + 1][0] - pts[i][0]);
          c = pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t; break;
        }
      }
    }
    return { lo: c - b.half, hi: c + b.half, c };
  }

  noBrake(dist) { return !!this.zoneAt(this.def.noBrake, dist); }

  // Is (x, z) clear of the road (for placing decorations)?
  clearance(x, z) {
    let bd = Infinity;
    for (let i = 0; i < this.count; i += 2) {
      const d = Math.hypot(x - this.px[i], z - this.pz[i]) - this.wo[i];
      if (d < bd) bd = d;
    }
    return bd;
  }

  // Distance from (x, z) to the nearest centerline sample (full search).
  distanceToCenter(x, z) {
    let bd = Infinity;
    for (let i = 0; i < this.count; i += 2) {
      const d = (x - this.px[i]) ** 2 + (z - this.pz[i]) ** 2;
      if (d < bd) bd = d;
    }
    return Math.sqrt(bd);
  }
}

// ---------- building the 3D scene for a track ----------

function canvasTexture(w, h, draw, repeat = true) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  if (repeat) { tex.wrapS = tex.wrapT = THREE.RepeatWrapping; }
  tex.anisotropy = 8;
  return tex;
}

export function rng(seed) {
  return function () {
    seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// A strip along the track from sample i0 to i1 (inclusive), between two
// sideways offsets. offA/offB/yAt are functions of the sample index.
function stripPositions(track, i0, i1, offA, offB, yA, yB, pos) {
  let k = 0;
  for (let s = i0; s <= i1; s++) {
    const j = track.wrap(s);
    const rx = -track.tz[j], rz = track.tx[j];
    const a = offA(j), b = offB(j);
    pos[k++] = track.px[j] + rx * a; pos[k++] = yA(j, a); pos[k++] = track.pz[j] + rz * a;
    pos[k++] = track.px[j] + rx * b; pos[k++] = yB(j, b); pos[k++] = track.pz[j] + rz * b;
  }
}

function strip(track, i0, i1, offA, offB, yA, yB, vScale, material, uAcross = false) {
  let color = null;
  if (material && material.isFlatColor) { color = material.color; material = FLAT_MAT; }
  const count = i1 - i0 + 1;
  const pos = new Float32Array(count * 6), uv = [], idx = [];
  stripPositions(track, i0, i1, offA, offB, yA, yB, pos);
  for (let s = 0; s < count; s++) {
    const v = ((i0 + s) * track.spacing) / vScale;
    if (uAcross) uv.push(v, 0, v, 1); else uv.push(0, v, 1, v);
    if (s < count - 1) { const a = s * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  if (color) {
    const c = new Float32Array(count * 6);
    for (let k = 0; k < count * 2; k++) { c[k * 3] = color.r; c[k * 3 + 1] = color.g; c[k * 3 + 2] = color.b; }
    g.setAttribute('color', new THREE.BufferAttribute(c, 3));
  }
  g.setIndex(idx);
  g.computeVertexNormals();
  const m = new THREE.Mesh(g, material);
  m.userData.rebuild = () => {
    stripPositions(track, i0, i1, offA, offB, yA, yB, g.attributes.position.array);
    g.attributes.position.needsUpdate = true;
    g.computeVertexNormals();
  };
  return m;
}

// Merge several geometries (with optional matrices) into one, to save draw calls.
export function mergeGeometries(list) {
  const pos = [], nor = [], uv = [], idx = [], col = [];
  let base = 0;
  const v = new THREE.Vector3(), nm = new THREE.Matrix3();
  const anyColor = list.some((it) => (it.geometry || it).attributes.color);
  for (const item of list) {
    const g = item.geometry || item;
    const mtx = item.matrix || null;
    if (mtx) nm.getNormalMatrix(mtx);
    const P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv;
    for (let i = 0; i < P.count; i++) {
      v.fromBufferAttribute(P, i); if (mtx) v.applyMatrix4(mtx); pos.push(v.x, v.y, v.z);
      if (N) { v.fromBufferAttribute(N, i); if (mtx) v.applyMatrix3(nm).normalize(); nor.push(v.x, v.y, v.z); } else nor.push(0, 1, 0);
      if (U) uv.push(U.getX(i), U.getY(i)); else uv.push(0, 0);
      if (anyColor) { const C = g.attributes.color; if (C) col.push(C.getX(i), C.getY(i), C.getZ(i)); else col.push(1, 1, 1); }
    }
    if (g.index) for (let i = 0; i < g.index.count; i++) idx.push(g.index.getX(i) + base);
    else for (let i = 0; i < P.count; i++) idx.push(i + base);
    base += P.count;
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  out.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  if (anyColor) out.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  out.setIndex(idx);
  return out;
}

// Merge the meshes of a group that share a material (keeps their transforms).
export function mergeGroup(group) {
  group.updateMatrixWorld(true);
  const inv = new THREE.Matrix4().copy(group.matrixWorld).invert();
  const byMat = new Map();
  group.traverse((o) => {
    if (!o.isMesh || o.isInstancedMesh) return;
    const key = o.material;
    if (!byMat.has(key)) byMat.set(key, []);
    byMat.get(key).push({ geometry: o.geometry, matrix: new THREE.Matrix4().multiplyMatrices(inv, o.matrixWorld) });
  });
  const out = new THREE.Group();
  out.position.copy(group.position); out.quaternion.copy(group.quaternion); out.scale.copy(group.scale);
  for (const [mat, list] of byMat) out.add(new THREE.Mesh(mergeGeometries(list), mat));
  return out;
}

// A flat decal that lies on the road surface (boost pads, start line, paint).
function flatPiece(track, dist, lateral, w, l, material, yOff = 0.08) {
  const segs = Math.max(1, Math.ceil(l / 1.5));
  const pos = [], uv = [], idx = [];
  const p = {};
  for (let s = 0; s <= segs; s++) {
    const d = dist - l / 2 + (l * s) / segs;
    for (const [u, o] of [[0, -w / 2], [1, w / 2]]) {
      track.pointAt(d, lateral + o, p);
      pos.push(p.x, p.y + yOff, p.z); uv.push(u, s / segs);
    }
    if (s < segs) { const a = s * 2; idx.push(a, a + 2, a + 1, a + 1, a + 2, a + 3); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  const m = new THREE.Mesh(g, material);
  m.material.side = THREE.DoubleSide;
  return m;
}

// A strip of road paint following a lateral center line c(d), from d0 to d1.
function paintStrip(track, d0, d1, cFn, half, material, yOff = 0.07) {
  const pos = [], uv = [], idx = [];
  const p = {};
  const segs = Math.max(1, Math.ceil(d1 - d0));
  for (let s = 0; s <= segs; s++) {
    const d = d0 + ((d1 - d0) * s) / segs;
    const c = cFn(d);
    for (const [u, o] of [[0, -half], [1, half]]) {
      track.pointAt(d, c + o, p);
      pos.push(p.x, p.y + yOff, p.z); uv.push(u, (d - d0) / 2);
    }
    if (s < segs) { const a = s * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  return new THREE.Mesh(g, material);
}

// Plain-colored road parts all share one material (colors are stored per vertex),
// so a whole chunk of road draws in very few calls.
const FLAT_MAT = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });
const flat = (c) => ({ isFlatColor: true, color: new THREE.Color(c) });

function makeStyleMaterials(theme, style) {
  const s = { ...theme, ...(style || {}) };
  const roadTex = canvasTexture(256, 256, (g, w, h) => {
    g.fillStyle = s.road; g.fillRect(0, 0, w, h);
    const r = rng(3);
    if (s.planks) {
      g.fillStyle = 'rgba(0,0,0,0.28)';
      for (let x = 0; x < w; x += 32) g.fillRect(x, 0, 3, h);
      for (let x = 0; x < w; x += 32) g.fillRect(x, (x * 7) % h, 32, 3);
    }
    for (let i = 0; i < 2500; i++) {
      const v = Math.floor(r() * 30) - 15;
      g.fillStyle = `rgba(${128 + v},${128 + v},${128 + v},0.12)`;
      g.fillRect(r() * w, r() * h, 2, 2);
    }
    if (s.roadLine) {
      g.fillStyle = s.roadLine;
      g.fillRect(4, 0, 5, h); g.fillRect(w - 9, 0, 5, h);
      if (!s.planks) g.fillRect(w / 2 - 3, 0, 6, h * 0.45);
    }
  });
  const curbTex = canvasTexture(16, 64, (g, w, h) => {
    g.fillStyle = s.curbA; g.fillRect(0, 0, w, h / 2);
    g.fillStyle = s.curbB; g.fillRect(0, h / 2, w, h / 2);
  });
  const wallTex = canvasTexture(64, 32, (g, w, h) => {
    g.fillStyle = s.wallA; g.fillRect(0, 0, w, h);
    g.fillStyle = s.wallB; g.fillRect(0, 0, w / 2, h);
    g.fillStyle = 'rgba(0,0,0,0.25)'; g.fillRect(0, h - 4, w, 4);
  });
  return {
    road: new THREE.MeshLambertMaterial({ map: roadTex, side: THREE.DoubleSide }),
    curb: new THREE.MeshLambertMaterial({ map: curbTex, side: THREE.DoubleSide }),
    shoulder: flat(s.shoulder),
    wall: new THREE.MeshLambertMaterial({ map: wallTex, side: THREE.DoubleSide }),
    under: flat(s.under || '#2a2230'),
    cap: flat(s.cap || s.wallB),
  };
}

function makeInteriorMaterials(style) {
  const tex = canvasTexture(64, 64, (g, w, h) => {
    g.fillStyle = style.wall; g.fillRect(0, 0, w, h);
    g.fillStyle = style.wallStripe || 'rgba(0,0,0,0.18)';
    for (let x = 0; x < w; x += 16) g.fillRect(x, 0, 6, h);
    g.fillStyle = style.trim || 'rgba(0,0,0,0.35)'; g.fillRect(0, h - 8, w, 8);
  });
  return {
    wall: new THREE.MeshLambertMaterial({ map: tex, side: THREE.DoubleSide }),
    roof: flat(style.roof),
  };
}

export function buildTrackScene(track) {
  const def = track.def;
  const theme = def.theme;
  const scene = new THREE.Scene();
  const n = track.count;

  // sky + fog
  scene.background = canvasTexture(4, 256, (g, w, h) => {
    const gr = g.createLinearGradient(0, 0, 0, h);
    theme.sky.forEach((c, i) => gr.addColorStop(i / (theme.sky.length - 1), c));
    g.fillStyle = gr; g.fillRect(0, 0, w, h);
  }, false);
  scene.fog = new THREE.Fog(theme.fog, theme.fogNear, theme.fogFar);

  // lights
  const hemi = new THREE.HemisphereLight(theme.skyLight, theme.groundLight, theme.hemiIntensity);
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(theme.sunColor, theme.sunIntensity);
  sun.position.set(-80, 140, 60);
  scene.add(sun);
  scene.userData.hemi = hemi;
  scene.userData.sun = sun;

  // ground
  const groundTex = canvasTexture(128, 128, (g, w, h) => {
    g.fillStyle = theme.ground; g.fillRect(0, 0, w, h);
    const r = rng(7);
    for (let i = 0; i < 900; i++) {
      g.fillStyle = r() < 0.5 ? theme.groundDark : theme.groundLightTone;
      g.fillRect(r() * w, r() * h, 2, 2);
    }
  });
  groundTex.repeat.set(200, 200);
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(2000, 2000), new THREE.MeshLambertMaterial({ map: groundTex }));
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.25; // well below the road so they never flicker
  scene.add(ground);

  // ---- road pieces, built in chunks so each view only draws what it can see ----
  const styleMats = new Map();
  const matsFor = (key) => {
    if (!styleMats.has(key)) styleMats.set(key, makeStyleMaterials(theme, key ? def.styles[key] : null));
    return styleMats.get(key);
  };
  const intMats = new Map();
  const intMatsFor = (key) => {
    if (!intMats.has(key)) intMats.set(key, makeInteriorMaterials(def.styles[key]));
    return intMats.get(key);
  };

  const breaks = new Set([0, n]);
  for (let d = 0; d < n; d += 110) breaks.add(d);
  const addZone = (z) => { breaks.add(clamp(track.idx(z.from), 0, n)); breaks.add(clamp(track.idx(z.to), 0, n)); };
  for (const list of [def.interiors, def.gaps, def.surfaces]) for (const z of list || []) addZone(z);
  if (def.rocking) addZone(def.rocking);
  // split where walls switch between "down to the ground" and "deck only"
  const deckAt = (i) => track.over[i] || track.py[i] >= 6;
  for (let i = 1; i < n; i++) if (deckAt(i) !== deckAt(i - 1)) breaks.add(i);
  const cuts = [...breaks].filter((b) => b >= 0 && b <= n).sort((a, b) => a - b);
  scene.userData.chunkCount = cuts.length - 1;

  const dynamic = [];
  const staticRoad = new THREE.Group();
  const hw = (i) => track.hw[i], wo = (i) => track.wo[i];
  const cw = track.curbWidth;
  const yAt = (i, lat) => {
    const g = track.groundAt(i * track.spacing, lat);
    return isFinite(g) ? g : track.py[i];
  };
  const roadY = (i, lat) => yAt(i, lat) + 0.03;
  for (let c = 0; c < cuts.length - 1; c++) {
    const i0 = cuts[c], i1 = cuts[c + 1];
    if (i1 <= i0) continue;
    const mid = Math.floor((i0 + i1) / 2);
    const dMid = mid * track.spacing;
    if (track.gap[mid]) continue;
    const surf = track.zoneAt(def.surfaces, dMid);
    const m = matsFor(surf ? surf.style : null);
    const interior = track.zoneAt(def.interiors, dMid);
    const rocking = def.rocking && track.inRange(dMid, def.rocking.from, def.rocking.to);
    const group = new THREE.Group();
    const e = i1; // inclusive end sample (wraps at n)
    group.add(strip(track, i0, e, (i) => -hw(i), (i) => hw(i), roadY, roadY, 10, m.road));
    const cy = (i, lat) => yAt(i, lat) + 0.04;
    group.add(strip(track, i0, e, (i) => -hw(i) - cw, (i) => -hw(i), cy, cy, 3, m.curb));
    group.add(strip(track, i0, e, (i) => hw(i), (i) => hw(i) + cw, cy, cy, 3, m.curb));
    const sy = (i, lat) => yAt(i, lat) + 0.02;
    group.add(strip(track, i0, e, (i) => -wo(i), (i) => -hw(i) - cw, sy, sy, 10, m.shoulder));
    group.add(strip(track, i0, e, (i) => hw(i) + cw, (i) => wo(i), sy, sy, 10, m.shoulder));
    const deck = deckAt(mid);
    const wallTopH = interior ? interior.wallH : 1.2;
    const wallMat = interior ? intMatsFor(interior.style).wall : m.wall;
    const bottom = (i, lat) => (deck || rocking ? yAt(i, lat) - 0.9 : -0.3);
    const top = (i, lat) => yAt(i, lat) + wallTopH;
    for (const side of [-1, 1]) {
      const off = (i) => side * wo(i);
      group.add(strip(track, i0, e, off, off, bottom, top, 4, wallMat, true));
      if (!interior) {
        const capY = (i, lat) => yAt(i, lat) + wallTopH + 0.02;
        group.add(strip(track, i0, e, (i) => side * wo(i) - 0.35, (i) => side * wo(i) + 0.35, capY, capY, 4, m.cap));
      }
    }
    if (deck || rocking || track.py[mid] > 1.5) {
      const uy = (i, lat) => yAt(i, lat) - 0.9;
      group.add(strip(track, i0, e, (i) => -wo(i), (i) => wo(i), uy, uy, 10, m.under));
    }
    if (interior) {
      const ry = (i, lat) => yAt(i, lat) + interior.roofH; // follows a tilting floor
      group.add(strip(track, i0, e, (i) => -wo(i) - 0.2, (i) => wo(i) + 0.2, ry, ry, 10, intMatsFor(interior.style).roof));
    }
    if (rocking) { scene.add(group); dynamic.push(group); }
    else staticRoad.add(group);
  }
  // one mesh per material for the whole road: few draw calls, and the GPU barely notices the extra triangles
  for (const m of [...mergeGroup(staticRoad).children]) { m.frustumCulled = false; scene.add(m); }
  scene.userData.dynamicRoad = dynamic;

  // support pillars under raised road
  const pillarGeo = new THREE.BoxGeometry(1.2, 1, 1.2); pillarGeo.translate(0, 0.5, 0);
  const pillarSpots = [];
  for (let i = 0; i < n; i += 14) {
    if (track.gap[i] || track.indoor[i] || track.py[i] < 6) continue;
    for (const side of [-1, 1]) {
      const p = track.pointAt(i * track.spacing, side * (track.wo[i] - 0.8));
      // skip spots that would land on a lower road
      let blocked = false;
      for (let j = 0; j < n && !blocked; j += 2) {
        if (track.py[j] > track.py[i] - 3) continue;
        if (Math.hypot(p.x - track.px[j], p.z - track.pz[j]) < track.wo[j] + 1.5) blocked = true;
      }
      if (!blocked) pillarSpots.push([p.x, p.z, p.y - 0.9]);
    }
  }
  if (pillarSpots.length) {
    const pillars = new THREE.InstancedMesh(pillarGeo, new THREE.MeshLambertMaterial({ color: theme.pillar || theme.wallA }), pillarSpots.length);
    const mm = new THREE.Matrix4();
    pillarSpots.forEach(([x, z, h], k) => { mm.makeScale(1, h + 0.3, 1); mm.setPosition(x, -0.3, z); pillars.setMatrixAt(k, mm); });
    scene.add(pillars);
  }

  // start / finish line
  const checker = canvasTexture(128, 32, (g, w, h) => {
    const s = 16;
    for (let x = 0; x < w / s; x++) for (let y = 0; y < h / s; y++) {
      g.fillStyle = (x + y) % 2 ? '#111' : '#fff';
      g.fillRect(x * s, y * s, s, s);
    }
  }, false);
  scene.add(flatPiece(track, 0, 0, track.hw[0] * 2, 2.5, new THREE.MeshLambertMaterial({ map: checker }), 0.1));

  // start arch with the game's name
  const modelHeight = (h) => { const m = h.userData.mesh; m.geometry.computeBoundingBox(); return m.geometry.boundingBox.max.y - m.geometry.boundingBox.min.y; };
  const arch = new THREE.Group();
  const hw0 = track.hw[0];
  const postMat = new THREE.MeshLambertMaterial({ color: theme.archColor });
  const postGeo = new THREE.BoxGeometry(1, 8, 1);
  const pL = new THREE.Mesh(postGeo, postMat); pL.position.set(-(track.wo[0] + 0.8), 4, 0);
  const pR = new THREE.Mesh(postGeo, postMat); pR.position.set(track.wo[0] + 0.8, 4, 0);
  const bannerTex = canvasTexture(1024, 160, (g, w, h) => {
    g.fillStyle = theme.bannerBg; g.fillRect(0, 0, w, h);
    g.strokeStyle = theme.bannerText; g.lineWidth = 8; g.strokeRect(8, 8, w - 16, h - 16);
    g.fillStyle = theme.bannerText;
    g.font = 'bold 104px "Lilita One", "Arial Black", sans-serif';
    g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText('LEAVITT LANES', w / 2, h / 2 + 4);
  }, false);
  const banner = new THREE.Mesh(new THREE.BoxGeometry(2 * track.wo[0] + 2.6, 2.6, 0.6), [
    postMat, postMat, postMat, postMat,
    new THREE.MeshBasicMaterial({ map: bannerTex }),
    new THREE.MeshBasicMaterial({ map: bannerTex }),
  ]);
  banner.position.set(0, 8, 0);
  if (theme.archModel && hasModel(theme.archModel)) {
    // the track's own arch model, wide enough for the road, with the name banner under its top
    const am = modelMesh(theme.archModel, { width: (2 * track.wo[0] + 2) / 0.72 });
    arch.add(am);
    const top = am.userData.scale * modelHeight(am);
    banner.position.y = top * 0.62;
    banner.scale.set(0.8, 0.8, 0.8);
    arch.add(banner);
  } else {
    arch.add(pL, pR, banner);
  }
  const ap = track.pointAt(0, 0);
  arch.position.set(ap.x, ap.y, ap.z);
  arch.rotation.y = ap.heading + Math.PI;
  scene.add(arch);

  // themed decorations
  const r = rng(def.seed || 1);
  const isClear = (x, z, margin = 4) => track.clearance(x, z) > margin;
  if (theme.decorate) theme.decorate({ THREE, scene, track, rng: r, isClear, flatPiece, paintStrip, canvasTexture });

  return scene;
}

export { canvasTexture, flatPiece, paintStrip };
