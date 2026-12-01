// Items and track pickups. The item set was designed by the kids
// (full design in docs/items.md):
//   Rocket Boost   - a quick burst of speed
//   Bubble Shield  - a few seconds of invincibility (blocks every item and hazard)
//   Oil Slick      - dropped behind you; whoever drives into it spins out
//   Lasso          - ropes the racer right ahead and yanks them back behind you
//   Swap           - trade places with the racer right ahead
//   T-Rex Stomp    - a T-rex runs up to the race leader and stomps them flat
// Item boxes are fair: the further back you are, the better the items.
// Shapes are simple placeholders until the Meshy art is ready.

import * as THREE from 'three';
import { flatPiece, canvasTexture } from './track.js';
import { hasModel, modelMesh } from './models.js';

export const ITEMS = {
  rocket: { name: 'Rocket Boost', icon: '🚀' },
  shield: { name: 'Bubble Shield', icon: '🛡️' },
  oil: { name: 'Oil Slick', icon: '🛢️' },
  lasso: { name: 'Lasso', icon: '🪢' },
  swap: { name: 'Swap', icon: '🔄' },
  trex: { name: 'T-Rex Stomp', icon: '🦖' },
};

export const LASSO_RANGE = 70;   // meters ahead the rope can reach
const REX_SPEED = 70;            // m/s, much faster than any kart
const OIL_LIFE = 45;             // seconds an oil slick stays on the road
const MAX_OILS = 10;

// Item odds by position: front of the pack, middle, back. Weights, not percent.
const ODDS = {
  first: { rocket: 2, shield: 3, oil: 5 },
  front: { rocket: 3, shield: 3, oil: 4, lasso: 1 },
  mid: { rocket: 3, shield: 2, oil: 2, lasso: 3, swap: 1, trex: 1 },
  back: { rocket: 3, shield: 2, oil: 1, lasso: 3, swap: 3, trex: 3 },
};

const wrapDelta = (d, L) => { d %= L; if (d > L / 2) d -= L; if (d < -L / 2) d += L; return d; };

// Spin out (oil) and flatten (T-rex). Both slow the kart for a moment.
function spinOut(k) {
  k.stunTime = Math.max(k.stunTime, 1.2);
  k.spinTime = 1.0;
  k.speed *= 0.45;
  k.drifting = false;
  k.events.push('slip');
}
function stomp(k) {
  k.stunTime = Math.max(k.stunTime, 1.8);
  k.squashTime = 1.8;
  k.speed *= 0.25;
  k.drifting = false;
  k.events.push('stomp');
}

