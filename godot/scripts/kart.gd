# Arcade kart handling (ported 1:1 from the web game's src/kart.js so it drives the same).
# Steering and speed work on the ground plane (x, z); height follows the road.
# `y` is height above the road surface (0 = on the road), `ground_y` the road's height.
# heading: forward is (sin h, cos h); right is (-cos h, sin h). Steering +1 = right.
class_name Kart
extends RefCounted

# Drift boosts: hold a drift long enough for blue, then orange, then purple sparks. Bigger sparks, longer boost.
const DRIFT_TIERS = [
	{time = 0.0, boost = 0.0, color = Color("#ffffff")},
	{time = 0.65, boost = 0.75, color = Color("#3ee8ff")},
	{time = 1.35, boost = 1.25, color = Color("#ff9a1f")},
	{time = 2.2, boost = 1.8, color = Color("#d64fff")},
]
# How much normal (not drifting) steering fades at top speed. At full speed a kart turns about 40% as
# sharply as when slow, so tight corners need a drift or a touch of brake. Drifting keeps its full turn.
const HIGH_SPEED_FADE := 0.58
const CANDY_MAX := 10
const CANDY_SPEED := 0.004 # top speed +0.4% per candy
const GLIDE_G := 9.0 # falling with bat wings out (normal gravity is 22)
const HOP_VY := 4.4 # hop takeoff speed (gravity is 22): about 0.4 s in the air, 0.44 m high
const NO_INPUT = {steer = 0.0, gas = 0.0, brake = 0.0, drift = false, item = false}

var name := ""
var character: Dictionary
var vehicle: Dictionary
var engine: Dictionary
var wheels: Dictionary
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
var slip := 0.0       # how far the body swings sideways in a drift (radians, eased with a little overshoot)
var drift_trn := 0.0  # the drift's turn rate, eased so the arc has weight instead of snapping to the stick
var hop_time := 9.0   # seconds since the last hop
var wheel_vis := 0.0  # front wheels: steer normally, point to the outside (counter-steer) in a drift
var glance := 0.0     # where the driver looks (radians, + = left); set by the game when someone is alongside
var drift_latch := false # a hit cancelled the drift: let go of the button before a new one can start
var _was_drifting := false
var slip_v := 0.0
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
var max_lap := 0 # highest lap reached (lap can go down when a lasso pulls you back)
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
# racing extras
var skill := {}          # computer racer difficulty (see AI.SKILLS); empty for players
var rival = null         # a computer rival chases this kart (the player it picked)
var draft_time := 0.0    # time spent in someone's slipstream
var gas_since = null     # race time the gas went down during the countdown (rocket start)
var candy := 0
var glide := false       # bat wings out after the Big Leap: a slower fall and a little steering
var glide_rings := 0     # air rings flown through on this glide (boost on landing)
var steer_in := 0.0
var glide_speed := 0.0
var vis_xf := Transform3D.IDENTITY # how the kart is drawn (turned over in the upside-down gallery)
var ai_drift := 0.0      # computer/helper drift bookkeeping
var ai_drift_bad := 0.0
var branch = null        # Track of the shortcut this kart is on (null = main road)
var b_index := -1
var b_dist := 0.0
var b_lat := 0.0
var item_count := 0      # items with several uses (Dino Eggs)
var item_held := false   # holding the item button: the item trails behind you and blocks one hit
var item_hold_time := 0.0
var roll_time := 0.0     # the item roulette is spinning (seconds left)
var roll_item = null     # what the roulette will land on
var lap_start := 0.0     # race time this lap began
var best_lap := INF
var entrant := -1        # index in the cup's entrants
var aim := 0.0           # stick up = throw forward (+1), stick down = drop backward (-1)
var bolt_time := 0.0     # Frankie's Bolt: big and electric
var ghostly_time := 0.0  # Ghost Mode item: see-through, pass through things
var stuck_web := 0.0

