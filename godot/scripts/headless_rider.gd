# The headless rider (the kids' idea). On the final lap a ghostly horseman gallops beside Lantern Lane, keeping
# pace with the front-most racer there, and lobs glowing jack-o'-lanterns onto the road ahead. A lantern sits
# on the road for a few seconds (it glows and wobbles first, so you see where it lands); hit one and you spin.
# A race to the finish against a ghost. Shapes only for now: a Meshy model can replace the horse and rider.
class_name HeadlessRider
extends RefCounted

const FROM := 1625.0   # Lantern Lane: where the rider joins
const TO := 1815.0     # and where it peels away into the mist before the finish
const SIDE := 1.0      # gallops on the right-hand side of the road
const THROW_EVERY := 1.5
const LIFE := 4.0      # seconds a lantern stays on the road

var track: Track
var root: Node3D
var node: Node3D
var legs: Array = []
var lantern_proto: Node3D = null
var pumpkins: Array = [] # {n, d, lat, t (age), fly}
var d_r := FROM
var shown := 0.0
var throw_t := 0.0
var greeted := false
var movers: Array

static func build(t: Track, r: Node3D, pieces: Array) -> void:
	var h := HeadlessRider.new()
	h.track = t
	h.root = r
	h._make()
	t.set_meta("rider", h) # (keeps it alive: a Callable alone doesn't)
	pieces.append(h.animate)

