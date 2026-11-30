# Arcade kart handling (ported 1:1 from the web game's src/kart.js so it drives the same).
# Steering and speed work on the ground plane (x, z); height follows the road.
# `y` is height above the road surface (0 = on the road), `ground_y` the road's height.
# heading: forward is (sin h, cos h); right is (-cos h, sin h). Steering +1 = right.
class_name Kart
extends RefCounted

const DRIFT_TIERS = [
	{time = 0.0, boost = 0.0, color = Color("#ffffff")},
	{time = 0.6, boost = 0.6, color = Color("#3ee8ff")},
	{time = 1.3, boost = 1.0, color = Color("#ffd23d")},
	{time = 2.2, boost = 1.4, color = Color("#ff4fd8")},
]
const NO_INPUT = {steer = 0.0, gas = 0.0, brake = 0.0, drift = false, item = false}

var name := ""
var character: Dictionary
var vehicle: Dictionary
var stats: Dictionary
var is_human := false
var player_index := -1
var device_id := ""
var assist := false
var model: RacerModel
var speed_scale := 1.0
var base_scale := 1.0
var ai_lane := 0.0
var ai_phase := 0.0
var ai_hold := 0.0
var item_prev := false
var gas_in := 0.0

var x := 0.0
var z := 0.0
var y := 0.0
var vy := 0.0
var ground_y := 0.0
var ground_ok := false
var air_time := 0.0
var pitch := 0.0
var roll := 0.0
var heading := 0.0
var speed := 0.0
var lat := 0.0
var vx := 0.0
var vz := 0.0
var drifting := false
var drift_dir := 0.0
var drift_time := 0.0
var drift_held_prev := false
var boost_time := 0.0
var shield_time := 0.0
var stun_time := 0.0
var spin_time := 0.0
var squash_time := 0.0
var ghost_time := 0.0
var item = null
var track_index := -1
var track_dist := 0.0
var track_lateral := 0.0
var progress := 0.0
var lap := 0
var finished := false
var finish_time := 0.0
var place := 1
var offroad := false
var wrong_way_time := 0.0
var steer_vis := 0.0
var wheel_spin := 0.0
var facing_dot := 1.0
var events: Array = []
# used by the track runtime
var ramp_prev = null
var last_good = null
var stuck_time := 0.0
var hazard_immune := {}
var wisp_cool := {}
var blackout := 0.0
var pd := {} # last track distance per set-piece trigger

func _init(opts: Dictionary) -> void:
	name = opts.get("name", "")
	character = opts.character
	vehicle = opts.vehicle
	stats = vehicle.stats.duplicate()
	is_human = opts.get("is_human", false)
	player_index = opts.get("player_index", -1)
	device_id = opts.get("device_id", "")
	assist = opts.get("assist", false)
	ai_phase = randf() * 10.0
	reset()

func reset() -> void:
	x = 0; z = 0; y = 0; vy = 0
	ground_y = 0; ground_ok = false; air_time = 0
	pitch = 0; roll = 0
	heading = 0; speed = 0; lat = 0; vx = 0; vz = 0
	drifting = false; drift_dir = 0; drift_time = 0; drift_held_prev = false
	boost_time = 0; shield_time = 0; stun_time = 0; spin_time = 0; squash_time = 0; ghost_time = 0
	item = null
	track_index = -1; track_dist = 0; track_lateral = 0
	progress = 0; lap = 0; finished = false; finish_time = 0; place = 1
	offroad = false; wrong_way_time = 0
	steer_vis = 0; wheel_spin = 0
	events = []
	ramp_prev = null; last_good = null; stuck_time = 0; hazard_immune = {}; wisp_cool = {}; blackout = 0; pd = {}

