// Track: "Creakwood Manor" (haunted house). Uses the Meshy models (see
// src/models.js) where they loaded, and simple shapes otherwise.
// Full design: docs/tracks/haunted-house.md
//
// A lap: Moonrise Gate -> Pumpkin Patch Rollers -> Grinning Door & Musical
// Chairs Ballroom -> Peekaboo Gallery -> Cuckoo Tower Corkscrew -> Rocking
// Attic -> Rooftop Ridge & the Big Leap -> Banister Slide (over the start) ->
// Popping Graves -> Wisp Bog -> Lantern Lane.
//
// Points are [x, z, height, width] in meters, driven in order; the first is the start line.
// All other positions are "d" = meters along the track from the start line.

import { hasModel, modelMesh, modelForInstancing } from '../models.js';

const LAPS = 3;

export default {
  id: 'creakwood-manor',
  name: 'Creakwood Manor',
  music: 'creakwood',
  seed: 31,
  laps: LAPS,
  width: 16,
  shoulder: 5,
  points: [
    [0, 0, 0, 16],            // P0  start line, heading +x (Moonrise Gate)
    [60, 0, 0, 16],
    [115, 2, 0, 16],          // Pumpkin Patch Rollers
    [155, 20, 1.5, 18],
    [172, 55, 3.5, 18],
    [160, 90, 1, 18],
    [172, 125, 3, 18],
    [165, 155, 3, 16],        // porch
    [140, 172, 3, 12],        // the Grinning Door
    [110, 178, 3, 24],        // Musical Chairs Ballroom
    [80, 172, 3, 24],
    [55, 178, 3, 20],
    [30, 183, 3, 11],         // Peekaboo Gallery
    [8, 178, 3, 11],
    [-50, 182, 3, 14],        // Cuckoo Tower Corkscrew (center -50, 212, radius 30)
    [-71.2, 190.8, 4.5, 14],
    [-80, 212, 6, 14],
    [-71.2, 233.2, 7.5, 14],
    [-50, 242, 9, 14],
    [-28.8, 233.2, 10.5, 14],
    [-20, 212, 12, 14],
    [-28.8, 190.8, 13.5, 14],
    [-50, 182, 15, 14],
    [-71.2, 190.8, 16.5, 14],
    [-80, 212, 18, 14],
    [-71.2, 233.2, 19.5, 14],
    [-50, 242, 21, 14],       // Rocking Attic
    [-20, 243, 21, 14],
    [5, 240, 21, 14],
    [30, 225, 21, 14],        // out onto the roof
    [38, 200, 21, 12],        // Rooftop Ridge
    [38, 175, 21, 12],
    [38, 160, 21.5, 12],      // the lip of the Big Leap
    [40, 140, 17, 16],        // landing: Banister Slide
    [55, 105, 15.5, 16],
    [65, 70, 13.5, 16],
    [55, 35, 11, 16],
    [45, 5, 9.5, 16],         // Banister Bridge over the start straight
    [42, -25, 8.5, 16],
    [30, -65, 4, 16],         // Popping Graves
    [-5, -108, 0, 16],
    [-45, -122, 0, 16],       // Wisp Bog
    [-85, -152, 0, 16],
    [-135, -155, 0, 16],
    [-172, -118, 0, 16],
    [-176, -65, 0, 16],       // Lantern Lane
    [-140, -18, 0, 16],
    [-90, -2, 0, 16],
    [-40, 0, 0, 16],
  ],

  // ---- zones (d ranges) ----
  interiors: [
    { from: 330, to: 430, roofH: 10, wallH: 10, shoulder: 2, style: 'ballroomRoom' },
    { from: 430, to: 529, roofH: 7, wallH: 7, shoulder: 2, style: 'galleryRoom' },
    { from: 815, to: 890, roofH: 6, wallH: 6, shoulder: 2, style: 'atticRoom' },
  ],
  surfaces: [
    { from: 300, to: 430, style: 'ballroom' },
    { from: 430, to: 529, style: 'gallery' },
    { from: 529, to: 811, style: 'tower' },
    { from: 811, to: 895, style: 'attic' },
    { from: 895, to: 985, style: 'roof' },
    { from: 985, to: 1105, style: 'banister' },
    { from: 1105, to: 1155, style: 'bridge' },
    { from: 1155, to: 1200, style: 'banister' },
  ],
  bank: [
    { from: 529, to: 811, deg: 6 },
    { from: 1035, to: 1082, deg: 10 },
    { from: 1300, to: 1490, deg: 6 },
  ],
  rocking: { from: 818, to: 862, deg: 8, period: 6 },
  gaps: [{ from: 963, to: 979, respawnAt: 992 }],
  ramps: [{ at: 962, minSpeed: 25, vy: 4.5 }],
  noBrake: [{ from: 935, to: 963 }],
  safeBands: [
    { from: 135, to: 300, half: 2.4, c: 0 },          // hopping pumpkins
    { from: 352, to: 424, half: 2.9, c: 0 },          // musical chairs
    { from: 1205, to: 1295, half: 2.5, c: [[1208, 0], [1222, 3], [1249, 3], [1255, -3], [1286, -3], [1295, 0]] }, // popping graves
  ],

  boostPads: [
    { at: 250, lateral: 0 },
    { at: 398, lateral: 0 },
    { at: 600, lateral: -4 },
    { at: 720, lateral: -4 },
    { at: 948, lateral: 0 },
    { at: 1075, lateral: -3 },
    { at: 1610, lateral: 0 },
  ],
  itemRows: [200, 470, 690, 1010, 1540],
  wisps: [1380, 1386, 1392, 1398, 1404].map((at) => ({ at, lateral: -4 })),

  // ---- moving hazards ----
  hazards: [
    {
      name: 'pumpkin', type: 'hopper', r: 1.6, slow: 0.75, push: 3, period: 1.6, height: 2.8, solidBelow: 0.9,
      items: [[150, 5.5], [172, -5.5], [222, 5.5], [240, -5.5], [268, 5.5], [290, -5.5]].map(([at, lateral], i) => ({ at, lateral, phase: 0.4 * i })),
      build(THREE) {
        const g = new THREE.Group();
        if (hasModel('jack-o-lantern')) { g.add(modelMesh('jack-o-lantern', { height: 3.4 })); return g; }
        const body = new THREE.Mesh(new THREE.SphereGeometry(1.6, 12, 9), new THREE.MeshLambertMaterial({ color: '#ff7a1a', emissive: '#5a1f00' }));
        body.scale.set(1.1, 0.9, 1.1); body.position.y = 1.45;
        const stem = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.25, 0.6, 6), new THREE.MeshLambertMaterial({ color: '#3d6b2a' }));
        stem.position.y = 2.9;
        const face = new THREE.MeshBasicMaterial({ color: '#ffe14a' });
        for (const s of [-1, 1]) {
          const e = new THREE.Mesh(new THREE.ConeGeometry(0.28, 0.4, 3), face);
          e.position.set(s * 0.55, 1.8, 1.62); e.rotation.x = Math.PI / 2; g.add(e);
        }
        const mouth = new THREE.Mesh(new THREE.BoxGeometry(1.2, 0.25, 0.2), face); mouth.position.set(0, 1.1, 1.6);
        g.add(body, stem, mouth);
        return g;
      },
    },
    {
      name: 'chair', type: 'orbiter', r: 1.6, slow: 0.7, push: 4, period: 5, radius: 2, every: 8, pause: 1,
      items: [[366, -8], [378, 8], [390, -8], [402, 8], [414, -8, 1.5]].map(([at, lateral, radius], i) => ({ at, lateral, radius, dir: i % 2 ? -1 : 1, phase: i * 1.3 })),
      build(THREE, i) {
        const g = new THREE.Group();
        if (hasModel('armchair')) { g.add(modelMesh('armchair', { height: 3.6 })); return g; }
        const color = ['#8a2a4a', '#2a5a8a', '#6a3a8a', '#2a7a5a', '#8a5a2a'][i % 5];
        const m = new THREE.MeshLambertMaterial({ color });
        const seat = new THREE.Mesh(new THREE.BoxGeometry(2.6, 1.0, 2.4), m); seat.position.y = 0.9;
        const back = new THREE.Mesh(new THREE.BoxGeometry(2.6, 3.2, 0.5), m); back.position.set(0, 2.2, -1.0);
        const armM = new THREE.MeshLambertMaterial({ color: '#d8b46a' });
        for (const s of [-1, 1]) {
          const arm = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.6, 2.4), armM); arm.position.set(s * 1.3, 1.6, 0); g.add(arm);
          const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.15, 0.5, 6), armM); leg.position.set(s * 1.1, 0.2, 0.9); g.add(leg);
        }
        const eyes = new THREE.MeshBasicMaterial({ color: '#fff6b0' });
        for (const s of [-1, 1]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.22, 8, 6), eyes); e.position.set(s * 0.6, 3.0, -0.72); g.add(e); }
        g.add(seat, back);
        return g;
      },
    },
    {
      name: 'grave', type: 'popper', r: 1.3, slow: 0.65, push: 4, up: 0.4, hold: 1.2, down: 0.4, rest: 1.2, height: 2.2,
      items: [[1228, -2.5], [1228, -6.5], [1237, -2.5], [1246, -2.5], [1246, -6.5], [1264, 2.5], [1264, 6.5], [1273, 2.5], [1282, 2.5], [1282, 6.5]]
        .map(([at, lateral]) => ({ at, lateral, phase: (at - 1228) * 0.05 })),
      build(THREE) {
        const g = new THREE.Group();
        if (hasModel('popping-grave')) { g.add(modelMesh('popping-grave', { height: 2.4, yaw: Math.PI })); return g; }
        const stone = new THREE.MeshLambertMaterial({ color: '#9a96a8' });
        const slab = new THREE.Mesh(new THREE.BoxGeometry(2.4, 1.7, 0.8), stone); slab.position.y = 0.85;
        const top = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 1.2, 0.8, 12, 1, false, 0, Math.PI), stone);
        top.rotation.z = Math.PI / 2; top.rotation.y = Math.PI / 2; top.position.y = 1.7;
        top.rotation.set(Math.PI / 2, 0, Math.PI / 2);
        const glow = new THREE.MeshBasicMaterial({ color: '#7dff9a' });
        const crossV = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.9, 0.1), glow); crossV.position.set(0, 1.2, 0.42);
        const crossH = new THREE.Mesh(new THREE.BoxGeometry(0.6, 0.2, 0.1), glow); crossH.position.set(0, 1.35, 0.42);
        const crossV2 = crossV.clone(); crossV2.position.z = -0.42;
        const crossH2 = crossH.clone(); crossH2.position.z = -0.42;
        g.add(slab, top, crossV, crossH, crossV2, crossH2);
        return g;
      },
    },
  ],

  // ---- room-by-room lighting ----
  ambience: [
    { from: 330, to: 430, fog: '#3a2410', near: 40, far: 160, sky: '#ffd27a', ground: '#3a2010', i: 1.4 },
    { from: 430, to: 529, fog: '#1c2a22', near: 30, far: 120, sky: '#7affb0', ground: '#101810', i: 0.9 },
    { from: 529, to: 812, fog: '#1a2040', near: 40, far: 200, sky: '#8fa8ff', ground: '#1a1430', i: 1.2 },
    { from: 812, to: 895, fog: '#2e241c', near: 30, far: 130, sky: '#e0c090', ground: '#2a2018', i: 1.1 },
    { from: 895, to: 1198, fog: '#5a4a7a', near: 120, far: 500, sky: '#d0c8ff', ground: '#3a2a3a', i: 1.8 },
    { from: 1198, to: 1500, fog: '#2a3a2a', near: 50, far: 220, sky: '#a0ffb0', ground: '#1a2a1a', i: 1.3 },
  ],

  styles: {
    ballroom: { road: '#7a3a2a', roadLine: '#e8c070', planks: true, curbA: '#e8c070', curbB: '#5a2a1a', shoulder: '#4a2418' },
    gallery: { road: '#2e3a34', roadLine: '#7affb0', curbA: '#7affb0', curbB: '#1c2a22', shoulder: '#1c2420' },
    tower: { road: '#3a3f5a', roadLine: '#ffc35a', curbA: '#ffc35a', curbB: '#2a2a40', shoulder: '#262a40', wallA: '#2a2c48', wallB: '#3c3f66', under: '#1c1e30' },
    attic: { road: '#7a5a3a', roadLine: null, planks: true, curbA: '#5a4028', curbB: '#8a6a48', shoulder: '#4a3622', wallA: '#4a3622', wallB: '#5a4430' },
    roof: { road: '#4a4658', roadLine: '#f2e6c8', curbA: '#ff7a1a', curbB: '#2b2238', shoulder: '#3a3448', wallA: '#2b2238', wallB: '#3a3050' },
    banister: { road: '#6a4428', roadLine: '#f2d8a0', planks: true, curbA: '#f2d8a0', curbB: '#4a2c18', shoulder: '#4a2c18', wallA: '#5a3820', wallB: '#6a4428', cap: '#8a5a30', under: '#3a2414' },
    bridge: { road: '#6d6878', roadLine: '#f2e6c8', curbA: '#ff7a1a', curbB: '#f4f0e8', shoulder: '#5a5664', wallA: '#7d7584', wallB: '#8d8594', cap: '#a49cae', under: '#4a4654' },
    ballroomRoom: { wall: '#6a2a3a', wallStripe: 'rgba(255,210,120,0.18)', trim: '#3a1a10', roof: '#2a1410' },
    galleryRoom: { wall: '#24382e', wallStripe: 'rgba(0,0,0,0.25)', trim: '#101810', roof: '#0e1410' },
    atticRoom: { wall: '#5a4430', wallStripe: 'rgba(0,0,0,0.3)', trim: '#2a1c10', roof: '#3a2a1c' },
  },

  theme: {
    sky: ['#2b1b4a', '#6b3a78', '#e0825a'],
    fog: '#4a2f5e', fogNear: 80, fogFar: 380,
    skyLight: '#b9a6ff', groundLight: '#3a2a2a', hemiIntensity: 1.6,
    sunColor: '#ffd9b0', sunIntensity: 1.6,
    ground: '#3f5a3a', groundDark: '#344d30', groundLightTone: '#4b6a44',
    shoulder: '#5b4a3a',
    road: '#4a4650', roadLine: '#f2e6c8',
    curbA: '#ff7a1a', curbB: '#f4f0e8',
    wallA: '#2d2238', wallB: '#4a3a5c',
    pillar: '#3a2e44',
    archColor: '#3a2a4a', archModel: 'start-arch', bannerBg: '#ff7a1a', bannerText: '#2b1b4a',
    decorate: decorateStatic,
  },

  setPieces: buildSetPieces,
};