// ---------- models (Meshy models when loaded, simple shapes otherwise) ----------
function buildRex() {
  if (hasModel('trex')) {
    // one solid model: it bobs and nods instead of moving its legs
    const g = new THREE.Group();
    const head = new THREE.Group(); // the whole dino tips forward for the stomp
    head.add(modelMesh('trex', { height: 6 }));
    g.add(head);
    g.userData = { legs: [new THREE.Object3D(), new THREE.Object3D()], head };
    g.visible = false;
    return g;
  }
  const g = new THREE.Group();
  const skin = new THREE.MeshLambertMaterial({ color: '#4caf50' });
  const belly = new THREE.MeshLambertMaterial({ color: '#c5e17a' });
  const dark = new THREE.MeshBasicMaterial({ color: '#1b1b1b' });
  const white = new THREE.MeshBasicMaterial({ color: '#ffffff' });
  const box = (w, h, d, mat, x, y, z) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat); m.position.set(x, y, z); g.add(m); return m; };
  const body = box(2.2, 2.2, 3.2, skin, 0, 3.0, 0); body.rotation.x = -0.25;
  box(1.6, 1.6, 2.2, belly, 0, 2.7, 0.5).rotation.x = -0.25;
  const head = new THREE.Group(); head.position.set(0, 4.9, 1.6); g.add(head);
  const hb = new THREE.Mesh(new THREE.BoxGeometry(1.8, 1.5, 2.4), skin); hb.position.z = 0.6; head.add(hb);
  const jaw = new THREE.Mesh(new THREE.BoxGeometry(1.6, 0.5, 2.0), belly); jaw.position.set(0, -0.8, 0.6); head.add(jaw);
  for (const s of [-1, 1]) {
    const e = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.45, 0.2), white); e.position.set(s * 0.6, 0.35, 1.2); head.add(e);
    const p = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.25, 0.1), dark); p.position.set(s * 0.6, 0.32, 1.33); head.add(p);
    for (let t = 0; t < 3; t++) {
      const tooth = new THREE.Mesh(new THREE.ConeGeometry(0.1, 0.3, 4), white);
      tooth.rotation.x = Math.PI; tooth.position.set(s * 0.6, -0.42, 0.9 + t * 0.4); head.add(tooth);
    }
  }
  const tail = new THREE.Mesh(new THREE.ConeGeometry(0.9, 3.6, 6).rotateX(-Math.PI / 2), skin);
  tail.position.set(0, 2.9, -3.0); g.add(tail);
  const legs = [];
  for (const s of [-1, 1]) {
    const leg = new THREE.Group(); leg.position.set(s * 0.9, 2.4, -0.2); g.add(leg);
    const thigh = new THREE.Mesh(new THREE.BoxGeometry(0.9, 2.2, 1.1), skin); thigh.position.y = -1.0; leg.add(thigh);
    const foot = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.4, 1.5), skin); foot.position.set(0, -2.2, 0.3); leg.add(foot);
    legs.push(leg);
    const arm = box(0.3, 0.3, 0.8, skin, s * 0.9, 3.6, 1.5); arm.rotation.x = 0.6;
  }
  g.userData = { legs, head };
  g.visible = false;
  return g;
}

function buildLasso() {
  const g = new THREE.Group();
  const mat = new THREE.MeshBasicMaterial({ color: '#c8954a' });
  const rope = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, 1, 5).rotateX(Math.PI / 2).translate(0, 0, 0.5), mat);
  let loop;
  if (hasModel('lasso')) {
    loop = new THREE.Group();
    const coil = modelMesh('lasso', { height: 1.8, floor: false });
    coil.rotation.x = Math.PI / 2; // loop end leads the way
    loop.add(coil);
  } else {
    loop = new THREE.Mesh(new THREE.TorusGeometry(1.1, 0.1, 6, 18).rotateX(Math.PI / 2), mat);
  }
  g.add(rope, loop);
  g.userData = { rope, loop };
  g.visible = false;
  return g;
}

function buildPoof() {
  const m = new THREE.Mesh(new THREE.TorusGeometry(1, 0.18, 6, 24).rotateX(Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: '#ffffff', transparent: true, opacity: 1, depthWrite: false, fog: false }));
  m.visible = false;
  return m;
}

const oilTex = canvasTexture(128, 128, (g, w, h) => {
  g.clearRect(0, 0, w, h);
  const blob = (x, y, r) => { g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill(); };
  g.fillStyle = '#0d0a14';
  blob(64, 64, 46); blob(30, 50, 22); blob(96, 78, 24); blob(70, 26, 18); blob(44, 98, 18);
  // rainbow sheen
  const gr = g.createLinearGradient(30, 30, 100, 100);
  gr.addColorStop(0, 'rgba(90,70,255,0.55)'); gr.addColorStop(0.35, 'rgba(40,220,200,0.45)');
  gr.addColorStop(0.65, 'rgba(255,220,60,0.4)'); gr.addColorStop(1, 'rgba(255,60,180,0.5)');
  g.fillStyle = gr; g.globalCompositeOperation = 'source-atop';
  g.beginPath(); g.ellipse(58, 56, 30, 14, -0.6, 0, Math.PI * 2); g.fill();
  g.fillStyle = 'rgba(255,255,255,0.5)'; blob(48, 44, 5);
}, false);

