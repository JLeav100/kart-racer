// Tiny synthesized sound effects (no sound files needed yet).
// Browsers only allow sound after a click or key press on the page.

export class Sfx {
  constructor() {
    this.ctx = null;
    const unlock = () => {
      if (!this.ctx) {
        try { this.ctx = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) { return; }
        this.master = this.ctx.createGain();
        this.master.gain.value = 0.35;
        this.master.connect(this.ctx.destination);
      }
      if (this.ctx.state === 'suspended') this.ctx.resume();
    };
    window.addEventListener('keydown', unlock);
    window.addEventListener('pointerdown', unlock);
  }

  get ready() { return !!this.ctx && this.ctx.state === 'running'; }

  tone(freq, dur = 0.15, type = 'square', vol = 0.3, slide = 0) {
    if (!this.ready) return;
    const t = this.ctx.currentTime;
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(30, freq + slide), t + dur);
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g).connect(this.master);
    o.start(t);
    o.stop(t + dur + 0.02);
  }

  countdown(n) { this.tone(n > 0 ? 440 : 880, n > 0 ? 0.25 : 0.5, 'square', 0.25); }
  boost() { this.tone(200, 0.4, 'sawtooth', 0.2, 600); }
  spark(tier) { this.tone(500 + tier * 200, 0.08, 'triangle', 0.15); }
  bonk() { this.tone(110, 0.15, 'square', 0.25, -60); }
  pickup() { this.tone(700, 0.08, 'triangle', 0.2); setTimeout(() => this.tone(1050, 0.1, 'triangle', 0.2), 70); }
  lap() { [523, 659, 784].forEach((f, i) => setTimeout(() => this.tone(f, 0.15, 'triangle', 0.25), i * 110)); }
  finish() { [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => this.tone(f, 0.22, 'triangle', 0.3), i * 140)); }
  select() { this.tone(600, 0.05, 'triangle', 0.15); }
  slip() { this.tone(900, 0.5, 'sine', 0.2, -700); }
  stomp() { this.tone(70, 0.5, 'square', 0.35, -30); setTimeout(() => this.tone(55, 0.4, 'sawtooth', 0.25, -20), 90); }
  roar() { this.tone(140, 0.6, 'sawtooth', 0.22, -80); }
  lasso() { this.tone(300, 0.3, 'triangle', 0.18, 500); }
  swap() { [880, 660, 990].forEach((f, i) => setTimeout(() => this.tone(f, 0.1, 'triangle', 0.2), i * 60)); }
  shield() { this.tone(500, 0.3, 'sine', 0.2, 300); }
  join() { this.tone(400, 0.1, 'triangle', 0.2, 400); }
}