// ======================================================================
// Static scenery (built once)
// ======================================================================
function decorateStatic({ THREE, scene, track, rng, isClear }) {
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(), p = new THREE.Vector3();
  const e = new THREE.Euler();
  const place = (count, cx, cz, maxR, margin, cb) => {
    let made = 0, tries = 0;
    while (made < count && tries < count * 40) {
      tries++;
      const x = cx + (rng() * 2 - 1) * maxR, z = cz + (rng() * 2 - 1) * maxR;
      if (!isClear(x, z, margin)) continue;
      if (Math.hypot(x + 50, z - 212) < 50) continue; // keep the tower clear
      cb(x, z, made++);
    }
    return made;
  };

  // spooky trees
  const N_TREES = 220;
  const treeModel = modelForInstancing('spooky-tree', { height: 10 });
  const trunkGeo = new THREE.CylinderGeometry(0.35, 0.6, 5, 6); trunkGeo.translate(0, 2.5, 0);
  const topGeo = new THREE.ConeGeometry(2.6, 6, 6); topGeo.translate(0, 7, 0);
  const trunks = treeModel ? new THREE.InstancedMesh(treeModel.geometry, treeModel.material, N_TREES)
    : new THREE.InstancedMesh(trunkGeo, new THREE.MeshLambertMaterial({ color: '#3b2a22' }), N_TREES);
  const tops = treeModel ? new THREE.Object3D() : new THREE.InstancedMesh(topGeo, new THREE.MeshLambertMaterial({ color: '#2a3b2c' }), N_TREES);
  const treeCount = place(N_TREES, 0, 45, 320, 6, (x, z, i) => {
    const sc = 0.7 + rng() * 0.8;
    e.set((rng() - 0.5) * 0.25, rng() * 6, (rng() - 0.5) * 0.25);
    q.setFromEuler(e); s.set(sc, sc, sc); p.set(x, -0.25, z);
    m.compose(p, q, s);
    trunks.setMatrixAt(i, m); if (tops.isInstancedMesh) tops.setMatrixAt(i, m);
  });
  trunks.count = tops.count = treeCount;
  scene.add(trunks, tops);

  // gravestones
  const graveModel = modelForInstancing('gravestones', { height: 2.6 }); // a little group of stones and fence
  const N_GRAVES = graveModel ? 45 : 90;
  const graveGeo = new THREE.BoxGeometry(1.4, 2, 0.4); graveGeo.translate(0, 1, 0);
  const graves = graveModel ? new THREE.InstancedMesh(graveModel.geometry, graveModel.material, N_GRAVES)
    : new THREE.InstancedMesh(graveGeo, new THREE.MeshLambertMaterial({ color: '#8b8796' }), N_GRAVES);
  graves.count = place(N_GRAVES, 0, -60, 200, graveModel ? 4.5 : 3, (x, z, i) => {
    e.set(0, graveModel ? rng() * 6 : rng() * 0.6 - 0.3, (rng() - 0.5) * 0.2); q.setFromEuler(e);
    s.set(1, 0.8 + rng() * 0.5, 1); p.set(x, -0.25, z); m.compose(p, q, s);
    graves.setMatrixAt(i, m);
  });
  scene.add(graves);

  // pumpkins and lantern posts just outside the walls, where the road is at ground level and outdoors
  const pumpModel = modelForInstancing('pumpkin-patch', { height: 1.6 });
  const postModel = modelForInstancing('lantern-post', { height: 4.8 });
  const pumpGeo = new THREE.SphereGeometry(0.8, 8, 6); pumpGeo.scale(1.2, 0.85, 1.2); pumpGeo.translate(0, 0.65, 0);
  const pumpMat = new THREE.MeshLambertMaterial({ color: '#ff7a1a', emissive: '#7a2a00' });
  const postGeo = new THREE.CylinderGeometry(0.15, 0.15, 4, 6); postGeo.translate(0, 2, 0);
  const bulbGeo = new THREE.SphereGeometry(0.45, 10, 8); bulbGeo.translate(0, 4.2, 0);
  const N_SIDE = Math.floor(track.length / 22) * 2;
  const pumpkins = pumpModel ? new THREE.InstancedMesh(pumpModel.geometry, pumpModel.material, N_SIDE + 80) : new THREE.InstancedMesh(pumpGeo, pumpMat, N_SIDE + 80);
  const posts = postModel ? new THREE.InstancedMesh(postModel.geometry, postModel.material, N_SIDE)
    : new THREE.InstancedMesh(postGeo, new THREE.MeshLambertMaterial({ color: '#221a28' }), N_SIDE);
  const bulbs = new THREE.InstancedMesh(bulbGeo, new THREE.MeshBasicMaterial({ color: '#ffd27a' }), N_SIDE);
  bulbs.visible = !postModel; // the lantern post model has its own pumpkin lantern
  let k = 0, kp = 0;
  const pt = {};
  for (let d = 0; d < track.length - 11; d += 22) {
    for (const side of [-1, 1]) {
      const dd = d + (side > 0 ? 11 : 0);
      const i = track.idx(dd);
      if (track.py[i] > 0.6 || track.indoor[i]) continue;
      track.pointAt(dd, side * (track.wo[i] + 2.2), pt);
      if (!isClear(pt.x, pt.z, 1.5)) continue;
      p.set(pt.x, -0.25, pt.z); q.identity(); s.set(1, 1, 1); m.compose(p, q, s);
      posts.setMatrixAt(k, m); bulbs.setMatrixAt(k, m);
      p.set(pt.x + 1.2, -0.25, pt.z + 0.6); s.setScalar(0.7 + rng() * 0.6); m.compose(p, q, s);
      pumpkins.setMatrixAt(kp++, m);
      k++;
    }
  }
  // the pumpkin patch: lots of little pumpkins and hay bales on the hillsides
  const hayGeo = new THREE.BoxGeometry(2.2, 1.3, 1.4); hayGeo.translate(0, 0.65, 0);
  const hay = new THREE.InstancedMesh(hayGeo, new THREE.MeshLambertMaterial({ color: '#c9a24a' }), 30);
  let kh = 0;
  for (let n = 0; n < 400 && (kp < N_SIDE + 80 || kh < 30); n++) {
    const d = 120 + rng() * 190;
    const i = track.idx(d);
    const side = rng() < 0.5 ? -1 : 1;
    track.pointAt(d, side * (track.wo[i] + 2 + rng() * 14), pt);
    if (!isClear(pt.x, pt.z, 1.5)) continue;
    q.setFromEuler(e.set(0, rng() * 6, 0));
    if (rng() < 0.3 && kh < 30) {
      p.set(pt.x, -0.25, pt.z); s.set(1, 1, 1); m.compose(p, q, s); hay.setMatrixAt(kh++, m);
    } else if (kp < N_SIDE + 80) {
      p.set(pt.x, -0.25, pt.z); s.setScalar(0.5 + rng() * 0.9); m.compose(p, q, s); pumpkins.setMatrixAt(kp++, m);
    }
  }
  pumpkins.count = kp; posts.count = bulbs.count = k; hay.count = kh;
  scene.add(pumpkins, posts, bulbs, hay);
}

