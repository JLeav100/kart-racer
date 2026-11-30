// Things on a track that move or happen during a race:
//  - moving hazards (hopping pumpkins, scooting chairs, popping gravestones)
//  - jump ramps, glowing wisp boosts
//  - the rescue bat that carries you back to the road if you fall or get stuck
//  - room-by-room lighting (fog and sky light change per player's view)
//  - the track's own set pieces (def.setPieces), which are just visuals
// All of it is driven by race time, so every player sees the same thing.

import * as THREE from 'three';
import { paintStrip, flatPiece, mergeGroup } from './track.js';
import { hasModel, modelMesh, modelForInstancing } from './models.js';

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const smooth = (t) => t * t * (3 - 2 * t);
const tmpC = new THREE.Color(), tmpC2 = new THREE.Color();
const pt = {};

// ---------- hazards ----------
// Each hazard group in def.hazards:
//   { type: 'hopper' | 'orbiter' | 'popper', r, slow, push, build(THREE) => Object3D,
//     items: [{ at, lateral, ... }], ...type settings }
// slow = speed multiplier on a hit, push = sideways bump (m/s). Hits never stop you.

function hazardPosition(h, t, track, out) {
  const it = h.item, g = h.group;
  if (g.type === 'hopper') {
    const k = Math.abs(Math.sin(Math.PI * (t + (it.phase || 0)) / g.period));
    out.x = h.bx; out.z = h.bz; out.h = g.height * k;
    out.solid = out.h < g.solidBelow;
  } else if (g.type === 'orbiter') {
    // the music stops for `pause` seconds every `every` seconds: the chairs freeze
    const every = g.every || 8, pause = g.pause || 1;
    const mt = Math.floor(t / every) * (every - pause) + Math.min(t % every, every - pause);
    const a = (it.dir || 1) * (2 * Math.PI * mt / g.period) + (it.phase || 0);
    const R = it.radius ?? g.radius;
    out.x = h.bx + Math.cos(a) * R; out.z = h.bz + Math.sin(a) * R; out.h = 0;
    out.angle = a; out.frozen = (t % every) > every - pause;
    out.solid = true;
  } else if (g.type === 'popper') {
    const c = g.up + g.hold + g.down + g.rest;
    let u = (t - (it.phase || 0)) % c; if (u < 0) u += c;
    let f;
    if (u < g.up) f = u / g.up;
    else if (u < g.up + g.hold) f = 1;
    else if (u < g.up + g.hold + g.down) f = 1 - (u - g.up - g.hold) / g.down;
    else f = 0;
    out.x = h.bx; out.z = h.bz; out.h = f * g.height;
    out.warn = u > c - 0.6; // the glow before it pops up
    out.solid = out.h > 0.5;
  }
  return out;
}

class Hazards {
  constructor(scene, track) {
    this.track = track;
    this.list = [];
    for (const g of track.def.hazards || []) {
      g.items.forEach((it, i) => {
        track.pointAt(it.at, it.lateral, pt);
        const obj = mergeGroup(g.build(THREE, i));
        scene.add(obj);
        let warn = null;
        if (g.type === 'popper' && g.warnMaterial) {
          warn = new THREE.Mesh(new THREE.CircleGeometry(g.r + 0.6, 16).rotateX(-Math.PI / 2), g.warnMaterial.clone());
          warn.position.set(pt.x, pt.y + 0.09, pt.z);
          warn.visible = false;
          scene.add(warn);
        }
        this.list.push({ group: g, item: it, obj, warn, bx: pt.x, by: pt.y, bz: pt.z, heading: pt.heading, state: {} });
      });
    }
    this.update(0); // start in place (otherwise they sit at the world origin until the race starts)
  }

  update(t) {
    for (const h of this.list) {
      const s = hazardPosition(h, t, this.track, h.state);
      h.obj.position.set(s.x, h.by + s.h, s.z);
      if (h.group.type === 'orbiter') h.obj.rotation.y = h.heading + (s.frozen ? 0 : Math.sin(t * 6 + h.bx) * 0.15) + Math.PI;
      if (h.group.type === 'hopper') {
        const sq = s.h < 0.4 ? 1 - (0.4 - s.h) * 0.6 : 1; // squash when landing
        h.obj.scale.set(1 / Math.sqrt(sq), sq, 1 / Math.sqrt(sq));
        h.obj.rotation.y = h.heading + Math.PI;
      }
      if (h.group.type === 'popper') {
        h.obj.visible = s.h > 0.02;
        h.obj.position.y = h.by - h.group.height + s.h;
        h.obj.rotation.y = h.heading;
        if (h.warn) h.warn.visible = s.warn || s.h > 0.02;
      }
    }
  }

