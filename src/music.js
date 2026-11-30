// Music: original songs played live by little synth instruments, so the game has a
// soundtrack before any recorded music exists. If a recorded file is listed in
// audio/manifest.json (for example music/creakwood.mp3), it plays instead.
//
// Songs are written as text: one token per eighth note, 8 per bar.
//   D4  play a note    -  hold the note    r  rest
//   Chords are names like Dm, A7, Bb; "Gm/A7" splits a bar in half.

const NOTE = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const midi = (name) => {
  const m = /^([A-G])(#|b)?(-?\d)$/.exec(name);
  if (!m) return null;
  return 12 * (+m[3] + 1) + NOTE[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0);
};
const hz = (n) => 440 * Math.pow(2, (n - 69) / 12);

function chordNotes(name) {
  const m = /^([A-G])(#|b)?(m7|m|7|maj7|dim)?$/.exec(name);
  if (!m) return null;
  const root = NOTE[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0);
  const q = m[3] || '';
  const iv = { '': [0, 4, 7], m: [0, 3, 7], 7: [0, 4, 7, 10], m7: [0, 3, 7, 10], maj7: [0, 4, 7, 11], dim: [0, 3, 6] }[q];
  return { root, iv };
}

// Place chord tones close to a center note so chords move smoothly.
function voice(ch, center) {
  return ch.iv.slice(0, 3).map((i) => {
    let n = ch.root + i;
    while (n < center - 6) n += 12;
    while (n >= center + 6) n -= 12;
    return n;
  }).sort((a, b) => a - b);
}

function parseLine(text, steps, from, track, extra = {}) {
  const toks = text.replace(/\|/g, ' ').trim().split(/\s+/).filter(Boolean);
  let last = null;
  toks.forEach((tok, i) => {
    const at = from + i;
    if (tok === '-') { if (last) last.len++; return; }
    last = null;
    if (tok === 'r' || tok === '.') return;
    const n = midi(tok);
    if (n === null) return;
    last = { track, notes: [n], len: 1, ...extra };
    steps[at].push(last);
  });
}

// Turn a song description into a list of events per step.
function compile(song) {
  const bars = song.sections.reduce((a, s) => a + s.chords.length, 0);
  const steps = Array.from({ length: bars * 8 }, () => []);
  let bar = 0;
  for (const sec of song.sections) {
    const L = sec.layers;
    sec.chords.forEach((cname, bi) => {
      const halves = cname.split('/').map(chordNotes);
      const at = (bar + bi) * 8;
      const chAt = (s) => halves[halves.length > 1 && s >= 4 ? 1 : 0];
      // bass
      if (L.bass) {
        const pat = L.bass === 'drive' ? [[0, 0], [2, 12], [4, 7], [6, 12]] : L.bass === 'walk' ? [[0, 0], [2, 7], [4, 12], [6, 7]] : [[0, 0], [4, 7]];
        for (const [s, iv] of pat) {
          const ch = chAt(s);
          steps[at + s].push({ track: 'bass', notes: [36 + ch.root + (iv === 7 ? 7 : iv)], len: L.bass === 'oompah' ? 2 : 1 });
        }
      }
      // off-beat chord stabs
      if (L.comp) for (const s of (L.compSteps || [2, 6])) steps[at + s].push({ track: L.comp, notes: voice(chAt(s), L.compCenter || 62), len: 1 });
      // held chords
      if (L.organ) {
        if (halves.length > 1) { steps[at].push({ track: 'organ', notes: voice(halves[0], 57), len: 4 }); steps[at + 4].push({ track: 'organ', notes: voice(halves[1], 57), len: 4 }); }
        else steps[at].push({ track: 'organ', notes: voice(halves[0], 57), len: 8 });
      }
      // twinkly arpeggio
      if (L.bells) {
        for (let s = 0; s < 8; s++) {
          const ch = chAt(s);
          const tones = [0, 1, 2, 1, 0, 1, 2, 1].map((k, i) => ch.root + ch.iv[k] + (i === 2 || i === 6 ? 12 : 0));
          steps[at + s].push({ track: 'bells', notes: [72 + tones[s]], len: 1, vel: s % 2 ? 0.6 : 1 });
        }
      }
      // drums
      if (L.drums) {
        const fill = sec.fill && bi === sec.chords.length - 1;
        const kit = fill ? DRUMS.fill : DRUMS[L.drums];
        kit.forEach((hits, s) => { for (const d of hits) steps[at + s].push({ track: 'drum', drum: d, len: 1 }); });
      }
    });
    if (sec.melody) parseLine(sec.melody, steps, bar * 8, sec.lead || 'lead', { transpose: sec.transpose || 0 });
    if (sec.counter) parseLine(sec.counter, steps, bar * 8, sec.counterLead || 'bells');
    bar += sec.chords.length;
  }
  const loopFrom = song.loopFrom ? song.sections.slice(0, song.loopFrom).reduce((a, s) => a + s.chords.length, 0) * 8 : 0;
  return { ...song, steps, loopFrom };
}

const DRUMS = {
  spooky: [['k'], ['h'], ['x'], ['h'], ['k'], ['h'], ['x'], ['h', 'k']],
  drive: [['k', 'h'], ['h'], ['s', 'h'], ['h', 'k'], ['k', 'h'], ['h'], ['s', 'h'], ['h']],
  tick: [['h'], [], ['x'], [], ['h'], [], ['x'], []],
  fill: [['k', 'h'], ['h'], ['s'], ['h'], ['t1'], ['t1'], ['t2'], ['t3']],
};

// ---------- the songs (written for Leavitt Lanes) ----------
const SONGS = {
  // Creakwood Manor: a bouncy spooky-fun waltz-y swing in D minor.
  creakwood: {
    tempo: 150, swing: 0.17, loop: true, loopFrom: 1,
    sections: [
      { chords: ['Dm', 'Dm'], layers: { bass: 'oompah', organ: true, drums: 'tick' } },
      {
        chords: ['Dm', 'Dm', 'Gm', 'A7', 'Dm', 'Bb', 'Gm/A7', 'Dm'],
        layers: { bass: 'oompah', comp: 'pluck', drums: 'spooky' }, lead: 'theremin',
        melody: 'D4 - F4 - A4 - - G4 | F4 - E4 - D4 - - - | G4 - Bb4 - D5 - Bb4 - | C#5 - - - A4 - - - | D4 - F4 - A4 - D5 - | C5 - Bb4 - A4 - F4 - | G4 - Bb4 - A4 - C#5 - | D5 - - - r - E4 F4',
      },
      {
        chords: ['Bb', 'F', 'Gm', 'Dm', 'Bb', 'F', 'Gm', 'A7'], fill: true,
        layers: { bass: 'walk', comp: 'pluck', drums: 'spooky' }, lead: 'theremin',
        melody: 'F4 - D4 - F4 - Bb4 - | A4 - - - F4 - C4 - | Bb3 - D4 - G4 - Bb4 - | A4 - - - F4 - D4 - | D4 F4 Bb4 F4 D5 - Bb4 - | C5 - A4 - F4 - A4 - | G4 - Bb4 - D5 - Bb4 G4 | A4 - - - C#4 - E4 G4',
      },
      {
        chords: ['Dm', 'Dm', 'Gm', 'A7', 'Dm', 'Bb', 'Gm/A7', 'Dm'],
        layers: { bass: 'oompah', comp: 'pluck', bells: true, drums: 'spooky' }, lead: 'pluckLead', transpose: 12,
        melody: 'D4 - F4 - A4 - - G4 | F4 - E4 - D4 - - - | G4 - Bb4 - D5 - Bb4 - | C#5 - - - A4 - - - | D4 - F4 - A4 - D5 - | C5 - Bb4 - A4 - F4 - | G4 - Bb4 - A4 - C#5 - | D5 - - - r - - -',
      },
      {
        chords: ['Gm', 'Gm', 'Dm', 'Dm', 'Bb', 'A7', 'Dm', 'A7'], fill: true,
        layers: { bass: 'oompah', organ: true, bells: true, drums: 'tick' }, lead: 'theremin',
        melody: 'G4 - - - - - Bb4 - | D5 - - - - - - - | F4 - - - - - A4 - | D5 - - - - - - - | Bb4 - - - D5 - F5 - | E5 - - - C#5 - - - | D5 - - - A4 - F4 - | E4 - - - C#4 - - -',
      },
    ],
  },

  // Menu: a sunny, bouncy tune in F major.
  menu: {
    tempo: 122, swing: 0.06, loop: true,
    sections: [
      {
        chords: ['F', 'Dm', 'Bb', 'C', 'F', 'Dm', 'Bb', 'C'],
        layers: { bass: 'drive', comp: 'keys', compSteps: [2, 5, 6], drums: 'drive' }, lead: 'mallet',
        melody: 'C5 - F5 - A5 - G5 F5 | A5 - - - D5 - F5 - | Bb5 - A5 - G5 - F5 - | G5 - - - E5 - C5 - | C5 - F5 - A5 - C6 - | D6 - C6 - A5 - F5 - | G5 - A5 - Bb5 - G5 - | C6 - - - r - - -',
      },
      {
        chords: ['Bb', 'C', 'Am', 'Dm', 'Bb', 'C', 'F', 'C7'], fill: true,
        layers: { bass: 'drive', comp: 'keys', compSteps: [2, 5, 6], bells: true, drums: 'drive' }, lead: 'mallet',
        melody: 'D6 - C6 - Bb5 - A5 - | G5 - E5 - C5 - E5 - | A5 - C6 - E6 - C6 - | D6 - - - A5 - F5 - | Bb5 - D6 - F6 - D6 - | C6 - G5 - E5 - G5 - | F5 - A5 - C6 - A5 - | G5 - - - Bb5 - E5 -',
      },
    ],
  },

  // Podium fanfare after a race, then the menu song comes back.
  podium: {
    tempo: 116, swing: 0, loop: false,
    sections: [
      {
        chords: ['F', 'Bb/C', 'F', 'F'],
        layers: { bass: 'oompah', comp: 'keys', compSteps: [0, 2, 4, 6], drums: 'drive', bells: true }, fill: false, lead: 'mallet',
        melody: 'C5 - F5 - A5 - C6 - | D6 - - - E6 - - - | F6 - - - - - - - | r - - - - - - -',
      },
    ],
  },
};
const COMPILED = {};
const getSong = (name) => COMPILED[name] || (SONGS[name] && (COMPILED[name] = compile(SONGS[name])));

// ---------- instruments ----------
function env(ctx, g, t, a, peak, dur, rel) {
  g.gain.setValueAtTime(0.0001, t);
  g.gain.linearRampToValueAtTime(peak, t + a);
  g.gain.setValueAtTime(peak, t + Math.max(a, dur));
  g.gain.exponentialRampToValueAtTime(0.0001, t + Math.max(a, dur) + rel);
  return t + Math.max(a, dur) + rel + 0.05;
}

function playNote(ctx, out, noise, inst, t, n, dur, vel) {
  const f = hz(n);
  const g = ctx.createGain();
  g.connect(out);
  const oscs = [];
  const osc = (type, freq, gain = 1, dest = g) => {
    const o = ctx.createOscillator(); o.type = type; o.frequency.setValueAtTime(freq, t);
    if (gain !== 1) { const gg = ctx.createGain(); gg.gain.value = gain; o.connect(gg).connect(dest); } else o.connect(dest);
    oscs.push(o); return o;
  };
  let end;
  switch (inst) {
    case 'pluck': case 'pluckLead': { // harpsichord-ish
      const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.Q.value = 1;
      lp.frequency.setValueAtTime(f * 8, t); lp.frequency.exponentialRampToValueAtTime(f * 2, t + 0.25);
      lp.connect(g);
      osc('sawtooth', f, 0.6, lp); osc('square', f * 2, 0.25, lp);
      end = env(ctx, g, t, 0.003, (inst === 'pluck' ? 0.07 : 0.11) * vel, 0.02, inst === 'pluck' ? 0.22 : Math.max(0.3, dur));
      break;
    }
    case 'theremin': { // spooky wobbly lead
      const o = osc('sine', f * 0.97); o.frequency.exponentialRampToValueAtTime(f, t + 0.06);
      const o2 = osc('triangle', f, 0.25);
      const lfo = ctx.createOscillator(); lfo.frequency.value = 5.5;
      const d = ctx.createGain(); d.gain.setValueAtTime(0, t); d.gain.linearRampToValueAtTime(f * 0.018, t + 0.25);
      lfo.connect(d); d.connect(o.frequency); d.connect(o2.frequency); oscs.push(lfo);
      end = env(ctx, g, t, 0.05, 0.13 * vel, dur, 0.18);
      break;
    }
    case 'organ': {
      for (const [m, a] of [[1, 1], [2, 0.5], [4, 0.2]]) osc('sine', f * m, a);
      end = env(ctx, g, t, 0.25, 0.028 * vel, dur, 0.3);
      break;
    }
    case 'bass': {
      const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 700; lp.connect(g);
      osc('triangle', f, 1, lp); osc('sine', f, 0.8, lp); osc('square', f, 0.12, lp);
      end = env(ctx, g, t, 0.005, 0.2 * vel, dur * 0.8, 0.08);
      break;
    }
    case 'bells': {
      osc('sine', f, 1); osc('sine', f * 2.76, 0.18); osc('sine', f * 5.4, 0.06);
      end = env(ctx, g, t, 0.002, 0.045 * vel, 0.01, 0.9);
      break;
    }
    case 'mallet': { // marimba-ish
      osc('sine', f, 1); osc('sine', f * 4, 0.22); osc('triangle', f * 2, 0.12);
      end = env(ctx, g, t, 0.003, 0.14 * vel, 0.02, Math.max(0.35, Math.min(0.9, dur)));
      break;
    }
    case 'keys': {
      const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = f * 3; lp.connect(g);
      osc('square', f, 0.5, lp); osc('triangle', f, 1, lp);
      end = env(ctx, g, t, 0.004, 0.035 * vel, 0.04, 0.16);
      break;
    }
    default: return;
  }
  for (const o of oscs) { o.start(t); o.stop(end); }
}

function playDrum(ctx, out, noise, d, t, vel = 1) {
  const g = ctx.createGain(); g.connect(out);
  const hit = (type, freq, q) => {
    const s = ctx.createBufferSource(); s.buffer = noise; s.loopStart = Math.random();
    const f = ctx.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
    s.connect(f).connect(g); s.start(t, Math.random() * 1.5); return s;
  };
  if (d === 'k') {
    const o = ctx.createOscillator(); o.frequency.setValueAtTime(140, t); o.frequency.exponentialRampToValueAtTime(42, t + 0.18);
    o.connect(g); o.start(t); o.stop(t + 0.3);
    env(ctx, g, t, 0.002, 0.42 * vel, 0.01, 0.22);
  } else if (d === 'h') {
    const s = hit('highpass', 7500, 0.7); s.stop(t + 0.08);
    env(ctx, g, t, 0.001, 0.05 * vel, 0.005, 0.04);
  } else if (d === 's' || d === 'x') {
    const s = hit('bandpass', d === 's' ? 1900 : 1300, d === 's' ? 0.8 : 2); s.stop(t + 0.2);
    if (d === 's') { const o = ctx.createOscillator(); o.frequency.value = 190; o.connect(g); o.start(t); o.stop(t + 0.08); }
    env(ctx, g, t, 0.001, (d === 's' ? 0.22 : 0.2) * vel, 0.005, d === 's' ? 0.13 : 0.07);
  } else if (d[0] === 't') {
    const f0 = { t1: 220, t2: 170, t3: 120 }[d];
    const o = ctx.createOscillator(); o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f0 * 0.55, t + 0.2);
    o.connect(g); o.start(t); o.stop(t + 0.3);
    env(ctx, g, t, 0.002, 0.3 * vel, 0.01, 0.2);
  }
}

// ---------- the player ----------
export class MusicPlayer {
  constructor(ctx, out, noise, getBuffer) {
    this.ctx = ctx; this.out = out; this.noise = noise; this.getBuffer = getBuffer;
    this.name = null; this.tempoMul = 1; this.timer = null; this.gain = null; this.src = null;
  }

  play(name, { onEnd, fadeIn = 0.4, force = false } = {}) {
    if (this.name === name && !onEnd && !force) return;
    this.stop(0.6);
    this.name = name;
    this.tempoMul = 1;
    const ctx = this.ctx;
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.0001, ctx.currentTime);
    g.gain.exponentialRampToValueAtTime(1, ctx.currentTime + fadeIn);
    g.connect(this.out);
    this.gain = g;
    this.onEnd = onEnd;

    // a recorded song wins over the built-in one
    const buf = this.getBuffer && this.getBuffer(name);
    if (buf) {
      const s = ctx.createBufferSource(); s.buffer = buf;
      s.loop = name !== 'podium';
      s.connect(g); s.start();
      if (!s.loop) s.onended = () => { if (this.src === s && this.onEnd) this.onEnd(); };
      this.src = s;
      return;
    }
    const song = getSong(name);
    if (!song) return;
    this.song = song;
    this.step = 0;
    this.nextTime = ctx.currentTime + 0.08;
    const tick = () => this.schedule();
    this.timer = setInterval(tick, 25);
    tick();
  }

  setTempo(mul) {
    this.tempoMul = mul;
    if (this.src) this.src.playbackRate.setTargetAtTime(mul > 1 ? 1.06 : 1, this.ctx.currentTime, 0.3);
  }

  schedule() {
    const { ctx, song } = this;
    if (!song || !this.gain) return;
    const stepDur = 60 / (song.tempo * this.tempoMul) / 2;
    while (this.nextTime < ctx.currentTime + 0.15) {
      if (this.step >= song.steps.length) {
        if (song.loop) this.step = song.loopFrom;
        else {
          const cb = this.onEnd;
          clearInterval(this.timer); this.timer = null; this.song = null;
          if (cb) setTimeout(cb, (this.nextTime - ctx.currentTime) * 1000 + 600);
          return;
        }
      }
      const swing = this.step % 2 ? song.swing * stepDur : 0;
      const t = this.nextTime + swing;
      for (const ev of song.steps[this.step]) {
        if (ev.track === 'drum') playDrum(ctx, this.gain, this.noise, ev.drum, t);
        else {
          const inst = ev.track === 'lead' ? 'mallet' : ev.track;
          for (const n of ev.notes) playNote(ctx, this.gain, this.noise, inst, t, n + (ev.transpose || 0), ev.len * stepDur, ev.vel || 1);
        }
      }
      this.nextTime += stepDur;
      this.step++;
    }
  }

  stop(fade = 0.5) {
    if (this.timer) { clearInterval(this.timer); this.timer = null; }
    const g = this.gain, s = this.src, t = this.ctx.currentTime;
    if (g) {
      g.gain.cancelScheduledValues(t);
      g.gain.setValueAtTime(Math.max(0.0001, g.gain.value), t);
      g.gain.exponentialRampToValueAtTime(0.0001, t + fade);
      setTimeout(() => { try { g.disconnect(); } catch (e) { /* gone */ } if (s) try { s.stop(); } catch (e) { /* gone */ } }, fade * 1000 + 300);
    }
    this.gain = null; this.src = null; this.song = null; this.name = null; this.onEnd = null;
  }
}

export const SONG_NAMES = Object.keys(SONGS);
