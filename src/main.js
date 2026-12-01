// Leavitt Lanes: game setup, lobby, race loop and split-screen rendering.

import * as THREE from 'three';
import { Input } from './input.js';
import { Track, buildTrackScene } from './track.js';
import { TRACKS } from './tracks/index.js';
import { CHARACTERS, VEHICLES, PLAYER_COLORS } from './roster.js';
import { Kart } from './kart.js';
import { cpuControl, assistControl } from './ai.js';
import { BoostPads, ItemBoxes, ItemSystem, ITEMS } from './items.js';
import { MiniMap } from './minimap.js';
import { Sfx, SOUND_SETTINGS } from './audio.js';
import { TrackRuntime } from './trackfx.js';
import { loadModels } from './models.js';

const STEP = 1 / 120;
const MAX_PLAYERS = 4;
const MAX_RACERS = 8;
const MARKER_LAYER = 5;

const ordinal = (n) => { const s = ['th', 'st', 'nd', 'rd'], v = n % 100; return n + (s[(v - 20) % 10] || s[v] || s[0]); };
const $ = (id) => document.getElementById(id);

// ---------- chase camera ----------
class ChaseCam {
  constructor(playerIndex) {
    this.cam = new THREE.PerspectiveCamera(68, 1, 0.3, 900);
    this.cam.layers.enable(0);
    for (let i = 0; i < MAX_PLAYERS; i++) if (i !== playerIndex) this.cam.layers.enable(1 + i);
    this.pos = new THREE.Vector3();
    this.yaw = 0;
    this.fov = 68;
    this.ready = false;
  }
  update(k, dt) {
    if (!this.ready) { this.yaw = k.heading; }
    let d = k.heading - this.yaw;
    d = Math.atan2(Math.sin(d), Math.cos(d));
    this.yaw += d * Math.min(1, (k.drifting ? 4.5 : 6) * dt);
    const dist = 7.2, h = 3.1;
    const tx = k.x - Math.sin(this.yaw) * dist, tz = k.z - Math.cos(this.yaw) * dist;
    if (!this.ready) { this.pos.set(tx, h + k.groundY, tz); this.ready = true; }
    const r = Math.min(1, 12 * dt);
    this.pos.x += (tx - this.pos.x) * r;
    this.pos.z += (tz - this.pos.z) * r;
    const ky = k.groundY + Math.max(k.y, -6);
    this.pos.y += (h + ky - this.pos.y) * Math.min(1, 8 * dt);
    this.cam.position.copy(this.pos);
    this.cam.lookAt(k.x + Math.sin(this.yaw) * 4, ky + 1.1, k.z + Math.cos(this.yaw) * 4);
    const targetFov = 68 + Math.max(0, k.speed) * 0.18 + (k.boostTime > 0 ? 8 : 0);
    this.fov += (targetFov - this.fov) * Math.min(1, 4 * dt);
    if (Math.abs(this.cam.fov - this.fov) > 0.01) { this.cam.fov = this.fov; this.cam.updateProjectionMatrix(); }
  }
}

// ---------- the game ----------
class Game {
  constructor() {
    this.renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
    this.renderer.setSize(innerWidth, innerHeight);
    this.renderer.setScissorTest(true);
    $('game').appendChild(this.renderer.domElement);

    this.input = new Input();
    this.sfx = new Sfx();

    this.track = new Track(TRACKS[0]);
    this.scene = buildTrackScene(this.track);
    this.pads = new BoostPads(this.scene, this.track);
    this.boxes = new ItemBoxes(this.scene, this.track);
    this.items = new ItemSystem(this.scene, this.track);
    this.minimap = new MiniMap(this.track);
    this.fx = new TrackRuntime(this.scene, this.track);

    this.slots = [null, null, null, null];
    this.cpuCount = 4;
    this.karts = [];
    this.humans = [];
    this.cams = [];
    this.lobbyKarts = [null, null, null, null];
    this.lobbyCam = new THREE.PerspectiveCamera(55, 1, 0.3, 900);
    this.overCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 1, 1200);
    this.overCam.layers.enable(MARKER_LAYER);
    for (let i = 0; i < MAX_PLAYERS; i++) this.overCam.layers.enable(1 + i);

    this.time = 0;
    this.acc = 0;
    this.paused = false;
    this.htmlCache = new Map();

    addEventListener('resize', () => this.onResize());
    addEventListener('keydown', (e) => {
      if (e.code === 'KeyF') this.toggleFullscreen();
    });
    $('game').addEventListener('dblclick', () => this.toggleFullscreen());