  collide(k, dt) {
    if (k.ghostTime > 0) return;
    const ky = k.groundY + k.y;
    for (const h of this.list) {
      const s = h.state;
      if (!s.solid) continue;
      if (Math.abs(ky - h.by) > 3) continue;
      const g = h.group;
      const dx = k.x - s.x, dz = k.z - s.z;
      const r = g.r + k.stats.radius;
      const d2 = dx * dx + dz * dz;
      if (d2 >= r * r) continue;
      const d = Math.sqrt(d2) || 0.01;
      const nx = dx / d, nz = dz / d;
      k.x += nx * (r - d); k.z += nz * (r - d);
      k.hazardImmune = k.hazardImmune || {};
      if ((k.hazardImmune[g.name] || 0) > 0) continue;
      k.hazardImmune[g.name] = 1.0;
      if (k.shieldTime > 0) { k.events.push('bump'); continue; } // the bubble shield shrugs it off
      k.speed *= g.slow;
      k.applyImpulse(nx * g.push, nz * g.push);
      k.events.push('bonk');
      k.events.push('hit:' + g.name);
    }
    if (k.hazardImmune) for (const key in k.hazardImmune) k.hazardImmune[key] -= dt;
  }
}

// ---------- the rescue bat ----------
function buildBat() {
  if (hasModel('batsy')) {
    const g = new THREE.Group();
    const m = modelMesh('batsy', { width: 5, floor: false });
    g.add(m);
    // one solid model, so it rocks side to side instead of flapping
    g.userData.wings = [new THREE.Object3D(), new THREE.Object3D()];
    g.userData.rock = m;
    g.visible = false;
    return g;
  }
  const g = new THREE.Group();
  const black = new THREE.MeshLambertMaterial({ color: '#1d1426' });
  const body = new THREE.Mesh(new THREE.SphereGeometry(0.9, 10, 8), black);
  body.scale.set(1, 0.9, 1.2);
  g.add(body);
  const eyeGeo = new THREE.SphereGeometry(0.16, 8, 6);
  const eyeMat = new THREE.MeshBasicMaterial({ color: '#ffe14a', fog: false });
  for (const s of [-1, 1]) {
    const e = new THREE.Mesh(eyeGeo, eyeMat); e.position.set(s * 0.33, 0.25, 0.95); g.add(e);
    const ear = new THREE.Mesh(new THREE.ConeGeometry(0.22, 0.6, 4), black); ear.position.set(s * 0.45, 0.9, 0.2); g.add(ear);
  }
  const wingGeo = new THREE.BoxGeometry(2.6, 0.1, 1.3); wingGeo.translate(1.3, 0, 0);
  const wl = new THREE.Mesh(wingGeo, black), wr = new THREE.Mesh(wingGeo, black);
  wr.rotation.y = Math.PI;
  const pl = new THREE.Group(), pr = new THREE.Group();
  pl.position.x = 0.6; pr.position.x = -0.6; pl.add(wl); pr.add(wr);
  g.add(pl, pr);
  g.userData.wings = [pl, pr];
  g.visible = false;
  return g;
}

