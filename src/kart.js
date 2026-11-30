// Arcade kart handling. Steering and speed work on the ground plane (x, z);
// height follows the road (hills, bridges, jumps). `y` is the height above
// the road surface (0 = on the road) and `groundY` is the road's height.
// heading = angle where forward is (sin h, cos h); right is (-cos h, sin h).
// Steering +1 means right.

import { buildRacer } from './roster.js';

export const DRIFT_TIERS = [
  { time: 0, boost: 0, color: '#ffffff' },
  { time: 0.6, boost: 0.6, color: '#3ee8ff' },   // level 1: teal sparks
  { time: 1.3, boost: 1.0, color: '#ffd23d' },  // level 2: gold sparks
  { time: 2.2, boost: 1.4, color: '#ff4fd8' },   // level 3: magenta sparks
];

const NO_INPUT = { steer: 0, gas: 0, brake: 0, drift: false, item: false };

export class Kart {
  constructor({ name, character, vehicle, isHuman = false, playerIndex = -1, deviceId = null, assist = false }) {
    this.name = name;
    this.character = character;
    this.vehicle = vehicle;
    this.stats = { ...vehicle.stats };
    this.isHuman = isHuman;
    this.playerIndex = playerIndex;
    this.deviceId = deviceId;
    this.assist = assist;
    this.model = buildRacer(character, vehicle, playerIndex);
    this.speedScale = 1;
    this.baseScale = 1;
    this.aiLane = 0;           // computer driving (also used after a player finishes)
    this.aiPhase = Math.random() * 10;
    this.reset();
  }

  reset() {
    this.x = 0; this.z = 0; this.y = 0; this.vy = 0;
    this.groundY = 0; this.groundOk = false; this.airTime = 0;
    this.pitch = 0; this.roll = 0;
    this.heading = 0; this.speed = 0; this.lat = 0;
    this.vx = 0; this.vz = 0;
    this.drifting = false; this.driftDir = 0; this.driftTime = 0; this.driftHeldPrev = false;
    this.boostTime = 0; this.shieldTime = 0; this.stunTime = 0; this.spinTime = 0; this.squashTime = 0;
    this.item = null;
    this.trackIndex = -1; this.trackDist = 0; this.trackLateral = 0;
    this.progress = 0; this.lap = 0; this.finished = false; this.finishTime = 0; this.place = 1;
    this.offroad = false; this.wrongWayTime = 0;
    this.steerVis = 0; this.wheelSpin = 0;
    this.events = [];
  }

  placeOnGrid(track, dist, lateral) {
    this.reset();
    const p = track.pointAt(dist, lateral);
    this.x = p.x; this.z = p.z; this.heading = p.heading;
    const pr = track.project(this.x, this.z, p.index);
    this.trackIndex = pr.index; this.trackDist = pr.dist; this.trackLateral = pr.lateral;
    this.groundY = p.y; this.groundOk = true;
    this.progress = dist; // negative: behind the start line
  }

  // Jump straight to a spot on the track (used by the Lasso). progress is
  // distance raced, so the lap count stays right.
  moveTo(track, progress, lateral) {
    const dist = track.wrapDist(progress);
    const p = track.pointAt(dist, lateral);
    this.x = p.x; this.z = p.z; this.heading = p.heading;
    const pr = track.project(p.x, p.z, p.index);
    this.trackIndex = pr.index; this.trackDist = pr.dist; this.trackLateral = pr.lateral;
    this.groundY = p.y; this.groundOk = true;
    this.y = 0; this.vy = 0; this.lat = 0; this.airTime = 0;
    this.drifting = false;
    this.progress = progress;
    this.rampPrev = pr.dist; this.lastGood = pr.dist;
  }

  get driftTier() {
    if (!this.drifting) return 0;
    let t = 0;
    for (let i = 1; i < DRIFT_TIERS.length; i++) if (this.driftTime >= DRIFT_TIERS[i].time) t = i;
    return t;
  }

  giveBoost(seconds) {
    this.boostTime = Math.max(this.boostTime, seconds);
    this.events.push('boost');
  }

  applyImpulse(ix, iz) {
    const sh = Math.sin(this.heading), ch = Math.cos(this.heading);
    this.speed += ix * sh + iz * ch;
    this.lat += -ix * ch + iz * sh;
  }