    this.enterLobby();
    this.last = performance.now();
    this.renderer.setAnimationLoop(() => this.frame());
  }

  toggleFullscreen() {
    if (document.fullscreenElement) document.exitFullscreen();
    else document.documentElement.requestFullscreen?.().catch(() => {});
  }

  setHtml(el, html) {
    if (this.htmlCache.get(el) !== html) { this.htmlCache.set(el, html); el.innerHTML = html; }
  }

  onResize() {
    this.renderer.setSize(innerWidth, innerHeight);
    if (this.state !== 'lobby') this.layoutHud();
  }

  // ======================= LOBBY =======================
  enterLobby() {
    this.state = 'lobby';
    this.paused = false;
    for (const k of this.karts) this.scene.remove(k.model.root);
    this.karts = []; this.humans = []; this.cams = [];
    for (const s of this.slots) if (s) s.ready = false;
    this.startTimer = 3;
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
    this.sfx.stopEngines();
    this.sfx.setPaused(false);
    this.sfx.setScreenSlots([]);
    this.sfx.playMusic('menu');
    this.soundPanel = null;
    $('sound').classList.add('hidden');
    $('hud').innerHTML = '';
    this.htmlCache.clear();
    $('results').classList.add('hidden');
    $('pause').classList.add('hidden');
    $('lobby').classList.remove('hidden');
    for (let i = 0; i < MAX_PLAYERS; i++) this.refreshLobbyKart(i);
  }

  refreshLobbyKart(i) {
    const s = this.slots[i];
    const old = this.lobbyKarts[i];
    if (old && s && old.character === CHARACTERS[s.char] && old.vehicle === VEHICLES[s.veh]) return;
    if (old) { this.scene.remove(old.model.root); this.lobbyKarts[i] = null; }
    if (!s) return;
    const k = new Kart({ name: '', character: CHARACTERS[s.char], vehicle: VEHICLES[s.veh] });
    k.placeOnGrid(this.track, -6, (1.5 - i) * 3.6); // camera faces backwards, so P1 shows on the left
    k.syncModel(0, this.time);
    this.scene.add(k.model.root);
    this.lobbyKarts[i] = k;
  }

  removeLobbyKarts() {
    for (let i = 0; i < MAX_PLAYERS; i++) {
      if (this.lobbyKarts[i]) this.scene.remove(this.lobbyKarts[i].model.root);
      this.lobbyKarts[i] = null;
    }
  }

  updateLobby(dt) {
    const inp = this.input;
    const joined = () => this.slots.filter(Boolean).length;
    const soundBusy = this.updateSoundPanel();
    for (const id of soundBusy ? [] : inp.ids()) {
      const idx = this.slots.findIndex((s) => s && s.deviceId === id);
      if (idx < 0) {
        if (inp.pressed(id, 'sound')) { this.openSoundPanel(id); break; }
        if (inp.pressed(id, 'confirm')) {
          const free = this.slots.indexOf(null);
          if (free >= 0) {
            const used = new Set(this.slots.filter(Boolean).map((s) => s.char));
            let char = free % CHARACTERS.length;
            while (used.has(char)) char = (char + 1) % CHARACTERS.length;
            this.slots[free] = { deviceId: id, char, veh: 0, assist: false, ready: false };
            this.cpuCount = Math.min(this.cpuCount, MAX_RACERS - joined());
            this.sfx.join();
            this.refreshLobbyKart(free);
          }
        }
        continue;
      }
      const s = this.slots[idx];
      if (inp.pressed(id, 'assist')) { s.assist = !s.assist; this.sfx.select(); }
      if (inp.pressed(id, 'sound')) { this.openSoundPanel(id); break; }
      if (inp.pressed(id, 'item')) {
        this.cpuCount = (this.cpuCount + 1) % (MAX_RACERS - joined() + 1);
        this.sfx.select();
      }
      if (inp.pressed(id, 'start')) { for (const o of this.slots) if (o) o.ready = true; this.startTimer = 0; }
      if (!s.ready) {
        const step = inp.pressed(id, 'left') ? -1 : inp.pressed(id, 'right') ? 1 : 0;
        if (step) {
          // skip racers another player already picked
          const taken = new Set(this.slots.filter((o) => o && o !== s).map((o) => o.char));
          let c = s.char;
          for (let n = 0; n < CHARACTERS.length; n++) {
            c = (c + step + CHARACTERS.length) % CHARACTERS.length;
            if (!taken.has(c)) break;
          }
          s.char = c;
          this.sfx.select();
        }
        if (inp.pressed(id, 'up')) { s.veh = (s.veh + VEHICLES.length - 1) % VEHICLES.length; this.sfx.select(); }
        if (inp.pressed(id, 'down')) { s.veh = (s.veh + 1) % VEHICLES.length; this.sfx.select(); }
        if (inp.pressed(id, 'confirm')) {
          s.ready = true;
          if (!this.sfx.voice({ character: CHARACTERS[s.char], playerIndex: idx }, 'pick')) this.sfx.play('ready');
        }
        else if (inp.pressed(id, 'back')) { this.slots[idx] = null; this.sfx.play('back'); }
      } else if (inp.pressed(id, 'back')) {
        s.ready = false;
        this.sfx.play('back');
      }
      this.refreshLobbyKart(idx);
    }

    const list = this.slots.filter(Boolean);
    const allReady = list.length > 0 && list.every((s) => s.ready);
    if (allReady && !this.soundPanel) {
      this.startTimer -= dt;
      if (this.startTimer <= 0) { this.startRace(); return; }
    } else {
      this.startTimer = 3;
    }

    // lobby camera: in front of the start line, looking back at the racers
    const p = this.track.pointAt(8, Math.sin(this.time * 0.4) * 1.5);
    this.lobbyCam.position.set(p.x, p.y + 2.4, p.z);
    const q = this.track.pointAt(-6, 0);
    this.lobbyCam.lookAt(q.x, q.y - 0.6, q.z);
    this.fx.animate(dt, this.time, 0, [], []);
    for (const k of this.lobbyKarts) if (k) k.syncModel(dt, this.time);

    this.drawLobby(allReady);
  }

  drawLobby(allReady) {
    const slotsHtml = this.slots.map((s, i) => {
      const color = PLAYER_COLORS[i];
      if (!s) {
        return `<div class="slot empty" style="--pc:${color}">
          <div class="pnum">P${i + 1}</div>
          <div class="join">Press <b class="btn a">A</b> to join</div>
          <div class="hint">Keyboard: Space or Enter</div></div>`;
      }
      const c = CHARACTERS[s.char], v = VEHICLES[s.veh];
      return `<div class="slot ${s.ready ? 'ready' : ''}" style="--pc:${color}">
        <div class="pnum">P${i + 1} <span class="dev">${this.input.label(s.deviceId)}</span></div>
        <div class="pick"><span class="arrow">◀</span><span class="emoji">${c.emoji}</span>${c.name}<span class="arrow">▶</span></div>
        <div class="pick small"><span class="arrow">▲</span><span class="emoji">${v.emoji}</span>${v.name}<span class="arrow">▼</span></div>
        <div class="assist ${s.assist ? 'on' : ''}"><b class="btn y">Y</b> Driving helper: ${s.assist ? 'ON' : 'OFF'}</div>
        <div class="status">${s.ready ? 'READY!' : 'Press <b class="btn a">A</b> when ready'}</div></div>`;
    }).join('');
    const starting = allReady ? `<div class="starting">Starting in ${Math.ceil(this.startTimer)}…</div>` : '';
    this.setHtml($('lobby'), `
      <div class="title">Leavitt Lanes</div>
      <div class="subtitle">Track: ${this.track.def.name} · ${this.track.def.laps} laps</div>
      <div class="slots">${slotsHtml}</div>
      ${starting}
      <div class="footer">
        <div>Computer racers: <b>${this.cpuCount}</b> <span class="dim">(press <b class="btn x">X</b> to change)</span></div>
        <div class="dim">Stick: pick racer and ride · <b class="btn a">A</b> ready · <b class="btn b">B</b> back · Race starts when everyone is ready</div>
        <div class="dim small">Driving: <b class="btn a">A</b>/RT gas · <b class="btn b">B</b>/LT brake · bumper = hop &amp; drift · <b class="btn x">X</b> use item · Menu = pause · F = full screen</div>
        <div class="dim small">Sound: View button or M · <a class="reclink" href="record.html" target="_blank">🎙️ Record racer voices</a></div>
      </div>`);
  }

  // ======================= RACE =======================
  startRace() {
    this.removeLobbyKarts();
    $('lobby').classList.add('hidden');
    const track = this.track;
    const humans = [];
    this.slots.forEach((s, i) => { if (s) humans.push({ ...s, index: i }); });
    const usedChars = new Set(humans.map((h) => h.char));
    const cpuChars = CHARACTERS.map((_, i) => i).filter((i) => !usedChars.has(i));
    const cpus = [];
    for (let i = 0; i < this.cpuCount; i++) {
      const ci = cpuChars.length ? cpuChars[i % cpuChars.length] : i % CHARACTERS.length;
      const k = new Kart({ name: CHARACTERS[ci].name, character: CHARACTERS[ci], vehicle: VEHICLES[Math.floor(Math.random() * VEHICLES.length)] });
      k.aiLane = (Math.random() * 2 - 1) * 4;
      k.aiPhase = Math.random() * 10;
      k.baseScale = 0.9 + Math.random() * 0.06;
      cpus.push(k);
    }
    this.humans = humans.map((h) => {
      const k = new Kart({ name: 'P' + (h.index + 1), character: CHARACTERS[h.char], vehicle: VEHICLES[h.veh], isHuman: true, playerIndex: h.index, deviceId: h.deviceId, assist: h.assist });
      k.model.tag.traverse((o) => o.layers.set(1 + h.index));
      return k;
    });
    // computer racers start in front, players at the back
    this.karts = [...cpus, ...this.humans];
    this.karts.forEach((k, i) => {
      const row = Math.floor(i / 2), col = i % 2;
      k.placeOnGrid(track, -8 - row * 7 - col * 3, col ? 3.6 : -3.6);
      k.itemPrev = false;
      const marker = new THREE.Mesh(new THREE.CircleGeometry(4.5, 20).rotateX(-Math.PI / 2),
        new THREE.MeshBasicMaterial({ color: k.isHuman ? PLAYER_COLORS[k.playerIndex] : k.character.color, fog: false, depthTest: false }));
      marker.position.y = 3;
      marker.renderOrder = 10;
      marker.layers.set(MARKER_LAYER);
      k.model.root.add(marker);
      this.scene.add(k.model.root);
      k.syncModel(0, 0);
    });
    this.cams = this.humans.map((k) => new ChaseCam(k.playerIndex));
    this.raceTime = -3.6;
    this.lastCount = 4;
    this.finishOrder = [];
    this.endTimer = 0;
    this.state = 'race';
    this.paused = false;
    for (const b of this.boxes.boxes) { b.respawn = 0; b.mesh.visible = true; }
    this.fx.reset();
    this.items.reset();
    this.order = [...this.karts].sort((a, b) => b.progress - a.progress);
    this.order.forEach((k, i) => { k.place = i + 1; });
    this.renderer.setPixelRatio(this.humans.length > 2 ? 1 : Math.min(devicePixelRatio, 1.5));
    this.renderer.setSize(innerWidth, innerHeight);
    this.sfx.stopMusic(0.8);
    this.sfx.setPaused(false);
    this.sfx.setScreenSlots(this.humans);
    this.sfx.startEngines(this.humans);
    this.finalLapMusic = false;
    this.buildHud();
  }

  viewports() {
    const W = innerWidth, H = innerHeight, n = this.humans.length;
    if (n <= 1) return [{ x: 0, y: 0, w: W, h: H }];
    if (n === 2) return [{ x: 0, y: 0, w: W, h: H / 2 }, { x: 0, y: H / 2, w: W, h: H / 2 }];
    const w = W / 2, h = H / 2;
    return [{ x: 0, y: 0, w, h }, { x: w, y: 0, w, h }, { x: 0, y: h, w, h }, { x: w, y: h, w, h }];
  }

  buildHud() {
    const hud = $('hud');
    hud.innerHTML = '';
    this.htmlCache.clear();
    this.hudEls = this.humans.map((k) => {
      const el = document.createElement('div');
      el.className = 'panel';
      el.style.setProperty('--pc', PLAYER_COLORS[k.playerIndex]);
      el.innerHTML = `
        <div class="tl"><div class="ptag">P${k.playerIndex + 1}</div><div class="lap"></div>${k.assist ? '<div class="helper">Helper on</div>' : ''}</div>
        <div class="itembox"><div class="itemicon"></div><div class="itemname"></div></div>
        <canvas class="minimap"></canvas>
        <div class="place"></div>
        <div class="center"></div>
        <div class="drift"></div>`;
      hud.appendChild(el);
      return {
        el, lap: el.querySelector('.lap'), item: el.querySelector('.itemicon'), itemName: el.querySelector('.itemname'),
        itemBox: el.querySelector('.itembox'), map: el.querySelector('.minimap'), place: el.querySelector('.place'),
        center: el.querySelector('.center'), drift: el.querySelector('.drift'), msg: '', msgTime: 0,
      };
    });
    if (this.humans.length === 3) {
      const el = document.createElement('div');
      el.className = 'panel overview';
      el.innerHTML = '<div class="overtitle">Race map</div>';
      hud.appendChild(el);
      this.overviewEl = el;
    } else this.overviewEl = null;
    this.layoutHud();
  }

  layoutHud() {
    const vps = this.viewports();
    const place = (el, v) => {
      Object.assign(el.style, { left: v.x + 'px', top: v.y + 'px', width: v.w + 'px', height: v.h + 'px', fontSize: Math.max(12, v.h * 0.045) + 'px' });
    };
    this.hudEls.forEach((h, i) => { place(h.el, vps[i]); this.minimap.layout(h.map, vps[i]); });
    if (this.overviewEl) place(this.overviewEl, vps[3]);
  }

  flash(k, text, seconds = 1.6) {
    const h = this.hudEls[this.humans.indexOf(k)];
    if (h) { h.msg = text; h.msgTime = seconds; }
  }

  stepRace(dt) {
    const track = this.track;
    this.raceTime += dt;
    const canDrive = this.raceTime >= 0;
    const L = track.length;
    const laps = track.def.laps;

    this.fx.preStep(this.raceTime);
    let bestHuman = -Infinity;
    for (const h of this.humans) bestHuman = Math.max(bestHuman, h.progress);

    for (const k of this.karts) {
      if (this.fx.isCarried(k)) continue;
      let ctl;
      if (k.isHuman && !k.finished) {
        const raw = this.input.state(k.deviceId);
        const r = { steer: raw.steer, gas: raw.gasAmt, brake: raw.brakeAmt, drift: raw.drift, item: raw.item };
        k.gasIn = raw.gasAmt;
        ctl = k.assist ? assistControl(k, track, r) : r;
      } else {
        if (k.isHuman) k.gasIn = 0.6; // the computer drives after the finish
        ctl = cpuControl(k, track, this.raceTime);
        if (!k.isHuman) {
          const ahead = k.progress - bestHuman;
          k.speedScale = k.baseScale * (ahead > 50 ? 0.9 : ahead < -80 ? 1.07 : 1);
        }
      }
      if (canDrive && k.item && !k.finished) {
        if (k.isHuman ? (ctl.item && !k.itemPrev) : this.items.cpuWants(k, this)) this.items.use(k, this);
      }
      k.itemPrev = ctl.item;
      k.update(dt, track, ctl, canDrive);
      this.pads.check(k);
    }

    this.fx.step(dt, this.raceTime, this.karts);
    this.items.step(dt, this);
    this.collideKarts();
    this.boxes.update(dt, this.raceTime, this.karts, (k) => this.items.roll(k, this), (k) => { if (k.isHuman) this.sfx.play('pickup', k); });

    for (const k of this.karts) {
      if (k.finished) continue;
      const lap = Math.max(1, Math.floor(k.progress / L) + 1);
      if (k.progress >= laps * L) {
        k.finished = true;
        k.finishTime = this.raceTime;
        this.finishOrder.push(k);
        if (k.isHuman) {
          const first = this.finishOrder.length === 1;
          this.sfx.play(first ? 'win' : 'finish', k);
          this.sfx.voice(k, first ? 'win' : 'finish');
          this.input.rumble(k.deviceId, 0.6, 0.6, 400);
        }
      } else if (lap > k.lap) {
        k.lap = lap;
        if (k.isHuman && lap > 1) {
          this.flash(k, lap === laps ? 'Final lap!' : 'Lap ' + lap);
          this.sfx.play(lap === laps ? 'finallap' : 'lap', k);
          if (lap === laps && !this.finalLapMusic) { this.finalLapMusic = true; this.sfx.musicTempo(1.1); }
        }
      }
      k.lap = Math.max(k.lap, lap);
      if (k.isHuman && !k.assist) {
        k.wrongWayTime = (k.facingDot < -0.3 && Math.abs(k.speed) > 2) ? k.wrongWayTime + dt : 0;
      }
    }

    const order = [...this.karts].sort((a, b) => {
      if (a.finished && b.finished) return a.finishTime - b.finishTime;
      if (a.finished !== b.finished) return a.finished ? -1 : 1;
      return b.progress - a.progress;
    });
    order.forEach((k, i) => { k.place = i + 1; });
    this.order = order;

    if (this.humans.every((h) => h.finished)) {
      this.endTimer += dt;
      if (this.endTimer > 3 && this.state === 'race') this.showResults();
    }
  }

  // After an item moves a kart backwards, bring its lap count back down.
  fixLap(k) {
    const lap = Math.max(1, Math.floor(k.progress / this.track.length) + 1);
    if (lap < k.lap) k.lap = lap;
  }

  // Jump a player's camera straight to their kart after a Swap or Lasso.
  snapCam(k) {
    const i = this.humans.indexOf(k);
    if (i >= 0 && this.cams[i]) this.cams[i].ready = false;
  }

  collideKarts() {
    const ks = this.karts;
    for (let i = 0; i < ks.length; i++) {
      for (let j = i + 1; j < ks.length; j++) {
        const a = ks[i], b = ks[j];
        if (a.ghostTime > 0 || b.ghostTime > 0 || this.fx.isCarried(a) || this.fx.isCarried(b)) continue;
        if (Math.abs(a.groundY + a.y - b.groundY - b.y) > 3) continue; // on different levels
        const dx = a.x - b.x, dz = a.z - b.z;
        const r = a.stats.radius + b.stats.radius;
        const d2 = dx * dx + dz * dz;
        if (d2 >= r * r || d2 < 1e-6) continue;
        const d = Math.sqrt(d2);
        const nx = dx / d, nz = dz / d;
        const overlap = r - d;
        const aS = a.shieldTime > 0, bS = b.shieldTime > 0;
        let wa = 0.5, wb = 0.5;
        if (aS && !bS) { wa = 0; wb = 1; }
        if (bS && !aS) { wa = 1; wb = 0; }
        a.x += nx * overlap * wa; a.z += nz * overlap * wa;
        b.x -= nx * overlap * wb; b.z -= nz * overlap * wb;
        const vrel = (a.vx - b.vx) * nx + (a.vz - b.vz) * nz;
        if (vrel < 0) {
          const imp = -vrel * 0.9;
          a.applyImpulse(nx * imp * wa * 2, nz * imp * wa * 2);
          b.applyImpulse(-nx * imp * wb * 2, -nz * imp * wb * 2);
          if (aS && !bS) b.applyImpulse(-nx * 6, -nz * 6);
          if (bS && !aS) a.applyImpulse(nx * 6, nz * 6);
          if (imp > 3) { a.events.push('bump'); b.events.push('bump'); }
        }
      }
    }
  }

  handleEvents() {
    for (const k of this.karts) {
      if (k.isHuman) {
        const sfx = this.sfx;
        for (const e of k.events) {
          if (e === 'boost') { sfx.play('boost', k); this.input.rumble(k.deviceId, 0.3, 0.7, 250); }
          else if (e === 'bonk') { sfx.play('bonk', k); this.input.rumble(k.deviceId, 0.8, 0.4, 150); }
          else if (e === 'bump') { sfx.play('bump', k, 0.7); this.input.rumble(k.deviceId, 0.5, 0.3, 100); }
          else if (e === 'land') { sfx.play('land', k); this.input.rumble(k.deviceId, 0.6, 0.3, 120); }
          else if (e === 'launch') { sfx.play('spring', k); sfx.play('boost', k, 0.6); this.input.rumble(k.deviceId, 0.3, 0.6, 200); }
          else if (e === 'wisp') { sfx.play('wisp', k); }
          else if (e === 'rescue') { sfx.play('rescue', k); this.flash(k, 'Batsy to the rescue!', 1.6); }
          else if (e === 'slip') { sfx.play('slip', k); sfx.voice(k, 'hit', 0.7); this.flash(k, 'Oil slick!', 1.4); this.input.rumble(k.deviceId, 0.7, 0.5, 400); }
          else if (e === 'stomp') { sfx.play('stomp', k); sfx.voice(k, 'hit', 0.9); this.flash(k, 'STOMP!', 1.6); this.input.rumble(k.deviceId, 1, 1, 500); }
          else if (e === 'lassoed') { sfx.play('yanked', k); sfx.voice(k, 'hit', 0.8); this.flash(k, 'Lassoed!', 1.4); this.input.rumble(k.deviceId, 0.6, 0.6, 300); }
          else if (e === 'lasso') { sfx.play('lasso', k); }
          else if (e === 'swap') { sfx.play('swap', k); this.flash(k, 'Swap!', 1.2); }
          else if (e === 'swapped') { sfx.play('swap', k); sfx.voice(k, 'hit', 0.7); this.flash(k, 'Swapped!', 1.4); }
          else if (e === 'blocked') { sfx.play('blocked', k); this.flash(k, 'Shield saved you!', 1.4); }
          else if (e === 'shield') { sfx.play('shield', k); }
          else if (e === 'roar') { sfx.play('roar', k); }
          else if (e.startsWith('use:')) {
            if (e === 'use:oil') sfx.play('oil', k);
            sfx.voice(k, 'item', 0.6);
          }
          else if (e.startsWith('msg:')) { this.flash(k, e.slice(4), 1.3); }
          else if (e.startsWith('spark')) { sfx.play(e, k); this.input.rumble(k.deviceId, 0.1, 0.4, 60); }
        }
      }
      k.events.length = 0;
    }
  }

  updateHud(dt) {
    const laps = this.track.def.laps;
    this.humans.forEach((k, i) => {
      const h = this.hudEls[i];
      const lapText = `Lap ${Math.min(k.lap, laps)}<span class="of">/${laps}</span>`;
      this.setHtml(h.lap, lapText);
      this.setHtml(h.place, `${k.place}<span class="suf">${ordinal(k.place).replace(/^\d+/, '')}</span>`);
      this.setHtml(h.item, k.item ? ITEMS[k.item].icon : '');
      this.setHtml(h.itemName, k.item ? ITEMS[k.item].name : '');
      // the Lasso looks faded until the racer ahead is close enough to rope
      h.itemBox.classList.toggle('far', k.item === 'lasso' && !this.items.lassoTarget(k, this));
      const rex = this.items.rex;
      const rexComing = rex && rex.phase === 'run' && rex.target === k && rex.owner !== k;
      if (rexComing && !h.rexWarned) this.sfx.play('rexsteps', k);
      h.rexWarned = !!rexComing;
      h.msgTime -= dt;
      let center = '';
      if (this.raceTime < 0) {
        const n = Math.ceil(-this.raceTime);
        if (n <= 3) center = `<span class="count">${n}</span>`;
      } else if (this.raceTime < 1) {
        center = '<span class="count go">GO!</span>';
      } else if (k.finished) {
        center = `<span class="finish">Finished ${ordinal(k.place)}!</span>`;
      } else if (k.wrongWayTime > 1) {
        center = '<span class="warn">Turn around!</span>';
      } else if (h.msgTime > 0) {
        center = `<span class="msg">${h.msg}</span>`;
      } else if (rexComing) {
        center = '<span class="warn">🦖 T-rex is coming!</span>';
      }
      this.setHtml(h.center, center);
      this.minimap.draw(h.map, k, this.karts, this.items);
      const tier = k.driftTier;
      this.setHtml(h.drift, k.drifting ? `<span class="t${tier}">${'✦'.repeat(Math.max(1, tier))}</span>` : '');
    });
    if (this.raceTime < 0) {
      const n = Math.ceil(-this.raceTime);
      if (n < this.lastCount && n <= 3) { this.sfx.countdown(n); }
      this.lastCount = n;
    } else if (this.lastCount > 0) {
      this.sfx.countdown(0); this.lastCount = 0;
      this.sfx.playMusic(this.track.def.music || this.track.def.id || 'creakwood');
    }
  }

  showResults() {
    this.state = 'results';
    this.resultsTime = 0;
    this.sfx.stopEngines();
    this.sfx.playMusic('podium', { onEnd: () => { if (this.state === 'results') this.sfx.playMusic('menu'); } });
    const order = [...this.karts].sort((a, b) => {
      if (a.finished && b.finished) return a.finishTime - b.finishTime;
      if (a.finished !== b.finished) return a.finished ? -1 : 1;
      return b.progress - a.progress;
    });
    const fmt = (t) => `${Math.floor(t / 60)}:${(t % 60).toFixed(2).padStart(5, '0')}`;
    const rows = order.map((k, i) => {
      const who = k.isHuman ? `<b class="who" style="background:${PLAYER_COLORS[k.playerIndex]}">P${k.playerIndex + 1}</b>` : '<b class="who cpu">CPU</b>';
      return `<tr class="${k.isHuman ? 'human' : ''}"><td class="pl">${ordinal(i + 1)}</td><td>${who}</td><td>${k.character.emoji} ${k.character.name}</td><td class="time">${k.finished ? fmt(k.finishTime) : '—'}</td></tr>`;
    }).join('');
    $('results').innerHTML = `<div class="card"><div class="title small">Race results</div>
      <table>${rows}</table>
      <div class="dim"><b class="btn a">A</b> race again · <b class="btn b">B</b> back to the lobby</div></div>`;
    $('results').classList.remove('hidden');
  }

  updateResults(dt) {
    this.resultsTime += dt;
    if (this.resultsTime < 1.5) return;
    for (const k of this.humans) {
      if (this.input.pressed(k.deviceId, 'confirm')) { $('results').classList.add('hidden'); this.restartRace(); return; }
      if (this.input.pressed(k.deviceId, 'back')) { this.enterLobby(); return; }
    }
  }

  restartRace() {
    for (const k of this.karts) this.scene.remove(k.model.root);
    this.startRace();
  }

  updatePause() {
    const who = this.humans.find((k) => this.input.pressed(k.deviceId, 'start'));
    const esc = this.input.anyPressed('start');
    const snd = this.input.anyPressed('sound');
    if (!this.paused) {
      if (who || esc || snd) {
        this.paused = true;
        this.sfx.setPaused(true);
        this.sfx.play('pause');
        $('pause').innerHTML = `<div class="card"><div class="title small">Paused</div>
          <div><b class="btn a">A</b> keep racing</div><div><b class="btn b">B</b> quit to the lobby</div>
          <div class="dim small">View button or M: sound</div></div>`;
        $('pause').classList.remove('hidden');
        if (snd) this.openSoundPanel(snd);
      }
      return;
    }
    if (this.updateSoundPanel()) return;
    const snd2 = this.input.anyPressed('sound');
    if (snd2) { this.openSoundPanel(snd2); return; }
    for (const k of this.humans) {
      if (this.input.pressed(k.deviceId, 'confirm') || this.input.pressed(k.deviceId, 'start')) {
        this.paused = false; this.sfx.setPaused(false); this.sfx.play('unpause'); $('pause').classList.add('hidden'); return;
      }
      if (this.input.pressed(k.deviceId, 'back')) { this.enterLobby(); return; }
    }
  }

  // ======================= SOUND SETTINGS =======================
  openSoundPanel(deviceId) {
    this.soundPanel = { deviceId, row: 0, opened: true };
    this.sfx.play('select');
    this.drawSoundPanel();
    $('sound').classList.remove('hidden');
    $('pause').classList.add('hidden');
  }

  // Returns true while the panel is open (so other menus ignore the buttons).
  updateSoundPanel() {
    const p = this.soundPanel;
    if (!p) return false;
    if (p.opened) { p.opened = false; return true; } // ignore the press that opened it
    const inp = this.input, id = p.deviceId, sfx = this.sfx;
    const rows = SOUND_SETTINGS.length + 1;
    const close = () => {
      this.soundPanel = null; $('sound').classList.add('hidden'); sfx.play('back');
      if (this.paused && this.state === 'race') $('pause').classList.remove('hidden');
    };
    if (!inp.isConnected(id) || inp.pressed(id, 'back') || inp.pressed(id, 'sound') || inp.anyPressed('start') || inp.anyPressed('sound')) { close(); return true; }
    if (inp.pressed(id, 'up')) { p.row = (p.row + rows - 1) % rows; sfx.play('select'); }
    if (inp.pressed(id, 'down')) { p.row = (p.row + 1) % rows; sfx.play('select'); }
    const step = inp.pressed(id, 'left') ? -1 : inp.pressed(id, 'right') ? 1 : 0;
    if (p.row < SOUND_SETTINGS.length) {
      if (step) {
        const key = SOUND_SETTINGS[p.row].key;
        sfx.setSetting(key, sfx.settings[key] + step * 0.1);
        if (sfx.settings.muted) sfx.setSetting('muted', false);
        sfx.play(key === 'voice' ? 'join' : 'tick');
      }
      if (inp.pressed(id, 'confirm')) { close(); return true; }
    } else if (step || inp.pressed(id, 'confirm')) {
      sfx.toggleMute(); sfx.play('select');
    }
    this.drawSoundPanel();
    return true;
  }

  drawSoundPanel() {
    const p = this.soundPanel, s = this.sfx.settings;
    const rows = SOUND_SETTINGS.map((r, i) => {
      const v = Math.round(s[r.key] * 10);
      const bar = '<span class="on">' + '▮'.repeat(v) + '</span><span class="off">' + '▮'.repeat(10 - v) + '</span>';
      return `<div class="srow ${p.row === i ? 'sel' : ''}"><span class="slabel">${r.label}</span><span class="arrow">◀</span><span class="sbar">${bar}</span><span class="arrow">▶</span></div>`;
    }).join('');
    const mute = `<div class="srow ${p.row === SOUND_SETTINGS.length ? 'sel' : ''}"><span class="slabel">Mute everything</span><span class="mute ${s.muted ? 'on' : ''}">${s.muted ? 'ON 🔇' : 'OFF'}</span></div>`;
    this.setHtml($('sound'), `<div class="card"><div class="title small">Sound</div>${rows}${mute}
      <div class="dim small">Stick ▲▼ pick · ◀▶ change · <b class="btn b">B</b> done</div></div>`);
  }

  // ======================= FRAME =======================
  frame() {
    const now = performance.now();
    const dt = Math.min(0.1, (now - this.last) / 1000);
    this.last = now;
    this.time += dt;
    this.input.poll();
    $('soundhint').classList.toggle('hidden', this.sfx.ready || this.sfx.settings.muted);

    if (this.state === 'lobby') {
      this.updateLobby(dt);
    } else {
      if (this.state === 'race') this.updatePause();
      if (this.state === 'lobby') { this.render(); return; }
      if (!this.paused) {
        this.acc += dt;
        while (this.acc >= STEP) { this.stepRace(STEP); this.acc -= STEP; }
        if (this.state === 'results') this.updateResults(dt);
      }
      if (this.state === 'lobby') { this.render(); return; }
      if (!this.paused) {
        for (const k of this.karts) k.syncModel(dt, this.time);
        this.cams.forEach((c, i) => c.update(this.humans[i], dt));
        this.fx.animate(dt, this.time, this.raceTime, this.humans, this.karts);
        this.items.animate(dt, this.time);
        if (this.state === 'race') this.sfx.updateEngines(this.karts);
      }
      this.handleEvents();
      this.updateHud(dt);
    }
    this.render();
  }

  render() {
    const r = this.renderer;
    const W = innerWidth, H = innerHeight;
    if (this.state === 'lobby') {
      r.setViewport(0, 0, W, H); r.setScissor(0, 0, W, H);
      this.lobbyCam.aspect = W / H; this.lobbyCam.updateProjectionMatrix();
      this.fx.beforeRender(null);
      r.render(this.scene, this.lobbyCam);
      return;
    }
    const vps = this.viewports();
    this.cams.forEach((c, i) => {
      const v = vps[i];
      const y = H - (v.y + v.h);
      r.setViewport(v.x, y, v.w, v.h); r.setScissor(v.x, y, v.w, v.h);
      if (Math.abs(c.cam.aspect - v.w / v.h) > 1e-3) { c.cam.aspect = v.w / v.h; c.cam.updateProjectionMatrix(); }
      this.fx.beforeRender(this.humans[i], c.cam);
      r.render(this.scene, c.cam);
    });
    if (this.humans.length === 3) {
      const v = vps[3];
      const y = H - (v.y + v.h);
      r.setViewport(v.x, y, v.w, v.h); r.setScissor(v.x, y, v.w, v.h);
      this.renderOverview(v.w / v.h);
    }
  }

  renderOverview(aspect) {
    const t = this.track;
    let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity;
    for (let i = 0; i < t.count; i += 5) {
      minx = Math.min(minx, t.px[i]); maxx = Math.max(maxx, t.px[i]);
      minz = Math.min(minz, t.pz[i]); maxz = Math.max(maxz, t.pz[i]);
    }
    const cx = (minx + maxx) / 2, cz = (minz + maxz) / 2;
    const pad = 30;
    let hw = (maxx - minx) / 2 + pad, hh = (maxz - minz) / 2 + pad;
    if (hw / hh > aspect) hh = hw / aspect; else hw = hh * aspect;
    const c = this.overCam;
    c.left = -hw; c.right = hw; c.top = hh; c.bottom = -hh;
    c.position.set(cx, 500, cz);
    c.up.set(0, 0, -1);
    c.lookAt(cx, 0, cz);
    c.updateProjectionMatrix();
    this.fx.beforeRender(null);
    const fog = this.scene.fog, near = fog.near, far = fog.far;
    fog.near = 5000; fog.far = 6000;
    this.renderer.render(this.scene, c);
    fog.near = near; fog.far = far;
  }
}

// Load the 3D models first (a few seconds), then start.
const loading = document.createElement('div');
loading.style.cssText = 'position:fixed;inset:0;display:flex;align-items:center;justify-content:center;background:#1b1530;color:#fff;font:32px "Lilita One",Arial,sans-serif;z-index:100';
loading.textContent = 'Loading Leavitt Lanes…';
document.body.appendChild(loading);
await loadModels((done, total) => { loading.textContent = `Loading Leavitt Lanes… ${Math.round((done / total) * 100)}%`; });
loading.remove();
window.game = new Game();
