// Track: a closed loop described by a few (x, z) points. We turn the points
// into a smooth curve, sample it every meter, and use the samples for
// everything: building the road, finding where a kart is, laps and AI.
// To add a new map, add a file in src/tracks/ and list it in src/tracks/index.js.

import * as THREE from 'three';

export class Track {
  constructor(def) {
    this.def = def;
    this.halfWidth = def.width / 2;
    this.curbWidth = 1.2;
    this.wallOffset = this.halfWidth + def.shoulder;
    const pts = def.points.map(([x, z]) => new THREE.Vector3(x, 0, z));
    this.curve = new THREE.CatmullRomCurve3(pts, true, 'centripetal');
    this.length = this.curve.getLength();
    const n = Math.round(this.length);
    this.count = n;
    this.spacing = this.length / n;
    const sp = this.curve.getSpacedPoints(n);
    this.px = new Float32Array(n);
    this.pz = new Float32Array(n);
    this.tx = new Float32Array(n);
    this.tz = new Float32Array(n);
    this.curv = new Float32Array(n);
    for (let i = 0; i < n; i++) { this.px[i] = sp[i].x; this.pz[i] = sp[i].z; }
    for (let i = 0; i < n; i++) {
      const a = this.wrap(i - 1), b = this.wrap(i + 1);
      const dx = this.px[b] - this.px[a], dz = this.pz[b] - this.pz[a];
      const l = Math.hypot(dx, dz) || 1;
      this.tx[i] = dx / l; this.tz[i] = dz / l;
    }
    const k = 4;
    for (let i = 0; i < n; i++) {
      const a = this.wrap(i - k), b = this.wrap(i + k);
      const cross = this.tx[a] * this.tz[b] - this.tz[a] * this.tx[b];
      const dot = this.tx[a] * this.tx[b] + this.tz[a] * this.tz[b];
      this.curv[i] = Math.abs(Math.atan2(cross, dot)) / (2 * k * this.spacing);
    }
  }

  wrap(i) { const n = this.count; return ((i % n) + n) % n; }

  // Point at a distance along the track, shifted sideways (+ = right).
  pointAt(dist, lateral = 0, out = {}) {
    const f = dist / this.spacing;
    const i0 = Math.floor(f);
    const t = f - i0;
    const a = this.wrap(i0), b = this.wrap(i0 + 1);
    let tx = this.tx[a] * (1 - t) + this.tx[b] * t;
    let tz = this.tz[a] * (1 - t) + this.tz[b] * t;
    const l = Math.hypot(tx, tz) || 1; tx /= l; tz /= l;
    out.x = this.px[a] * (1 - t) + this.px[b] * t + -tz * lateral;
    out.z = this.pz[a] * (1 - t) + this.pz[b] * t + tx * lateral;
    out.tx = tx; out.tz = tz;
    out.heading = Math.atan2(tx, tz);
    return out;
  }

