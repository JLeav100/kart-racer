// Racers and vehicles. Each one uses its Meshy model (assets/models, see
// models.js) when it loaded, and falls back to the simple placeholder shapes
// in its build function otherwise. All designs are our own.

import * as THREE from 'three';
import { hasModel, modelMesh } from './models.js';

const std = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.55, metalness: 0.1, ...extra });
const basic = (color) => new THREE.MeshBasicMaterial({ color });
const SKIN = '#f1c7a0';

function mesh(geo, mat, x = 0, y = 0, z = 0) {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  return m;
}

function torso(g, color) {
  g.add(mesh(new THREE.CylinderGeometry(0.26, 0.34, 0.6, 10), std(color), 0, 0.3, 0));
}

function eyes(g, y, z, spread, r, color = '#111') {
  const geo = new THREE.SphereGeometry(r, 8, 6);
  g.add(mesh(geo, basic(color), -spread, y, z), mesh(geo, basic(color), spread, y, z));
}

// ---- characters (each builds a driver at the seat; +z is forward) ----

export const CHARACTERS = [
  {
    id: 'robot', name: 'Robot', emoji: '🤖', color: '#9fb4c8', accent: '#ffc93c',
    build(g) {
      torso(g, '#7f93a8');
      g.add(mesh(new THREE.BoxGeometry(0.55, 0.5, 0.5), std('#c4d2de', { metalness: 0.5 }), 0, 0.88, 0));
      const eye = new THREE.BoxGeometry(0.14, 0.08, 0.04);
      g.add(mesh(eye, basic('#38f0ff'), -0.12, 0.92, 0.26), mesh(eye, basic('#38f0ff'), 0.12, 0.92, 0.26));
      g.add(mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.35), std('#333'), 0, 1.3, 0));
      g.add(mesh(new THREE.SphereGeometry(0.07, 8, 6), basic('#ff3b3b'), 0, 1.5, 0));
    },
  },
  {
    id: 'alien', name: 'Alien', emoji: '👽', color: '#6fdc4a', accent: '#b84cff',
    build(g) {
      torso(g, '#b84cff');
      const head = mesh(new THREE.SphereGeometry(0.34, 14, 10), std('#7fe85a'), 0, 0.92, 0);
      head.scale.set(1, 1.2, 1); g.add(head);
      const eye = new THREE.SphereGeometry(0.1, 10, 8);
      const e1 = mesh(eye, basic('#111'), -0.13, 0.98, 0.27); e1.scale.set(1, 1.5, 0.6);
      const e2 = mesh(eye, basic('#111'), 0.13, 0.98, 0.27); e2.scale.set(1, 1.5, 0.6);
      g.add(e1, e2);
      for (const s of [-1, 1]) {
        const a = mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.4), std('#7fe85a'), s * 0.15, 1.38, 0);
        a.rotation.z = -s * 0.4; g.add(a);
        g.add(mesh(new THREE.SphereGeometry(0.07, 8, 6), basic('#e9a4ff'), s * 0.24, 1.56, 0));
      }
    },
  },
  {
    id: 'ghost', name: 'Ghost', emoji: '👻', color: '#e8f0ff', accent: '#7ad7ff',
    build(g) {
      const mat = std('#f4f8ff', { transparent: true, opacity: 0.85, emissive: '#3a4a6a' });
      g.add(mesh(new THREE.ConeGeometry(0.42, 0.8, 12), mat, 0, 0.35, 0));
      g.add(mesh(new THREE.SphereGeometry(0.38, 14, 10), mat, 0, 0.88, 0));
      eyes(g, 0.95, 0.32, 0.12, 0.07);
      const mouth = mesh(new THREE.SphereGeometry(0.06, 8, 6), basic('#111'), 0, 0.78, 0.34);
      mouth.scale.set(1, 1.4, 0.5); g.add(mouth);
    },
  },
  {
    id: 'cowboy', name: 'Cowboy', emoji: '🤠', color: '#b5652b', accent: '#f2d16b',
    build(g) {
      torso(g, '#3d6fb5');
      g.add(mesh(new THREE.SphereGeometry(0.3, 14, 10), std(SKIN), 0, 0.88, 0));
      eyes(g, 0.92, 0.27, 0.1, 0.04);
      g.add(mesh(new THREE.CylinderGeometry(0.33, 0.33, 0.12, 12), std('#d62f2f'), 0, 0.62, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.6, 0.6, 0.05, 18), std('#8a4b1f'), 0, 1.1, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.24, 0.3, 0.32, 14), std('#8a4b1f'), 0, 1.28, 0));
    },
  },
  {
    id: 'cowgirl', name: 'Cowgirl', emoji: '👢', color: '#ff6fae', accent: '#ffffff',
    build(g) {
      torso(g, '#ff6fae');
      g.add(mesh(new THREE.SphereGeometry(0.3, 14, 10), std(SKIN), 0, 0.88, 0));
      eyes(g, 0.92, 0.27, 0.1, 0.04);
      for (const s of [-1, 1]) {
        const b = mesh(new THREE.CylinderGeometry(0.07, 0.05, 0.5, 8), std('#f5c542'), s * 0.28, 0.7, -0.05);
        b.rotation.z = s * 0.2; g.add(b);
      }
      g.add(mesh(new THREE.CylinderGeometry(0.6, 0.6, 0.05, 18), std('#ffffff'), 0, 1.1, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.24, 0.3, 0.32, 14), std('#ffffff'), 0, 1.28, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.305, 0.305, 0.06, 14), std('#ff6fae'), 0, 1.16, 0));
    },
  },
  {
    id: 'frankie', name: 'Frankie', emoji: '⚡', color: '#5f9a55', accent: '#2a2a2a',
    build(g) {
      torso(g, '#2a2a2a');
      g.add(mesh(new THREE.BoxGeometry(0.5, 0.6, 0.48), std('#8cc07a'), 0, 0.92, 0));
      g.add(mesh(new THREE.BoxGeometry(0.54, 0.12, 0.52), std('#1b1b1b'), 0, 1.25, 0));
      eyes(g, 0.98, 0.25, 0.11, 0.05);
      const bolt = new THREE.CylinderGeometry(0.05, 0.05, 0.18, 8); bolt.rotateZ(Math.PI / 2);
      g.add(mesh(bolt, std('#999', { metalness: 0.6 }), -0.32, 0.72, 0), mesh(bolt, std('#999', { metalness: 0.6 }), 0.32, 0.72, 0));
      g.add(mesh(new THREE.BoxGeometry(0.2, 0.02, 0.02), basic('#333'), 0.05, 0.8, 0.25));
    },
  },
  {
    id: 'bride', name: 'Bride', emoji: '👰', color: '#f2f2f2', accent: '#2a2a2a',
    build(g) {
      torso(g, '#f7f7f7');
      g.add(mesh(new THREE.SphereGeometry(0.29, 14, 10), std('#d9e4d4'), 0, 0.88, 0));
      eyes(g, 0.92, 0.26, 0.1, 0.04);
      g.add(mesh(new THREE.CylinderGeometry(0.22, 0.3, 0.85, 12), std('#1d1d1d'), 0, 1.38, -0.05));
      for (const s of [-1, 1]) {
        g.add(mesh(new THREE.BoxGeometry(0.05, 0.8, 0.05), basic('#ffffff'), s * 0.18, 1.4, 0.12));
      }
    },
  },
  {
    id: 'angel', name: 'Angel Girl', emoji: '😇', color: '#fff6d8', accent: '#ffd23d', model: 'angel-girl',
    build(g) {
      g.add(mesh(new THREE.CylinderGeometry(0.24, 0.38, 0.65, 12), std('#ffffff'), 0, 0.32, 0));
      g.add(mesh(new THREE.SphereGeometry(0.29, 14, 10), std(SKIN), 0, 0.88, 0));
      eyes(g, 0.92, 0.26, 0.1, 0.04);
      g.add(mesh(new THREE.SphereGeometry(0.31, 14, 10, 0, Math.PI * 2, 0, Math.PI / 2), std('#f5c542'), 0, 0.92, -0.03));
      const halo = mesh(new THREE.TorusGeometry(0.26, 0.04, 8, 24), basic('#ffe066'), 0, 1.35, 0);
      halo.rotation.x = Math.PI / 2; g.add(halo);
      for (const sd of [-1, 1]) {
        const wing = mesh(new THREE.SphereGeometry(0.4, 12, 8), std('#ffffff', { emissive: '#40402a' }), sd * 0.38, 0.55, -0.3);
        wing.scale.set(0.35, 1.1, 0.8);
        wing.rotation.z = -sd * 0.5;
        g.add(wing);
      }
    },
  },
  {
    id: 'angel-boy', name: 'Angel Boy', emoji: '👼', color: '#dff1ff', accent: '#ffd23d',
    build(g) { CHARACTERS.find((c) => c.id === 'angel').build(g); },
  },
  {
    id: 'chicken', name: 'Chicken', emoji: '🐔', color: '#ffffff', accent: '#ff4d3d',
    build(g) {
      const body = mesh(new THREE.SphereGeometry(0.38, 14, 10), std('#ffffff'), 0, 0.35, 0);
      body.scale.set(1, 1.05, 1.15); g.add(body);
      g.add(mesh(new THREE.SphereGeometry(0.25, 14, 10), std('#ffffff'), 0, 0.88, 0.05));
      eyes(g, 0.94, 0.25, 0.11, 0.04);
      const beak = mesh(new THREE.ConeGeometry(0.08, 0.2, 8), std('#ffa21f'), 0, 0.85, 0.33);
      beak.rotation.x = Math.PI / 2; g.add(beak);
      g.add(mesh(new THREE.SphereGeometry(0.05, 8, 6), std('#ff3b30'), 0, 0.74, 0.28));
      for (const [y, z] of [[1.12, 0.1], [1.15, 0], [1.11, -0.1]]) g.add(mesh(new THREE.SphereGeometry(0.07, 8, 6), std('#ff3b30'), 0, y, z));
      for (const sd of [-1, 1]) {
        const wing = mesh(new THREE.SphereGeometry(0.2, 10, 8), std('#f2f2f2'), sd * 0.36, 0.38, -0.02);
        wing.scale.set(0.4, 0.8, 1.2); g.add(wing);
      }
    },
  },
  {
    id: 'banana', name: 'Banana', emoji: '🍌', color: '#ffe135', accent: '#6b4a1f',
    build(g) {
      // a curved banana standing up in the seat (curve shows from behind), with a face
      const yellow = std('#ffe135');
      const body = mesh(new THREE.TorusGeometry(0.5, 0.19, 12, 24, Math.PI * 0.8), yellow, 0.3, 0.58, 0);
      body.rotation.z = Math.PI * 0.6;
      g.add(body);
      g.add(mesh(new THREE.CylinderGeometry(0.05, 0.07, 0.2, 8), std('#6b4a1f'), 0.17, 1.13, 0));
      g.add(mesh(new THREE.SphereGeometry(0.07, 8, 6), std('#4a3216'), 0.15, 0.08, 0));
      eyes(g, 0.66, 0.17, 0.07, 0.04);
      for (const e of g.children.slice(-2)) e.position.x -= 0.12;
      const smile = mesh(new THREE.TorusGeometry(0.06, 0.014, 6, 12, Math.PI), basic('#3a2a10'), -0.12, 0.56, 0.18);
      smile.rotation.z = Math.PI; g.add(smile);
    },
  },
];

