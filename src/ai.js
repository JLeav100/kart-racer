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

// Keep a lateral target inside the road, and inside the track's safe lane
// (the part of the road that hazards never touch) when there is one.
// The lane must hold over the whole stretch from here to the look-ahead point
// (not just at that point), and we aim for the middle half of it, so cutting
// corners never carries a kart into a hazard.
function laneLimit(track, kart, lateral, look) {
  const hw = track.halfWidthAt(kart.trackIndex + Math.round(look));
  let lo = -hw + 2, hi = hw - 2;
  let any = false, near = null;
  for (let o = 0; o <= look; o += 1.5) {
    const s = track.safeLane(kart.trackDist + o);
    if (!s) continue;
    const q = (s.hi - s.lo) * 0.25;
    if (!near && o >= 3) near = s;
    any = true;
    lo = Math.max(lo, s.lo + q); hi = Math.min(hi, s.hi - q);
  }
  if (!any) return clamp(lateral, lo, hi);
  if (lo > hi) { // the safe lane bends within the look-ahead: head for where it goes
    const s = track.safeLane(kart.trackDist + look) || near;
    return s ? s.c : clamp(lateral, -hw + 2, hw - 2);
  }
  return clamp(lateral, lo, hi);
}

// Look less far ahead near hazards: tighter line, less corner cutting.
function lookAhead(kart, track, base, perSpeed) {
  const v = Math.max(0, kart.speed);
  const nearBand = track.safeLane(kart.trackDist + 6) || track.safeLane(kart.trackDist + 20);
  return nearBand ? 5 + v * 0.22 : base + v * perSpeed;
}

// Steer around oil slicks dropped on the road. Computer racers only notice
// some of them (otherwise the oil would never catch them); the driving helper
// always dodges, to be kind to the youngest players.
function dodgeOil(kart, track, lateral, always) {
  const slicks = track.slicks;
  if (!slicks || !slicks.length) return lateral;
  const L = track.length;
  for (const s of slicks) {
    if (!always && ((s.id * 7 + Math.floor(kart.aiPhase * 10)) % 10) >= 6) continue;
    let d = (s.dist - kart.trackDist) % L;
    if (d < 0) d += L;
    if (d < 2 || d > 24 || Math.abs(s.y - kart.groundY) > 3) continue;
    if (Math.abs(lateral - s.lat) < 3.2) {
      const hw = track.halfWidthAt(track.idx(s.dist)) - 1.5;
      let side = lateral >= s.lat ? 1 : -1;
      if (Math.abs(s.lat + side * 3.4) > hw) side = -side;
      lateral = clamp(s.lat + side * 3.4, -hw, hw);
    }
  }
  return lateral;
}

export function cpuControl(kart, track, time) {
  const look = lookAhead(kart, track, 7, 0.45);
  const want = dodgeOil(kart, track, kart.aiLane + Math.sin(time * 0.35 + kart.aiPhase) * 2.5, false);
  const lane = laneLimit(track, kart, want, look);
  const steer = steerToward(kart, track, lane, look);
  const safe = safeSpeed(kart, track);
  const noBrake = track.noBrake(kart.trackDist);
  const ctl = {
    steer,
    gas: kart.speed < safe || noBrake ? 1 : 0,
    brake: kart.speed > safe + 5 && !noBrake ? 1 : 0,
    drift: false,
    item: false, // decided by the item system (ItemSystem.cpuWants)
  };
  return ctl;
}

// Driving assist for young players: the stick moves you left/right within the
// road, and the game does the rest (steering through corners, keeping you on
// the road, pointing the right way, and holding the gas).
export function assistControl(kart, track, raw) {
  const look = lookAhead(kart, track, 6, 0.4);
  const hw = track.halfWidthAt(kart.trackIndex + Math.round(look));
  let target = clamp(kart.trackLateral + raw.steer * 6, -hw * 0.7, hw * 0.7);
  target = dodgeOil(kart, track, target, true);
  target = laneLimit(track, kart, target, look);
  const steer = steerToward(kart, track, target, look);
  const safe = safeSpeed(kart, track);
  const noBrake = track.noBrake(kart.trackDist);
  const braking = raw.brake > 0.1 && !noBrake;
  return {
    steer,
    gas: braking ? 0 : (kart.speed < safe || noBrake ? 1 : 0),
    brake: braking ? raw.brake : (kart.speed > safe + 6 && !noBrake ? 0.6 : 0),
    // drift still works if the kid presses it: drift direction comes from the assist
    drift: raw.drift,
    item: raw.item,
  };
}
