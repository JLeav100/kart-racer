// Leavitt Lanes sound system.
//
// Every sound is made live in the browser (no files needed), and any sound can be
// swapped for a recorded file by listing it in audio/manifest.json. See audio/README.md.
//
// The mix:  music ─┐
//           effects ┼─> master ─> limiter ─> speakers
//           engines ┘   (engines are part of effects)
//           voices ─┘
// In split screen, each player's sounds lean toward their side of the TV, and
// everything gets a little quieter per player so four players never get too loud.
//
// Browsers only allow sound after a click or key press on the page (a controller
// button doesn't count), so the lobby shows a hint until sound is on.

import { MusicPlayer } from './music.js';
import { EngineVoice } from './engines.js';
import { loadRecordedVoices, VOICE_LINES } from './voices.js';

const SETTINGS_KEY = 'leavitt-lanes-sound';
export const SOUND_SETTINGS = [
  { key: 'master', label: 'Volume' },
  { key: 'music', label: 'Music' },
  { key: 'sfx', label: 'Sound effects' },
  { key: 'voice', label: 'Racer voices' },
];
const DEFAULTS = { master: 0.8, music: 0.6, sfx: 0.8, voice: 0.9, muted: false };

function loadSettings() {
  try {
    const s = JSON.parse(localStorage.getItem(SETTINGS_KEY) || '{}');
    const out = { ...DEFAULTS };
    for (const k of Object.keys(DEFAULTS)) if (typeof s[k] === typeof DEFAULTS[k]) out[k] = s[k];
    return out;
  } catch (e) { return { ...DEFAULTS }; }
}

const rand = (a, b) => a + Math.random() * (b - a);

export class Sfx {
  constructor() {
    this.ctx = null;
    this.settings = loadSettings();
    this.buffers = new Map();       // sound name -> [AudioBuffer]
    this.voiceBuffers = new Map();  // "racerId/line" -> [AudioBuffer]
    this.lastPlayed = new Map();
    this.voiceCooldown = new Map();
    this.players = [];              // { pan, gain } per player index
    this.engines = [];
    const unlock = () => {
      if (!this.ctx) this.init();
      if (this.ctx && this.ctx.state === 'suspended' && !document.hidden) this.ctx.resume();
    };
    window.addEventListener('keydown', unlock);
    window.addEventListener('pointerdown', unlock);
    document.addEventListener('visibilitychange', () => {
      if (!this.ctx) return;
      if (document.hidden) this.ctx.suspend(); else { this.ctx.resume(); this.reloadVoices(); }
    });
    this.setPlayers(1);
  }

  get ready() { return !!this.ctx && this.ctx.state === 'running'; }

  init() {
    let ctx;
    try { ctx = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) { return; }
    this.ctx = ctx;
    const gain = (v, to) => { const g = ctx.createGain(); g.gain.value = v; if (to) g.connect(to); return g; };
    this.limiter = ctx.createDynamicsCompressor();
    this.limiter.threshold.value = -14; this.limiter.knee.value = 6; this.limiter.ratio.value = 12;
    this.limiter.attack.value = 0.003; this.limiter.release.value = 0.2;
    this.limiter.connect(ctx.destination);
    this.master = gain(0, this.limiter);
    this.musicBus = gain(0, this.master);
    this.musicDuck = gain(1, this.musicBus);
    this.sfxBus = gain(0, this.master);
    this.engineBus = gain(1, this.sfxBus);
    this.voiceBus = gain(0, this.master);

    const len = ctx.sampleRate * 2;
    this.noise = ctx.createBuffer(1, len, ctx.sampleRate);
    const d = this.noise.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;

    this.music = new MusicPlayer(ctx, this.musicDuck, this.noise, (name) => {
      const b = this.buffers.get('music:' + name); return b && b[0] && b[0].buffer;
    });
    this.applySettings();
    this.loadFiles();
    if (this.pendingMusic) { const m = this.pendingMusic; this.pendingMusic = null; this.playMusic(m); }
    if (this.engineHumans) this.startEngines(this.engineHumans); // sound turned on mid-race
  }