func _init(opts: Dictionary) -> void:
	name = opts.get("name", "")
	character = opts.character
	vehicle = opts.vehicle
	engine = opts.get("engine", Roster.ENGINES[0])
	wheels = opts.get("wheels", Roster.WHEELS[0])
	stats = opts.stats.duplicate() if opts.has("stats") else vehicle.stats.duplicate()
	if not stats.has("drift"): stats.drift = 1.0
	if not stats.has("mass"): stats.mass = 1.0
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
	drifting = false; drift_dir = 0; drift_time = 0; drift_held_prev = false; slip = 0; slip_v = 0; drift_trn = 0; hop_time = 9.0; wheel_vis = 0
	boost_time = 0; shield_time = 0; stun_time = 0; spin_time = 0; squash_time = 0; ghost_time = 0
	item = null
	track_index = -1; track_dist = 0; track_lateral = 0
	progress = 0; lap = 0; max_lap = 0; finished = false; finish_time = 0; place = 1
	offroad = false; wrong_way_time = 0
	steer_vis = 0; wheel_spin = 0
	events = []
	ramp_prev = null; last_good = null; stuck_time = 0; hazard_immune = {}; wisp_cool = {}; blackout = 0; pd = {}
	draft_time = 0; gas_since = null; candy = 0; ai_drift = 0; ai_drift_bad = 0
	branch = null; b_index = -1; b_dist = 0; b_lat = 0
	item_count = 0; item_held = false; item_hold_time = 0; aim = 0; bolt_time = 0; ghostly_time = 0; stuck_web = 0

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
	drifting = false; slip = 0; slip_v = 0
	branch = null
	progress = prog
	ramp_prev = pr.dist; last_good = pr.dist

func drift_tier() -> int:
	if not drifting: return 0
	var t := 0
	for i in range(1, DRIFT_TIERS.size()):
		if drift_time >= DRIFT_TIERS[i].time: t = i
	return t

# Normal steering turn rate (radians a second) at a speed, not drifting.
static func turn_rate_for(st: Dictionary, spd: float) -> float:
	var a: float = abs(spd)
	var low: float = min(1.0, a / 5.0)
	var f: float = clampf(a / st.maxSpeed, 0.0, 1.3)
	return st.turn * low * max(0.25, 1.0 - HIGH_SPEED_FADE * pow(f, 1.5))

# How hard a drift turns (radians a second) for a stick amount s, measured against the drift direction:
# -1 = pushed away from the turn (wide arc), 0 = stick in the middle (medium arc), +1 = pushed into it (tight arc).
# Classic kart drifting: once you're in the drift the arc is yours. The track never steers for you, the kart
# never goes straight or turns the other way, and the middle arc is a touch wider than most corners, so a lazy
# drift on a gentle bend wants the stick eased toward the middle or out, like any kart racer.
# Fractions of the kart's turn rate. Plain full-lock steering at top speed is about 0.43 and Creakwood's corners
# need about 0.3 to 0.47 at full speed, so the middle arc is about what plain steering does, full-in is a bit
# tighter than plain full lock (a fine dial, not a lunge), and pushing away opens it wide.
const DRIFT_WIDE := 0.18
const DRIFT_MID := 0.34
const DRIFT_TIGHT := 0.50
static func drift_rate_for(st: Dictionary, s: float) -> float:
	s = clampf(s, -1.0, 1.0)
	var k: float = DRIFT_MID + ((DRIFT_TIGHT - DRIFT_MID) * s if s >= 0 else (DRIFT_MID - DRIFT_WIDE) * s)
	return st.turn * st.drift * k

# The other way round: the stick (relative to the drift, -1..+1, dead zone included) that gives a drift turn rate.
# Used by computer racers and the driving helper so they can steer a drift the way a player does.
static func drift_stick_for(st: Dictionary, rate: float, spd: float) -> float:
	var base: float = st.turn * st.drift * min(1.0, abs(spd) / 5.0)
	if base <= 0.0: return 0.0
	var r: float = rate / base
	var s: float
	if r <= DRIFT_MID:
		s = max(-1.0, (r - DRIFT_MID) / (DRIFT_MID - DRIFT_WIDE))
	else:
		s = min(1.0, (r - DRIFT_MID) / (DRIFT_TIGHT - DRIFT_MID))
	return 0.15 + 0.85 * s if s > 0.0 else -0.15 + 0.85 * s if s < 0.0 else 0.0

func top_speed() -> float:
	return stats.maxSpeed * speed_scale * (1.0 + CANDY_SPEED * candy)