// ---------- the item system ----------
export class ItemSystem {
  constructor(scene, track) {
    this.scene = scene;
    this.track = track;
    this.oilMat = new THREE.MeshBasicMaterial({ map: oilTex, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 });
    this.rexModel = buildRex(); scene.add(this.rexModel);
    this.lassos = [];
    this.poofs = [];
    this.slicks = [];
    track.slicks = this.slicks; // the CPU drivers and driving helper steer around these
    this.nextId = 1;
    this.reset();
  }

  reset() {
    for (const s of this.slicks) this.removeSlickMesh(s);
    this.slicks.length = 0;
    this.rex = null;
    this.rexModel.visible = false;
    for (const l of this.lassos) l.model.visible = false;
    for (const p of this.poofs) p.mesh.visible = false;
    this.activeLassos = [];
  }

  // ----- picking an item from a box -----
  roll(k, race) {
    const n = race.karts.length;
    const others = n > 1;
    const f = n > 1 ? (k.place - 1) / (n - 1) : 0;
    let table = k.place === 1 ? ODDS.first : f < 0.3 ? ODDS.front : f < 0.65 ? ODDS.mid : ODDS.back;
    const list = [];
    for (const id in table) {
      if (!others && (id === 'lasso' || id === 'swap' || id === 'trex')) continue;
      if (id === 'trex' && (this.rex || race.karts.some((o) => o.item === 'trex'))) continue; // one T-rex at a time
      list.push([id, table[id]]);
    }
    let total = 0;
    for (const [, w] of list) total += w;
    let r = Math.random() * total;
    for (const [id, w] of list) { r -= w; if (r <= 0) return id; }
    return list[0][0];
  }

  // The racer directly in front of k (null if k is leading).
  ahead(k, race) {
    const o = race.order;
    if (!o || k.place < 2) return null;
    return o[k.place - 2] || null;
  }

  canTarget(t, race) {
    return t && !t.finished && !race.fx.isCarried(t) && t.y > -0.5; // not falling into a gap
  }

  // Move a spot backwards (in distance raced) until it is safely on the road:
  // not over a jump gap, and not between a jump ramp's lip and its gap.
  safeSpot(prog) {
    const tr = this.track, L = tr.length;
    for (let n = 0; n < 60; n++) {
      const d = tr.wrapDist(prog);
      if (tr.gap[tr.idx(d)] || !isFinite(tr.groundAt(d, 0))) { prog -= 2; continue; }
      const r = (tr.def.ramps || []).find((rp) => { const dd = wrapDelta(d - rp.at, L); return dd >= -4 && dd <= 4; });
      if (r) { prog -= wrapDelta(d - r.at, L) + 8; continue; }
      break;
    }
    return prog;
  }

  lassoTarget(k, race) {
    const t = this.ahead(k, race);
    if (!this.canTarget(t, race)) return null;
    const gap = t.progress - k.progress;
    return gap <= LASSO_RANGE ? t : null;
  }

  // Use k's item. Returns false (and keeps the item) when it can't be used yet.
  use(k, race) {
    const id = k.item;
    if (!id) return false;
    switch (id) {
      case 'rocket':
        k.giveBoost(1.6);
        break;
      case 'shield':
        k.shieldTime = 6;
        k.events.push('shield');
        break;
      case 'oil':
        this.dropOil(k);
        break;
      case 'lasso': {
        const t = this.lassoTarget(k, race);
        if (!t) { k.events.push(this.ahead(k, race) ? 'msg:Too far to lasso!' : 'msg:Nobody to lasso!'); return false; }
        this.throwLasso(k, t);
        break;
      }
      case 'swap': {
        const t = this.ahead(k, race);
        if (!this.canTarget(t, race)) { k.events.push('msg:Nobody to swap with!'); return false; }
        this.swap(k, t, race);
        break;
      }
      case 'trex':
        if (this.rex) return false;
        this.rex = { owner: k, prog: k.progress - 2, lat: k.trackLateral, phase: 'run', t: 0, target: null, total: 0 };
        k.events.push('roar');
        break;
    }
    k.item = null;
    k.events.push('use:' + id);
    return true;
  }