  // ---------- settings ----------
  applySettings() {
    if (!this.ctx) return;
    const s = this.settings, t = this.ctx.currentTime;
    const curve = (v) => v * v; // feels more even to the ear
    this.master.gain.setTargetAtTime(s.muted ? 0 : curve(s.master) * 2, t, 0.05);
    this.musicBus.gain.setTargetAtTime(curve(s.music) * 0.9, t, 0.05);
    this.sfxBus.gain.setTargetAtTime(curve(s.sfx), t, 0.05);
    this.voiceBus.gain.setTargetAtTime(curve(s.voice) * 1.2, t, 0.05);
  }
  setSetting(key, value) {
    this.settings[key] = typeof DEFAULTS[key] === 'boolean' ? !!value : Math.max(0, Math.min(1, Math.round(value * 10) / 10));
    try { localStorage.setItem(SETTINGS_KEY, JSON.stringify(this.settings)); } catch (e) { /* private window */ }
    this.applySettings();
  }
  toggleMute() { this.setSetting('muted', !this.settings.muted); }

  // ---------- recorded files (optional) ----------
  async loadFiles() {
    const cache = new Map(); // one decode per file, even if several sounds share it
    const decode = (url) => {
      if (!cache.has(url)) cache.set(url, decodeOnce(url));
      return cache.get(url);
    };
    const decodeOnce = async (url) => {
      const r = await fetch(url);
      if (!r.ok) throw new Error(url);
      return this.ctx.decodeAudioData(await r.arrayBuffer());
    };
    let man = null;
    try { const r = await fetch('audio/manifest.json', { cache: 'no-cache' }); if (r.ok) man = await r.json(); } catch (e) { /* no files */ }
    const jobs = [];
    // an entry is a path, or { src, rate, vol, withSynth } to tune it
    const add = (key, entry, map = this.buffers) => {
      const e = typeof entry === 'string' ? { src: entry } : entry;
      jobs.push(decode('audio/' + e.src).then((b) => {
        if (!map.has(key)) map.set(key, []);
        map.get(key).push(map === this.buffers ? { ...e, buffer: b } : b);
      }).catch(() => console.warn('[sound] could not load', e.src)));
    };
    if (man) {
      for (const [name, urls] of Object.entries(man.sfx || {})) for (const u of [].concat(urls)) add(name, u);
      if (man.engine) jobs.push(decode('audio/' + man.engine).then((b) => {
        this.engineSample = b;
        if (this.engineHumans) this.startEngines(this.engineHumans); // swap the new sample in
      }).catch(() => console.warn('[sound] could not load', man.engine)));
      for (const [name, url] of Object.entries(man.music || {})) add('music:' + name, url);
      for (const [racer, lines] of Object.entries(man.voices || {})) {
        for (const [line, urls] of Object.entries(lines)) for (const u of [].concat(urls)) add(racer + '/' + line, u, this.voiceBuffers);
      }
    }
    await Promise.all(jobs);
    // the menu song may have started before its recording finished loading: swap it in
    const m = this.music;
    if (m.name && !m.src && this.buffers.has('music:' + m.name)) m.play(m.name, { onEnd: m.onEnd, force: true });
    await this.loadRecorded();
  }

  // lines the kids recorded on this computer (record.html) win over files
  async loadRecorded() {
    try {
      const rec = await loadRecordedVoices();
      const fresh = new Map();
      for (const { racer, line, data } of rec) {
        try { fresh.set(racer + '/' + line, [await this.ctx.decodeAudioData(data.slice(0))]); } catch (e) { /* skip a broken clip */ }
      }
      this.recordedVoices = fresh; // replaces the old set, so deleted lines go away
    } catch (e) { /* no recordings */ }
  }
  reloadVoices() { if (this.ctx) this.loadRecorded(); }

  // ---------- split screen ----------
  // Lean each player's sounds toward their side of the TV.
  setPlayers(n) {
    const pans = n <= 2 ? [0, 0, 0, 0] : [-0.55, 0.55, -0.55, 0.55];
    const gain = [1, 1, 0.8, 0.7, 0.62][n] || 0.62;
    this.playerCount = n;
    this.players = pans.map((pan) => ({ pan, gain }));
  }
  who(k) {
    if (!k || k.playerIndex === undefined || k.playerIndex < 0) return { pan: 0, gain: 1 };
    return this.players[this.slotOf(k)] || { pan: 0, gain: 1 };
  }
  // the player's position on screen (P1, P3 on the left in 4-way)
  slotOf(k) { return this.screenSlots ? this.screenSlots.get(k) ?? 0 : 0; }
  setScreenSlots(humans) {
    this.screenSlots = new Map(humans.map((k, i) => [k, i]));
    this.setPlayers(humans.length);
  }