// ---- vehicles ----
// maxSpeed in m/s, accel in m/s², turn in rad/s, grip = how fast sideways
// sliding stops, offroad = top speed multiplier on grass, radius for bumping.

function wheel(r, w) {
  const geo = new THREE.CylinderGeometry(r, r, w, 14);
  geo.rotateZ(Math.PI / 2);
  const m = new THREE.Mesh(geo, std('#1d1d22'));
  const hub = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.45, r * 0.45, w + 0.02, 10).rotateZ(Math.PI / 2), std('#cfcfcf', { metalness: 0.6 }));
  m.add(hub);
  return m;
}

export const VEHICLES = [
  {
    id: 'kart', name: 'Go-Kart', emoji: '🏎️',
    stats: { maxSpeed: 28, accel: 17, turn: 2.25, grip: 9, offroad: 0.5, radius: 1.3, lean: 0.06, hover: 0 },
    build(g, ch) {
      const body = std(ch.color);
      g.add(mesh(new THREE.BoxGeometry(1.5, 0.3, 2.3), body, 0, 0.38, 0));
      g.add(mesh(new THREE.BoxGeometry(1.2, 0.25, 0.6), std(ch.accent), 0, 0.42, 1.25));
      g.add(mesh(new THREE.BoxGeometry(1.7, 0.12, 0.35), std('#222'), 0, 0.75, -1.15));
      const wheels = [];
      for (const [x, z] of [[-0.85, 0.8], [0.85, 0.8], [-0.85, -0.8], [0.85, -0.8]]) {
        const w = wheel(0.34, 0.32); w.position.set(x, 0.34, z); g.add(w); wheels.push(w);
      }
      return { wheels, seat: new THREE.Vector3(0, 0.5, -0.2), exhaust: new THREE.Vector3(0, 0.45, -1.3), sparks: [[-0.85, -0.9], [0.85, -0.9]] };
    },
    model: { length: 3.1, yaw: Math.PI / 2, seat: [0, 0.45, -0.35], exhaust: [0, 0.45, -1.5], sparks: [[-0.85, -1.0], [0.85, -1.0]] },
  },
  {
    id: 'bike', name: 'Motorcycle', emoji: '🏍️',
    stats: { maxSpeed: 28.5, accel: 19, turn: 2.45, grip: 7, offroad: 0.45, radius: 1.0, lean: 0.35, hover: 0 },
    build(g, ch) {
      g.add(mesh(new THREE.BoxGeometry(0.45, 0.45, 1.9), std(ch.color), 0, 0.65, 0));
      g.add(mesh(new THREE.BoxGeometry(0.5, 0.3, 0.5), std(ch.accent), 0, 0.95, 0.75));
      const bar = mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.9, 8), std('#333'), 0, 1.15, 0.6);
      bar.rotation.z = Math.PI / 2; g.add(bar);
      const wheels = [];
      for (const z of [0.95, -0.95]) { const w = wheel(0.45, 0.22); w.position.set(0, 0.45, z); g.add(w); wheels.push(w); }
      return { wheels, seat: new THREE.Vector3(0, 0.85, -0.25), exhaust: new THREE.Vector3(0.25, 0.5, -1.1), sparks: [[0, -1.2]] };
    },
    model: { length: 2.7, yaw: Math.PI / 2, seat: [0, 0.78, -0.2], exhaust: [0.2, 0.5, -1.3], sparks: [[0, -1.3]] },
  },
  {
    id: 'saucer', name: 'Alien Ship', emoji: '🛸',
    stats: { maxSpeed: 29, accel: 15, turn: 2.05, grip: 5, offroad: 0.75, radius: 1.45, lean: 0.2, hover: 0.55 },
    build(g, ch) {
      const disc = mesh(new THREE.CylinderGeometry(1.45, 1.1, 0.35, 24), std('#b8c0cc', { metalness: 0.7, roughness: 0.3 }), 0, 0.3, 0);
      g.add(disc);
      g.add(mesh(new THREE.CylinderGeometry(1.5, 1.5, 0.08, 24), std(ch.color), 0, 0.45, 0));
      const dome = mesh(new THREE.SphereGeometry(0.75, 18, 12, 0, Math.PI * 2, 0, Math.PI / 2),
        new THREE.MeshStandardMaterial({ color: '#9ff3ff', transparent: true, opacity: 0.35, roughness: 0.1 }), 0, 0.45, 0);
      g.add(dome);
      const ring = new THREE.Group();
      for (let i = 0; i < 10; i++) {
        const a = (i / 10) * Math.PI * 2;
        ring.add(mesh(new THREE.SphereGeometry(0.1, 8, 6), basic(i % 2 ? ch.accent : '#fffb8a'), Math.sin(a) * 1.3, 0.3, Math.cos(a) * 1.3));
      }
      g.add(ring);
      return { wheels: [], spin: ring, seat: new THREE.Vector3(0, 0.2, 0), exhaust: new THREE.Vector3(0, 0.3, -1.5), sparks: [[-0.9, -1.0], [0.9, -1.0]], driverScale: 0.85 };
    },
    model: { width: 2.9, yaw: 0, seat: [0, 0.98, 0], exhaust: [0, 0.6, -1.5], sparks: [[-0.9, -1.0], [0.9, -1.0]], driverScale: 0.85, dome: [0.93, 1.08] },
  },
];