  // ----- oil slick -----
  dropOil(k) {
    const tr = this.track;
    const prog = this.safeSpot(k.progress - 3.5);
    const dist = tr.wrapDist(prog);
    const lat = Math.max(-tr.halfWidthAt(tr.idx(dist)) + 1.5, Math.min(tr.halfWidthAt(tr.idx(dist)) - 1.5, k.trackLateral));
    const p = tr.pointAt(dist, lat);
    const mesh = flatPiece(tr, dist, lat, 3.8, 3.8, this.oilMat, 0.12);
    mesh.renderOrder = 2;
    this.scene.add(mesh);
    this.slicks.push({ id: this.nextId++, dist, lat, x: p.x, y: p.y, z: p.z, owner: k, age: 0, mesh });
    while (this.slicks.length > MAX_OILS) this.removeSlick(this.slicks[0]);
  }
  removeSlickMesh(s) { this.scene.remove(s.mesh); s.mesh.geometry.dispose(); }
  removeSlick(s) {
    this.removeSlickMesh(s);
    const i = this.slicks.indexOf(s);
    if (i >= 0) this.slicks.splice(i, 1);
  }

  // ----- lasso -----
  throwLasso(k, t) {
    let l = this.lassos.find((x) => !x.model.visible);
    if (!l) { l = { model: buildLasso() }; this.scene.add(l.model); this.lassos.push(l); }
    Object.assign(l, { from: k, to: t, t: 0, done: false, blocked: false });
    l.model.visible = true;
    this.activeLassos.push(l);
    k.events.push('lasso');
  }

  yank(k, t, race) {
    const tr = this.track;
    const prog = this.safeSpot(k.progress - 6);
    const hw = tr.halfWidthAt(tr.idx(tr.wrapDist(prog)));
    const side = k.trackLateral > 0 ? -3 : 3;
    const lat = Math.max(-hw + 1.5, Math.min(hw - 1.5, k.trackLateral + side));
    this.poof(t);
    t.moveTo(tr, prog, lat);
    t.speed = Math.max(0, k.speed * 0.6);
    t.stunTime = Math.max(t.stunTime, 0.6);
    t.ghostTime = Math.max(t.ghostTime || 0, 0.8);
    race.fixLap(t);
    race.snapCam(t);
    this.poof(t);
    t.events.push('lassoed');
    k.events.push('msg:Yee-haw!');
  }

  // ----- swap -----
  swap(a, b, race) {
    if (b.shieldTime > 0) { b.shieldTime = 0; b.events.push('blocked'); a.events.push('msg:Blocked by a shield!'); return; }
    this.poof(a); this.poof(b);
    const keys = ['x', 'z', 'y', 'vy', 'groundY', 'heading', 'speed', 'lat', 'vx', 'vz', 'trackIndex', 'trackDist',
      'trackLateral', 'progress', 'lastGood', 'rampPrev', 'airTime', 'pitch', 'roll'];
    for (const key of keys) { const v = a[key]; a[key] = b[key]; b[key] = v; }
    a.drifting = b.drifting = false;
    a.ghostTime = Math.max(a.ghostTime || 0, 0.6);
    b.ghostTime = Math.max(b.ghostTime || 0, 0.6);
    race.fixLap(a); race.fixLap(b);
    race.snapCam(a); race.snapCam(b);
    this.poof(a); this.poof(b);
    a.events.push('swap'); b.events.push('swapped');
  }