  // ---------- playing a sound ----------
  out(k, vol = 1, hold = 0) {
    const ctx = this.ctx, p = this.who(k);
    const g = ctx.createGain(); g.gain.value = vol * p.gain;
    if (ctx.createStereoPanner && p.pan) {
      const pn = ctx.createStereoPanner(); pn.pan.value = p.pan;
      g.connect(pn).connect(this.sfxBus);
    } else g.connect(this.sfxBus);
    setTimeout(() => { try { g.disconnect(); } catch (e) { /* gone */ } }, 4000 + (hold || 0) * 1000);
    return g;
  }

  // Play a named sound for kart k (or for everyone if k is omitted).
  play(name, k = null, vol = 1) {
    if (!this.ready) return;
    const now = this.ctx.currentTime;
    const key = name + (k ? '@' + this.slotOf(k) : '');
    if (now - (this.lastPlayed.get(key) || -1) < 0.06) return; // no machine-gun repeats
    this.lastPlayed.set(key, now);
    const files = this.buffers.get(name);
    if (files && files.length) {
      const f = files[Math.floor(Math.random() * files.length)];
      const s = this.ctx.createBufferSource();
      s.buffer = f.buffer;
      s.playbackRate.value = (f.rate || 1) * rand(0.97, 1.03);
      s.connect(this.out(k, vol * (f.vol ?? 1), s.buffer.duration)); s.start();
      // some recordings get a little made-up sound on top (a whip crack, tire squeal)
      if (f.withSynth && LAYER[name]) LAYER[name](this, now + 0.005, this.out(k, vol));
      return;
    }
    const fn = SYNTH[name];
    if (fn) fn(this, now + 0.005, this.out(k, vol));
  }

  // A racer says a line ('pick', 'item', 'hit', 'win', 'finish'), if one was recorded.
  voice(k, line, chance = 1) {
    if (!this.ready) return false;
    const racer = k.character ? k.character.id : k.id;
    const key = racer + '/' + line;
    const clips = (this.recordedVoices && this.recordedVoices.get(key)) || this.voiceBuffers.get(key);
    if (!clips || !clips.length || Math.random() > chance) return false;
    const now = this.ctx.currentTime;
    const ck = k.playerIndex ?? racer;
    if (now < (this.voiceCooldown.get(ck) || 0)) return false;
    const b = clips[Math.floor(Math.random() * clips.length)];
    this.voiceCooldown.set(ck, now + b.duration + 2.5);
    const s = this.ctx.createBufferSource(); s.buffer = b;
    const p = this.who(k);
    const g = this.ctx.createGain(); g.gain.value = p.gain;
    if (this.ctx.createStereoPanner && p.pan) { const pn = this.ctx.createStereoPanner(); pn.pan.value = p.pan * 0.6; g.connect(pn).connect(this.voiceBus); } else g.connect(this.voiceBus);
    s.connect(g); s.start();
    // music dips so the voice is clear
    this.duckFor(b.duration);
    return true;
  }

  duckFor(seconds) {
    const t = this.ctx.currentTime, g = this.musicDuck.gain;
    g.cancelScheduledValues(t);
    g.setTargetAtTime(0.45, t, 0.05);
    g.setTargetAtTime(this.paused ? 0.35 : 1, t + seconds, 0.3);
  }

  // ---------- music ----------
  playMusic(name, opts) {
    if (!this.ctx) { this.pendingMusic = name; return; }
    this.music.play(name, opts);
  }
  stopMusic(fade = 0.6) { if (this.ctx) this.music.stop(fade); this.pendingMusic = null; }
  musicTempo(mul) { if (this.ctx) this.music.setTempo(mul); }
  setPaused(on) {
    this.paused = on;
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    this.musicDuck.gain.cancelScheduledValues(t);
    this.musicDuck.gain.setTargetAtTime(on ? 0.35 : 1, t, 0.1);
    this.engineBus.gain.setTargetAtTime(on ? 0 : 1, t, 0.05);
  }