func place_on_grid(track: Track, dist: float, lateral: float) -> void:
	reset()
	var p := track.point_at(dist, lateral)
	x = p.x; z = p.z; heading = p.heading
	var pr := track.project(x, z, p.index)
	track_index = pr.index; track_dist = pr.dist; track_lateral = pr.lateral
	ground_y = p.y; ground_ok = true
	progress = dist

# Jump straight to a spot on the track (Lasso). progress = distance raced, so laps stay right.
func move_to(track: Track, prog: float, lateral: float) -> void:
	var dist := track.wrap_dist(prog)
	var p := track.point_at(dist, lateral)
	x = p.x; z = p.z; heading = p.heading
	var pr := track.project(p.x, p.z, p.index)
	track_index = pr.index; track_dist = pr.dist; track_lateral = pr.lateral
	ground_y = p.y; ground_ok = true
	y = 0; vy = 0; lat = 0; air_time = 0
	drifting = false
	progress = prog
	ramp_prev = pr.dist; last_good = pr.dist

func drift_tier() -> int:
	if not drifting: return 0
	var t := 0
	for i in range(1, DRIFT_TIERS.size()):
		if drift_time >= DRIFT_TIERS[i].time: t = i
	return t

func give_boost(seconds: float) -> void:
	boost_time = max(boost_time, seconds)
	events.append("boost")

func apply_impulse(ix: float, iz: float) -> void:
	var sh := sin(heading)
	var ch := cos(heading)
	speed += ix * sh + iz * ch
	lat += -ix * ch + iz * sh

func update(dt: float, track: Track, ctl: Dictionary, can_drive: bool) -> void:
	if not can_drive: ctl = NO_INPUT
	var st := stats
	boost_time = max(0.0, boost_time - dt)
	shield_time = max(0.0, shield_time - dt)
	stun_time = max(0.0, stun_time - dt)
	spin_time = max(0.0, spin_time - dt)
	squash_time = max(0.0, squash_time - dt)
	var boosting := boost_time > 0
	var shielded := shield_time > 0
	var slowed_by_grass := offroad and not boosting and not shielded
	gas_in = ctl.gas

	var top: float = st.maxSpeed * speed_scale
	if slowed_by_grass: top *= st.offroad
	if boosting: top *= 1.32
	if shielded: top *= 1.08
	if stun_time > 0: top *= 0.35

	# --- speed ---
	var gas: float = ctl.gas
	var brake: float = ctl.brake
	if boosting:
		speed = min(top, speed + 50 * dt)
	elif gas > 0.05:
		if speed < 0: speed += 25 * dt
		elif speed < top: speed = min(top, speed + st.accel * gas * dt * (1.3 - 0.6 * speed / top))
	if brake > 0.05 and gas <= 0.05:
		if speed > 0.5: speed -= 30 * brake * dt
		else: speed = max(-9.0, speed - 14 * brake * dt)
	if gas <= 0.05 and brake <= 0.05 and not boosting:
		speed -= sign(speed) * min(abs(speed), 7 * dt)
	if speed > top: speed = max(top, speed - (35.0 if slowed_by_grass else 16.0) * dt)

	# --- hop & drift ---
	var grounded := y <= 0.0001
	var drift_pressed: bool = ctl.drift and not drift_held_prev
	drift_held_prev = ctl.drift
	if drift_pressed and grounded: vy = 2.6
	if ctl.drift and not drifting and abs(ctl.steer) > 0.35 and speed > 9:
		drifting = true
		drift_dir = sign(ctl.steer)
		drift_time = 0
	if drifting and (not ctl.drift or speed < 7):
		var tier := drift_tier()
		drifting = false
		if tier > 0 and speed >= 7: give_boost(DRIFT_TIERS[tier].boost)

	# --- steering ---
	var abs_s: float = abs(speed)
	var low_speed: float = min(1.0, abs_s / 5.0)
	var sf: float = low_speed * (1.0 - 0.22 * min(1.0, abs_s / st.maxSpeed))
	var dir_sign := 1.0 if speed >= 0 else -1.0
	var trn: float
	if drifting:
		var s: float = ctl.steer * drift_dir
		trn = drift_dir * st.turn * (0.85 + 0.6 * s)
		var before := drift_tier()
		drift_time += dt * (0.8 + 0.4 * max(0.0, s))
		if drift_tier() > before: events.append("spark%d" % drift_tier())
		var target_lat := -drift_dir * speed * 0.05
		lat += (target_lat - lat) * min(1.0, 4 * dt)
	else:
		trn = ctl.steer * st.turn
		lat *= exp(-st.grip * dt)
	heading -= trn * (low_speed if drifting else sf) * dir_sign * dt
	steer_vis += ((drift_dir if drifting else float(ctl.steer)) - steer_vis) * min(1.0, 10 * dt)

	# --- move ---
	var sh := sin(heading)
	var ch := cos(heading)
	vx = sh * speed - ch * lat
	vz = ch * speed + sh * lat
	x += vx * dt
	z += vz * dt

	collide_with_track(track)
	follow_ground(track, dt)

