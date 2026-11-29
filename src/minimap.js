// The mini map in the bottom corner of each player's screen: the whole track
// seen from above, with a dot for every racer. Your own racer is the big
// arrow with a white ring. Oil slicks and the T-rex show up too.
// The track picture is drawn once per screen size; only the dots move.

import { PLAYER_COLORS } from './roster.js';

export class MiniMap {
  constructor(track) {
    this.track = track;
    const t = track;
    let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity;
    for (let i = 0; i < t.count; i++) {
      const w = t.wallOffsetAt(i);
      minx = Math.min(minx, t.px[i] - w); maxx = Math.max(maxx, t.px[i] + w);
      minz = Math.min(minz, t.pz[i] - w); maxz = Math.max(maxz, t.pz[i] + w);
    }
    this.box = { minx, minz, w: maxx - minx, h: maxz - minz };
    this.aspect = this.box.w / this.box.h;
    this.cache = new Map(); // "w x h" -> pre-drawn track picture
  }

  // Size and place a player's map canvas inside their part of the screen.
  layout(canvas, vp) {
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    let h = vp.h * (vp.h > 500 ? 0.3 : 0.42), w = h * this.aspect;
    const maxW = vp.w * 0.32;
    if (w > maxW) { w = maxW; h = w / this.aspect; }
    w = Math.round(w); h = Math.round(h);
    canvas.style.width = w + 'px';
    canvas.style.height = h + 'px';
    canvas.width = Math.round(w * dpr);
    canvas.height = Math.round(h * dpr);
    canvas._scale = (canvas.width - 16 * dpr) / this.box.w;
    canvas._pad = 8 * dpr;
    canvas._dpr = dpr;
  }

  toMap(canvas, x, z) {
    const s = canvas._scale, p = canvas._pad;
    return [p + (x - this.box.minx) * s, p + (z - this.box.minz) * s];
  }

  background(canvas) {
    const key = canvas.width + 'x' + canvas.height;
    let bg = this.cache.get(key);
    if (bg) return bg;
    bg = document.createElement('canvas');
    bg.width = canvas.width; bg.height = canvas.height;
    const g = bg.getContext('2d');
    const t = this.track, s = canvas._scale, dpr = canvas._dpr;
    g.fillStyle = 'rgba(15, 8, 28, 0.55)';
    g.beginPath(); g.roundRect(0, 0, bg.width, bg.height, 10 * dpr); g.fill();
    // Draw the road in short pieces, lowest first, so bridges and stacked
    // roads are drawn on top of the roads they cross.
    const CH = 12;
    const pieces = [];
    for (let i = 0; i < t.count; i += CH) {
      let y = 0;
      for (let j = 0; j <= CH; j++) y += t.py[t.wrap(i + j)];
      pieces.push({ i, y: y / (CH + 1) });
    }
    pieces.sort((a, b) => a.y - b.y);
    // group into height levels; each level gets its dark edge, then its road
    const levels = [];
    for (const pc of pieces) {
      const lv = levels[levels.length - 1];
      if (lv && pc.y - lv.y0 < 4) lv.list.push(pc); else levels.push({ y0: pc.y, list: [pc] });
    }
    const road = Math.max(3 * dpr, 2 * 6 * s);
    const path = (pc) => {
      g.beginPath();
      for (let j = 0; j <= CH + 1; j++) {
        const k = t.wrap(pc.i + j);
        const [x, y] = this.toMap(canvas, t.px[k], t.pz[k]);
        if (j === 0) g.moveTo(x, y); else g.lineTo(x, y);
      }
    };
    g.lineCap = 'round'; g.lineJoin = 'round';
    for (const lv of levels) {
      g.strokeStyle = 'rgba(0,0,0,0.85)'; g.lineWidth = road + 3 * dpr;
      for (const pc of lv.list) { path(pc); g.stroke(); }
      g.strokeStyle = '#d9cfe8'; g.lineWidth = road;
      for (const pc of lv.list) { path(pc); g.stroke(); }
    }
    // start / finish line
    const p0 = t.pointAt(0, -t.halfWidthAt(0)), p1 = t.pointAt(0, t.halfWidthAt(0));
    const [ax, ay] = this.toMap(canvas, p0.x, p0.z), [bx, by] = this.toMap(canvas, p1.x, p1.z);
    g.strokeStyle = '#000'; g.lineWidth = 4 * dpr; g.lineCap = 'butt';
    g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.stroke();
    g.setLineDash([2 * dpr, 2 * dpr]); g.strokeStyle = '#fff'; g.lineWidth = 4 * dpr;
    g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.stroke();
    g.setLineDash([]);
    this.cache.set(key, bg);
    return bg;
  }

  draw(canvas, me, karts, items) {
    if (!canvas._scale) return;
    const g = canvas.getContext('2d');
    const dpr = canvas._dpr;
    g.clearRect(0, 0, canvas.width, canvas.height);
    g.drawImage(this.background(canvas), 0, 0);

    for (const s of items.slicks) {
      const [x, y] = this.toMap(canvas, s.x, s.z);
      g.fillStyle = '#120a1e'; g.strokeStyle = '#b48cff'; g.lineWidth = 1.5 * dpr;
      g.beginPath(); g.arc(x, y, 3 * dpr, 0, Math.PI * 2); g.fill(); g.stroke();
    }

    const dot = (k, r, fill, ring, ringW) => {
      const [x, y] = this.toMap(canvas, k.x, k.z);
      g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2);
      g.fillStyle = fill; g.fill();
      g.strokeStyle = ring; g.lineWidth = ringW; g.stroke();
    };
    // computer racers first, then the other players, then you on top
    for (const k of karts) if (!k.isHuman) dot(k, 3.5 * dpr, k.character.color, '#000', 1.5 * dpr);
    for (const k of karts) if (k.isHuman && k !== me) dot(k, 5 * dpr, PLAYER_COLORS[k.playerIndex], '#000', 2 * dpr);

    const r = items.rex;
    if (r && r.x !== undefined) {
      const [x, y] = this.toMap(canvas, r.x, r.z);
      g.font = `${Math.round(16 * dpr)}px sans-serif`;
      g.textAlign = 'center'; g.textBaseline = 'middle';
      g.fillText('🦖', x, y);
    }

    // you: an arrow pointing the way you face, inside a white ring
    const [x, y] = this.toMap(canvas, me.x, me.z);
    const R = 9 * dpr;
    g.beginPath(); g.arc(x, y, R, 0, Math.PI * 2);
    g.fillStyle = PLAYER_COLORS[me.playerIndex]; g.fill();
    g.strokeStyle = '#fff'; g.lineWidth = 2.5 * dpr; g.stroke();
    const fx = Math.sin(me.heading), fz = Math.cos(me.heading); // forward on the map
    const rx = -fz, rz = fx;
    g.beginPath();
    g.moveTo(x + fx * R * 0.75, y + fz * R * 0.75);
    g.lineTo(x - fx * R * 0.5 + rx * R * 0.5, y - fz * R * 0.5 + rz * R * 0.5);
    g.lineTo(x - fx * R * 0.5 - rx * R * 0.5, y - fz * R * 0.5 - rz * R * 0.5);
    g.closePath();
    g.fillStyle = '#fff'; g.fill();
  }
}