  // ---------- engines ----------
  // Each player hears their own ride, plus the nearest other ride of each kind.
  startEngines(humans) {
    this.stopEngines();
    this.engineHumans = humans;
    if (!this.ctx) return;
    this.engineBus.gain.setTargetAtTime(this.paused ? 0 : 1, this.ctx.currentTime, 0.05);
    this.engines = humans.map((k) => ({
      k,
      own: new EngineVoice(this.ctx, this.engineBus, k.vehicle.id, this.noise, true, this.engineSample),
      near: Object.fromEntries(['kart', 'bike', 'saucer'].map((id) => [id, new EngineVoice(this.ctx, this.engineBus, id, null, false, this.engineSample)])),
    }));
  }
  stopEngines() {
    this.engineHumans = null;
    for (const e of this.engines) { e.own.stop(); for (const v of Object.values(e.near)) v.stop(); }
    this.engines = [];
  }
  updateEngines(karts, finishedQuiet = true) {
    if (!this.ready || !this.engines.length) return;
    for (const e of this.engines) {
      const k = e.k, p = this.who(k);
      const base = p.gain * (finishedQuiet && k.finished ? 0.5 : 1);
      e.own.update({
        speed: k.speed, max: k.stats.maxSpeed, gas: k.gasIn || 0, drifting: k.drifting,
        boosting: k.boostTime > 0, offroad: k.offroad, air: k.y > 0.4, gain: base, pan: p.pan,
      });
      // nearest other racer of each ride type
      const best = {};
      for (const o of karts) {
        if (o === k) continue;
        const dx = o.x - k.x, dz = o.z - k.z, dy = (o.groundY + o.y) - (k.groundY + k.y);
        const d2 = dx * dx + dz * dz + dy * dy * 4;
        const id = o.vehicle.id;
        if (d2 < 900 && (!best[id] || d2 < best[id].d2)) best[id] = { o, d2, dx, dz };
      }
      for (const [id, v] of Object.entries(e.near)) {
        const b = best[id];
        if (!b) { v.silence(); continue; }
        const d = Math.sqrt(b.d2);
        const near = Math.pow(1 - d / 30, 2);
        // left/right from where this player is facing
        const side = (b.dx * Math.cos(k.heading) - b.dz * Math.sin(k.heading)) / Math.max(4, d);
        v.update({
          speed: b.o.speed, max: b.o.stats.maxSpeed, gas: 0.6, drifting: false, boosting: b.o.boostTime > 0,
          offroad: false, air: false, gain: base * near * 0.55, pan: p.pan * 0.6 - side * 0.4,
        });
      }
    }
  }

  // ---------- older calls still used around the game ----------
  countdown(n) { this.play(n > 0 ? 'count' + n : 'go'); }
  select() { this.play('select'); }
  join() { this.play('join'); }
}

// ---------- synthesized sounds ----------
// Small helpers. t = start time, out = where the sound goes.
function tone(a, out, t, { type = 'sine', f, f2, dur = 0.2, vol = 0.3, at = 0.004, curve = 'exp', vib = 0, vibRate = 7 }) {
  const ctx = a.ctx;
  const o = ctx.createOscillator(); o.type = type;
  f = Math.min(f, 18000); if (f2) f2 = Math.min(f2, 18000);
  o.frequency.setValueAtTime(f, t);
  if (f2) { if (curve === 'exp') o.frequency.exponentialRampToValueAtTime(Math.max(20, f2), t + dur); else o.frequency.linearRampToValueAtTime(f2, t + dur); }
  const g = ctx.createGain();
  g.gain.setValueAtTime(0.0001, t);
  g.gain.linearRampToValueAtTime(vol, t + at);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g).connect(out);
  const nodes = [o];
  if (vib) {
    const l = ctx.createOscillator(); l.frequency.value = vibRate;
    const lg = ctx.createGain(); lg.gain.value = vib; l.connect(lg).connect(o.frequency); nodes.push(l);
  }
  for (const n of nodes) { n.start(t); n.stop(t + dur + 0.05); }
  return o;
}
function hiss(a, out, t, { type = 'bandpass', f = 1000, f2, q = 1, dur = 0.2, vol = 0.3, at = 0.004 }) {
  const ctx = a.ctx;
  const s = ctx.createBufferSource(); s.buffer = a.noise;
  const fl = ctx.createBiquadFilter(); fl.type = type; fl.Q.value = q;
  fl.frequency.setValueAtTime(f, t);
  if (f2) fl.frequency.exponentialRampToValueAtTime(f2, t + dur);
  const g = ctx.createGain();
  g.gain.setValueAtTime(0.0001, t);
  g.gain.linearRampToValueAtTime(vol, t + at);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  s.connect(fl).connect(g).connect(out);
  s.start(t, Math.random() * 1.2); s.stop(t + dur + 0.05);
}
// marimba-like note
const mallet = (a, out, t, f, vol = 0.3, dur = 0.5) => {
  tone(a, out, t, { f, dur, vol });
  tone(a, out, t, { f: f * 4, dur: dur * 0.18, vol: vol * 0.25 });
  tone(a, out, t, { type: 'triangle', f: f * 2, dur: dur * 0.4, vol: vol * 0.15 });
};
const bell = (a, out, t, f, vol = 0.2, dur = 0.8) => {
  tone(a, out, t, { f, dur, vol, at: 0.002 });
  tone(a, out, t, { f: f * 2.76, dur: dur * 0.5, vol: vol * 0.3, at: 0.002 });
  tone(a, out, t, { f: f * 5.4, dur: dur * 0.25, vol: vol * 0.12, at: 0.002 });
};
const N = (m) => 440 * Math.pow(2, (m - 69) / 12);