  update(dt, track, ctl, canDrive) {
    if (!canDrive) ctl = NO_INPUT;
    const st = this.stats;
    this.boostTime = Math.max(0, this.boostTime - dt);
    this.shieldTime = Math.max(0, this.shieldTime - dt);
    this.stunTime = Math.max(0, this.stunTime - dt);
    this.spinTime = Math.max(0, this.spinTime - dt);
    this.squashTime = Math.max(0, this.squashTime - dt);
    const boosting = this.boostTime > 0;
    const shielded = this.shieldTime > 0;
    const slowedByGrass = this.offroad && !boosting && !shielded;

    let top = st.maxSpeed * this.speedScale;
    if (slowedByGrass) top *= st.offroad;
    if (boosting) top *= 1.32;
    if (shielded) top *= 1.08;
    if (this.stunTime > 0) top *= 0.35;

    // --- speed ---
    const gas = ctl.gas, brake = ctl.brake;
    if (boosting) {
      this.speed = Math.min(top, this.speed + 50 * dt);
    } else if (gas > 0.05) {
      if (this.speed < 0) this.speed += 25 * dt;
      else if (this.speed < top) this.speed = Math.min(top, this.speed + st.accel * gas * dt * (1.3 - 0.6 * this.speed / top));
    }
    if (brake > 0.05 && gas <= 0.05) {
      if (this.speed > 0.5) this.speed -= 30 * brake * dt;
      else this.speed = Math.max(-9, this.speed - 14 * brake * dt);
    }
    if (gas <= 0.05 && brake <= 0.05 && !boosting) {
      this.speed -= Math.sign(this.speed) * Math.min(Math.abs(this.speed), 7 * dt);
    }
    if (this.speed > top) this.speed = Math.max(top, this.speed - (slowedByGrass ? 35 : 16) * dt);

    // --- hop & drift ---
    const grounded = this.y <= 0.0001;
    const driftPressed = ctl.drift && !this.driftHeldPrev;
    this.driftHeldPrev = ctl.drift;
    if (driftPressed && grounded) this.vy = 2.6; // small hop, just for feel
    if (ctl.drift && !this.drifting && Math.abs(ctl.steer) > 0.35 && this.speed > 9) {
      this.drifting = true;
      this.driftDir = Math.sign(ctl.steer);
      this.driftTime = 0;
    }
    if (this.drifting && (!ctl.drift || this.speed < 7)) {
      const tier = this.driftTier;
      this.drifting = false;
      if (tier > 0 && this.speed >= 7) this.giveBoost(DRIFT_TIERS[tier].boost);
    }

    // --- steering ---
    const absS = Math.abs(this.speed);
    const lowSpeed = Math.min(1, absS / 5);
    const sf = lowSpeed * (1 - 0.22 * Math.min(1, absS / st.maxSpeed));
    const dirSign = this.speed >= 0 ? 1 : -1;
    let turn;
    if (this.drifting) {
      // Drifting always turns toward the drift side. The stick only changes
      // how tight: pushed out = wide arc, pushed in = tight arc.
      const s = ctl.steer * this.driftDir; // -1 = wide, +1 = tight
      turn = this.driftDir * st.turn * (0.85 + 0.6 * s);
      const before = this.driftTier;
      this.driftTime += dt * (0.8 + 0.4 * Math.max(0, s));
      if (this.driftTier > before) this.events.push('spark' + this.driftTier);
      // only a slight outward slide; the kart's angled nose sells the drift
      const targetLat = -this.driftDir * this.speed * 0.05;
      this.lat += (targetLat - this.lat) * Math.min(1, 4 * dt);
    } else {
      turn = ctl.steer * st.turn;
      this.lat *= Math.exp(-st.grip * dt);
    }
    // drifts keep full turning power at top speed so they can hold the line
    this.heading -= turn * (this.drifting ? lowSpeed : sf) * dirSign * dt;
    this.steerVis += ((this.drifting ? this.driftDir : ctl.steer) - this.steerVis) * Math.min(1, 10 * dt);

    // --- move ---
    const sh = Math.sin(this.heading), ch = Math.cos(this.heading);
    this.vx = sh * this.speed - ch * this.lat;
    this.vz = ch * this.speed + sh * this.lat;
    this.x += this.vx * dt;
    this.z += this.vz * dt;

    this.collideWithTrack(track);
    this.followGround(track, dt);
  }

  // Height: the kart flies with gravity and lands on the road. When the road
  // drops away faster than gravity pulls (a crest or a jump lip), you get air.
  followGround(track, dt) {
    let g = track.groundAt(this.trackDist, this.trackLateral);
    const hole = !isFinite(g);
    if (hole) g = track.centerY(this.trackDist);
    const gv = this.groundOk ? (g - this.groundY) / dt : 0; // how fast the road under us moves up/down
    const abs = this.groundY + this.y + this.vy * dt;
    this.vy -= 22 * dt;
    this.groundY = g; this.groundOk = true;
    this.y = abs - g;
    if (!hole && this.y <= 0.05 && this.y > -2.5 && this.vy <= gv + 0.5) {
      if (this.airTime > 0.35) this.events.push('land');
      this.y = 0;
      this.vy = Math.max(-15, Math.min(15, gv));
      this.airTime = 0;
    } else {
      this.airTime += dt;
    }
    // tilt with the road (used for the model)
    const i = track.wrap(this.trackIndex);
    const fdot = Math.sin(this.heading) * track.tx[i] + Math.cos(this.heading) * track.tz[i];
    const slope = track.slope[i];
    const side = (track.groundAt(this.trackDist, this.trackLateral + 1) - track.groundAt(this.trackDist, this.trackLateral - 1)) / 2;
    if (this.y < 0.3 && isFinite(side)) {
      this.pitch = -Math.atan(slope * fdot);
      this.roll = -Math.atan(side * fdot);
    }
  }