  poof(k, color = '#ffffff') {
    let p = this.poofs.find((x) => !x.mesh.visible);
    if (!p) { p = { mesh: buildPoof() }; this.scene.add(p.mesh); this.poofs.push(p); }
    p.t = 0;
    p.mesh.material.color.set(color);
    p.mesh.position.set(k.x, k.groundY + k.y + 0.8, k.z);
    p.mesh.visible = true;
  }

  // ----- T-rex -----
  rexTarget(owner, race) {
    for (const o of race.order || []) if (o !== owner && this.canTarget(o, race)) return o;
    return null;
  }

  // physics, once per fixed step
  step(dt, race) {
    // oil slicks
    for (let i = this.slicks.length - 1; i >= 0; i--) {
      const s = this.slicks[i];
      s.age += dt;
      if (s.age > OIL_LIFE) { this.removeSlick(s); continue; }
      for (const k of race.karts) {
        if (k === s.owner && s.age < 1.0) continue;
        if (k.y > 0.6 || (k.ghostTime || 0) > 0 || race.fx.isCarried(k)) continue;
        if ((k.x - s.x) ** 2 + (k.z - s.z) ** 2 > 2.1 * 2.1 || Math.abs(k.groundY - s.y) > 2) continue;
        if (k.shieldTime > 0) continue; // the shield glides right over it
        spinOut(k);
        this.removeSlick(s);
        break;
      }
    }

    // lassos: the loop flies out, then yanks
    for (let i = this.activeLassos.length - 1; i >= 0; i--) {
      const l = this.activeLassos[i];
      l.t += dt;
      if (!l.done && l.t >= 0.45) {
        l.done = true;
        if (!this.canTarget(l.to, race)) l.blocked = true;
        else if (l.to.shieldTime > 0) {
          l.blocked = true; l.to.shieldTime = 0; l.to.events.push('blocked'); l.from.events.push('msg:Blocked by a shield!');
        } else this.yank(l.from, l.to, race);
      }
      if (l.t > 0.9) { l.model.visible = false; this.activeLassos.splice(i, 1); }
    }

    // the T-rex
    const r = this.rex;
    if (r) {
      r.t += dt; r.total += dt;
      if (r.phase === 'run') {
        r.target = this.rexTarget(r.owner, race);
        if (!r.target || r.total > 30) { r.phase = 'leave'; r.t = 0; }
        else {
          r.prog += REX_SPEED * dt;
          r.lat += (r.target.trackLateral - r.lat) * Math.min(1, 3 * dt);
          if (r.prog >= r.target.progress - 5) {
            r.phase = 'jump'; r.t = 0;
            r.jx = r.x ?? r.target.x; r.jz = r.z ?? r.target.z; r.jy = r.y ?? r.target.groundY;
          }
        }
      } else if (r.phase === 'jump') {
        if (r.t >= 0.5) {
          const t = r.target;
          if (t && !t.finished && !race.fx.isCarried(t)) {
            if (t.shieldTime > 0) { t.shieldTime = 0; t.events.push('blocked'); }
            else stomp(t);
            this.poof(t, '#c5e17a');
          }
          r.phase = 'stay'; r.t = 0;
        }
      } else if (r.phase === 'stay') {
        if (r.t > 0.7) { r.phase = 'leave'; r.t = 0; }
      } else if (r.phase === 'leave') {
        if (r.t > 0.6) { this.rex = null; this.rexModel.visible = false; }
      }
    }
  }

