// Track 1: "Haunted Hollow" (placeholder art). A twilight loop with spooky
// trees, gravestones, pumpkins and a haunted house in the middle.
// Points are (x, z) in meters, driven in order; the first point is the start line.

export default {
  id: 'haunted-hollow',
  name: 'Haunted Hollow',
  seed: 31,
  laps: 3,
  width: 16,
  shoulder: 5,
  points: [
    [0, -80], [60, -90], [120, -70], [150, -20], [130, 30], [90, 40], [70, 80],
    [100, 120], [80, 160], [20, 170], [-40, 150], [-60, 100], [-110, 90],
    [-150, 40], [-140, -20], [-90, -50], [-50, -80],
  ],
  // distance along the track (meters) and sideways offset
  boostPads: [
    { at: 120, lateral: -3 },
    { at: 470, lateral: 3 },
    { at: 760, lateral: 0 },
  ],
  itemRows: [200, 560, 840],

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
    archColor: '#3a2a4a', bannerBg: '#ff7a1a', bannerText: '#2b1b4a',

    decorate({ THREE, scene, track, rng, isClear }) {
      const place = (count, minR, maxR, margin, cb) => {
        let made = 0, tries = 0;
        while (made < count && tries < count * 40) {
          tries++;
          const x = (rng() * 2 - 1) * maxR, z = (rng() * 2 - 1) * maxR + 40;
          if (Math.hypot(x, z - 40) < minR) continue;
          if (!isClear(x, z, margin)) continue;
          cb(x, z, made++);
        }
        return made;
      };

      // spooky trees (instanced: trunk + crooked cone top)
      const N_TREES = 170;
      const trunkGeo = new THREE.CylinderGeometry(0.35, 0.6, 5, 6); trunkGeo.translate(0, 2.5, 0);
      const topGeo = new THREE.ConeGeometry(2.6, 6, 6); topGeo.translate(0, 7, 0);
      const trunks = new THREE.InstancedMesh(trunkGeo, new THREE.MeshLambertMaterial({ color: '#3b2a22' }), N_TREES);
      const tops = new THREE.InstancedMesh(topGeo, new THREE.MeshLambertMaterial({ color: '#2a3b2c' }), N_TREES);
      const m = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(), p = new THREE.Vector3();
      const e = new THREE.Euler();
      const treeCount = place(N_TREES, 0, 260, 6, (x, z, i) => {
        const sc = 0.7 + rng() * 0.8;
        e.set((rng() - 0.5) * 0.25, rng() * 6, (rng() - 0.5) * 0.25);
        q.setFromEuler(e); s.set(sc, sc, sc); p.set(x, 0, z);
        m.compose(p, q, s);
        trunks.setMatrixAt(i, m); tops.setMatrixAt(i, m);
      });
      trunks.count = tops.count = treeCount;
      scene.add(trunks, tops);

      // gravestones
      const N_GRAVES = 70;
      const graveGeo = new THREE.BoxGeometry(1.4, 2, 0.4); graveGeo.translate(0, 1, 0);
      const graves = new THREE.InstancedMesh(graveGeo, new THREE.MeshLambertMaterial({ color: '#8b8796' }), N_GRAVES);
      graves.count = place(N_GRAVES, 0, 200, 3, (x, z, i) => {
        e.set(0, rng() * 0.6 - 0.3, (rng() - 0.5) * 0.2); q.setFromEuler(e);
        s.set(1, 0.8 + rng() * 0.5, 1); p.set(x, 0, z); m.compose(p, q, s);
        graves.setMatrixAt(i, m);
      });
      scene.add(graves);

      // pumpkins and lantern posts just outside the walls
      const pumpGeo = new THREE.SphereGeometry(0.8, 10, 8); pumpGeo.scale(1.2, 0.85, 1.2); pumpGeo.translate(0, 0.65, 0);
      const pumpMat = new THREE.MeshLambertMaterial({ color: '#ff7a1a', emissive: '#7a2a00' });
      const postGeo = new THREE.CylinderGeometry(0.15, 0.15, 4, 6); postGeo.translate(0, 2, 0);
      const bulbGeo = new THREE.SphereGeometry(0.45, 10, 8); bulbGeo.translate(0, 4.2, 0);
      const N_SIDE = Math.floor(track.length / 22) * 2;
      const pumpkins = new THREE.InstancedMesh(pumpGeo, pumpMat, N_SIDE);
      const posts = new THREE.InstancedMesh(postGeo, new THREE.MeshLambertMaterial({ color: '#221a28' }), N_SIDE);
      const bulbs = new THREE.InstancedMesh(bulbGeo, new THREE.MeshBasicMaterial({ color: '#ffd27a' }), N_SIDE);
      let k = 0;
      const pt = {};
      for (let d = 0; d < track.length - 11; d += 22) {
        for (const side of [-1, 1]) {
          track.pointAt(d + (side > 0 ? 11 : 0), side * (track.wallOffset + 2.2), pt);
          if (!isClear(pt.x, pt.z, 1.5)) continue;
          p.set(pt.x, 0, pt.z); q.identity(); s.set(1, 1, 1); m.compose(p, q, s);
          posts.setMatrixAt(k, m); bulbs.setMatrixAt(k, m);
          p.set(pt.x + 1.2, 0, pt.z + 0.6); s.setScalar(0.7 + rng() * 0.6); m.compose(p, q, s);
          pumpkins.setMatrixAt(k, m);
          k++;
        }
      }
      pumpkins.count = posts.count = bulbs.count = k;
      scene.add(pumpkins, posts, bulbs);

      // the haunted house in the infield
      const house = new THREE.Group();
      const wallMat = new THREE.MeshLambertMaterial({ color: '#4b3b55' });
      const roofMat = new THREE.MeshLambertMaterial({ color: '#241a2c' });
      const winMat = new THREE.MeshBasicMaterial({ color: '#ffcf5a' });
      const main = new THREE.Mesh(new THREE.BoxGeometry(22, 14, 16), wallMat); main.position.y = 7;
      const roof = new THREE.Mesh(new THREE.ConeGeometry(15, 10, 4), roofMat); roof.position.y = 19; roof.rotation.y = Math.PI / 4;
      const tower = new THREE.Mesh(new THREE.BoxGeometry(6, 24, 6), wallMat); tower.position.set(9, 12, 6);
      const towerRoof = new THREE.Mesh(new THREE.ConeGeometry(5, 9, 4), roofMat); towerRoof.position.set(9, 28.5, 6); towerRoof.rotation.y = Math.PI / 4;
      house.add(main, roof, tower, towerRoof);
      for (const [wx, wy] of [[-6, 5], [0, 5], [6, 5], [-6, 10], [6, 10]]) {
        const w = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 2.8), winMat);
        w.position.set(wx, wy, 8.05);
        house.add(w);
        const w2 = w.clone(); w2.position.z = -8.05; w2.rotation.y = Math.PI; house.add(w2);
      }
      house.position.set(10, 0, 40);
      house.rotation.y = 0.4;
      scene.add(house);

      // moon
      const moon = new THREE.Mesh(new THREE.SphereGeometry(30, 24, 16), new THREE.MeshBasicMaterial({ color: '#fff3d6', fog: false }));
      moon.position.set(-300, 220, 500);
      scene.add(moon);
    },
  },
};