// ======================================================================
// Set pieces: the manor, the tower, and everything that moves (visual only)
// ======================================================================
function buildSetPieces({ THREE, scene, track, runtime }) {
  const pieces = [];
  const pt = {};
  const at = (d, lat = 0) => track.pointAt(d, lat, {});
  const lambert = (color, extra) => new THREE.MeshLambertMaterial({ color, ...extra });
  const basic = (color, extra) => new THREE.MeshBasicMaterial({ color, ...extra });
  const box = (w, h, dd, mat) => new THREE.Mesh(new THREE.BoxGeometry(w, h, dd), mat);
  // facing angle for something on a wall at `side` (+1 right, -1 left) so it faces the road
  const faceIn = (p, side) => Math.atan2(side * p.tz, -side * p.tx);
  const crossed = (k, d) => {
    const prev = k._pd?.[d];
    k._pd = k._pd || {};
    k._pd[d] = k.trackDist;
    return prev !== undefined && prev < d && k.trackDist >= d && k.trackDist - prev < 30;
  };
  const near = (k, from, to) => track.inRange(k.trackDist, from, to);
  const merge = runtime.helpers.mergeGroup;
  const addMerged = (g) => { const m = merge(g); scene.add(m); return m; };
  const instanced = (geo, mat, mats) => {
    const im = new THREE.InstancedMesh(geo, mat, mats.length);
    mats.forEach((m, k) => im.setMatrixAt(k, m));
    scene.add(im);
    return im;
  };
  const M4 = (x, y, z, ry = 0, sx = 1, sy = 1, sz = 1) => new THREE.Matrix4().compose(
    new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(0, ry, 0)), new THREE.Vector3(sx, sy, sz));

  // ---------- a house front with a doorway for the road ----------
  function facade(d, { width = 70, height = 16, doorH, color = '#3d2f4a', flip = false, fromRoad = false }) {
    const p = at(d);
    const i = track.idx(d);
    const half = track.wo[i] + 0.5;
    const baseY = track.py[i];
    const g = new THREE.Group();
    const mat = lambert(color);
    const side = (width / 2 - half);
    const top = baseY + height;
    const bottom = fromRoad ? baseY - 1.2 : -0.3; // high up fronts don't reach the ground (roads pass below)
    for (const s of [-1, 1]) {
      const b = box(side, top - bottom, 1.5, mat);
      b.position.set(s * (half + side / 2), (top + bottom) / 2, 0);
      g.add(b);
    }
    const lintel = box(half * 2, top - (baseY + doorH), 1.5, mat);
    lintel.position.set(0, (top + baseY + doorH) / 2, 0);
    g.add(lintel);
    if (baseY > 0.2 && !fromRoad) { const under = box(half * 2, baseY + 0.3, 1.5, mat); under.position.set(0, (baseY - 0.3) / 2, 0); g.add(under); }
    const roof = new THREE.Mesh(new THREE.ConeGeometry(width * 0.55, 10, 4), lambert('#241a2c'));
    roof.rotation.y = Math.PI / 4; roof.scale.set(1, 1, 0.12); roof.position.set(0, top + 5, 0);
    g.add(roof);
    g.position.set(p.x, 0, p.z);
    g.rotation.y = p.heading + (flip ? Math.PI : 0);
    const anim = new THREE.Group();
    anim.position.copy(g.position); anim.rotation.copy(g.rotation);
    scene.add(anim);
    return { g, anim, baseY, half, top, done: () => addMerged(g) };
  }

  // ======== S3: the Grinning Door ========
  {
    const f = facade(331, { width: 80, height: 17, doorH: 10, color: '#4b3b55' });
    const eyeMat = basic('#ffcf3a');
    const eyes = [];
    const pupilMat = basic('#1a1020');
    for (const s of [-1, 1]) {
      const eye = new THREE.Mesh(new THREE.CircleGeometry(3.2, 20), eyeMat);
      eye.position.set(s * 13, f.baseY + 13.5, -0.8); eye.rotation.y = Math.PI;
      const pupil = new THREE.Mesh(new THREE.CircleGeometry(1.2, 16), pupilMat);
      pupil.position.set(s * 13, f.baseY + 13.3, -0.85); pupil.rotation.y = Math.PI;
      f.g.add(eye); f.anim.add(pupil); eyes.push(pupil);
    }
    // teeth along the top of the doorway: the "upper jaw" chomps up and down
    const jaw = new THREE.Group();
    const toothMat = lambert('#f4f0e0');
    const nT = Math.floor(f.half * 2 / 2.2);
    for (let t = 0; t < nT; t++) {
      const tooth = new THREE.Mesh(new THREE.ConeGeometry(0.9, 1.6, 4), toothMat);
      tooth.rotation.x = Math.PI; tooth.position.set(-f.half + 1.1 + t * 2.2, -0.8, -0.9);
      jaw.add(tooth);
    }
    jaw.position.y = f.baseY + 10;
    const jawM = merge(jaw); f.anim.add(jawM);
    // porch
    const porch = box(f.half * 2 + 6, 0.6, 6, lambert('#5a4a3a'));
    porch.position.set(0, f.baseY - 0.25, 3.5);
    f.g.add(porch);
    f.done();
    pieces.push({
      update(ctx) {
        jawM.position.y = f.baseY + 10.2 + Math.abs(Math.sin(ctx.time * Math.PI / 2)) * 1.5;
        eyeMat.color.set(ctx.midnight ? '#ff3030' : '#ffcf3a');
        for (const pu of eyes) pu.position.x = Math.sign(pu.position.x) * 13 + Math.sin(ctx.time * 0.7) * 1.2;
      },
    });
  }

  // ======== the manor body: pointy roofs and lit windows along the indoor rooms ========
  {
    const roofGeo = new THREE.ConeGeometry(1, 1, 4); roofGeo.rotateY(Math.PI / 4); roofGeo.translate(0, 0.5, 0);
    const roofMat = lambert('#241a2c');
    const winGeo = new THREE.PlaneGeometry(2, 3);
    const winMat = basic('#ffcf5a', { side: THREE.DoubleSide });
    const spots = [], wins = [];
    for (const z of track.def.interiors) {
      for (let d = z.from + 6; d < z.to - 4; d += 14) {
        const i = track.idx(d);
        const p = at(d);
        // skip where a higher road passes right overhead
        let blocked = false;
        for (let j = 0; j < track.count && !blocked; j += 3) {
          if (track.py[j] < track.py[i] + 8) continue;
          if (Math.hypot(track.px[j] - p.x, track.pz[j] - p.z) < track.wo[j] + track.wo[i] + 2) blocked = true;
        }
        if (!blocked) spots.push([p.x, track.py[i] + z.roofH, p.z, track.wo[i] + 1.5, p.heading]);
        for (const s of [-1, 1]) {
          const w = at(d + 5, s * (track.wo[i] + 0.12));
          wins.push([w.x, track.py[i] + z.roofH * 0.55, w.z, faceIn(w, -s)]);
        }
      }
    }
    const roofs = new THREE.InstancedMesh(roofGeo, roofMat, spots.length);
    const mm = new THREE.Matrix4(), qq = new THREE.Quaternion(), ss = new THREE.Vector3(), pp = new THREE.Vector3(), ee = new THREE.Euler();
    spots.forEach(([x, y, z, r, h], k) => {
      qq.setFromEuler(ee.set(0, h, 0)); ss.set(r * 1.42, 6, r * 1.42); pp.set(x, y, z);
      roofs.setMatrixAt(k, mm.compose(pp, qq, ss));
    });
    const windows = new THREE.InstancedMesh(winGeo, winMat, wins.length);
    wins.forEach(([x, y, z, h], k) => {
      qq.setFromEuler(ee.set(0, h, 0)); ss.set(1, 1, 1); pp.set(x, y, z);
      windows.setMatrixAt(k, mm.compose(pp, qq, ss));
    });
    scene.add(roofs, windows);
  }

  // ======== S3: ballroom: red carpet safe lane, chandeliers, tall windows ========
  {
    const carpet = runtime && track.def.safeBands[1];
    const carpetMat = new THREE.MeshLambertMaterial({ color: '#c0182a', emissive: '#3a0008' });
    const { paintStrip } = runtime.helpers;
    scene.add(paintStrip(track, carpet.from - 4, carpet.to + 4, () => 0, 3, carpetMat, 0.06));
    const chandeliers = [];
    for (const d of [368, 390, 412]) {
      const p = at(d);
      const pivot = new THREE.Group();
      pivot.position.set(p.x, p.y + 10, p.z);
      pivot.rotation.y = p.heading;
      const chain = box(0.15, 2.5, 0.15, lambert('#2a2a2a')); chain.position.y = -1.25;
      if (hasModel('chandelier')) {
        const cm = modelMesh('chandelier', { height: 4.5, floor: false });
        cm.position.y = -4.5;
        pivot.add(chain, cm);
        chandeliers.push(addMerged(pivot));
        continue;
      }
      const body = new THREE.Mesh(new THREE.ConeGeometry(2.2, 1.4, 8), lambert('#c9a24a', { emissive: '#3a2a00' }));
      body.position.y = -3; body.rotation.x = Math.PI;
      pivot.add(chain, body);
      const candle = basic('#fff2a0');
      for (let c = 0; c < 6; c++) {
        const a = c / 6 * Math.PI * 2;
        const fl = new THREE.Mesh(new THREE.SphereGeometry(0.25, 8, 6), candle);
        fl.position.set(Math.cos(a) * 2, -2.1, Math.sin(a) * 2);
        pivot.add(fl);
      }
      chandeliers.push(addMerged(pivot));
    }
    const wm = [];
    for (let d = 340; d < 428; d += 9) {
      for (const s of [-1, 1]) {
        const i = track.idx(d);
        const p = at(d, s * (track.wo[i] - 0.1));
        wm.push(M4(p.x, track.py[i] + 5.2, p.z, faceIn(p, s)));
      }
    }
    instanced(new THREE.PlaneGeometry(2.4, 6), basic('#ffe6a0'), wm);
    pieces.push({
      update(ctx) {
        chandeliers.forEach((c, k) => { c.rotation.z = Math.sin(ctx.time * 2 * Math.PI / 3 + k) * 0.17; });
      },
    });
  }

  // the wall above the doorway from the tall ballroom into the lower gallery
  {
    const d = track.def.interiors[1].from;
    const p = at(d), i = track.idx(d);
    const w = box(track.wo[i] * 2 + 3, 3.6, 0.8, lambert('#5a2434'));
    w.position.set(p.x, track.py[i] + 7 + 1.7, p.z); w.rotation.y = p.heading;
    scene.add(w);
  }

  // ======== S4: Peekaboo Gallery: portraits whose eyes follow you, peekaboo ghosts, blackout ========
  {
    const frames = [];
    for (let d = 436; d < 526; d += 8) {
      for (const s of [-1, 1]) {
        const i = track.idx(d + (s > 0 ? 4 : 0));
        const p = at(d + (s > 0 ? 4 : 0), s * (track.wo[i] - 0.08));
        frames.push({ p, s, y: track.py[i] + 3.4 });
      }
    }
    const N = frames.length;
    const frameMs = [], picMs = [], headMs = [], whiteMs = [], bases = [];
    frames.forEach((f) => {
      const base = M4(f.p.x, f.y, f.p.z, faceIn(f.p, f.s));
      bases.push({ m: base, inv: base.clone().invert() });
      const loc = (x, y, z, sz = 1) => base.clone().multiply(new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion(), new THREE.Vector3(1, 1, sz)));
      frameMs.push(base.clone());
      picMs.push(loc(0, 0, 0.09)); headMs.push(loc(0, 0.3, 0.1));
      whiteMs.push(loc(-0.28, 0.4, 0.12, 0.4), loc(0.28, 0.4, 0.12, 0.4));
    });
    const portrait = modelForInstancing('portrait', { height: 3.4 });
    if (portrait) {
      // the painted portraits; centered on the frame spot, a little off the wall
      portrait.geometry.computeBoundingBox();
      portrait.geometry.translate(0, -portrait.size.y / 2, 0.12 - portrait.geometry.boundingBox.min.z);
      instanced(portrait.geometry, portrait.material, frameMs);
    }
    if (!portrait) instanced(new THREE.BoxGeometry(2.6, 3.2, 0.15), lambert('#c9a24a', { emissive: '#2a1a00' }), frameMs);
    const pics = portrait ? null : instanced(new THREE.PlaneGeometry(2.1, 2.7), basic('#ffffff'), picMs);
    const picCols = ['#3a5a8a', '#7a3a5a', '#3a7a5a', '#6a5a2a'].map((c) => new THREE.Color(c));
    let pupilIM = null;
    const pupils = [];
    if (!portrait) {
      for (let k = 0; k < N; k++) pics.setColorAt(k, picCols[k % 4]);
      instanced(new THREE.CircleGeometry(0.75, 14), basic('#e8d0b0'), headMs);
      instanced(new THREE.SphereGeometry(0.24, 8, 6), basic('#ffffff', { fog: false }), whiteMs);
      pupilIM = instanced(new THREE.SphereGeometry(0.12, 6, 5), basic('#111111', { fog: false }), whiteMs);
      bases.forEach((b, k) => { for (const ex of [-0.28, 0.28]) pupils.push({ b, ex, k }); });
    }
    // peekaboo ghosts
    const ghostMat = lambert('#f4f8ff', { emissive: '#5a6a8a' });
    const ghosts = [455, 480, 505].map((d, k) => {
      const s = k % 2 ? 1 : -1;
      const i = track.idx(d);
      const inner = at(d, s * (track.wo[i] - 0.3));
      const outer = at(d, s * (track.wo[i] + 1.8));
      const g = new THREE.Group();
      if (hasModel('peekaboo-ghost')) {
        const gm = modelMesh('peekaboo-ghost', { height: 3.6, floor: false });
        gm.position.y = 0.6;
        g.add(gm);
      } else {
        const head = new THREE.Mesh(new THREE.SphereGeometry(1.1, 12, 9), ghostMat); head.position.y = 1.2;
        const body = new THREE.Mesh(new THREE.ConeGeometry(1.1, 2.2, 10, 1, true), ghostMat); body.rotation.x = Math.PI; body.position.y = 0.1;
        const eye = basic('#111111');
        for (const ex of [-0.4, 0.4]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.18, 8, 6), eye); e.position.set(ex, 1.4, 0.95); g.add(e); }
        const mouth = new THREE.Mesh(new THREE.SphereGeometry(0.3, 8, 6), eye); mouth.position.set(0, 0.9, 0.95); mouth.scale.set(1, 1.3, 0.5);
        g.add(head, body, mouth);
      }
      g.rotation.y = faceIn(inner, s);
      return { g: addMerged(g), d, inner, outer, y: track.py[i] + 2.6, out: 0 };
    });
    const tmp = new THREE.Vector3(), pm = new THREE.Matrix4();
    pieces.push({
      update(ctx) {
        const humans = ctx.humans;
        // eyes follow the nearest player
        if (humans.length && pupilIM) {
          pupils.forEach((e, k) => {
            let best = null, bd = Infinity;
            tmp.setFromMatrixPosition(e.b.m);
            for (const h of humans) { const dd = (h.x - tmp.x) ** 2 + (h.z - tmp.z) ** 2; if (dd < bd) { bd = dd; best = h; } }
            if (!best || bd > 60 * 60) return;
            tmp.set(best.x, best.groundY + 1, best.z).applyMatrix4(e.b.inv);
            const l = Math.hypot(tmp.x, tmp.y) || 1;
            pm.makeTranslation(e.ex + (tmp.x / l) * 0.1, 0.4 + (tmp.y / l) * 0.1, 0.22).premultiply(e.b.m);
            pupilIM.setMatrixAt(k, pm);
          });
          pupilIM.instanceMatrix.needsUpdate = true;
        }
        for (const gh of ghosts) {
          const close = humans.some((h) => near(h, gh.d - 25, gh.d + 2));
          gh.out += ((close ? 1 : 0) - gh.out) * Math.min(1, ctx.dt * 6);
          gh.g.position.set(gh.outer.x + (gh.inner.x - gh.outer.x) * gh.out, gh.y + Math.sin(ctx.time * 3) * 0.2, gh.outer.z + (gh.inner.z - gh.outer.z) * gh.out);
        }
        // the lights blink out for a moment
        for (const h of humans) {
          if (crossed(h, 490)) h.blackout = 0.6;
          else if (h.blackout > 0) h.blackout = Math.max(0, h.blackout - ctx.dt);
        }
      },
    });
  }

  // ======== S5: Cuckoo Tower: core with gears and pendulum, pillar shell, clock, cuckoo ========
  {
    const C = { x: -50, z: 212 };
    const coreMat = lambert('#3a3150');
    const core = new THREE.Mesh(new THREE.CylinderGeometry(14, 14, 44, 24), coreMat);
    core.position.set(C.x, 22 - 0.3, C.z);
    scene.add(core);
    const gearMat = lambert('#8a6a2a', { emissive: '#3a2400' });
    const toothMat = lambert('#ffb02a', { emissive: '#6a3a00' });
    const gears = [];
    const gearDefs = [[0.3, 7, 5, 0.5], [1.4, 12, 4, 0.8], [2.6, 9, 6, -0.4], [3.7, 16, 4.5, 0.6], [4.8, 20, 5.5, -0.5], [5.7, 27, 4, 0.9]];
    for (const [ang, y, r, spd] of gearDefs) {
      const g = new THREE.Group();
      const disc = new THREE.Mesh(new THREE.CylinderGeometry(r, r, 0.8, 16), gearMat);
      disc.rotation.x = Math.PI / 2;
      g.add(disc);
      for (let t = 0; t < 10; t++) {
        const a = t / 10 * Math.PI * 2;
        const tooth = box(1, 1, 0.9, toothMat);
        tooth.position.set(Math.cos(a) * (r + 0.4), Math.sin(a) * (r + 0.4), 0); tooth.rotation.z = a;
        g.add(tooth);
      }
      const hub = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.25, r * 0.25, 1.2, 10), toothMat); hub.rotation.x = Math.PI / 2;
      g.add(hub);
      const holder = new THREE.Group();
      holder.position.set(C.x + Math.sin(ang) * 14.5, y, C.z + Math.cos(ang) * 14.5);
      holder.rotation.y = ang;
      const gm = merge(g);
      holder.add(gm);
      scene.add(holder);
      gears.push({ g: gm, spd });
    }
    // pendulum
    const pend = new THREE.Group();
    const pa = 2.0;
    pend.position.set(C.x + Math.sin(pa) * 15, 30, C.z + Math.cos(pa) * 15);
    pend.rotation.y = pa;
    const rod = box(0.3, 14, 0.3, lambert('#c9a24a')); rod.position.y = -7;
    const bob = new THREE.Mesh(new THREE.CylinderGeometry(2, 2, 0.6, 16), lambert('#ffcf3a', { emissive: '#5a3a00' }));
    bob.rotation.x = Math.PI / 2; bob.position.y = -14;
    pend.add(rod, bob);
    const pendM = addMerged(pend);
    // outer shell: pillars and a pointy roof
    const pillarGeo = new THREE.BoxGeometry(2, 36, 2); pillarGeo.translate(0, 18 - 0.3, 0);
    const spots = [];
    for (let k = 0; k < 32; k++) {
      const a = k / 32 * Math.PI * 2;
      const x = C.x + Math.sin(a) * 45, z = C.z + Math.cos(a) * 45;
      if (track.clearance(x, z) > 1.5) spots.push([x, z]);
    }
    const shell = new THREE.InstancedMesh(pillarGeo, lambert('#2e2440'), spots.length);
    const mm = new THREE.Matrix4();
    spots.forEach(([x, z], k) => shell.setMatrixAt(k, mm.makeTranslation(x, 0, z)));
    scene.add(shell);
    const ring = new THREE.Mesh(new THREE.CylinderGeometry(46.5, 46.5, 2, 32, 1, true), lambert('#2e2440', { side: THREE.DoubleSide }));
    ring.position.set(C.x, 35, C.z);
    const roof = new THREE.Mesh(new THREE.ConeGeometry(49, 18, 16), lambert('#241a2c'));
    roof.position.set(C.x, 45, C.z);
    const spire = new THREE.Mesh(new THREE.ConeGeometry(2, 10, 6), lambert('#241a2c')); spire.position.set(C.x, 58, C.z);
    scene.add(ring, roof, spire);
    // the big clock face, looking toward the start line
    const clockMat = basic('#fff0c0');
    const clock = new THREE.Group();
    const face = new THREE.Mesh(new THREE.CircleGeometry(9, 32), clockMat);
    const rim = new THREE.Mesh(new THREE.RingGeometry(9, 10, 32), lambert('#c9a24a'));
    const handMat = basic('#1a1020');
    const hourHand = box(0.8, 5, 0.2, handMat); hourHand.geometry.translate(0, 2.5, 0);
    const minHand = box(0.5, 7.5, 0.2, handMat); minHand.geometry.translate(0, 3.75, 0);
    hourHand.position.z = minHand.position.z = 0.15;
    clock.add(face, rim, hourHand, minHand);
    const ca = Math.atan2(50 - C.x, 0 - C.z); // face toward the start area
    clock.position.set(C.x + Math.sin(ca) * 47.5, 44, C.z + Math.cos(ca) * 47.5);
    clock.rotation.y = ca;
    clock.rotation.x = -0.35;
    scene.add(clock);
    // the cuckoo: pops out of a door in the core when a player goes by
    const cd = 760;
    const cp = at(cd);
    const ang = Math.atan2(cp.x - C.x, cp.z - C.z);
    const cuckoo = new THREE.Group();
    const headM = lambert('#f4f8ff', { emissive: '#4a5a7a' });
    const head = new THREE.Mesh(new THREE.SphereGeometry(1.8, 12, 9), headM);
    const beak = new THREE.Mesh(new THREE.ConeGeometry(0.6, 1.6, 6), lambert('#ffb02a', { emissive: '#5a3000' }));
    beak.rotation.x = Math.PI / 2; beak.position.z = 1.9;
    const ceyeM = basic('#ff4fd8', { fog: false });
    for (const s of [-1, 1]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.3, 8, 6), ceyeM); e.position.set(s * 0.7, 0.5, 1.5); cuckoo.add(e); }
    const arm = box(0.5, 0.5, 6, lambert('#c9a24a')); arm.position.z = -3.5;
    if (hasModel('cuckoo')) {
      cuckoo.clear();
      const cm = modelMesh('cuckoo', { height: 5.5, floor: false });
      cuckoo.add(cm, arm);
    } else cuckoo.add(head, beak, arm);
    const holder = new THREE.Group();
    holder.position.set(C.x, cp.y + 3.5, C.z); holder.rotation.y = ang;
    const cuckooM = merge(cuckoo);
    holder.add(cuckooM);
    const door = box(5, 5, 0.5, lambert('#5a3a20')); door.position.set(0, 0, 14.2);
    holder.add(door);
    scene.add(holder);
    let pop = -1;
    pieces.push({
      update(ctx) {
        for (const g of gears) g.g.rotation.z = ctx.time * g.spd;
        pendM.rotation.z = Math.sin(ctx.time * 2 * Math.PI / 3) * 0.45;
        const tt = ctx.time;
        minHand.rotation.z = -tt * 0.5; hourHand.rotation.z = -tt * 0.5 / 12;
        clockMat.color.set(ctx.midnight ? '#ff5a5a' : '#fff0c0');
        if (pop < 0 && ctx.humans.some((h) => crossed(h, cd - 22) || (ctx.midnight && crossed(h, cd - 21)))) pop = 0;
        let out = 0;
        if (pop >= 0) {
          pop += ctx.dt;
          out = pop < 0.25 ? pop / 0.25 : pop < 1.4 ? 1 : Math.max(0, 1 - (pop - 1.4) / 0.5);
          if (pop > 2) pop = -1;
        }
        cuckooM.position.z = 13 + out * 6;
        cuckooM.rotation.z = out > 0.9 ? Math.sin(ctx.time * 20) * 0.15 : 0;
        door.rotation.y = out * 1.2;
      },
    });
  }

  // ======== S6: Rocking Attic: rafters, swinging bulbs, trunks that tilt with the floor ========
  {
    const z = track.def.interiors[2];
    const bulbs = [], beams = [];
    const bulbGeo = new THREE.SphereGeometry(0.3, 8, 6); bulbGeo.translate(0, -0.7, 0);
    const bulbMat = basic('#ffe6a0');
    for (let d = z.from + 3; d < z.to; d += 6) {
      const i = track.idx(d);
      const p = at(d);
      const y = track.py[i] + z.roofH - 0.4;
      beams.push(M4(p.x, y, p.z, p.heading, track.wo[i] * 2, 1, 1));
      if ((d - z.from) % 12 < 6) {
        const bulb = new THREE.Mesh(bulbGeo, bulbMat);
        bulb.position.set(p.x, y, p.z); bulb.rotation.y = p.heading;
        scene.add(bulb); bulbs.push(bulb);
      }
    }
    instanced(new THREE.BoxGeometry(1, 0.5, 0.6), lambert('#4a3420'), beams);
    const r = track.def.rocking;
    const props = [];
    const trunkMat = lambert('#6a3a1a'), bandMat = lambert('#c9a24a');
    for (let d = r.from + 4; d < r.to - 2; d += 9) {
      for (const s of [-1, 1]) {
        const g = new THREE.Group();
        if (hasModel('attic-props')) {
          // the loot chest and rocking chair (hanging bulbs and all), turned to face the road
          const am = modelMesh('attic-props', { height: 2.2, yaw: -s * Math.PI / 2 });
          g.add(am);
        } else {
          const t = box(1.3, 0.9, 1.0, trunkMat); t.position.y = 0.45;
          const b = box(1.35, 0.15, 1.05, bandMat); b.position.y = 0.7;
          g.add(t, b);
        }
        props.push({ g: addMerged(g), d: d + (s > 0 ? 4 : 0), lat: s * (track.wo[track.idx(d)] + (hasModel('attic-props') ? -0.7 : 0.25)) });
      }
    }
    pieces.push({
      update(ctx) {
        bulbs.forEach((b, k) => { b.rotation.z = Math.sin(ctx.time * 2.2 + k) * 0.3; });
        for (const pr of props) {
          track.pointAt(pr.d, pr.lat, pt);
          pr.g.position.set(pt.x, pt.y, pt.z);
          pr.g.rotation.set(0, pt.heading, 0);
          pr.g.rotateZ(-track.rockAngle(pr.d));
        }
      },
    });
    // the attic's own gable ends: entrance from the tower, exit onto the roof
    facade(z.from, { width: 40, height: 9, doorH: z.roofH, color: '#3d2f4a', fromRoad: true }).done();
    facade(z.to, { width: 34, height: 9, doorH: z.roofH, color: '#3d2f4a', flip: true, fromRoad: true }).done();
  }

  // ======== S7: Rooftop Ridge: chimneys with smoke, the Boo Moon ========
  {
    const smoke = [];
    const smokeMat = lambert('#d8d0e8', { transparent: true, opacity: 0.7 });
    const chimMat = lambert('#6a3a3a');
    for (const [d, s] of [[918, -1], [936, 1], [952, -1]]) {
      const i = track.idx(d);
      const p = at(d, s * (track.wo[i] + 1.6));
      const top = track.py[i] + 6;
      const bottom = track.py[i] - 2; // hangs off the ridge: rooms and roads are below
      if (hasModel('chimney')) {
        const c = modelMesh('chimney', { height: top - bottom + 2 });
        c.position.set(p.x, bottom, p.z); c.rotation.y = p.heading;
        scene.add(c);
      } else {
        const c = box(3, top - bottom, 3, chimMat); c.position.set(p.x, (top + bottom) / 2, p.z);
        scene.add(c);
      }
      for (let k = 0; k < 2; k++) {
        const puff = new THREE.Mesh(new THREE.SphereGeometry(1, 8, 6), smokeMat);
        scene.add(puff);
        smoke.push({ puff, x: p.x, y: top, z: p.z, ph: k / 2 });
      }
    }
    // the Boo Moon: a big smiling ghost moon that rises ahead of the Big Leap
    const lip = at(962), ahead = at(990);
    const dir = { x: ahead.x - lip.x, z: ahead.z - lip.z };
    const l = Math.hypot(dir.x, dir.z); dir.x /= l; dir.z /= l;
    const moon = new THREE.Group();
    const mface = new THREE.Mesh(new THREE.SphereGeometry(60, 24, 16), basic('#f4f6ff', { fog: false }));
    const featM = basic('#1a1430', { fog: false });
    for (const s of [-1, 1]) { const e = new THREE.Mesh(new THREE.SphereGeometry(6, 12, 9), featM); e.position.set(s * 21, 15, 54); e.scale.set(1.5, 1.5, 0.6); moon.add(e); }
    const mouth = new THREE.Mesh(new THREE.TorusGeometry(18, 3.5, 8, 20, Math.PI), featM);
    mouth.rotation.z = Math.PI; mouth.position.set(0, -9, 56);
    moon.add(mface);
    moon.position.set(lip.x + dir.x * 430, 40, lip.z + dir.z * 430);
    moon.lookAt(lip.x, 40, lip.z);
    scene.add(moon);
    moon.add(mouth);
    let rise = 0;
    pieces.push({
      update(ctx) {
        for (const s of smoke) {
          const f = (ctx.time * 0.35 + s.ph) % 1;
          s.puff.position.set(s.x + f * 2, s.y + f * 7, s.z);
          s.puff.scale.setScalar(0.6 + f * 1.8);
        }
        const want = ctx.humans.some((h) => near(h, 925, 990)) ? 1 : 0;
        rise += (want - rise) * Math.min(1, ctx.dt * 1.2);
        moon.position.y = 20 + rise * 110;
        mouth.scale.set(1, 0.6 + rise * 0.6, 1);
      },
    });
  }

  // ======== S9: Popping Graves: glowing safe path, iron fence ========
  {
    const band = track.def.safeBands[2];
    const pathMat = new THREE.MeshBasicMaterial({ color: '#58ff8a', transparent: true, opacity: 0.35, depthWrite: false });
    scene.add(runtime.helpers.paintStrip(track, band.from, band.to, (d) => track.safeLane(d).c, 2.5, pathMat, 0.07));
    const postGeo = new THREE.BoxGeometry(0.2, 2.2, 0.2); postGeo.translate(0, 1.1, 0);
    const spots = [];
    for (let d = 1200; d < 1300; d += 2.5) {
      const i = track.idx(d);
      for (const s of [-1, 1]) {
        const p = at(d, s * (track.wo[i] + 1));
        spots.push([p.x, Math.max(-0.25, track.py[i] - 0.3), p.z]);
      }
    }
    const fence = new THREE.InstancedMesh(postGeo, lambert('#1a1a22'), spots.length);
    const mm = new THREE.Matrix4();
    spots.forEach(([x, y, z], k) => fence.setMatrixAt(k, mm.makeTranslation(x, y, z)));
    scene.add(fence);
  }

  // ======== S2: Pumpkin Patch: glowing seeds mark the safe middle lane ========
  {
    const seedGeo = new THREE.SphereGeometry(0.3, 6, 4); seedGeo.scale(1, 0.3, 1.6);
    const spots = [];
    for (let d = 138; d < 300; d += 3) spots.push(at(d, 0));
    const seeds = new THREE.InstancedMesh(seedGeo, basic('#ffe14a'), spots.length);
    const mm = new THREE.Matrix4(), qq = new THREE.Quaternion(), ee = new THREE.Euler(), one = new THREE.Vector3(1, 1, 1), pp = new THREE.Vector3();
    spots.forEach((p, k) => seeds.setMatrixAt(k, mm.compose(pp.set(p.x, p.y + 0.1, p.z), qq.setFromEuler(ee.set(0, p.heading, 0)), one)));
    scene.add(seeds);
  }

  // ======== S10: Wisp Bog: pond, drifting will-o'-wisps, bubbles, the mausoleum ========
  {
    // find the open middle of the bog sweep
    let best = null, bc = 0;
    for (let x = -150; x <= -70; x += 4) for (let z = -140; z <= -70; z += 4) {
      const c = track.clearance(x, z);
      if (c > bc) { bc = c; best = [x, z]; }
    }
    const [px, pz] = best;
    const pondR = Math.max(8, bc - 6);
    const pond = new THREE.Mesh(new THREE.CircleGeometry(pondR, 28), lambert('#1c3a3a', { emissive: '#0a2a2a' }));
    pond.rotation.x = -Math.PI / 2; pond.position.set(px, -0.2, pz);
    scene.add(pond);
    // mausoleum on a little island
    const mz = new THREE.Group();
    const stone = lambert('#8a8496');
    const base = box(10, 6, 8, stone); base.position.y = 3;
    const roofM = new THREE.Mesh(new THREE.ConeGeometry(7.5, 4, 4), lambert('#4a4456')); roofM.rotation.y = Math.PI / 4; roofM.position.y = 8;
    const doorM = basic('#7dff9a');
    const door = box(3, 4, 0.2, doorM); door.position.set(0, 2, 4.05);
    const island = new THREE.Mesh(new THREE.CylinderGeometry(9, 10, 0.6, 16), lambert('#3a4a30')); island.position.y = 0;
    const mausModel = modelMesh('mausoleum', { height: 13 });
    if (mausModel) mz.add(island, mausModel, door);
    else {
      mz.add(island, base, roofM, door);
      for (const s of [-1, 1]) { const col = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.5, 6, 8), stone); col.position.set(s * 4, 3, 4.6); mz.add(col); }
    }
    mz.position.set(px, -0.2, pz);
    const toRoad = at(1400);
    mz.rotation.y = Math.atan2(toRoad.x - px, toRoad.z - pz);
    mz.remove(door);
    door.position.applyMatrix4(new THREE.Matrix4().compose(mz.position, mz.quaternion, mz.scale)); door.rotation.y = mz.rotation.y;
    if (!mausModel) scene.add(door); // the model has its own glowing doorway
    addMerged(mz);
    // will-o'-wisps over the water
    const wispMat = basic('#9adfff', { fog: false });
    const wisps = [];
    for (let k = 0; k < 12; k++) wisps.push({ a: k / 12 * Math.PI * 2, r: pondR * (0.4 + (k % 3) * 0.2), s: 0.2 + (k % 4) * 0.07 });
    const wispIM = instanced(new THREE.SphereGeometry(0.45, 8, 6), wispMat, wisps.map(() => new THREE.Matrix4()));
    const bubbles = [];
    for (let k = 0; k < 6; k++) {
      const a = k * 2.1, rr = pondR * (0.35 + (k % 3) * 0.2);
      bubbles.push({ x: px + Math.cos(a) * rr, z: pz + Math.sin(a) * rr, ph: k / 6 });
    }
    const bubIM = instanced(new THREE.SphereGeometry(1, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), lambert('#5a9a8a', { emissive: '#103a30' }), bubbles.map(() => new THREE.Matrix4()));
    const wm4 = new THREE.Matrix4();
    pieces.push({
      update(ctx) {
        const col = ctx.midnight ? '#ff7ad8' : '#9adfff';
        wispMat.color.set(col);
        runtime.wispMaterial.color.set(ctx.midnight ? '#ffb0ec' : '#bfe9ff');
        wisps.forEach((o, k) => {
          const a = o.a + ctx.time * o.s;
          wispIM.setMatrixAt(k, wm4.makeTranslation(px + Math.cos(a) * o.r, 2 + Math.sin(ctx.time * 1.3 + o.a) * 0.8, pz + Math.sin(a) * o.r));
        });
        wispIM.instanceMatrix.needsUpdate = true;
        bubbles.forEach((o, k) => {
          const f = (ctx.time * 0.4 + o.ph) % 1;
          const sc = f < 0.95 ? 0.2 + f * 1.6 : 0.001;
          bubIM.setMatrixAt(k, wm4.makeScale(sc, sc, sc).setPosition(o.x, -0.2, o.z));
        });
        bubIM.instanceMatrix.needsUpdate = true;
        doorM.color.set(ctx.midnight ? '#ff7ad8' : '#7dff9a');
      },
    });
  }

  // ======== S11: Lantern Lane: the ghost crowd grandstand ========
  {
    const ghostGeo = new THREE.SphereGeometry(0.8, 10, 8); ghostGeo.scale(1, 1.3, 1);
    const crowd = [];
    const stand = new THREE.Group();
    const standMat = lambert('#3a2e44');
    for (let row = 0; row < 3; row++) {
      for (let d = 1640; d <= 1690; d += 3.6) {
        const i = track.idx(d);
        const p = at(d, track.wo[i] + 2.5 + row * 2.2);
        crowd.push({ x: p.x, y: 0.9 + row * 1.4, z: p.z, ph: d * 0.7 + row });
      }
      const a = at(1665, track.wo[track.idx(1665)] + 2.5 + row * 2.2);
      const step = box(2.2, 0.6 + row * 1.4, 54, standMat);
      step.position.set(a.x, (0.6 + row * 1.4) / 2 - 0.25, a.z); step.rotation.y = a.heading;
      stand.add(step);
    }
    addMerged(stand);
    const crowdModel = modelForInstancing('ghost-crowd', { height: 3.2 });
    if (crowdModel) {
      // benches of cheering ghosts, one per stand row every few meters, facing the road
      crowd.length = 0;
      const wid = Math.max(crowdModel.size.x, 3);
      for (let row = 0; row < 3; row++) {
        for (let d = 1640 + wid / 2; d <= 1690; d += wid + 0.4) {
          const i = track.idx(d);
          const p = at(d, track.wo[i] + 2.5 + row * 2.2);
          crowd.push({ x: p.x, y: -0.25 + 0.6 + row * 1.4, z: p.z, ph: d * 0.7 + row, ry: faceIn(p, 1) });
        }
      }
    }
    const ghosts = crowdModel ? new THREE.InstancedMesh(crowdModel.geometry, crowdModel.material, crowd.length)
      : new THREE.InstancedMesh(ghostGeo, lambert('#f4f8ff', { emissive: '#4a5a7a' }), crowd.length);
    scene.add(ghosts);
    const mm = new THREE.Matrix4(), cq = new THREE.Quaternion(), cv = new THREE.Vector3(), one = new THREE.Vector3(1, 1, 1), cy = new THREE.Vector3(0, 1, 0);
    if (crowdModel) pieces.push({
      update(ctx) {
        crowd.forEach((g, k) => {
          cq.setFromAxisAngle(cy, g.ry);
          mm.compose(cv.set(g.x, g.y + Math.abs(Math.sin(ctx.time * 3 + g.ph)) * 0.25, g.z), cq, one);
          ghosts.setMatrixAt(k, mm);
        });
        ghosts.instanceMatrix.needsUpdate = true;
      },
    });
    else pieces.push({
      update(ctx) {
        crowd.forEach((g, k) => {
          mm.makeTranslation(g.x, g.y + 0.6 + Math.abs(Math.sin(ctx.time * 3 + g.ph)) * 0.35, g.z);
          ghosts.setMatrixAt(k, mm);
        });
        ghosts.instanceMatrix.needsUpdate = true;
      },
    });
  }

  return pieces;
}
