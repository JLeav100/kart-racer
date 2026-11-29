// Steering helpers shared by computer racers and the driving assist.

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const pt = {};

// Steer toward a point `lookahead` meters ahead on the track, `lateral` meters
// to the right of the center line.
export function steerToward(kart, track, lateral, lookahead) {
  track.pointAt(kart.trackDist + lookahead, lateral, pt);
  const desired = Math.atan2(pt.x - kart.x, pt.z - kart.z);
  let diff = desired - kart.heading;
  diff = Math.atan2(Math.sin(diff), Math.cos(diff));
  return clamp(-diff * 2.4, -1, 1);
}

// Fastest speed that still makes the coming corners.
function safeSpeed(kart, track) {
  const curv = track.curvatureAhead(kart.trackIndex, 12 + Math.max(0, kart.speed) * 0.9);
  const turnRate = kart.stats.turn * 0.8;
  return curv > 1e-4 ? turnRate / curv : 1e9;
}

export function cpuControl(kart, track, time) {
  const hw = track.halfWidth;
  const lane = clamp(kart.aiLane + Math.sin(time * 0.35 + kart.aiPhase) * 2.5, -hw + 2, hw - 2);
  const look = 7 + Math.max(0, kart.speed) * 0.45;
  const steer = steerToward(kart, track, lane, look);
  const safe = safeSpeed(kart, track);
  const ctl = {
    steer,
    gas: kart.speed < safe ? 1 : 0,
    brake: kart.speed > safe + 5 ? 1 : 0,
    drift: false,
    item: false,
  };
  if (kart.item) {
    kart.aiItemTimer = (kart.aiItemTimer ?? 1 + Math.random() * 3) - 1 / 120;
    if (kart.aiItemTimer <= 0) { ctl.item = true; kart.aiItemTimer = undefined; }
  }
  return ctl;
}

// Driving assist for young players: the stick moves you left/right within the
// road, and the game does the rest (steering through corners, keeping you on
// the road, pointing the right way, and holding the gas).
export function assistControl(kart, track, raw) {
  const hw = track.halfWidth;
  const target = clamp(kart.trackLateral + raw.steer * 6, -hw * 0.7, hw * 0.7);
  const look = 6 + Math.max(0, kart.speed) * 0.4;
  const steer = steerToward(kart, track, target, look);
  const safe = safeSpeed(kart, track);
  const braking = raw.brake > 0.1;
  return {
    steer,
    gas: braking ? 0 : (kart.speed < safe ? 1 : 0),
    brake: braking ? raw.brake : (kart.speed > safe + 6 ? 0.6 : 0),
    // drift still works if the kid presses it: drift direction comes from the assist
    drift: raw.drift,
    item: raw.item,
  };
}
