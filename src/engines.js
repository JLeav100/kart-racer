// Engine sounds, made live so the pitch follows each racer's speed.
// Every ride has its own voice:
//   Go-Kart     - a buzzy little lawnmower putt
//   Motorcycle  - a revving whine that shifts up through four gears
//   Alien Ship  - a warbling sci-fi hum
// A "full" voice (your own ride) also has tire skid, boost roar and bumpy-grass rumble.
// A "simple" voice is used for the other racers near you.

const VOICES = {
  kart: { recBase: 118, sample: 1.3, synthMix: 0.35, lo: 46, hi: 150, gears: 1, wave: 'sawtooth', sub: 'square', subRatio: 0.5, cutLo: 320, cutHi: 1800, putt: 0.6, puttRatio: 0.5, vib: 0, vol: 0.2, skid: 1500 },
  bike: { recBase: 175, sample: 1.1, synthMix: 0.35, lo: 68, hi: 210, gears: 4, wave: 'sawtooth', sub: 'sawtooth', subRatio: 2.004, cutLo: 520, cutHi: 3000, putt: 0.35, puttRatio: 0.25, vib: 0, vol: 0.15, skid: 1700 },
  saucer: { lo: 170, hi: 400, gears: 1, wave: 'sine', sub: 'triangle', subRatio: 1.498, cutLo: 900, cutHi: 2600, putt: 0, puttRatio: 0, vib: 9, vol: 0.13, skid: 3200 },
};

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

export class EngineVoice {
  constructor(ctx, dest, vehicleId, noiseBuffer, full = true, sample = null) {
    const v = VOICES[vehicleId] || VOICES.kart;
    this.ctx = ctx; this.v = v; this.full = full;
    const t = ctx.currentTime;
    this.out = ctx.createGain(); this.out.gain.value = 0;
    this.pan = ctx.createStereoPanner ? ctx.createStereoPanner() : null;
    if (this.pan) { this.out.connect(this.pan); this.pan.connect(dest); } else this.out.connect(dest);

    // the motor: two oscillators -> tone filter -> "putt" wobble
    this.filter = ctx.createBiquadFilter(); this.filter.type = 'lowpass'; this.filter.Q.value = 2.5;
    this.am = ctx.createGain(); this.am.gain.value = 1 - v.putt;
    this.filter.connect(this.am).connect(this.out);
    this.osc = ctx.createOscillator(); this.osc.type = v.wave;
    this.sub = ctx.createOscillator(); this.sub.type = v.sub;
    const subGain = ctx.createGain(); subGain.gain.value = 0.55;
    this.osc.connect(this.filter); this.sub.connect(subGain).connect(this.filter);
    this.nodes = [this.osc, this.sub];
    // a recorded engine, sped up and slowed down with your speed (the alien ship stays electronic)
    if (sample && v.sample) {
      this.rec = ctx.createBufferSource(); this.rec.buffer = sample; this.rec.loop = true;
      this.recGain = ctx.createGain(); this.recGain.gain.value = v.sample;
      this.rec.connect(this.recGain).connect(this.out);
      this.nodes.push(this.rec);
      this.am.gain.value *= v.synthMix; // the made-up motor stays underneath for character
      this.synthMix = v.synthMix;
    }
    if (v.putt > 0) {
      this.lfo = ctx.createOscillator(); this.lfo.type = 'sine';
      const depth = ctx.createGain(); depth.gain.value = v.putt * (this.synthMix || 1);
      this.lfo.connect(depth).connect(this.am.gain);
      this.nodes.push(this.lfo);
    }
    if (v.vib > 0) {
      this.vib = ctx.createOscillator(); this.vib.frequency.value = 6.5;
      const depth = ctx.createGain(); depth.gain.value = v.vib;
      this.vib.connect(depth); depth.connect(this.osc.frequency); depth.connect(this.sub.frequency);
      this.nodes.push(this.vib);
    }

    if (full && noiseBuffer) {
      const layer = (type, freq, q) => {
        const src = ctx.createBufferSource(); src.buffer = noiseBuffer; src.loop = true;
        src.loopStart = Math.random(); // so layers don't line up
        const f = ctx.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
        const g = ctx.createGain(); g.gain.value = 0;
        src.connect(f).connect(g).connect(this.out);
        this.nodes.push(src);
        return { g, f };
      };
      this.skid = layer('bandpass', v.skid, 4);
      this.boost = layer('highpass', 1800, 0.7);
      this.rumble = layer('lowpass', 220, 1);
    }
    for (const n of this.nodes) n.start(t);
    this.level = 0;
  }

