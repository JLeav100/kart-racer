# The parts you pick in the ride builder, built from simple shapes so every choice shows on the ride:
# engines sit at the back (pipes and nozzles), wheels fit over the ride's own wheels, paint recolors the body.
# (Meshy versions can replace these later; the positions below stay the same.)
class_name RideParts
extends RefCounted

# Where each ride's wheels are (game space: +z is forward), and their radius and width.
const WHEELS_AT = {
	kart = {r = 0.45, w = 0.34, pts = [Vector3(-0.84, 0.45, -0.87), Vector3(0.84, 0.45, -0.87), Vector3(-0.84, 0.45, 0.77), Vector3(0.84, 0.45, 0.77)]},
	bike = {r = 0.47, w = 0.26, pts = [Vector3(0, 0.47, -0.84), Vector3(0, 0.47, 0.82)]},
	# the saucer has no wheels: its "wheels" are pods underneath
	saucer = {r = 0.32, w = 0.3, pts = [Vector3(-0.62, -0.08, -0.55), Vector3(0.62, -0.08, -0.55), Vector3(-0.62, -0.08, 0.55), Vector3(0.62, -0.08, 0.55)]},
}

static var _mats := {}

static func mat(key: String, color: Color, extra := {}) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := TrackBuilder.lit(color, extra)
	if extra.has("rim"):
		m.rim_enabled = true
		m.rim = extra.rim
	if extra.has("clearcoat"):
		m.clearcoat_enabled = true
		m.clearcoat = extra.clearcoat
	_mats[key] = m
	return m

