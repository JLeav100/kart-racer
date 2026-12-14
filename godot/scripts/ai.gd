# Steering helpers shared by computer racers and the driving helper (ported from src/ai.js).
class_name AI
extends RefCounted

# Computer racer difficulty. base = top speed scale, catch = how far the catch-up help can go,
# drift = drifts through corners (best_tier = how long it holds a drift), items = how smart with items,
# start = chance of a rocket start.
const SKILLS = {
	pup = {id = "pup", name = "Pup", base = [0.88, 0.93], catch = [0.9, 1.06], drift = false, best_tier = 1, items = 0, start = 0.2, line = 2.5},
	wolf = {id = "wolf", name = "Wolf", base = [0.95, 0.985], catch = [0.93, 1.08], drift = true, best_tier = 2, items = 1, start = 0.6, line = 1.8},
	trex = {id = "trex", name = "T-Rex", base = [0.985, 1.01], catch = [0.96, 1.1], drift = true, best_tier = 3, items = 2, start = 0.95, line = 1.0},
}
const SKILL_ORDER = ["pup", "wolf", "trex"]

static func steer_toward(k: Kart, track: Track, lateral: float, lookahead: float) -> float:
	var p := track.point_at(k.track_dist + lookahead, lateral)
	var desired := atan2(p.x - k.x, p.z - k.z)
	var diff := wrapf(desired - k.heading, -PI, PI)
	if k.drifting:
		# in a drift the stick sets the arc (middle = medium arc), so work out the turn rate that reaches the
		# target point (pure pursuit) and the stick that gives it
		var dist: float = max(3.0, Vector2(p.x - k.x, p.z - k.z).length())
		var rate: float = -2.0 * max(0.0, k.speed) * sin(diff) / dist # + = turning right
		return Kart.drift_stick_for(k.stats, rate * k.drift_dir, k.speed) * k.drift_dir
	return clampf(-diff * 2.4, -1, 1)

# Fastest speed that still makes the corners ahead with normal steering (or with a drift, if drifting).
static func safe_speed(k: Kart, track: Track, drifting := false) -> float:
	var c := track.curvature_ahead(k.track_index, 12 + max(0.0, k.speed) * 0.9)
	if c <= 1e-4: return 1e9
	if drifting: return Kart.drift_rate_for(k.stats, 0.95) / c
	return normal_corner_speed(k.stats, c)

static func normal_corner_speed(st: Dictionary, c: float) -> float:
	var lo := 3.0
	var hi: float = st.maxSpeed * 1.5
	if Kart.turn_rate_for(st, hi) * 0.85 >= hi * c: return 1e9
	for n in 14:
		var v := (lo + hi) * 0.5
		if Kart.turn_rate_for(st, v) * 0.85 >= v * c: lo = v
		else: hi = v
	return lo

# Should this kart be drifting now? Used by computer racers and by the helper's auto-drift.
# A drift starts when a corner ahead is tighter than normal steering can take at this speed,
# and ends when the corner straightens out (or the drift points the wrong way).
static func want_drift(k: Kart, track: Track, steer: float, best_tier: int, dt: float) -> bool:
	if k.speed < 12 or k.y > 0.5 or k.stun_time > 0:
		k.ai_drift = 0
		return false
	var look: float = 10 + k.speed * 0.6
	var c := track.curvature_ahead(k.track_index, look)
	var need := k.speed * c
	var normal: float = Kart.turn_rate_for(k.stats, k.speed)
	if not k.drifting:
		if need > normal * 0.8 and abs(steer) > 0.4:
			# drift the way the corner bends
			var bend := 0.0
			for o in range(4, int(look), 3): bend += track.turn[track.ring(k.track_index + o)]
			if sign(bend) == sign(steer):
				k.ai_drift_bad = 0
				return true
		return false
	# already drifting: keep going while the corner lasts, or until the wanted spark color
	var near := track.curvature_ahead(k.track_index, 6 + k.speed * 0.25)
	var want_tier: int = mini(best_tier, 3)
	if steer * k.drift_dir < -0.9: k.ai_drift_bad += dt # wants an even wider arc than the drift allows
	else: k.ai_drift_bad = max(0.0, k.ai_drift_bad - dt)
	if k.ai_drift_bad > 0.22: return false
	if k.drift_tier() >= want_tier and k.speed * near < normal * 0.75: return false
	if k.speed * near < normal * 0.35 and k.drift_tier() >= 1: return false
	if k.speed * near < normal * 0.2: return false
	return true