  collideWithTrack(track) {
    const p = track.project(this.x, this.z, this.trackIndex);
    this.trackIndex = p.index;
    const lim = track.wallOffsetAt(p.index) - this.stats.radius;
    if (Math.abs(p.lateral) > lim) {
      const sgn = Math.sign(p.lateral);
      const over = Math.abs(p.lateral) - lim;
      const nx = -p.tz * sgn, nz = p.tx * sgn; // points out of the track
      this.x -= nx * over; this.z -= nz * over;
      const vn = this.vx * nx + this.vz * nz;
      if (track.gap[track.wrap(p.index)]) {
        // over a jump gap the side walls only keep you lined up: no speed lost in the air
        if (vn > 0) { this.vx -= nx * vn; this.vz -= nz * vn; this.lat *= 0.5; }
      } else if (vn > 0) {
        this.vx -= nx * vn * 1.3; this.vz -= nz * vn * 1.3;
        const sh = Math.sin(this.heading), ch = Math.cos(this.heading);
        this.speed = (this.vx * sh + this.vz * ch) * 0.95;
        this.lat = -this.vx * ch + this.vz * sh;
        if (vn > 5) { this.speed *= 0.85; this.events.push('bonk'); }
        // turn the nose away from the wall a little so you don't get stuck
        const along = Math.atan2(p.tx, p.tz);
        let d = along - this.heading;
        d = Math.atan2(Math.sin(d), Math.cos(d));
        if (Math.abs(d) < Math.PI / 2) this.heading += d * 0.15;
      }
      p.lateral = sgn * lim;
    }
    this.trackLateral = p.lateral;
    this.offroad = !track.gap[track.wrap(p.index)] && Math.abs(p.lateral) > track.halfWidthAt(p.index) + track.curbWidth * 0.6;

    let d = p.dist - this.trackDist;
    if (d > track.length / 2) d -= track.length;
    if (d < -track.length / 2) d += track.length;
    this.progress += d;
    this.trackDist = p.dist;

    const fdot = Math.sin(this.heading) * p.tx + Math.cos(this.heading) * p.tz;
    this.facingDot = fdot;
  }

  // Update the 3D model (once per rendered frame).
  syncModel(dt, time) {
    const m = this.model;
    const st = this.stats;
    const bob = st.hover ? st.hover + Math.sin(time * 3 + this.x) * 0.12 : 0;
    m.root.position.set(this.x, this.groundY + this.y + bob, this.z);
    m.root.rotation.order = 'YXZ';
    m.root.rotation.y = this.heading;
    m.root.rotation.x += (this.pitch - m.root.rotation.x) * Math.min(1, 10 * dt);
    m.root.rotation.z += (this.roll - m.root.rotation.z) * Math.min(1, 10 * dt);
    // spinning out on oil: two full turns
    m.body.rotation.y = (this.drifting ? -this.driftDir * 0.38 : 0) + this.spinTime * Math.PI * 4;
    // flattened by the T-rex, popping back up at the end
    const sq = this.squashTime > 0 ? Math.min(1, this.squashTime / 0.3) : 0;
    m.body.scale.set(1 + 0.45 * sq, 1 - 0.7 * sq, 1 + 0.45 * sq);
    m.body.rotation.z = this.steerVis * st.lean * Math.min(1, Math.abs(this.speed) / 10);
    m.body.rotation.x = -Math.min(0.06, Math.max(-0.06, this.vy * 0.02));
    this.wheelSpin += this.speed * dt / 0.4;
    for (const w of m.wheels) w.rotation.x = this.wheelSpin;
    if (m.spin) m.spin.rotation.y += dt * 4;

    const tier = this.driftTier;
    for (const s of m.sparks) {
      s.visible = this.drifting && this.y < 0.1;
      if (s.visible) {
        s.material.color.set(DRIFT_TIERS[tier].color);
        const sc = (tier > 0 ? 0.7 + tier * 0.25 : 0.35) * (0.7 + Math.random() * 0.6);
        s.scale.set(sc, sc, 1);
      }
    }
    m.flame.visible = this.boostTime > 0;
    if (m.flame.visible) m.flame.scale.set(1, 1, 0.7 + Math.random() * 0.7);
    if (m.rocket) m.rocket.visible = m.flame.visible;
    m.shield.visible = this.shieldTime > 0;
    if (m.shield.visible) m.shield.material.opacity = 0.18 + Math.sin(time * 10) * 0.07;
    if (m.shield.visible && m.shield.userData.emblem) m.shield.userData.emblem.rotation.y = time * 2.5;
  }
}