export class TrackRuntime {
  constructor(scene, track) {
    this.scene = scene;
    this.track = track;
    this.def = track.def;
    this.hazards = new Hazards(scene, track);
    this.carries = new Map();
    this.bats = [];
    this.hemi = scene.userData.hemi;
    this.base = {
      fog: new THREE.Color(this.def.theme.fog), near: this.def.theme.fogNear, far: this.def.theme.fogFar,
      sky: new THREE.Color(this.def.theme.skyLight), ground: new THREE.Color(this.def.theme.groundLight), i: this.def.theme.hemiIntensity,
    };
    this.zones = (this.def.ambience || []).map((z) => ({
      ...z, fogC: new THREE.Color(z.fog), skyC: new THREE.Color(z.sky), groundC: new THREE.Color(z.ground),
    }));
    // glowing wisps: drive through for a little boost
    this.wisps = [];
    const wm = new THREE.MeshBasicMaterial({ color: '#bfe9ff' });
    for (const w of this.def.wisps || []) {
      track.pointAt(w.at, w.lateral, pt);
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.7, 10, 8), wm);
      m.position.set(pt.x, pt.y + 1.1, pt.z);
      scene.add(m);
      this.wisps.push({ ...w, x: pt.x, y: pt.y, z: pt.z, mesh: m });
    }
    this.wispMaterial = wm;
    this.ctx = { midnight: false };
    this.helpers = { paintStrip, flatPiece, mergeGroup };
    this.pieces = this.def.setPieces ? this.def.setPieces({ THREE, scene, track, runtime: this }) : [];
  }

  reset() {
    this.carries.clear();
    for (const b of this.bats) b.visible = false;
  }

  isCarried(k) { return this.carries.has(k); }

  preStep(raceTime) { this.track.time = Math.max(0, raceTime); }

  // physics, once per fixed step (after the karts moved)
  step(dt, raceTime, karts) {
    const track = this.track;
    const t = Math.max(0, raceTime);
    this.hazards.update(t);
    for (const k of karts) {
      if (this.carries.has(k)) { this.updateCarry(k, dt); continue; }
      k.ghostTime = Math.max(0, (k.ghostTime || 0) - dt);
      this.hazards.collide(k, dt);

      // launch ramps
      const prev = k.rampPrev ?? k.trackDist;
      for (const r of this.def.ramps || []) {
        let a = prev - r.at, b = k.trackDist - r.at;
        if (Math.abs(a - b) < 20 && a < 0 && b >= 0 && k.y < 1.5 && k.speed > 0) {
          // the lip lines you up and guarantees enough speed to clear the gap
          const lip = track.pointAt(r.at, 0, pt);
          k.heading = lip.heading;
          k.lat = 0;
          k.speed = Math.max(k.speed, r.minSpeed);
          k.vy = r.vy;
          k.y = Math.max(k.y, 0.06);
          k.events.push('launch');
        }
      }
      k.rampPrev = k.trackDist;
      // over a gap you fly straight: the stick can't turn you into the side walls
      if (track.gap[track.wrap(k.trackIndex)] && k.y > 0.1) {
        const i = track.wrap(k.trackIndex);
        let dh = Math.atan2(track.tx[i], track.tz[i]) - k.heading;
        dh = Math.atan2(Math.sin(dh), Math.cos(dh));
        k.heading += dh * Math.min(1, 12 * dt);
      }

      // wisps
      for (const w of this.wisps) {
        if ((k.x - w.x) ** 2 + (k.z - w.z) ** 2 < 2.2 * 2.2 && Math.abs(k.groundY + k.y - w.y) < 3) {
          k.wispCool = k.wispCool || new Map();
          if ((k.wispCool.get(w) || 0) < raceTime) {
            k.wispCool.set(w, raceTime + 4);
            k.boostTime = Math.min(1.2, k.boostTime + 0.35);
            k.events.push('wisp');
          }
        }
      }

      // remember the last good place on the road
      const inGap = track.gap[track.wrap(k.trackIndex)];
      if (k.y < 0.2 && k.y > -0.5 && !inGap) k.lastGood = k.trackDist;

      // rescue: fell into a gap, got past a wall, or a computer driver got stuck
      let rescueAt = null;
      if (k.y < -4) {
        const gap = track.zoneAt(this.def.gaps, k.trackDist);
        rescueAt = gap ? gap.respawnAt : (k.lastGood ?? k.trackDist);
      } else if (Math.abs(k.trackLateral) > track.wallOffsetAt(k.trackIndex) + 3) {
        rescueAt = k.lastGood ?? k.trackDist;
      }
      const autoDriven = !k.isHuman || k.assist || k.finished;
      if (raceTime > 3 && autoDriven && Math.abs(k.speed) < 1.5) k.stuckTime = (k.stuckTime || 0) + dt;
      else k.stuckTime = 0;
      if (k.stuckTime > 4) { rescueAt = (k.lastGood ?? k.trackDist) + 4; k.stuckTime = 0; }
      if (rescueAt !== null) this.startCarry(k, rescueAt);
    }
  }

  startCarry(k, dist) {
    let bat = this.bats.find((b) => !b.visible);
    if (!bat) { bat = buildBat(); this.scene.add(bat); this.bats.push(bat); }
    bat.visible = true;
    const to = this.track.pointAt(dist, 0, {});
    this.carries.set(k, {
      t: 0, bat, dist,
      from: { x: k.x, y: k.groundY + k.y, z: k.z, heading: k.heading },
      to,
    });
    k.drifting = false; k.speed = 0; k.lat = 0; k.vy = 0;
    k.events.push('rescue');
  }

  updateCarry(k, dt) {
    const c = this.carries.get(k);
    c.t += dt;
    const T = 1.6;
    const { from, to } = c;
    let x, y, z, heading;
    if (c.t < 0.4) { // bat swoops in, kart waits (still falling a little)
      x = from.x; z = from.z; y = from.y - c.t * 3; heading = from.heading;
    } else {
      const f = smooth(clamp((c.t - 0.4) / 1.0, 0, 1));
      const startY = from.y - 1.2;
      x = from.x + (to.x - from.x) * f;
      z = from.z + (to.z - from.z) * f;
      y = startY + (to.y - startY) * f + Math.sin(Math.PI * f) * 5;
      let dh = to.heading - from.heading; dh = Math.atan2(Math.sin(dh), Math.cos(dh));
      heading = from.heading + dh * f;
    }
    k.x = x; k.z = z; k.groundY = y; k.y = 0; k.heading = heading;
    const bat = c.bat;
    const swoop = c.t < 0.4 ? (0.4 - c.t) * 12 : 0;
    bat.position.set(x - Math.sin(heading) * swoop, y + 2.3 + swoop * 0.6, z - Math.cos(heading) * swoop);
    bat.rotation.y = heading;
    const flap = Math.sin(c.t * 28) * 0.7;
    bat.userData.wings[0].rotation.z = flap; bat.userData.wings[1].rotation.z = -flap;
    if (bat.userData.rock) { bat.userData.rock.rotation.z = flap * 0.25; bat.userData.rock.position.y = Math.abs(flap) * 0.3; }
    if (c.t >= T) {
      // drop the kart back on the road facing forward
      const tr = this.track;
      const p = tr.project(to.x, to.z, to.index);
      let d = p.dist - k.trackDist;
      if (d > tr.length / 2) d -= tr.length;
      if (d < -tr.length / 2) d += tr.length;
      k.progress += d;
      k.trackIndex = p.index; k.trackDist = p.dist; k.trackLateral = p.lateral;
      k.x = to.x; k.z = to.z; k.heading = to.heading;
      k.groundY = tr.groundAt(p.dist, p.lateral); if (!isFinite(k.groundY)) k.groundY = to.y;
      k.y = 0; k.vy = 0; k.groundOk = true;
      k.speed = 12; k.lat = 0; k.rampPrev = p.dist;
      k.ghostTime = 1.5;
      k.lastGood = p.dist;
      bat.visible = false;
      this.carries.delete(k);
    }
  }

  // visuals, once per rendered frame
  animate(dt, time, raceTime, humans, karts) {
    const track = this.track;
    // the rocking floor
    if (this.def.rocking) for (const g of this.scene.userData.dynamicRoad || []) for (const m of g.children) m.userData.rebuild?.();
    for (const w of this.wisps) {
      w.mesh.position.y = w.y + 1.1 + Math.sin(time * 3 + w.at) * 0.3;
    }
    const laps = this.def.laps;
    this.ctx.midnight = humans.some((h) => h.lap >= laps && !h.finished);
    for (const k of karts) {
      // blink while in ghost mode after a rescue
      k.model.body.visible = !(k.ghostTime > 0) || Math.floor(time * 12) % 2 === 0;
    }
    const ctx = Object.assign(this.ctx, { dt, time, raceTime, humans, karts, track });
    for (const p of this.pieces) p.update?.(ctx);
  }

  // per player view: set the room's fog and light just before drawing it
  beforeRender(kart, camera = null) {
    const fog = this.scene.fog;
    let fogC = this.base.fog, near = this.base.near, far = this.base.far;
    let sky = this.base.sky, ground = this.base.ground, inten = this.base.i;
    if (kart && this.zones.length) {
      const d = kart.trackDist;
      const zi = this.zones.findIndex((z) => this.track.inRange(d, z.from, z.to));
      if (zi >= 0) {
        const z = this.zones[zi];
        const prev = this.zones.find((o) => this.track.inRange(z.from - 1, o.from, o.to)) || null;
        const into = this.track.wrapDist(d - z.from);
        const f = prev ? smooth(clamp(into / 15, 0, 1)) : 1;
        const P = prev || { fogC: this.base.fog, near: this.base.near, far: this.base.far, skyC: this.base.sky, groundC: this.base.ground, i: this.base.i };
        tmpC.copy(P.fogC).lerp(z.fogC, f); fogC = tmpC;
        near = P.near + (z.near - P.near) * f; far = P.far + (z.far - P.far) * f;
        tmpC2.copy(P.skyC).lerp(z.skyC, f); sky = tmpC2;
        ground = f < 0.5 ? P.groundC : z.groundC;
        inten = P.i + (z.i - P.i) * f;
      }
      if (kart.blackout > 0) {
        const b = clamp(kart.blackout / 0.6, 0, 1);
        const s = Math.sin(Math.PI * b); // fade out and back in
        if (fogC !== tmpC) { tmpC.copy(fogC); fogC = tmpC; }
        fogC.multiplyScalar(1 - 0.8 * s);
        near *= 1 - 0.85 * s; far = far * (1 - s) + 22 * s;
        inten *= 1 - 0.75 * s;
      }
    }
    fog.color.copy(fogC); fog.near = near; fog.far = far;
    // don't draw what the fog hides anyway
    if (camera) {
      const f = Math.max(160, far + 60);
      if (Math.abs(camera.far - f) > 5) { camera.far = f; camera.updateProjectionMatrix(); }
    }
    this.hemi.color.copy(sky); this.hemi.groundColor.copy(ground); this.hemi.intensity = inten;
  }
}