# Height: flies with gravity and lands on the road. When the road drops away faster than gravity pulls, you get air.
func follow_ground(track: Track, dt: float) -> void:
	var g := track.ground_at(track_dist, track_lateral)
	var hole := not is_finite(g)
	if hole: g = track.center_y(track_dist)
	var gv := (g - ground_y) / dt if ground_ok else 0.0
	var ab := ground_y + y + vy * dt
	vy -= 22 * dt
	ground_y = g; ground_ok = true
	y = ab - g
	if not hole and y <= 0.05 and y > -2.5 and vy <= gv + 0.5:
		if air_time > 0.35: events.append("land")
		y = 0
		vy = clampf(gv, -15, 15)
		air_time = 0
	else:
		air_time += dt
	var i := track.ring(track_index)
	var fdot := sin(heading) * track.tx[i] + cos(heading) * track.tz[i]
	var slp := track.slope[i]
	var side := (track.ground_at(track_dist, track_lateral + 1) - track.ground_at(track_dist, track_lateral - 1)) / 2.0
	if y < 0.3 and is_finite(side):
		pitch = -atan(slp * fdot)
		roll = -atan(side * fdot)

func collide_with_track(track: Track) -> void:
	var p := track.project(x, z, track_index)
	track_index = p.index
	var lim: float = track.wall_offset_at(p.index) - stats.radius
	var plat: float = p.lateral
	if abs(plat) > lim:
		var sgn := signf(plat)
		var ov: float = abs(plat) - lim
		var nx: float = -p.tz * sgn
		var nz: float = p.tx * sgn
		x -= nx * ov; z -= nz * ov
		var vn := vx * nx + vz * nz
		if track.gap[track.ring(p.index)]:
			if vn > 0:
				vx -= nx * vn; vz -= nz * vn; lat *= 0.5
		elif vn > 0:
			vx -= nx * vn * 1.3; vz -= nz * vn * 1.3
			var sh := sin(heading)
			var ch := cos(heading)
			speed = (vx * sh + vz * ch) * 0.95
			lat = -vx * ch + vz * sh
			if vn > 5:
				speed *= 0.85
				events.append("bonk")
			var along := atan2(p.tx, p.tz)
			var d := wrapf(along - heading, -PI, PI)
			if abs(d) < PI / 2: heading += d * 0.15
		plat = sgn * lim
	track_lateral = plat
	offroad = not track.gap[track.ring(p.index)] and abs(plat) > track.half_width_at(p.index) + track.curb_width * 0.6

	var dd: float = p.dist - track_dist
	if dd > track.length / 2: dd -= track.length
	if dd < -track.length / 2: dd += track.length
	progress += dd
	track_dist = p.dist
	facing_dot = sin(heading) * p.tx + cos(heading) * p.tz

func world_pos() -> Vector3:
	return Vector3(x, ground_y + y, z)
