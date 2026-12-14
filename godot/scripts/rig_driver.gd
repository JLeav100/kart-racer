# A driver with a real skeleton (rigged in Meshy). Instead of a statue in a seat, the driver sits with
# their legs forward, holds the steering wheel or handlebars and turns them as you steer, leans with the
# corner, looks at racers alongside, throws a fist up when they pass someone and flinches when hit.
# Everything is posed in code each frame (no animation files): two-bone reaching for arms and legs, plus
# turns for the spine and head.
class_name RigDriver
extends Node3D

const FULL_HEIGHT := 1.7  # the rigged models come out 1.7 m tall

# Where the hands and feet go, per ride, in meters relative to the seat (x = driver's left, z = forward).
# grip_axis: the steering column the hands turn around (kart wheel) or "bars" (handlebars swing fore/aft).
const RIDES := {
	kart = {grip = Vector3(0.2, 0.6, 0.5), wheel_c = Vector3(0, 0.6, 0.55), column = Vector3(0, 0.55, 0.83), turn = 1.4,
		foot = Vector3(0.2, 0.12, 1.0), lean = 0.06},
	bike = {grip = Vector3(0.4, 0.58, 0.6), bars = true, turn = 0.35,
		foot = Vector3(0.24, -0.3, 0.32), lean = 0.42},
	saucer = {grip = Vector3(0.17, 0.4, 0.56), wheel_c = Vector3(0, 0.4, 0.56), column = Vector3(0, 0.6, 0.8), turn = 0.9,
		foot = Vector3(0.24, 0.0, 0.78), lean = 0.12, console = true},
}

var sk: Skeleton3D
var ride: Dictionary
var s := 1.0          # game meters per model meter
var cut := 0.42       # the seat sits at this fraction of the full height (same as the old legless models)
var _to_skel: Transform3D
var _rest: Array[Transform3D] = []
var _par: PackedInt32Array
var _q: Array[Quaternion] = []
var _g: Array[Transform3D] = []
var B := {}           # bone name -> index
var grip_w := 1.0
var grip_dy := 0.0
var body_k := 0.0
var foot_off := Vector3.ZERO
var _ordered := true # every bone comes after its parent (lets a change refresh only the bones after it)
var arms_k := 1.0  # how far reactions lift the arms (less for flowing clothes)

# where each racer's old legless model was cut (fraction of full height); the seat sits there
const CUT := {"robot": 0.3, "alien": 0.3, "ghost": 0.0, "cowboy": 0.42, "cowgirl": 0.42, "frankie": 0.38, "bride": 0.42,
	"angel-girl": 0.42, "angel-boy": 0.42, "chicken": 0.28, "banana": 0.35}

# per-racer fit, judged from close-up shots: lift (game m) raises a racer who sank into the seat (round bodies
# and tall antennas/combs made the old height rule seat them low), size shrinks a racer who filled the cockpit,
# grip_w spreads the hands for wide shoulders
# arms: how high reactions lift the arms (coats, sleeves and veils stretch when arms go high)
# body: small arms don't read, so the whole body reacts too (0..1)
# foot_dy / foot_dz: feet lower / further forward (a long dress made a wall over the saucer yoke)
# saucer_lift: extra seat height in the alien ship
const TUNE := {
	"robot": {lift = 0.2, grip_w = 1.15},
	"alien": {lift = 0.12, body = 0.6},
	"chicken": {lift = 0.24, grip_w = 1.15, body = 0.8},
	"frankie": {size = 0.7, lift = 0.0, grip_w = 1.2, grip_dy = -0.08, saucer_lift = 0.12},
	"bride": {lift = 0.04, arms = 0.45, foot_dy = -0.15, foot_dz = 0.15},
	"cowboy": {arms = 0.6},
	"cowgirl": {arms = 0.6},
	"angel-boy": {arms = 0.8},
	"banana": {lift = 0.04},
}

static func available(id: String) -> bool:
	return ResourceLoader.exists("res://models/rigs/%s.glb" % id)