  // Where is (x, z) relative to the track? hint = last known sample index.
  project(x, z, hint = -1) {
    const n = this.count;
    let best = 0, bd = Infinity;
    const scan = (i) => {
      const dx = x - this.px[i], dz = z - this.pz[i];
      const d = dx * dx + dz * dz;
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

// A strip that follows the track between two sideways offsets.
function ribbon(track, offA, offB, y, vScale, material) {
  const n = track.count;
  const pos = [], uv = [], idx = [];
  for (let i = 0; i <= n; i++) {
    const j = i % n;
    const rx = -track.tz[j], rz = track.tx[j];
    const v = (i * track.spacing) / vScale;
    pos.push(track.px[j] + rx * offA, y, track.pz[j] + rz * offA);
    pos.push(track.px[j] + rx * offB, y, track.pz[j] + rz * offB);
    uv.push(0, v, 1, v);
    if (i < n) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  const m = new THREE.Mesh(g, material);
  return m;
}

// A vertical wall that follows the track at a sideways offset.
function wall(track, off, y0, y1, material) {
  const n = track.count;
  const pos = [], uv = [], idx = [];
  for (let i = 0; i <= n; i++) {
    const j = i % n;
    const x = track.px[j] + -track.tz[j] * off, z = track.pz[j] + track.tx[j] * off;
    const v = (i * track.spacing) / 4;
    pos.push(x, y0, z, x, y1, z);
    uv.push(v, 0, v, 1);
    if (i < n) { const a = i * 2; idx.push(a, a + 2, a + 1, a + 1, a + 2, a + 3); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  return new THREE.Mesh(g, material);
}

function flatPiece(track, dist, lateral, w, l, material, y = 0.05) {
  const g = new THREE.PlaneGeometry(w, l);
  g.rotateX(-Math.PI / 2);
  g.rotateY(Math.PI);
  const m = new THREE.Mesh(g, material);
  const p = track.pointAt(dist, lateral);
  m.position.set(p.x, y, p.z);
  m.rotation.y = p.heading;
  return m;
}

export function buildTrackScene(track) {
  const def = track.def;
  const theme = def.theme;
  const scene = new THREE.Scene();
  const hw = track.halfWidth;

  // sky + fog
  scene.background = canvasTexture(4, 256, (g, w, h) => {
    const gr = g.createLinearGradient(0, 0, 0, h);
    theme.sky.forEach((c, i) => gr.addColorStop(i / (theme.sky.length - 1), c));
    g.fillStyle = gr; g.fillRect(0, 0, w, h);
  }, false);
  scene.fog = new THREE.Fog(theme.fog, theme.fogNear, theme.fogFar);

  // lights
  scene.add(new THREE.HemisphereLight(theme.skyLight, theme.groundLight, theme.hemiIntensity));
  const sun = new THREE.DirectionalLight(theme.sunColor, theme.sunIntensity);
  sun.position.set(-80, 140, 60);
  scene.add(sun);

  // ground
  const groundTex = canvasTexture(128, 128, (g, w, h) => {
    g.fillStyle = theme.ground; g.fillRect(0, 0, w, h);
    const r = rng(7);
    for (let i = 0; i < 900; i++) {
      g.fillStyle = r() < 0.5 ? theme.groundDark : theme.groundLightTone;
      g.fillRect(r() * w, r() * h, 2, 2);
    }
  });
  groundTex.repeat.set(160, 160);
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(1600, 1600), new THREE.MeshLambertMaterial({ map: groundTex }));
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.25; // well below the road so they never flicker
  scene.add(ground);

  // road
  const roadTex = canvasTexture(256, 256, (g, w, h) => {
    g.fillStyle = theme.road; g.fillRect(0, 0, w, h);
    const r = rng(3);
    for (let i = 0; i < 2500; i++) {
      const v = Math.floor(r() * 30) - 15;
      g.fillStyle = `rgba(${128 + v},${128 + v},${128 + v},0.12)`;
      g.fillRect(r() * w, r() * h, 2, 2);
    }
    g.fillStyle = theme.roadLine;
    g.fillRect(4, 0, 5, h); g.fillRect(w - 9, 0, 5, h);
    g.fillRect(w / 2 - 3, 0, 6, h * 0.45);
  });
  scene.add(ribbon(track, -hw, hw, 0.03, 10, new THREE.MeshLambertMaterial({ map: roadTex })));

  // curbs
  const curbTex = canvasTexture(16, 64, (g, w, h) => {
    g.fillStyle = theme.curbA; g.fillRect(0, 0, w, h / 2);
    g.fillStyle = theme.curbB; g.fillRect(0, h / 2, w, h / 2);
  });
  const curbMat = new THREE.MeshLambertMaterial({ map: curbTex });
  scene.add(ribbon(track, -hw - track.curbWidth, -hw, 0.04, 3, curbMat));
  scene.add(ribbon(track, hw, hw + track.curbWidth, 0.04, 3, curbMat));

  // shoulder (a little different from the ground so it reads as "off road")
  const shoulderMat = new THREE.MeshLambertMaterial({ color: theme.shoulder });
  scene.add(ribbon(track, -track.wallOffset, -hw - track.curbWidth, 0.02, 10, shoulderMat));
  scene.add(ribbon(track, hw + track.curbWidth, track.wallOffset, 0.02, 10, shoulderMat));

  // walls
  const wallTex = canvasTexture(64, 32, (g, w, h) => {
    g.fillStyle = theme.wallA; g.fillRect(0, 0, w, h);
    g.fillStyle = theme.wallB; g.fillRect(0, 0, w / 2, h);
    g.fillStyle = 'rgba(0,0,0,0.25)'; g.fillRect(0, h - 4, w, 4);
  });
  const wallMat = new THREE.MeshLambertMaterial({ map: wallTex, side: THREE.DoubleSide });
  scene.add(wall(track, -track.wallOffset, 0, 1.2, wallMat));
  scene.add(wall(track, track.wallOffset, 0, 1.2, wallMat));

  // start / finish line
  const checker = canvasTexture(128, 32, (g, w, h) => {
    const s = 16;
    for (let x = 0; x < w / s; x++) for (let y = 0; y < h / s; y++) {
      g.fillStyle = (x + y) % 2 ? '#111' : '#fff';
      g.fillRect(x * s, y * s, s, s);
    }
  }, false);
  scene.add(flatPiece(track, 0, 0, track.def.width, 2.5, new THREE.MeshLambertMaterial({ map: checker }), 0.1));

  // start arch with the game's name
  const arch = new THREE.Group();
  const postMat = new THREE.MeshLambertMaterial({ color: theme.archColor });
  const postGeo = new THREE.BoxGeometry(1, 8, 1);
  const pL = new THREE.Mesh(postGeo, postMat); pL.position.set(-(hw + 2), 4, 0);
  const pR = new THREE.Mesh(postGeo, postMat); pR.position.set(hw + 2, 4, 0);
  const bannerTex = canvasTexture(1024, 160, (g, w, h) => {
    g.fillStyle = theme.bannerBg; g.fillRect(0, 0, w, h);
    g.strokeStyle = theme.bannerText; g.lineWidth = 8; g.strokeRect(8, 8, w - 16, h - 16);
    g.fillStyle = theme.bannerText;
    g.font = 'bold 104px "Lilita One", "Arial Black", sans-serif';
    g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText('LEAVITT LANES', w / 2, h / 2 + 4);
  }, false);
  const banner = new THREE.Mesh(new THREE.BoxGeometry(2 * hw + 5, 2.6, 0.6), [
    postMat, postMat, postMat, postMat,
    new THREE.MeshBasicMaterial({ map: bannerTex }),
    new THREE.MeshBasicMaterial({ map: bannerTex }),
  ]);
  banner.position.set(0, 8, 0);
  arch.add(pL, pR, banner);
  const ap = track.pointAt(0, 0);
  arch.position.set(ap.x, 0, ap.z);
  arch.rotation.y = ap.heading + Math.PI;
  scene.add(arch);

  // themed decorations
  const r = rng(def.seed || 1);
  const isClear = (x, z, margin = 4) => track.distanceToCenter(x, z) > track.wallOffset + margin;
  if (theme.decorate) theme.decorate({ THREE, scene, track, rng: r, isClear });

  return scene;
}

export { canvasTexture, flatPiece };