  // CPU racers decide when to use their item.
  cpuWants(k, race) {
    if (!k.item) { k.aiHold = 0; return false; }
    k.aiHold = (k.aiHold || 0) + 1 / 120;
    const h = k.aiHold;
    if (h < 0.8) return false;
    // a Lasso or Swap with nobody to aim at for a long time: throw it away so
    // the computer racer can pick up something else
    if (h > 12 && (k.item === 'lasso' || k.item === 'swap') && !this.canTarget(this.ahead(k, race), race)) { k.item = null; return false; }
    switch (k.item) {
      case 'rocket': return h > 1.5 + (k.aiPhase % 2);
      case 'shield': {
        const rexComing = this.rex && this.rex.target === k && this.rex.prog > k.progress - 60;
        return rexComing || h > 7;
      }
      case 'oil': {
        const close = race.karts.some((o) => o !== k && !o.finished && k.progress - o.progress > 3 && k.progress - o.progress < 25);
        return close || h > 9;
      }
      case 'lasso': return !!this.lassoTarget(k, race) && h > 1.2;
      case 'swap': {
        const t = this.ahead(k, race);
        return this.canTarget(t, race) && (t.progress - k.progress > 15 || h > 5);
      }
      case 'trex': return !this.rex && h > 1.2;
    }
    return false;
  }

  // visuals, once per rendered frame
  animate(dt, time) {
    const tr = this.track;
    for (const s of this.slicks) {
      // fade out at the end of its life
      s.mesh.visible = s.age < OIL_LIFE - 3 || Math.floor(time * 8) % 2 === 0;
    }
    const pt = {};
    for (const l of this.activeLassos) {
      const a = l.from, b = l.to;
      const ax = a.x, ay = a.groundY + a.y + 1.4, az = a.z;
      const f = Math.min(1, l.t / 0.45);
      let bx, by, bz;
      if (!l.done || l.blocked) {
        const back = l.blocked ? Math.max(0, 1 - (l.t - 0.45) / 0.45) : f;
        bx = ax + (b.x - ax) * back; by = ay + (b.groundY + b.y + 1.2 - ay) * back + Math.sin(Math.PI * back) * 3; bz = az + (b.z - az) * back;
      } else { bx = b.x; by = b.groundY + b.y + 1.2; bz = b.z; }
      const m = l.model;
      m.position.set(ax, ay, az);
      const dx = bx - ax, dy = by - ay, dz = bz - az;
      const len = Math.hypot(dx, dy, dz) || 0.01;
      m.lookAt(bx, by, bz);
      m.userData.rope.scale.set(1, 1, len);
      m.userData.loop.position.set(0, 0, len);
      m.userData.loop.rotation.z = time * 8;
      m.userData.loop.scale.setScalar(l.done && !l.blocked ? 1.2 : 0.8 + Math.sin(time * 20) * 0.1);
    }
    for (const p of this.poofs) {
      if (!p.mesh.visible) continue;
      p.t += dt;
      const s = 1 + p.t * 9;
      p.mesh.scale.set(s, 1, s);
      p.mesh.material.opacity = Math.max(0, 1 - p.t / 0.5);
      if (p.t > 0.5) p.mesh.visible = false;
    }
    const r = this.rex, m = this.rexModel;
    if (!r) { m.visible = false; return; }
    m.visible = true;
    let x, y, z, heading;
    if (r.phase === 'run' || (r.phase === 'leave' && r.x === undefined)) {
      tr.pointAt(tr.wrapDist(r.prog), r.lat, pt);
      x = pt.x; y = pt.y; z = pt.z; heading = pt.heading;
    } else if (r.phase === 'jump') {
      const t = r.target;
      const f = Math.min(1, r.t / 0.5);
      x = r.jx + (t.x - r.jx) * f; z = r.jz + (t.z - r.jz) * f;
      y = r.jy + (t.groundY - r.jy) * f + Math.sin(Math.PI * f) * 6;
      heading = r.heading ?? t.heading;
    } else {
      x = r.x; y = r.y; z = r.z; heading = r.heading;
      if (r.phase === 'stay' && r.target) { x = r.target.x; z = r.target.z; y = r.target.groundY; }
    }
    r.x = x; r.y = y; r.z = z; r.heading = heading;
    let sink = 0;
    if (r.phase === 'leave') sink = r.t * 12;
    m.position.set(x, y - sink, z);
    m.rotation.y = heading;
    const run = r.phase === 'run' ? Math.sin(time * 22) * 0.7 : 0;
    m.userData.legs[0].rotation.x = run; m.userData.legs[1].rotation.x = -run;
    m.userData.head.rotation.x = r.phase === 'stay' ? -0.4 + Math.sin(time * 30) * 0.08 : Math.sin(time * 11) * 0.1;
    m.position.y += r.phase === 'run' ? Math.abs(Math.sin(time * 22)) * 0.5 : 0;
  }
}