func _init(id: String, vehicle_id: String, seated_height: float, cut_frac: float) -> void:
	var scene: Node3D = (load("res://models/rigs/%s.glb" % id) as PackedScene).instantiate()
	cut = cut_frac
	# same size as the old seated model: its height was the part above the cut
	var tune: Dictionary = TUNE.get(id, {})
	s = seated_height / ((1.0 - cut) * FULL_HEIGHT) * float(tune.get("size", 1.0))
	scene.scale = Vector3.ONE * s
	scene.position.y = -cut * FULL_HEIGHT * s + float(tune.get("lift", 0.0))
	if vehicle_id == "saucer": scene.position.y += float(tune.get("saucer_lift", 0.0))
	grip_w = float(tune.get("grip_w", 1.0))
	grip_dy = float(tune.get("grip_dy", 0.0))
	arms_k = float(tune.get("arms", 1.0))
	body_k = float(tune.get("body", 0.0))
	foot_off = Vector3(0, float(tune.get("foot_dy", 0.0)), float(tune.get("foot_dz", 0.0)))
	add_child(scene)
	sk = scene.find_children("*", "Skeleton3D", true, false)[0]
	ride = RIDES.get(vehicle_id, RIDES.kart)
	if ride.get("console", false): grip_dy = 0.0 # the yoke bar is fixed; hands stay on it
	# holder space -> skeleton space (walk the parents: the armature is usually scaled to centimeters)
	var t := Transform3D.IDENTITY
	var n: Node = sk
	while n != self:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	_to_skel = t.affine_inverse()
	var nb := sk.get_bone_count()
	_par.resize(nb)
	for i in nb:
		B[sk.get_bone_name(i)] = i
		_rest.append(sk.get_bone_rest(i))
		_par[i] = sk.get_bone_parent(i)
		_q.append(_rest[i].basis.get_rotation_quaternion())
		_g.append(Transform3D.IDENTITY)
		if _par[i] >= i: _ordered = false
	if ride.get("console", false): _add_console()
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).extra_cull_margin = 1.0 # posed limbs leave the rest-pose bounds
	pose({}, 0.0, 0.0)

# the alien ship has no steering wheel, so a pilot gets a little control yoke on a pedestal to hold
func _add_console() -> void:
	var metal := RideParts.mat("chrome", Color("#e6e9f0"), {roughness = 0.3, metallic = 0.45, clearcoat = 0.8})
	var glow := TrackBuilder.lit(Color("#6ff7c8"), {emission = Color("#6ff7c8"), energy = 1.4})
	var dark := TrackBuilder.lit(Color("#2b2f3a"), {roughness = 0.5, metallic = 0.3})
	var c: Vector3 = ride.wheel_c
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035; cm.bottom_radius = 0.06; cm.height = c.y + 0.05
	post.mesh = cm; post.material_override = metal
	post.position = Vector3(0, (c.y - 0.05) / 2.0, c.z + 0.06)
	add_child(post)
	var bar := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.03; bm.height = ride.grip.x * grip_w * 2.0 + 0.1
	bar.mesh = bm; bar.material_override = dark
	bar.rotation.z = PI / 2
	bar.position = c
	add_child(bar)
	var gem := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05; sm.height = 0.1
	gem.mesh = sm; gem.material_override = glow
	gem.position = c + Vector3(0, 0.05, 0.02)
	add_child(gem)
	_yoke = bar

var _yoke: Node3D = null

func _bone(name: String) -> int:
	return B.get(name, -1)

func _globals() -> void:
	_refresh(0)

# recompute global transforms from bone `from` on (bones are stored parents-first, so nothing before it changes)
func _refresh(from: int) -> void:
	if not _ordered: from = 0
	for i in range(from, _g.size()):
		var l := Transform3D(Basis(_q[i]), _rest[i].origin)
		_g[i] = l if _par[i] < 0 else _g[_par[i]] * l

func _pt(p: Vector3) -> Vector3:
	return _to_skel * p

# turn bone i so that its child (or `child_off`, in the bone's own space) points at `target` (skeleton space)
func _aim(i: int, child: int, target: Vector3) -> void:
	if i < 0 or child < 0: return
	var g := _g[i]
	var cur := (g.basis * _rest[child].origin).normalized()
	var want := (target - g.origin)
	if want.length() < 0.0001: return
	var r := Quaternion(cur, want.normalized())
	var nb := Basis(r) * g.basis
	var pb := _g[_par[i]].basis if _par[i] >= 0 else Basis.IDENTITY
	_q[i] = (pb.inverse() * nb).get_rotation_quaternion()
	_refresh(i)