var boost_tier := 0 # spark color of the last drift boost (0 = not a drift boost), for a bigger whoosh
func give_boost(seconds: float, tier := 0) -> void:
	boost_time = max(boost_time, seconds)
	boost_tier = tier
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
	bolt_time = max(0.0, bolt_time - dt)
	ghostly_time = max(0.0, ghostly_time - dt)
	stuck_web = max(0.0, stuck_web - dt)
	stun_time = max(0.0, stun_time - dt)
	spin_time = max(0.0, spin_time - dt)
	squash_time = max(0.0, squash_time - dt)
	var boosting := boost_time > 0
	var shielded := shield_time > 0 or bolt_time > 0
	var slowed_by_grass := offroad and not boosting and not shielded
	gas_in = ctl.gas
	steer_in = ctl.steer

	var top: float = top_speed()
	if slowed_by_grass: top *= st.offroad
	if boosting: top *= 1.32
	if shielded: top *= 1.08
	if ghostly_time > 0: top *= 1.05
	if stun_time > 0: top *= 0.35
	if stuck_web > 0: top *= 0.45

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
	# gliding on bat wings: you keep the speed you launched with (it decides whether you clear the Big Leap)
	if glide and y > 0.1: speed = glide_speed

	# --- hop & drift ---
	var grounded := y <= 0.0001
	var drift_pressed: bool = ctl.drift and not drift_held_prev
	drift_held_prev = ctl.drift
	# a real hop: about a third of a second in the air, high enough to clear a pumpkin's shockwave
	# something knocked you out of the drift (a hit, a spin): you have to let go and press again
	if _was_drifting and not drifting and ctl.drift: drift_latch = true
	if not ctl.drift: drift_latch = false
	var can_drift: bool = not drift_latch and spin_time <= 0 and stun_time <= 0
	if drift_pressed and grounded and hop_time > 0.55 and can_drift:
		vy = HOP_VY
		hop_time = 0.0
		events.append("hop")
	hop_time += dt
	# a drift only starts from a hop: steer during (or just after) the hop to pick the direction. Holding the
	# button and steering later just steers, so a held button never locks a kid into a slide by surprise.
	if ctl.drift and can_drift and not drifting and hop_time < 0.45 and abs(ctl.steer) > 0.3 and speed > 9:
		drifting = true
		drift_dir = sign(ctl.steer)
		drift_time = 0
		# the hop breaks the tyres loose: the kart carries straight on for a moment (sliding a little wide),
		# then the drift arc bites
		drift_trn = drift_dir * min(abs(ctl.steer) * turn_rate_for(st, speed) * 0.5, drift_rate_for(st, -1.0))
		# the back kicks out with a little overshoot, so starting a drift has a snap to it
		slip_v -= drift_dir * (5.0 if st.lean < 0.3 else 2.5)
	if drifting and (not ctl.drift or speed < 7):
		var tier := drift_tier()
		drifting = false
		if tier > 0 and speed >= 7: give_boost(DRIFT_TIERS[tier].boost * stats.drift, tier)
		# straighten up with a kick back the other way
		slip_v += drift_dir * (3.0 + tier)
	_was_drifting = drifting

	# --- steering ---
	var abs_s: float = abs(speed)
	var low_speed: float = min(1.0, abs_s / 5.0)
	var dir_sign := 1.0 if speed >= 0 else -1.0
	var trn: float
	if drifting:
		# the stick sets the arc; a small dead zone so a resting thumb is the middle arc
		var raw_s: float = ctl.steer * drift_dir
		var s: float = maxf(0.0, raw_s - 0.15) / 0.85 if raw_s >= 0 else minf(0.0, raw_s + 0.15) / 0.85
		var want_trn: float = drift_dir * drift_rate_for(st, s) * low_speed
		# the arc builds with weight: the kart carries its momentum for a moment, then the slide bites
		drift_trn += (want_trn - drift_trn) * min(1.0, 5.0 * dt)
		trn = drift_trn
		var before := drift_tier()
		# sparks charge with how hard you're actually turning: tight lines charge fastest, wide ones slowest,
		# and weaving down a straight with a wide drift barely charges at all
		var bite: float = clampf(abs(drift_trn) / (0.36 * st.turn), 0.35, 1.3)
		drift_time += dt * bite * (0.85 + 0.15 * st.drift)
		if drift_tier() > before: events.append("spark%d" % drift_tier())
		# the back steps out: the kart slides a little toward the outside of the turn while its nose points in,
		# like a real kart drift. Small (a few degrees), so it reads as a slide, not a shove off the road.
		var slide: float = -drift_dir * abs_s * 0.07 * clampf(abs(drift_trn) / (DRIFT_MID * st.turn * st.drift), 0.5, 1.4)
		lat += (slide - lat) * min(1.0, 6.0 * dt)
		if glide and y > 0.1:
			# gliding over the Big Leap: a drift held off the lip keeps its sparks but flies straight,
			# so it can't carry the kart sideways past the air rings or the landing
			trn = 0.0
			lat *= exp(-st.grip * dt)
	else:
		trn = ctl.steer * turn_rate_for(st, speed)
		lat *= exp(-st.grip * dt)
		# yanking the wheel at high speed scrubs a little speed: drifting is the fast way round
		var hard: float = abs(ctl.steer) - 0.7
		if hard > 0 and abs_s > top * 0.75 and not boosting:
			speed -= sign(speed) * hard * 9.0 * dt
	heading -= trn * dir_sign * dt
	# body swing: nose turns into the corner (about 30 to 40 degrees), springs back straight when you let go
	# The kart's path is the arc above; the body is turned well into the corner on top of that (about 30 degrees
	# for karts and saucers, more when you pull it tight), and the camera follows the path, so you see the kart
	# side-on as it slides round. Motorcycles mostly lean instead.
	var swing: float = 0.42 if st.lean < 0.3 else 0.22
	var slip_target: float = -drift_dir * swing * (1.0 + 0.3 * ctl.steer * drift_dir) if drifting else 0.0
	slip_v += ((slip_target - slip) * 40.0 - slip_v * 9.0) * dt
	slip += slip_v * dt
	steer_vis += ((drift_dir if drifting else float(ctl.steer)) - steer_vis) * min(1.0, 10 * dt)
	var wheel_target: float = -drift_dir * (0.35 + 0.2 * (1.0 - ctl.steer * drift_dir)) if drifting else float(ctl.steer) * 0.45
	wheel_vis += (wheel_target - wheel_vis) * min(1.0, 12 * dt)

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
func follow_ground(main: Track, dt: float) -> void:
	var track: Track = branch if branch != null else main
	var g_dist: float = b_dist if branch != null else track_dist
	var g_lat: float = b_lat if branch != null else track_lateral
	var g_idx: int = b_index if branch != null else track_index
	var g := track.ground_at(g_dist, g_lat)
	if branch == null and main.has_meta("lane_raise"): g += main.get_meta("lane_raise").call(g_dist, g_lat) # the hall's staircase
	var hole := not is_finite(g)
	if hole: g = track.center_y(g_dist)
	var gv := (g - ground_y) / dt if ground_ok else 0.0
	var ab := ground_y + y + vy * dt
	vy -= (GLIDE_G if glide and vy < 0 else 22.0) * dt
	ground_y = g; ground_ok = true
	y = ab - g
	if not hole and y <= 0.05 and y > -2.5 and vy <= gv + 0.5:
		if air_time > 0.35 and hop_time > 0.6: events.append("land")
		elif air_time > 0.2: events.append("hopland") # a soft touchdown after a hop
		y = 0
		vy = clampf(gv, -15, 15)
		air_time = 0
		if glide:
			glide = false
			if glide_rings > 0: give_boost(0.5 + 0.4 * glide_rings)
			glide_rings = 0
	else:
		air_time += dt
	var i := track.ring(g_idx)
	var fdot := sin(heading) * track.tx[i] + cos(heading) * track.tz[i]
	var slp := track.slope[i]
	var side := (track.ground_at(g_dist, g_lat + 1) - track.ground_at(g_dist, g_lat - 1)) / 2.0
	if y < 0.3 and is_finite(side):
		pitch = -atan(slp * fdot)
		roll = -atan(side * fdot)

