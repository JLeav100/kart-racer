// Items and track pickups.
//
// Built so far: Rocket (temporary boost) and Bubble Shield (temporary
// invincibility). Planned by the kids, to add next:
//   - T-Rex Stomp: a dinosaur runs to the race leader and stomps them (slows them, uses kart.stunTime)
//   - Swap: trade places with the racer right in front of you
//   - Lasso: rope the racer in front of you and yank them back behind you
//   - a slippery hazard you drop behind you (our own design)
// Each item is one entry in ITEMS with a use(kart, race) function.

import * as THREE from 'three';
import { flatPiece, canvasTexture } from './track.js';

export const ITEMS = {
  rocket: {
    name: 'Rocket', icon: '🚀',
    use(kart) { kart.giveBoost(1.4); },
  },
  shield: {
    name: 'Bubble Shield', icon: '🛡️',
    use(kart) { kart.shieldTime = 6; kart.events.push('shield'); },
  },
};
const ITEM_IDS = Object.keys(ITEMS);

export function useItem(kart, race) {
  if (!kart.item) return;
  const it = ITEMS[kart.item];
  kart.item = null;
  it.use(kart, race);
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
      let d = kart.trackDist - p.at;
      if (d > this.track.length / 2) d -= this.track.length;
      if (d < -this.track.length / 2) d += this.track.length;
      if (Math.abs(d) < 3 && Math.abs(kart.trackLateral - p.lateral) < 2.4) {
        if (kart.boostTime < 0.6) kart.giveBoost(1.0);
      }
    }
  }
}

// Floating item crystals. Drive through one to get a random item.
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

  update(dt, time, karts, onPick) {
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
        if ((k.x - b.x) ** 2 + (k.z - b.z) ** 2 < 2.2 * 2.2 && Math.abs(k.groundY + k.y - b.y) < 3) {
          b.respawn = 3;
          b.mesh.visible = false;
          if (!k.item) {
            k.item = ITEM_IDS[Math.floor(Math.random() * ITEM_IDS.length)];
            onPick(k);
          }
          break;
        }
      }
    }
  }
}