# turn bone i by `angle` around `axis` (skeleton space)
func _turn(i: int, axis: Vector3, angle: float) -> void:
	if i < 0 or abs(angle) < 0.0001: return
	var nb := Basis(axis.normalized(), angle) * _g[i].basis
	var pb := _g[_par[i]].basis if _par[i] >= 0 else Basis.IDENTITY
	_q[i] = (pb.inverse() * nb).get_rotation_quaternion()
	_refresh(i)

# two-bone reach: upper bone a, lower bone b, end bone c; `pole` pulls the middle joint (elbow/knee) toward it
func _reach(a: int, b: int, c: int, target: Vector3, pole: Vector3) -> void:
	if a < 0 or b < 0 or c < 0: return
	var S := _g[a].origin
	var la := _rest[b].origin.length()
	var lb := _rest[c].origin.length()
	var to := target - S
	var d: float = clampf(to.length(), abs(la - lb) + 0.01, la + lb - 0.01)
	var dir := to.normalized()
	var ca: float = clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var side := (pole - S) - dir * (pole - S).dot(dir)
	if side.length() < 0.0001: side = Vector3.UP
	side = side.normalized()
	var elbow := S + dir * la * ca + side * la * sqrt(1.0 - ca * ca)
	_aim(a, b, elbow)
	_aim(b, c, S + dir * d)