func collide_with_track(track: Track) -> void:
	if branch != null:
		_collide_branch(track)
		return
	var p := track.project(x, z, track_index)
	track_index = p.index
	var lim: float = track.wall_limit(p.index, p.lateral) - stats.radius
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
	if offroad and track.has_meta("paved"):
		# floored places beside the road (the secret passage behind the gallery's bookcases)
		for pz in track.get_meta("paved"):
			if track.in_range(track_dist, pz.from, pz.to) and plat >= pz.lo and plat <= pz.hi: offroad = false

	var dd: float = p.dist - track_dist
	if dd > track.length / 2: dd -= track.length
	if dd < -track.length / 2: dd += track.length
	progress += dd
	track_dist = p.dist
	facing_dot = sin(heading) * p.tx + cos(heading) * p.tz

# Bounce off a wall at sideways offset plat beyond lim (n = the road's sideways direction there).
func _wall_bounce(nx: float, nz: float) -> void:
	var vn := vx * nx + vz * nz
	if vn > 0:
		vx -= nx * vn * 1.3; vz -= nz * vn * 1.3
		var sh := sin(heading)
		var ch := cos(heading)
		speed = (vx * sh + vz * ch) * 0.95
		lat = -vx * ch + vz * sh
		if vn > 5:
			speed *= 0.85
			events.append("bonk")