// Glowing "P1" style tag floating over human players.
const PLAYER_COLORS = ['#ff4d5e', '#3da5ff', '#45e07a', '#ffd23d'];
export { PLAYER_COLORS };

function tagSprite(text, color) {
  const c = document.createElement('canvas');
  c.width = 128; c.height = 64;
  const g = c.getContext('2d');
  g.fillStyle = color;
  g.beginPath(); g.roundRect(4, 4, 120, 56, 18); g.fill();
  g.fillStyle = '#fff';
  g.font = 'bold 40px "Lilita One", Arial, sans-serif';
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(text, 64, 35);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, depthTest: false, transparent: true }));
  s.scale.set(1.6, 0.8, 1);
  s.renderOrder = 10;
  return s;
}

function radialTexture(inner, outer) {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const g = c.getContext('2d');
  const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
  gr.addColorStop(0, inner); gr.addColorStop(1, outer);
  g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
}
const shadowTex = radialTexture('rgba(0,0,0,0.55)', 'rgba(0,0,0,0)');
const sparkTex = radialTexture('rgba(255,255,255,1)', 'rgba(255,255,255,0)');

// The vehicle's Meshy model, painted in the racer's color.
const domeMat = new THREE.MeshStandardMaterial({ color: '#bff6ff', transparent: true, opacity: 0.28, roughness: 0.05, metalness: 0.2, depthWrite: false });
const lidMat = new THREE.MeshStandardMaterial({ color: '#5b6577', roughness: 0.4, metalness: 0.6 });
function buildVehicleModel(g, vehicle, ch) {
  const c = vehicle.model;
  const tint = new THREE.Color('#ffffff').lerp(new THREE.Color(ch.color), 0.6);
  const m = modelMesh(vehicle.id, { length: c.length, width: c.width, yaw: c.yaw, tint: '#' + tint.getHexString() });
  g.add(m);
  const v3 = (a) => new THREE.Vector3(...a);
  const out = { wheels: [], seat: v3(c.seat), exhaust: v3(c.exhaust), sparks: c.sparks, driverScale: c.driverScale };
  if (c.dome) {
    // a see-through glass dome so you can see who is flying the ship
    const [r, y] = c.dome;
    const dome = new THREE.Mesh(new THREE.SphereGeometry(r, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2), domeMat);
    dome.position.y = y; dome.renderOrder = 2;
    const lid = new THREE.Mesh(new THREE.CylinderGeometry(r + 0.03, r + 0.03, 0.06, 32), lidMat);
    lid.position.y = y - 0.02;
    g.add(lid, dome);
  }
  if (vehicle.id === 'saucer') { out.spin = m.userData.mesh; }
  return out;
}