# k: the Kart (or {} for a still pose); called every frame.
# fx: reaction levels from RacerModel, each 0..1 unless noted: glance (radians), cheer (s left), whoa (hit/spin-out),
# throw (s left on an item throw), kick (boost shove), slump (lost a place), celebrate (finished on the podium)
func pose(k, dt: float, time: float, fx := {}) -> void:
	for i in _q.size(): _q[i] = _rest[i].basis.get_rotation_quaternion()
	_globals()
	var is_k: bool = k is Kart
	var steer: float = k.steer_vis if is_k else 0.0
	var boost: bool = k.boost_time > 0 if is_k else false
	var speed_f: float = clampf(abs(k.speed) / 25.0, 0.0, 1.0) if is_k else 0.0
	var glance: float = fx.get("glance", 0.0)
	var cheer: float = fx.get("cheer", 0.0)
	var whoa: float = fx.get("whoa", 0.0)
	var throw_t: float = fx.get("throw", 0.0)
	var kick: float = fx.get("kick", 0.0)
	var slump: float = fx.get("slump", 0.0)
	var party: float = fx.get("celebrate", 0.0)
	var big: bool = fx.get("big", false)       # took the lead: both fists up
	var toss_back: bool = fx.get("back", false) # a dropped item goes over the shoulder
	var ready: float = fx.get("ready", 0.0)     # crouched for the countdown
	var air: float = clampf((k.air_time - 0.15) * 3.0, 0.0, 1.0) if is_k else 0.0
	var big_air: float = clampf((k.air_time - 0.4) * 3.0, 0.0, 1.0) if is_k else 0.0 # real jumps, not hops
	var up := Vector3.UP
	# --- spine: sit up, lean forward for bikes and boosts, lean into the corner ---
	var pitch: float = ride.lean + (0.12 if boost else 0.0)
	pitch -= 0.3 * kick          # the boost shoves you back into the seat for a moment
	pitch += 0.45 * slump        # shoulders drop when someone gets past
	pitch += 0.2 * ready         # hunched over the wheel, waiting for GO
	pitch -= 0.18 * whoa + 0.1 * air + 0.12 * party
	# lean into the corner, and hard into a drift so it reads from behind the kart
	var roll: float = steer * (0.4 if (is_k and k.drifting) else 0.22) * speed_f
	roll += sin(time * 13.0) * 0.12 * whoa # thrown about when hit
	for nm in ["Spine02", "Spine01", "Spine"]:
		var i := _bone(nm)
		_turn(i, Vector3.RIGHT, pitch / 3.0)
		_turn(i, Vector3.FORWARD, -roll / 3.0)
	# --- head: look into the turn, glance at racers alongside, shake when hit, hang it after being passed ---
	var head := _bone("Head")
	var yaw: float = glance + steer * 0.22 * speed_f
	yaw += sin(time * 22.0) * 0.35 * whoa
	yaw += sin(time * 7.0) * 0.28 * slump # "no, no, no"
	yaw += sin(time * 9.0) * 0.2 * party
	_turn(_bone("neck"), up, yaw * 0.4)
	_turn(head, up, yaw * 0.6)
	_turn(head, Vector3.RIGHT, -pitch * 0.6 + 0.35 * slump - 0.25 * kick) # eyes on the road; chin down when passed
	_turn(head, Vector3.FORWARD, roll * 0.5) # tip the head into the corner
	# --- legs: forward to the pedals or pegs; they kick out in the air and on a hit ---
	for side in [1.0, -1.0]:
		var pre := "Left" if side > 0 else "Right"
		var f: Vector3 = ride.foot + foot_off
		var kickout: float = max(air * 0.5, whoa) * 0.12
		var foot := _pt(Vector3(f.x * side * (1.0 + kickout), f.y + kickout * (1.0 + sin(time * 16.0 + side)), f.z))
		var knee_pole := _pt(Vector3(f.x * side * 1.6, 1.2, 0.6))
		_reach(_bone(pre + "UpLeg"), _bone(pre + "Leg"), _bone(pre + "Foot"), foot, knee_pole)
		_aim(_bone(pre + "Foot"), _bone(pre + "ToeBase"), foot + _pt(Vector3(0, -0.1, 1)) - _pt(Vector3.ZERO))
	# --- arms: hands on the wheel or bars, turning with your steering; reactions pull them off ---
	for side in [1.0, -1.0]:
		var pre := "Left" if side > 0 else "Right"
		var g: Vector3 = ride.grip
		g.x *= grip_w
		g.y += grip_dy
		var hand := Vector3(g.x * side, g.y, g.z)
		if ride.get("bars", false):
			# handlebars swing around the steering head: one grip comes back, the other goes forward
			hand.z += side * steer * ride.turn * g.x
		else:
			var c: Vector3 = ride.wheel_c
			hand = c + (hand - c).rotated(ride.column.normalized(), steer * ride.turn * 0.5)
		var right: bool = side < 0
		# a big jump: arms fling out ("whoo!")
		if big_air > 0:
			hand = hand.lerp(Vector3(0.62 * side, 1.0, 0.25), big_air * 0.6 * arms_k)
		# hit or spinning out: both arms fly up and flail
		if whoa > 0:
			var flail := Vector3(0.55 * side, 1.08 + 0.12 * sin(time * 19.0 + side * 1.7), 0.35 + 0.1 * cos(time * 15.0 + side))
			hand = hand.lerp(flail, clampf((whoa - 0.2) * 3.0, 0.0, 1.0) * arms_k) # small bumps only jolt the head
		# finished on the podium: both fists up, pumping in turn
		if party > 0:
			var pump := Vector3(0.45 * side, 1.28 + 0.13 * sin(time * 9.0 + (PI if right else 0.0)), 0.2)
			hand = hand.lerp(pump, party * arms_k)
		# using an item: the right arm winds back and throws (forward, or a toss over the shoulder for a drop)
		if right and throw_t > 0:
			var ph: float = 1.0 - throw_t / 0.5
			var wind := Vector3(-0.38, 1.15, -0.25) if not toss_back else Vector3(-0.35, 0.95, 0.5)
			var rel := Vector3(-0.3, 0.95, 0.95) if not toss_back else Vector3(-0.32, 1.15, -0.45)
			var t2 := hand.lerp(wind, smoothstep(0.0, 0.35, ph)).lerp(rel, smoothstep(0.35, 0.7, ph))
			hand = hand.lerp(t2, clampf(min(ph / 0.1, (1.0 - ph) / 0.25), 0.0, 1.0) * arms_k)
		if cheer > 0 and (right or big):
			# "got 'em!": the right fist goes up and pumps (both fists for taking the lead)
			var fist := Vector3(0.5 * side, 1.3 + 0.12 * sin(time * 14.0 + (PI if right else 0.0)), 0.15) # up and out, clear of the hat
			hand = hand.lerp(fist, cheer * arms_k)
		var elbow_pole := _pt(Vector3(g.x * side * 3.5, -0.5, -0.4)) # elbows out, so steering shows from behind
		_reach(_bone(pre + "Arm"), _bone(pre + "ForeArm"), _bone(pre + "Hand"), _pt(hand), elbow_pole)
	if _yoke != null: _yoke.rotation = Vector3(0, 0, PI / 2 - steer * ride.turn * 0.5)
	# idle life: breathing and the engine's shake
	_turn(_bone("Spine01"), Vector3.RIGHT, sin(time * 2.2) * 0.015)
	position.y = sin(time * 31.0) * 0.008 * speed_f
	for i in _q.size(): sk.set_bone_pose_rotation(i, _q[i])