func _ghost_mat(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.4
	m.roughness = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _part(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make() -> void:
	node = Node3D.new()
	node.visible = false
	node.scale = Vector3.ONE * 1.3
	root.add_child(node)
	var horse := _ghost_mat(Color(0.45, 0.85, 0.8), 0.55)
	var dark := _ghost_mat(Color(0.12, 0.2, 0.3), 0.85)
	var cape_m := _ghost_mat(Color(0.35, 0.1, 0.45), 0.8)
	var cap := CapsuleMesh.new(); cap.radius = 0.75; cap.height = 3.2
	node.add_child(_part(cap, horse, Vector3(0, 2.3, 0), Vector3(PI / 2, 0, 0)))          # body (along +z = forward)
	var neck := CapsuleMesh.new(); neck.radius = 0.38; neck.height = 1.8
	node.add_child(_part(neck, horse, Vector3(0, 3.2, 1.45), Vector3(-0.7, 0, 0)))         # neck
	var head := CapsuleMesh.new(); head.radius = 0.32; head.height = 1.3
	node.add_child(_part(head, horse, Vector3(0, 3.75, 2.15), Vector3(PI / 2 + 0.5, 0, 0))) # head
	var mane := BoxMesh.new(); mane.size = Vector3(0.12, 0.5, 1.3)
	node.add_child(_part(mane, dark, Vector3(0, 3.6, 1.2), Vector3(-0.7, 0, 0)))
	for e in [-0.18, 0.18]:
		var eye := SphereMesh.new(); eye.radius = 0.09; eye.height = 0.18
		node.add_child(_part(eye, TrackBuilder.glow(Color("#ff5a2a"), 4.0), Vector3(e, 3.95, 2.45)))
	var tail := CylinderMesh.new(); tail.top_radius = 0.18; tail.bottom_radius = 0.04; tail.height = 1.6
	node.add_child(_part(tail, dark, Vector3(0, 2.2, -1.9), Vector3(0.6, 0, 0)))
	# legs: pivots at the hips/shoulders so they can swing in a gallop
	var leg := CylinderMesh.new(); leg.top_radius = 0.16; leg.bottom_radius = 0.1; leg.height = 1.7
	for spot in [Vector3(-0.4, 2.0, 1.1), Vector3(0.4, 2.0, 1.1), Vector3(-0.4, 2.0, -1.1), Vector3(0.4, 2.0, -1.1)]:
		var piv := Node3D.new()
		piv.position = spot
		piv.add_child(_part(leg, horse, Vector3(0, -0.85, 0)))
		var hoof := CylinderMesh.new(); hoof.top_radius = 0.13; hoof.bottom_radius = 0.16; hoof.height = 0.25
		piv.add_child(_part(hoof, dark, Vector3(0, -1.75, 0)))
		node.add_child(piv)
		legs.append(piv)
	# the rider: no head, a high collar, a flowing cape, one arm holding up a lantern
	var torso := CapsuleMesh.new(); torso.radius = 0.4; torso.height = 1.5
	node.add_child(_part(torso, dark, Vector3(0, 3.7, -0.2)))
	var collar := CylinderMesh.new(); collar.top_radius = 0.42; collar.bottom_radius = 0.25; collar.height = 0.4
	node.add_child(_part(collar, cape_m, Vector3(0, 4.55, -0.2)))
	var cape := BoxMesh.new(); cape.size = Vector3(1.2, 1.8, 0.08)
	var cape_n := _part(cape, cape_m, Vector3(0, 3.7, -0.75), Vector3(0.45, 0, 0))
	cape_n.name = "Cape"
	node.add_child(cape_n)
	for s in [-1.0, 1.0]:
		var thigh := CapsuleMesh.new(); thigh.radius = 0.17; thigh.height = 1.0
		node.add_child(_part(thigh, dark, Vector3(s * 0.55, 3.0, 0.1), Vector3(PI / 2.4, 0, 0)))
	var arm := CapsuleMesh.new(); arm.radius = 0.13; arm.height = 1.1
	node.add_child(_part(arm, dark, Vector3(0.55, 4.3, 0.1), Vector3(0, 0, -0.5)))
	var lantern := Models.model_node("jack-o-lantern", {height = 0.9, extra = {emission = Color("#ff9a3a"), emission_energy = 1.2}})
	if lantern != null:
		lantern.position = Vector3(0.95, 4.75, 0.15)
		node.add_child(lantern)
	var glow := Creakwood.omni(Color("#ff8a2a"), 2.5, 9.0, Vector3(0.95, 4.9, 0.15), 120.0)
	glow.shadow_enabled = false
	node.add_child(glow)
	var ghost_l := Creakwood.omni(Color("#7affe0"), 1.6, 8.0, Vector3(0, 2.5, 0), 120.0)
	ghost_l.shadow_enabled = false
	node.add_child(ghost_l)
	movers = track.get_meta("movers", [])
	if not track.has_meta("movers"): track.set_meta("movers", movers)

func _lantern() -> Node3D:
	var n := Models.model_node("jack-o-lantern", {height = 1.6, extra = {emission = Color("#ff9a3a"), emission_energy = 0.9}})
	if n == null:
		n = Node3D.new()
		n.add_child(Creakwood.sphere(0.8, TrackBuilder.glow(Color("#ff8a2a"), 2.0), 12))
	var l := Creakwood.omni(Color("#ff8a2a"), 1.2, 6.0, Vector3(0, 1.0, 0), 80.0)
	l.shadow_enabled = false
	n.add_child(l)
	root.add_child(n)
	return n

func animate(ctx) -> void:
	var dt: float = min(ctx.dt, 0.05)
	var active: bool = track.flip_on # (the final lap)
	# who the rider races: the front-most racer in Lantern Lane, players first
	var target = null
	if active:
		for list in [ctx.humans, ctx.karts]:
			for k in list:
				if k.finished or k.branch != null: continue
				if k.track_dist < FROM - 30 or k.track_dist > TO: continue
				if target == null or k.track_dist > target.track_dist: target = k
			if target != null: break
	var want_show := 1.0 if target != null else 0.0
	shown = move_toward(shown, want_show, dt * 1.2)
	node.visible = shown > 0.01
	if target != null:
		if not greeted:
			greeted = true
			if ctx.sfx != null: ctx.sfx.play_at("ghost", node.position, 1.6, 90.0)
		var aim: float = clampf(target.track_dist + 14.0, FROM, TO + 20.0)
		if d_r < FROM or abs(aim - d_r) > 60.0: d_r = aim - 8.0 # appear just behind and catch up
		d_r = move_toward(d_r, aim, dt * max(8.0, abs(target.speed) * 1.25))
		throw_t -= dt
		if throw_t <= 0.0 and d_r < TO - 30.0:
			throw_t = THROW_EVERY
			_throw(ctx)
	if node.visible:
		var i := track.idx(d_r)
		var lat: float = SIDE * (track.wo[i] + 4.8)
		var p := track.point_at(d_r, lat)
		var gallop: float = ctx.time * 11.0
		node.position = Vector3(p.x, track.center_y(d_r) + abs(sin(gallop)) * 0.35 - (1.0 - shown) * 3.0, p.z)
		node.rotation = Vector3(0, p.heading + PI * 0.5, sin(gallop) * 0.06)
		for n in legs.size():
			legs[n].rotation.x = sin(gallop + (0.0 if n < 2 else PI) + n * 0.4) * 0.8
		var cape: Node3D = node.get_node("Cape")
		cape.rotation.x = 0.55 + sin(ctx.time * 9.0) * 0.15
	_update_pumpkins(ctx, dt)

func _throw(ctx) -> void:
	var land_d: float = d_r + randf_range(24.0, 34.0)
	if land_d > TO: return
	var h := track.half_width_at(track.idx(land_d))
	var land_lat: float = randf_range(-h + 2.0, h - 2.0)
	var n := _lantern()
	var from := node.position + Vector3(0, 4.8, 0)
	pumpkins.append({n = n, d = land_d, lat = land_lat, t = 0.0, from = from, fly = 0.9})
	if ctx.sfx != null: ctx.sfx.play_at("throw", from, 1.0, 50.0)

func _update_pumpkins(ctx, dt: float) -> void:
	for pk in pumpkins.duplicate():
		pk.t += dt
		var p := track.point_at(pk.d, pk.lat)
		var land := Vector3(p.x, track.ground_at(pk.d, pk.lat), p.z)
		if pk.t < pk.fly:
			var f: float = pk.t / pk.fly
			var pos: Vector3 = (pk.from as Vector3).lerp(land, f)
			pos.y += sin(f * PI) * 6.0
			pk.n.position = pos
			pk.n.rotation.x += dt * 9.0
			continue
		if not pk.has("landed"):
			pk.landed = true
			pk.n.rotation = Vector3(0, p.heading + PI, 0)
			if ctx.sfx != null: ctx.sfx.play_at("stomp", land, 0.6, 45.0)
		var age: float = pk.t - pk.fly
		pk.n.position = land + Vector3(0, abs(sin(age * 6.0)) * 0.25 * max(0.0, 1.0 - age), 0)
		if age > LIFE:
			pk.n.scale = Vector3.ONE * max(0.01, 1.0 - (age - LIFE) * 3.0)
			if age > LIFE + 0.33:
				pk.n.queue_free()
				pumpkins.erase(pk)
				continue
		movers.append({d = pk.d, lat = pk.lat, r = 1.0, y = land.y})
		for k in ctx.karts:
			if k.y > 1.0: continue
			var dx: float = k.x - land.x
			var dz: float = k.z - land.z
			var rr: float = 1.0 + k.stats.radius
			if dx * dx + dz * dz > rr * rr: continue
			if k.get_meta("rider_t", -10.0) > ctx.race_time: continue
			k.set_meta("rider_t", ctx.race_time + 1.2)
			if k.shield_time > 0 or k.ghostly_time > 0 or k.ghost_time > 0:
				k.events.append("bump")
				continue
			k.speed *= 0.6
			k.spin_time = max(k.spin_time, 0.8); k.stun_time = max(k.stun_time, 0.6)
			k.drifting = false
			k.events.append("hit:lantern")
			k.events.append("slip")
			pk.t = pk.fly + LIFE # smashed: it fades away