// How tall the seated (legs-free) driver model is, per character.
const SEATED_HEIGHT = { robot: 1.35, alien: 1.35, ghost: 1.3, cowboy: 1.45, cowgirl: 1.45, frankie: 1.5, bride: 1.45,
  'angel-girl': 1.4, 'angel-boy': 1.4, chicken: 1.25, banana: 1.4 };

// Build the full racer model: vehicle + driver + effects.
export function buildRacer(character, vehicle, playerIndex = -1) {
  const root = new THREE.Group();
  const body = new THREE.Group();
  root.add(body);
  const v = vehicle.model && hasModel(vehicle.id) ? buildVehicleModel(body, vehicle, character) : vehicle.build(body, character);
  const charModel = character.model || character.id;
  let driver;
  if (hasModel(charModel)) {
    driver = modelMesh(charModel, { height: SEATED_HEIGHT[charModel] || 1.25 });
  } else {
    driver = new THREE.Group();
    character.build(driver);
  }
  driver.position.copy(v.seat);
  if (v.driverScale) driver.scale.setScalar(v.driverScale);
  body.add(driver);

  const shadow = new THREE.Mesh(new THREE.PlaneGeometry(3, 3.4).rotateX(-Math.PI / 2),
    new THREE.MeshBasicMaterial({ map: shadowTex, transparent: true, depthWrite: false }));
  shadow.position.y = 0.09;
  root.add(shadow);

  const sparks = v.sparks.map(([x, z]) => {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: sparkTex, color: '#ffffff', transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }));
    s.position.set(x, 0.25, z);
    s.visible = false;
    body.add(s);
    return s;
  });

  const flame = new THREE.Mesh(new THREE.ConeGeometry(0.3, 1.4, 10).rotateX(-Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: '#ffb02e', transparent: true, opacity: 0.85 }));
  flame.position.copy(v.exhaust).add(new THREE.Vector3(0, 0, -0.6));
  flame.visible = false;
  body.add(flame);

  // the Rocket Boost item: a rocket strapped on the back while boosting
  let rocket = null;
  if (hasModel('rocket')) {
    rocket = new THREE.Group();
    const rm = modelMesh('rocket', { height: 1.8, floor: false });
    rm.rotation.x = Math.PI / 2; // nose forward
    rocket.add(rm);
    rocket.position.copy(v.exhaust).add(new THREE.Vector3(0, 0.75, 0.3));
    rocket.visible = false;
    body.add(rocket);
    // the flame comes out of the rocket's tail
    flame.position.copy(rocket.position).add(new THREE.Vector3(0, 0, -0.9 - 0.6));
    flame.geometry.scale(0.6, 0.6, 0.85);
  }

  const shield = new THREE.Mesh(new THREE.SphereGeometry(2, 20, 14),
    new THREE.MeshBasicMaterial({ color: '#7ae8ff', transparent: true, opacity: 0.25, depthWrite: false }));
  shield.position.y = 0.9;
  shield.visible = false;
  root.add(shield);
  if (hasModel('shield')) {
    // the Bubble Shield item's emblem, spinning above the racer's head
    const emblem = modelMesh('shield', { height: 0.7, floor: false });
    emblem.position.y = 1.5;
    shield.add(emblem);
    shield.userData.emblem = emblem;
  }

  let tag = null;
  if (playerIndex >= 0) {
    tag = tagSprite('P' + (playerIndex + 1), PLAYER_COLORS[playerIndex]);
    tag.position.y = 2.8;
    root.add(tag);
  }
  return { root, body, wheels: v.wheels, spin: v.spin || null, sparks, flame, rocket, shield, tag };
}