# Keep a lateral target inside the road, and inside the track's safe lane when there is one.
static func lane_limit(track: Track, k: Kart, lateral: float, look: float) -> float:
	var h := track.half_width_at(k.track_index + int(round(look)))
	var lo := -h + 2
	var hi := h - 2
	var any := false
	var near = null
	var o := 0.0
	while o <= look:
		var s = track.safe_lane(k.track_dist + o)
		if s != null:
			var q: float = (s.hi - s.lo) * 0.25
			if near == null and o >= 3: near = s
			any = true
			lo = max(lo, s.lo + q)
			hi = min(hi, s.hi - q)
		o += 1.5
	if not any: return clampf(lateral, lo, hi)
	if lo > hi:
		var s = track.safe_lane(k.track_dist + look)
		if s == null: s = near
		return s.c if s != null else clampf(lateral, -h + 2, h - 2)
	return clampf(lateral, lo, hi)

static func look_ahead(k: Kart, track: Track, base: float, per_speed: float) -> float:
	var v: float = max(0.0, k.speed)
	var near_band = track.safe_lane(k.track_dist + 6)
	if near_band == null: near_band = track.safe_lane(k.track_dist + 20)
	return 5 + v * 0.22 if near_band != null else base + v * per_speed

# Steer around oil slicks. CPU racers only notice some; the helper always dodges.
static func dodge_oil(k: Kart, track: Track, lateral: float, always: bool) -> float:
	var L := track.length
	for s in track.slicks:
		if not always and ((s.id * 7 + int(floor(k.ai_phase * 10))) % 10) >= 6: continue
		var d := fposmod(s.dist - k.track_dist, L)
		if d < 2 or d > 24 or abs(s.y - k.ground_y) > 3: continue
		if abs(lateral - s.lat) < 3.2:
			var h := track.half_width_at(track.idx(s.dist)) - 1.5
			var side := 1.0 if lateral >= s.lat else -1.0
			if abs(s.lat + side * 3.4) > h: side = -side
			lateral = clampf(s.lat + side * 3.4, -h, h)
	return lateral

# Steer around set-piece obstacles that move across the road (the attic's sliding trunks). Each registers
# {d, lat, r} in the track's "movers" meta every frame.
static func dodge_movers(k: Kart, track: Track, lateral: float, always: bool) -> float:
	if not track.has_meta("movers"): return lateral
	var L := track.length
	for m in track.get_meta("movers"):
		if not always and ((int(m.d) + int(floor(k.ai_phase * 10))) % 10) >= 7: continue
		var d := fposmod(m.d - k.track_dist, L)
		if d < 1 or d > 14 + max(0.0, k.speed) * 0.9: continue
		if abs(lateral - m.lat) < m.r + 2.2:
			var h := track.half_width_at(track.idx(m.d)) - 1.5
			var side := 1.0 if lateral >= m.lat else -1.0
			if abs(m.lat + side * (m.r + 2.4)) > h: side = -side
			lateral = clampf(m.lat + side * (m.r + 2.4), -h, h)
	return lateral

static func cpu_control(k: Kart, track: Track, time: float, dt := 1.0 / 120.0) -> Dictionary:
	var sk: Dictionary = k.skill if not k.skill.is_empty() else SKILLS.pup
	var look := look_ahead(k, track, 7, 0.45)
	var want := dodge_oil(k, track, k.ai_lane + sin(time * 0.35 + k.ai_phase) * sk.line, sk.items >= 1)
	want = dodge_movers(k, track, want, sk.items >= 2)
	var lane := lane_limit(track, k, want, look)
	var steer := steer_toward(k, track, lane, look)
	var drift := false
	if sk.drift: drift = want_drift(k, track, steer, sk.best_tier, dt)
	var safe := safe_speed(k, track, drift and k.drifting)
	var nb := track.no_brake(k.track_dist)
	return {
		steer = steer,
		gas = 1.0 if (k.speed < safe or nb) else 0.0,
		brake = 1.0 if (k.speed > safe + 5 and not nb) else 0.0,
		drift = drift, item = false,
	}

# Driving helper for young players: the stick moves you left/right within the road,
# and the game steers through corners, keeps you on the road and holds the gas.
static func assist_control(k: Kart, track: Track, raw: Dictionary) -> Dictionary:
	var look := look_ahead(k, track, 6, 0.4)
	var h := track.half_width_at(k.track_index + int(round(look)))
	var target := clampf(k.track_lateral + raw.steer * 6, -h * 0.7, h * 0.7)
	target = dodge_oil(k, track, target, true)
	target = dodge_movers(k, track, target, true)
	target = lane_limit(track, k, target, look)
	var steer := steer_toward(k, track, target, look)
	# auto-drift: hold a bumper and the helper drifts through the corners for you
	var drift := false
	if raw.drift: drift = want_drift(k, track, steer, 2, 1.0 / 120.0)
	var safe := safe_speed(k, track, drift and k.drifting)
	var nb := track.no_brake(k.track_dist)
	var braking: bool = raw.brake > 0.1 and not nb
	var gas := 0.0
	if not braking: gas = 1.0 if (k.speed < safe or nb) else 0.0
	var brake := 0.0
	if braking: brake = raw.brake
	elif k.speed > safe + 6 and not nb: brake = 0.6
	return {steer = steer, gas = gas, brake = brake, drift = drift, item = raw.item}