static func _mesh(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func _cyl(r: float, h: float, r2 := -1.0, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0 else r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

# ---------------- engines ----------------
# exhaust = the ride's exhaust point (Roster.VEHICLES[].model.exhaust)
# The Meshy models of each part (from the concepts Jordan approved). How each one is turned so it faces the
# back of the ride, and how long it is (meters, front to back once turned).
const ENGINE_MODELS := {
	putt = {yaw = -PI / 2, length = 1.05, lift = 0.1},
	rocket = {yaw = -PI / 2, length = 1.05, lift = 0.05},
	zippy = {yaw = -PI / 2, length = 0.8, lift = 0.02},
	drift = {yaw = PI, length = 0.75, lift = 0.1},
}
const WHEEL_SIZE := {monster = 1.32, slick = 1.06, bouncy = 1.15}

# where the engine model sits relative to the exhaust point, per ride: up on the back deck where you can see it
# kart: on the deck between the seat and the wing; bike: up behind the rider, above the back wheel; saucer: on the rim
const ENGINE_SPOT := {kart = Vector3(0, 0.5, 0.66), bike = Vector3(-0.2, 0.66, 0.3), saucer = Vector3(0, 0.4, 0.12)}
const ENGINE_SCALE := {kart = 1.3, bike = 0.85, saucer = 1.2}

static func engine_node(engine_id: String, exhaust: Vector3, vehicle_id := "") -> Node3D:
	var n := Node3D.new()
	n.position = exhaust + Vector3(0, 0, 0.15)
	var em: Dictionary = ENGINE_MODELS.get(engine_id, {})
	if not em.is_empty() and Models.has("engine-" + engine_id):
		var m := Models.model_node("engine-" + engine_id, {yaw = em.yaw, length = em.length * ENGINE_SCALE.get(vehicle_id, 1.0), floor = false, extra = {roughness = 0.45}})
		m.position = Vector3(0, em.lift, 0.2) if vehicle_id == "" else ENGINE_SPOT.get(vehicle_id, Vector3.ZERO) + Vector3(0, em.lift, 0)
		n.add_child(m)
		n.set_meta("model", true)
		# the boost fire comes out of the back of the engine
		var half: float = em.length * ENGINE_SCALE.get(vehicle_id, 1.0) * 0.5
		n.set_meta("nozzle", n.position + m.position + Vector3(0, 0, -half))
		return n
	var chrome := mat("chrome", Color("#e6e9f0"), {roughness = 0.3, metallic = 0.45, clearcoat = 0.8})
	var dark := mat("darkmetal", Color("#4a4e60"), {roughness = 0.4, metallic = 0.4})
	match engine_id:
		"putt":
			# one small round muffler with a short tailpipe
			_mesh(n, _cyl(0.13, 0.5), chrome, Vector3(0, 0, -0.05), Vector3(PI / 2, 0, 0))
			_mesh(n, _cyl(0.06, 0.3), dark, Vector3(0, 0.02, -0.4), Vector3(PI / 2, 0, 0))
			# brass straps and a flared tip so it reads as a little muffler, not a tube
			var brass := mat("brass", Color("#e0a63a"), {roughness = 0.3, metallic = 0.5})
			for zz in [0.12, -0.2]: _mesh(n, _cyl(0.142, 0.05), brass, Vector3(0, 0, zz), Vector3(PI / 2, 0, 0))
			_mesh(n, _cyl(0.09, 0.08, 0.06), brass, Vector3(0, 0.02, -0.58), Vector3(PI / 2, 0, 0))
		"rocket":
			# a big rocket nozzle with red fins and a glowing throat
			var red := mat("rocketred", Color("#d8342c"), {roughness = 0.4, metallic = 0.3, clearcoat = 0.6})
			_mesh(n, _cyl(0.2, 0.55, 0.2), red, Vector3(0, 0.05, 0.05), Vector3(PI / 2, 0, 0))
			_mesh(n, _cyl(0.2, 0.42, 0.36), dark, Vector3(0, 0.05, -0.42), Vector3(PI / 2, 0, 0))
			_mesh(n, _cyl(0.28, 0.03, 0.28), mat("rocketglow", Color("#ff6a2a"), {emission = Color("#ff4a12"), energy = 2.2}), Vector3(0, 0.05, -0.63), Vector3(PI / 2, 0, 0))
			for i in 3:
				var a := i * TAU / 3 + PI / 2
				var fin := BoxMesh.new()
				fin.size = Vector3(0.04, 0.26, 0.34)
				var f := _mesh(n, fin, red, Vector3(cos(a) * 0.27, 0.05 + sin(a) * 0.27, -0.05))
				f.rotation.z = a - PI / 2
		"zippy":
			# twin short pipes with bright green tips
			var green := mat("zippygreen", Color("#4dff7c"), {emission = Color("#2bff66"), energy = 1.2})
			for sx in [-1, 1]:
				_mesh(n, _cyl(0.085, 0.5), chrome, Vector3(sx * 0.2, 0, -0.1), Vector3(PI / 2 - 0.12, 0, 0))
				_mesh(n, _cyl(0.1, 0.07), green, Vector3(sx * 0.2, 0.04, -0.37), Vector3(PI / 2 - 0.12, 0, 0))
		"drift":
			# four tall purple stacks fanned out, angled up and back
			var purple := mat("driftpurple", Color("#a03cff"), {roughness = 0.25, metallic = 0.7})
			var tip := mat("drifttip", Color("#e9b6ff"), {emission = Color("#c45cff"), energy = 1.5})
			for i in 4:
				var x := (i - 1.5) * 0.17
				var p := Node3D.new()
				p.position = Vector3(x, 0.05, -0.05)
				p.rotation = Vector3(-0.75, 0, -x * 0.9)
				n.add_child(p)
				_mesh(p, _cyl(0.055, 0.7), purple, Vector3(0, 0.35, 0))
				_mesh(p, _cyl(0.07, 0.06), tip, Vector3(0, 0.72, 0))
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

# ---------------- wheels ----------------
# returns {node, lift}: lift = how much higher the ride sits on these wheels
static func wheels_node(wheel_id: String, vehicle_id: String) -> Dictionary:
	var n := Node3D.new()
	var info: Dictionary = WHEELS_AT[vehicle_id]
	var lift := 0.0
	if wheel_id == "standard": return {node = n, lift = 0.0, spinners = [], steerers = []}
	var spinners := []
	var steerers := [] # front wheels turn with the steering (and point outward in a drift)
	var saucer := vehicle_id == "saucer"
	for p in info.pts:
		var side := 0.0 if abs(p.x) < 0.01 else (1.0 if p.x > 0 else -1.0)  # bikes: wheels on the center line
		var w := Node3D.new()
		w.position = p
		n.add_child(w)
		if p.z > 0 and not saucer: steerers.append(w)
		var axle := Node3D.new() # spins around x as the ride rolls
		w.add_child(axle)
		spinners.append(axle)
		if Models.has("wheels-" + wheel_id):
			# the Meshy wheel, hub facing out on each side
			var r: float = info.r * WHEEL_SIZE.get(wheel_id, 1.1) * (1.12 if saucer else 1.0)
			lift = r - info.r
			w.position = p + Vector3(side * 0.08 if not saucer else 0.0, lift, 0)
			var yaw := PI / 2 if side >= 0 else -PI / 2
			var wm := Models.model_node("wheels-" + wheel_id, {height = r * 2.0, yaw = yaw, floor = false, extra = {roughness = 0.5}})
			axle.add_child(wm)
			continue
		match wheel_id:
			"monster":
				# big chunky off-road tyres with tread blocks and a yellow hub
				var r: float = info.r * (1.32 if not saucer else 1.5)
				var wd: float = info.w * 1.6
				lift = r - info.r
				w.position = p + Vector3(side * 0.14 if not saucer else 0.0, lift, 0)
				var tyre := mat("monstertyre", Color("#1f1f24"), {roughness = 0.95})
				_mesh(axle, _cyl(r, wd, -1, 28), tyre, Vector3.ZERO, Vector3(0, 0, PI / 2))
				for t in 16:
					var a := t * TAU / 16
					var blk := BoxMesh.new()
					blk.size = Vector3(wd * 0.92, r * 0.1, r * 0.2)
					_mesh(axle, blk, tyre, Vector3(0, cos(a) * r, sin(a) * r), Vector3(-a, 0, 0))
				_mesh(axle, _cyl(r * 0.45, wd * 1.08, -1, 20), mat("monsterhub", Color("#ffcf2e"), {roughness = 0.4, metallic = 0.6}), Vector3.ZERO, Vector3(0, 0, PI / 2))
				_mesh(axle, _cyl(r * 0.16, wd * 1.16, -1, 12), mat("chrome", Color("#e6e9f0"), {roughness = 0.3, metallic = 0.45, clearcoat = 0.8}), Vector3.ZERO, Vector3(0, 0, PI / 2))
			"slick":
				# low, wide, shiny racing slicks with a red rim and a white stripe
				var r: float = info.r * 1.06
				var wd: float = info.w * 1.25
				lift = r - info.r
				w.position = p + Vector3(0, lift, 0)
				_mesh(axle, _cyl(r, wd, -1, 32), mat("slicktyre", Color("#141418"), {roughness = 0.12, metallic = 0.0, clearcoat = 1.0}), Vector3.ZERO, Vector3(0, 0, PI / 2))
				_mesh(axle, _cyl(r * 0.56, wd * 1.04, -1, 28), mat("slickrim", Color("#e8263b"), {roughness = 0.3, metallic = 0.7}), Vector3.ZERO, Vector3(0, 0, PI / 2))
				var ring := TorusMesh.new()
				ring.inner_radius = r * 0.8; ring.outer_radius = r * 0.88; ring.rings = 28; ring.ring_segments = 8
				_mesh(axle, ring, mat("slickstripe", Color("#ffffff"), {emission = Color("#ffffff"), energy = 0.3}), Vector3(side * wd * 0.53, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.25, 1))
			"bouncy":
				# shiny party balloons instead of wheels, each a different color, tied with a knot
				var cols := [Color("#ff6fae"), Color("#5ec8ff"), Color("#ffd23d"), Color("#7cf06a")]
				var ci: int = info.pts.find(p) % cols.size()
				var r: float = info.r * (1.12 if vehicle_id == "kart" else 1.22)
				lift = r - info.r
				w.position = p + Vector3(side * 0.05 if not saucer else 0.0, lift, 0)
				var sm := SphereMesh.new()
				sm.radius = r; sm.height = r * 2.1; sm.radial_segments = 28; sm.rings = 14
				var bm := mat("balloon%d" % ci, cols[ci], {roughness = 0.08, metallic = 0.0, rim = 0.6, clearcoat = 1.0})
				_mesh(axle, sm, bm, Vector3.ZERO, Vector3.ZERO, Vector3(0.82, 1, 1))
				var knot := SphereMesh.new()
				knot.radius = r * 0.12; knot.height = r * 0.24
				_mesh(axle, knot, bm, Vector3(side * r * 0.8, 0, 0))
	if saucer and Models.has("wheels-" + wheel_id):
		lift = 0.32 # stand the saucer up on its wheels so they show whole, not sliced by the hull
	elif saucer and wheel_id == "monster":
		lift = 0.18
	elif saucer:
		lift = 0.1
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return {node = n, lift = lift, spinners = spinners, steerers = steerers}

# ---------------- icons for the lobby ----------------
# A part on its own, centered, for rendering an icon.
static func icon_node(kind: String, id: String) -> Node3D:
	if kind == "engine":
		var e := engine_node(id, Vector3.ZERO)
		e.position = Vector3.ZERO
		e.rotation.y = PI * 0.75
		return e
	var holder := Node3D.new()
	var w := wheels_node(id if id != "standard" else "standard", "kart")
	if id == "standard":
		# the ride's own wheels look like this: plain black tyre, grey hub
		var axle := Node3D.new()
		holder.add_child(axle)
		_mesh(axle, _cyl(0.45, 0.34, -1, 28), mat("stdtyre", Color("#2a2a30"), {roughness = 0.9}), Vector3.ZERO, Vector3(0, 0, PI / 2))
		_mesh(axle, _cyl(0.26, 0.36, -1, 20), mat("stdhub", Color("#b8bcc6"), {roughness = 0.4, metallic = 0.6}), Vector3.ZERO, Vector3(0, 0, PI / 2))
		axle.rotation.y = PI * 0.3
		return holder
	# just one wheel from the set
	var first: Node3D = w.node.get_child(0)
	w.node.remove_child(first)
	first.position = Vector3.ZERO
	first.rotation.y = PI * 0.12 # mostly side-on, so the colored hub shows
	holder.add_child(first)
	w.node.free()
	return holder