  // s = { speed, max, gas, drifting, boosting, offroad, air, gain, pan }
  update(s) {
    const { ctx, v } = this;
    const t = ctx.currentTime;
    const frac = clamp(Math.abs(s.speed) / Math.max(1, s.max), 0, 1.35);
    let rpm, mul = 1;
    if (v.gears > 1) {
      const g = Math.min(v.gears - 1, Math.floor(Math.min(frac, 0.999) * v.gears));
      const within = frac * v.gears - g;
      rpm = g === v.gears - 1 ? 0.3 + 0.7 * Math.min(1.4, within) : 0.3 + 0.7 * within;
      mul = 1 + g * 0.1;
      if (frac < 0.03) rpm = 0;
    } else rpm = frac;
    // revving at the start line (or with the wheels off the ground)
    if (s.gas > 0.1 && frac < 0.25) rpm = Math.max(rpm, 0.35 + 0.15 * Math.sin(t * 9));
    if (s.air) rpm += 0.15;
    if (s.boosting) rpm += 0.15;
    const f = (v.lo + (v.hi - v.lo) * rpm) * mul;
    this.osc.frequency.setTargetAtTime(f, t, 0.06);
    if (this.rec) this.rec.playbackRate.setTargetAtTime(Math.max(0.4, Math.min(2, f / v.recBase)), t, 0.06);
    this.sub.frequency.setTargetAtTime(f * v.subRatio, t, 0.06);
    if (this.lfo) this.lfo.frequency.setTargetAtTime(f * v.puttRatio, t, 0.06);
    const load = Math.max(s.gas, frac * 0.7);
    this.filter.frequency.setTargetAtTime(v.cutLo + (v.cutHi - v.cutLo) * (0.35 * rpm + 0.65 * load), t, 0.08);
    const vol = v.vol * (0.5 + 0.5 * load) * s.gain;
    this.out.gain.setTargetAtTime(vol, t, 0.08);
    if (this.pan && s.pan !== undefined) this.pan.pan.setTargetAtTime(clamp(s.pan, -1, 1), t, 0.1);
    if (this.skid) {
      const skidOn = s.drifting && !s.air && frac > 0.3;
      this.skid.g.gain.setTargetAtTime(skidOn ? 0.5 : 0, t, skidOn ? 0.04 : 0.1);
      this.skid.f.frequency.setTargetAtTime(v.skid * (0.9 + 0.2 * Math.sin(t * 13)), t, 0.03);
      this.boost.g.gain.setTargetAtTime(s.boosting ? 0.45 : 0, t, s.boosting ? 0.03 : 0.25);
      const bumpy = s.offroad && !s.air && frac > 0.15;
      this.rumble.g.gain.setTargetAtTime(bumpy ? 1.6 * Math.min(1, frac) : 0, t, 0.08);
    }
  }

  silence() { this.out.gain.setTargetAtTime(0, this.ctx.currentTime, 0.05); }

  stop() {
    const t = this.ctx.currentTime;
    this.out.gain.cancelScheduledValues(t);
    this.out.gain.setTargetAtTime(0, t, 0.12);
    for (const n of this.nodes) { try { n.stop(t + 0.6); } catch (e) { /* already stopped */ } }
    setTimeout(() => { try { (this.pan || this.out).disconnect(); } catch (e) { /* gone */ } }, 800);
  }
}