const SYNTH = {
  // --- start of the race: three rising notes, then a bright GO chord ---
  count3: (a, t, o) => mallet(a, o, t, N(67), 0.45, 0.45),
  count2: (a, t, o) => mallet(a, o, t, N(71), 0.45, 0.45),
  count1: (a, t, o) => mallet(a, o, t, N(74), 0.45, 0.45),
  go: (a, t, o) => {
    for (const m of [79, 83, 86, 91]) mallet(a, o, t, N(m), 0.28, 0.9);
    hiss(a, o, t, { type: 'bandpass', f: 500, f2: 5000, q: 0.8, dur: 0.6, vol: 0.25, at: 0.05 });
  },

  // --- driving ---
  boost: (a, t, o) => {
    hiss(a, o, t, { type: 'bandpass', f: 400, f2: 3500, q: 0.9, dur: 0.55, vol: 0.5, at: 0.02 });
    tone(a, o, t, { type: 'sawtooth', f: 110, f2: 420, dur: 0.45, vol: 0.12 });
  },
  spark1: (a, t, o) => bell(a, o, t, N(84), 0.12, 0.3),
  spark2: (a, t, o) => { bell(a, o, t, N(88), 0.12, 0.3); bell(a, o, t + 0.05, N(91), 0.1, 0.3); },
  spark3: (a, t, o) => { bell(a, o, t, N(91), 0.12, 0.35); bell(a, o, t + 0.05, N(95), 0.1, 0.35); bell(a, o, t + 0.1, N(98), 0.09, 0.4); },
  bonk: (a, t, o) => { // cartoon thunk into a wall
    tone(a, o, t, { f: 160, f2: 55, dur: 0.22, vol: 0.55 });
    tone(a, o, t, { type: 'square', f: 320, f2: 240, dur: 0.06, vol: 0.12 });
    hiss(a, o, t, { type: 'lowpass', f: 900, dur: 0.12, vol: 0.35 });
  },
  bump: (a, t, o) => { tone(a, o, t, { f: 210, f2: 90, dur: 0.12, vol: 0.35 }); hiss(a, o, t, { type: 'lowpass', f: 1200, dur: 0.06, vol: 0.2 }); },
  land: (a, t, o) => { tone(a, o, t, { f: 95, f2: 40, dur: 0.25, vol: 0.5 }); hiss(a, o, t, { type: 'lowpass', f: 400, dur: 0.2, vol: 0.35 }); },
  spring: (a, t, o) => tone(a, o, t, { f: 220, f2: 880, dur: 0.4, vol: 0.25, vib: 40, vibRate: 18 }), // jump pad "boing"
  wisp: (a, t, o) => { bell(a, o, t, N(86), 0.12, 0.6); bell(a, o, t + 0.07, N(93), 0.09, 0.7); },
  rescue: (a, t, o) => { // Batsy's wing flaps
    for (let i = 0; i < 4; i++) hiss(a, o, t + i * 0.11, { type: 'bandpass', f: 700, q: 1.5, dur: 0.08, vol: 0.35 });
    tone(a, o, t, { f: 1400, f2: 2200, dur: 0.12, vol: 0.06 });
  },

  // --- items ---
  pickup: (a, t, o) => { // item crystal: glassy sparkle
    [84, 88, 91, 96].forEach((m, i) => bell(a, o, t + i * 0.035, N(m), 0.13, 0.35));
    hiss(a, o, t, { type: 'highpass', f: 6000, dur: 0.3, vol: 0.08 });
  },
  oil: (a, t, o) => { // glorp splat
    tone(a, o, t, { f: 260, f2: 70, dur: 0.25, vol: 0.4, vib: 30, vibRate: 25 });
    hiss(a, o, t + 0.02, { type: 'lowpass', f: 1400, f2: 300, dur: 0.25, vol: 0.4 });
  },
  slip: (a, t, o) => { // tires squeal + a slide whistle down
    hiss(a, o, t, { type: 'bandpass', f: 2400, f2: 1500, q: 6, dur: 0.7, vol: 0.45, at: 0.02 });
    tone(a, o, t + 0.05, { f: 1300, f2: 300, dur: 0.75, vol: 0.18, vib: 15, vibRate: 9 });
  },
  shield: (a, t, o) => { // bubble wobbling into place
    tone(a, o, t, { f: 300, f2: 900, dur: 0.45, vol: 0.25, vib: 25, vibRate: 12 });
    [0.1, 0.22, 0.3].forEach((d, i) => tone(a, o, t + d, { f: 700 + i * 250, f2: 1400 + i * 300, dur: 0.07, vol: 0.14 }));
  },
  blocked: (a, t, o) => { // bonnng, the shield takes the hit and pops
    bell(a, o, t, 620, 0.3, 0.7);
    hiss(a, o, t + 0.05, { type: 'highpass', f: 3000, dur: 0.15, vol: 0.25 });
    tone(a, o, t + 0.05, { f: 900, f2: 1800, dur: 0.08, vol: 0.18 });
  },
  lasso: (a, t, o) => { // rope whirling, then a whip crack
    for (let i = 0; i < 3; i++) hiss(a, o, t + i * 0.1, { type: 'bandpass', f: 500, f2: 1400, q: 2, dur: 0.1, vol: 0.25, at: 0.04 });
    hiss(a, o, t + 0.32, { type: 'highpass', f: 2500, dur: 0.06, vol: 0.7, at: 0.001 });
    tone(a, o, t + 0.32, { type: 'square', f: 1800, f2: 600, dur: 0.04, vol: 0.12 });
  },
  crack: (a, t, o) => { hiss(a, o, t, { type: 'highpass', f: 2500, dur: 0.06, vol: 0.7, at: 0.001 }); tone(a, o, t, { type: 'square', f: 1800, f2: 600, dur: 0.04, vol: 0.12 }); },
  yanked: (a, t, o) => { // you got lassoed: crack, slide whistle down, boing
    SYNTH.crack(a, t, o);
    tone(a, o, t + 0.04, { f: 1500, f2: 350, dur: 0.5, vol: 0.2 });
    tone(a, o, t + 0.55, { f: 180, f2: 420, dur: 0.3, vol: 0.2, vib: 30, vibRate: 20 });
  },
  swap: (a, t, o) => { // magic warp: two sweeps crossing
    tone(a, o, t, { f: 300, f2: 1500, dur: 0.4, vol: 0.18, vib: 20, vibRate: 14 });
    tone(a, o, t, { f: 1500, f2: 300, dur: 0.4, vol: 0.18, vib: 20, vibRate: 14 });
    [96, 100, 103].forEach((m, i) => bell(a, o, t + 0.3 + i * 0.05, N(m), 0.07, 0.3));
  },
  roar: (a, t, o) => { // cartoon T-rex roar
    const ctx = a.ctx;
    const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.Q.value = 3;
    lp.frequency.setValueAtTime(300, t); lp.frequency.linearRampToValueAtTime(1600, t + 0.25); lp.frequency.exponentialRampToValueAtTime(250, t + 1.1);
    lp.connect(o);
    tone(a, lp, t, { type: 'sawtooth', f: 85, f2: 120, dur: 1.1, vol: 0.5, at: 0.08, curve: 'lin', vib: 18, vibRate: 31 });
    tone(a, lp, t, { type: 'sawtooth', f: 128, f2: 95, dur: 1.0, vol: 0.3, at: 0.1, vib: 12, vibRate: 23 });
    hiss(a, o, t, { type: 'bandpass', f: 700, q: 1, dur: 1.0, vol: 0.25, at: 0.1 });
  },
  rexsteps: (a, t, o) => { // THUD THUD THUD, it's coming for the leader
    for (let i = 0; i < 4; i++) { tone(a, o, t + i * 0.28, { f: 70, f2: 32, dur: 0.25, vol: 0.55 }); hiss(a, o, t + i * 0.28, { type: 'lowpass', f: 250, dur: 0.18, vol: 0.3 }); }
  },
  stomp: (a, t, o) => { // the big squash
    tone(a, o, t, { f: 90, f2: 28, dur: 0.6, vol: 0.8 });
    hiss(a, o, t, { type: 'lowpass', f: 600, f2: 120, dur: 0.6, vol: 0.6 });
    tone(a, o, t + 0.1, { f: 900, f2: 1500, dur: 0.12, vol: 0.15 }); // squeak
  },

  // --- laps and the finish ---
  lap: (a, t, o) => [72, 76, 79].forEach((m, i) => mallet(a, o, t + i * 0.1, N(m), 0.3, 0.4)),
  finallap: (a, t, o) => {
    [74, 74, 77, 81, 86].forEach((m, i) => mallet(a, o, t + [0, 0.12, 0.24, 0.36, 0.5][i], N(m), 0.32, i === 4 ? 0.9 : 0.3));
    bell(a, o, t + 0.5, N(98), 0.1, 1);
  },
  finish: (a, t, o) => { [72, 76, 79, 84].forEach((m, i) => mallet(a, o, t + i * 0.12, N(m), 0.3, 0.6)); },
  win: (a, t, o) => {
    [72, 76, 79, 84].forEach((m, i) => mallet(a, o, t + i * 0.1, N(m), 0.3, 0.5));
    for (const m of [84, 88, 91]) mallet(a, o, t + 0.45, N(m), 0.25, 1.2);
    [96, 100, 103, 108].forEach((m, i) => bell(a, o, t + 0.5 + i * 0.06, N(m), 0.07, 0.6));
  },

  // --- menus ---
  select: (a, t, o) => { tone(a, o, t, { type: 'triangle', f: 880, f2: 990, dur: 0.06, vol: 0.18 }); },
  join: (a, t, o) => { tone(a, o, t, { f: 400, f2: 950, dur: 0.14, vol: 0.3 }); },
  ready: (a, t, o) => { mallet(a, o, t, N(79), 0.3, 0.4); mallet(a, o, t + 0.08, N(84), 0.3, 0.6); },
  back: (a, t, o) => { tone(a, o, t, { f: 700, f2: 300, dur: 0.14, vol: 0.25 }); },
  pause: (a, t, o) => { mallet(a, o, t, N(76), 0.25, 0.3); mallet(a, o, t + 0.08, N(69), 0.25, 0.4); },
  unpause: (a, t, o) => { mallet(a, o, t, N(69), 0.25, 0.3); mallet(a, o, t + 0.08, N(76), 0.25, 0.4); },
  tick: (a, t, o) => { tone(a, o, t, { type: 'triangle', f: 1200, dur: 0.04, vol: 0.15 }); },
};

// Extra made-up sounds played on top of a recording (manifest "withSynth").
const LAYER = {
  slip: (a, t, o) => hiss(a, o, t, { type: 'bandpass', f: 2400, f2: 1500, q: 6, dur: 0.7, vol: 0.4, at: 0.02 }),
  lasso: (a, t, o) => SYNTH.crack(a, t + 0.3, o),
  yanked: (a, t, o) => SYNTH.crack(a, t, o),
  stomp: (a, t, o) => tone(a, o, t, { f: 90, f2: 28, dur: 0.6, vol: 0.7 }),
};

export const SOUND_NAMES = Object.keys(SYNTH);
export { VOICE_LINES };