// Glowing pads on the road that give a short boost.
export class BoostPads {
  constructor(scene, track) {
    this.track = track;
    this.pads = track.def.boostPads || [];
    const tex = canvasTexture(128, 192, (g, w, h) => {
      g.fillStyle = '#1a1030'; g.fillRect(0, 0, w, h);
      for (let i = 0; i < 3; i++) {
        const y = 20 + i * 58;
        g.fillStyle = i % 2 ? '#3ee8ff' : '#ffe14a';
        g.beginPath();
        g.moveTo(w / 2, y); g.lineTo(w - 12, y + 44); g.lineTo(w - 36, y + 44);
        g.lineTo(w / 2, y + 22); g.lineTo(36, y + 44); g.lineTo(12, y + 44); g.closePath();
        g.fill();
      }
    }, false);
    this.mat = new THREE.MeshBasicMaterial({ map: tex });
    for (const p of this.pads) scene.add(flatPiece(track, p.at, p.lateral, 4, 6, this.mat, 0.1));
  }

  check(kart) {
    for (const p of this.pads) {
      const d = wrapDelta(kart.trackDist - p.at, this.track.length);
      if (Math.abs(d) < 3 && Math.abs(kart.trackLateral - p.lateral) < 2.4) {
        if (kart.boostTime < 0.6) kart.giveBoost(1.0);
      }
    }
  }
}

// Floating item crystals. Drive through one to get an item (fair odds by place).
export class ItemBoxes {
  constructor(scene, track) {
    this.boxes = [];
    const geo = new THREE.OctahedronGeometry(0.9, 0);
    for (const at of track.def.itemRows || []) {
      const hw = track.halfWidthAt(track.idx(at));
      for (const f of [-0.6, -0.2, 0.2, 0.6]) {
        const p = track.pointAt(at, f * hw);
        const mat = new THREE.MeshStandardMaterial({ color: '#ffffff', emissive: '#6a2cff', emissiveIntensity: 0.6, transparent: true, opacity: 0.9, roughness: 0.2 });
        const m = new THREE.Mesh(geo, mat);
        m.position.set(p.x, p.y + 1.4, p.z);
        scene.add(m);
        this.boxes.push({ mesh: m, x: p.x, y: p.y, z: p.z, respawn: 0, hue: Math.random() });
      }
    }
  }

  update(dt, time, karts, roll, onPick) {
    for (const b of this.boxes) {
      if (b.respawn > 0) {
        b.respawn -= dt;
        b.mesh.visible = b.respawn <= 0;
      }
      b.mesh.rotation.y = time * 1.5;
      b.mesh.position.y = b.y + 1.4 + Math.sin(time * 2 + b.hue * 6) * 0.25;
      b.mesh.material.emissive.setHSL((time * 0.2 + b.hue) % 1, 0.9, 0.45);
      if (b.respawn > 0) continue;
      for (const k of karts) {
        if (k.finished) continue;
        if ((k.x - b.x) ** 2 + (k.z - b.z) ** 2 < 2.2 * 2.2 && Math.abs(k.groundY + k.y - b.y) < 3) {
          b.respawn = 3;
          b.mesh.visible = false;
          if (!k.item && !k.finished) {
            k.item = roll(k);
            k.itemGotAt = time;
            onPick(k);
          }
          break;
        }
      }
    }
  }
}
