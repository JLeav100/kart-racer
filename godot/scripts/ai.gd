# Steering helpers shared by computer racers and the driving helper (ported from src/ai.js).
class_name AI
extends RefCounted

static func steer_toward(k: Kart, track: Track, lateral: float, lookahead: float) -> float:
	var p := track.point_at(k.track_dist + lookahead, lateral)
	var desired := atan2(p.x - k.x, p.z - k.z)
	var diff := wrapf(desired - k.heading, -PI, PI)
	return clampf(-diff * 2.4, -1, 1)

static func safe_speed(k: Kart, track: Track) -> float:
	var c := track.curvature_ahead(k.track_index, 12 + max(0.0, k.speed) * 0.9)
	var turn_rate: float = k.stats.turn * 0.8
	return turn_rate / c if c > 1e-4 else 1e9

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

static func cpu_control(k: Kart, track: Track, time: float) -> Dictionary:
	var look := look_ahead(k, track, 7, 0.45)
	var want := dodge_oil(k, track, k.ai_lane + sin(time * 0.35 + k.ai_phase) * 2.5, false)
	var lane := lane_limit(track, k, want, look)
	var steer := steer_toward(k, track, lane, look)
	var safe := safe_speed(k, track)
	var nb := track.no_brake(k.track_dist)
	return {
		steer = steer,
		gas = 1.0 if (k.speed < safe or nb) else 0.0,
		brake = 1.0 if (k.speed > safe + 5 and not nb) else 0.0,
		drift = false, item = false,
	}

# Driving helper for young players: the stick moves you left/right within the road,
# and the game steers through corners, keeps you on the road and holds the gas.
static func assist_control(k: Kart, track: Track, raw: Dictionary) -> Dictionary:
	var look := look_ahead(k, track, 6, 0.4)
	var h := track.half_width_at(k.track_index + int(round(look)))
	var target := clampf(k.track_lateral + raw.steer * 6, -h * 0.7, h * 0.7)
	target = dodge_oil(k, track, target, true)
	target = lane_limit(track, k, target, look)
	var steer := steer_toward(k, track, target, look)
	var safe := safe_speed(k, track)
	var nb := track.no_brake(k.track_dist)
	var braking: bool = raw.brake > 0.1 and not nb
	var gas := 0.0
	if not braking: gas = 1.0 if (k.speed < safe or nb) else 0.0
	var brake := 0.0
	if braking: brake = raw.brake
	elif k.speed > safe + 6 and not nb: brake = 0.6
	return {steer = steer, gas = gas, brake = brake, drift = raw.drift, item = raw.item}