# A wall along the road at a set sideways offset (the secret bookcases, the staircase banister): put the kart
# back at `to` and bounce off it like off the road's own walls. sgn = which side the wall is on (-1 left, +1 right).
func push_off_line(track: Track, d: float, to: float, sgn: float) -> void:
	var p := track.point_at(d, to)
	x = p.x; z = p.z
	track_lateral = to
	var i := track.idx(d)
	var nx: float = -track.tz[i] * sgn
	var nz: float = track.tx[i] * sgn
	_wall_bounce(nx, nz)
	var along := atan2(track.tx[i], track.tz[i])
	var dh := wrapf(along - heading, -PI, PI)
	if abs(dh) < PI / 2: heading += dh * 0.15

# On a shortcut branch: the branch's own fences and mud, and progress counted along the main road.
var branch_info: Dictionary = {} # {from, to, open_side_until, open_side_after} from the shortcut
func _collide_branch(main: Track) -> void:
	var br: Track = branch
	var p := br.project(x, z, b_index)
	b_index = p.index
	var plat: float = p.lateral
	var lim: float = br.wall_offset_at(p.index) - stats.radius
	# in the Y-junctions the side facing the main road is open
	var open_side: bool = plat > 0 and (p.dist < branch_info.get("open_until", 0.0) or p.dist > br.length - branch_info.get("open_last", 0.0))
	# the plank trail over the bog has no rails: drive off it and you fall in (see TrackExtras.step)
	var bridge = branch_info.get("bridge", null)
	var on_planks: bool = bridge != null and p.dist > bridge[0] and p.dist < bridge[1]
	if abs(plat) > lim and not open_side and not on_planks:
		var sgn := signf(plat)
		var ov: float = abs(plat) - lim
		var nx: float = -p.tz * sgn
		var nz: float = p.tx * sgn
		x -= nx * ov; z -= nz * ov
		_wall_bounce(nx, nz)
		plat = sgn * lim
	b_lat = plat
	b_dist = p.dist
	offroad = abs(plat) > br.half_width_at(p.index) + br.curb_width * 0.6
	var md: float
	if branch_info.has("map"):
		var mp_arr: PackedFloat32Array = branch_info.map
		var fi: float = clampf(b_dist / br.spacing, 0.0, mp_arr.size() - 1.001)
		var i0 := int(fi)
		md = lerpf(mp_arr[i0], mp_arr[i0 + 1], fi - i0)
	else:
		md = branch_info.from + clampf(b_dist / br.length, 0.0, 1.0) * (branch_info.to - branch_info.from)
	var dd: float = md - track_dist
	if dd > main.length / 2: dd -= main.length
	if dd < -main.length / 2: dd += main.length
	progress += dd
	track_dist = main.wrap_dist(md)
	var mp := main.project(x, z, main.idx(track_dist))
	track_index = main.idx(track_dist)
	track_lateral = mp.lateral
	facing_dot = sin(heading) * p.tx + cos(heading) * p.tz

func world_pos() -> Vector3:
	return Vector3(x, ground_y + y, z)
