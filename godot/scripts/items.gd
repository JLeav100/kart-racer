# The kids' six items, item crystals and boost pads (port of src/items.js; full design in docs/items.md):
#   Rocket Boost, Bubble Shield, Oil Slick, Lasso, Swap, T-Rex Stomp.
# Item crystals are fair: the further back you are, the better the items.
class_name Items
extends RefCounted

const ITEMS = {
	rocket = {name = "Rocket Boost", icon = "rocket"},
	shield = {name = "Bubble Shield", icon = "shield"},
	oil = {name = "Oil Slick", icon = "oil-slick"},
	lasso = {name = "Lasso", icon = "lasso"},
	swap = {name = "Swap", icon = "swap"},
	trex = {name = "T-Rex Stomp", icon = "trex"},
}
const LASSO_RANGE := 70.0
const REX_SPEED := 70.0
const OIL_LIFE := 45.0
const MAX_OILS := 10
const ODDS = {
	first = {rocket = 2, shield = 3, oil = 5},
	front = {rocket = 3, shield = 3, oil = 4, lasso = 1},
	mid = {rocket = 3, shield = 2, oil = 2, lasso = 3, swap = 1, trex = 1},
	back = {rocket = 3, shield = 2, oil = 1, lasso = 3, swap = 3, trex = 3},
}

var track: Track
var root: Node3D
var builder: TrackBuilder
var oil_mat: StandardMaterial3D
var rex_model: Node3D
var rex_head: Node3D
var rex = null
var lassos: Array = []
var active_lassos: Array = []
var poofs: Array = []
var slicks: Array = []
var next_id := 1

static func wrap_delta(d: float, L: float) -> float:
	d = fmod(d, L)
	if d > L / 2: d -= L
	if d < -L / 2: d += L
	return d

static func spin_out(k: Kart) -> void:
	k.stun_time = max(k.stun_time, 1.2)
	k.spin_time = 1.0
	k.speed *= 0.45
	k.drifting = false
	k.events.append("slip")

static func stomp(k: Kart) -> void:
	k.stun_time = max(k.stun_time, 1.8)
	k.squash_time = 1.8
	k.speed *= 0.25
	k.drifting = false
	k.events.append("stomp")

func _init(t: Track, r: Node3D, b: TrackBuilder) -> void:
	track = t
	root = r
	builder = b
	oil_mat = StandardMaterial3D.new()
	oil_mat.albedo_texture = load("res://textures/oil.png") # the approved oil slick art
	oil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	oil_mat.roughness = 0.05
	oil_mat.metallic = 0.4
	oil_mat.render_priority = 1
	rex_model = Node3D.new()
	rex_head = Node3D.new()
	rex_model.add_child(rex_head)
	var m := Models.model_node("trex", {height = 6.0})
	if m != null: rex_head.add_child(m)
	rex_model.visible = false
	root.add_child(rex_model)
	track.slicks = slicks
	reset()

func reset() -> void:
	for s in slicks: s.mesh.queue_free()
	slicks.clear()
	rex = null
	rex_model.visible = false
	for l in lassos: l.model.visible = false
	for p in poofs: p.mesh.visible = false
	active_lassos = []

func roll(k: Kart, race) -> String:
	var n: int = race.karts.size()
	var others := n > 1
	var f := (k.place - 1) / float(n - 1) if n > 1 else 0.0
	var table: Dictionary = ODDS.first if k.place == 1 else (ODDS.front if f < 0.3 else (ODDS.mid if f < 0.65 else ODDS.back))
	var list := []
	for id in table:
		if not others and (id == "lasso" or id == "swap" or id == "trex"): continue
		if id == "trex":
			var busy := rex != null
			for o in race.karts:
				if o.item == "trex": busy = true
			if busy: continue
		list.append([id, table[id]])
	var total := 0.0
	for e in list: total += e[1]
	var r := randf() * total
	for e in list:
		r -= e[1]
		if r <= 0: return e[0]
	return list[0][0]

func ahead(k: Kart, race):
	var o: Array = race.order
	if o.is_empty() or k.place < 2: return null
	return o[k.place - 2] if k.place - 2 < o.size() else null

func can_target(t, race) -> bool:
	return t != null and not t.finished and not race.fx.is_carried(t) and t.y > -0.5

# Move a spot backwards (in distance raced) until it is safely on the road (not over a gap or ramp lip).
func safe_spot(prog: float) -> float:
	var L := track.length
	for n in 60:
		var d := track.wrap_dist(prog)
		if track.gap[track.idx(d)] or not is_finite(track.ground_at(d, 0)):
			prog -= 2
			continue
		var hit = null
		for rp in track.def.get("ramps", []):
			var dd := wrap_delta(d - rp.at, L)
			if dd >= -4 and dd <= 4:
				hit = rp
				break
		if hit != null:
			prog -= wrap_delta(d - hit.at, L) + 8
			continue
		break
	return prog

func lasso_target(k: Kart, race):
	var t = ahead(k, race)
	if not can_target(t, race): return null
	return t if t.progress - k.progress <= LASSO_RANGE else null

func use(k: Kart, race) -> bool:
	var id = k.item
	if id == null: return false
	match id:
		"rocket":
			k.give_boost(1.6)
		"shield":
			k.shield_time = 6
			k.events.append("shield")
		"oil":
			drop_oil(k)
		"lasso":
			var t = lasso_target(k, race)
			if t == null:
				k.events.append("msg:Too far to lasso!" if ahead(k, race) != null else "msg:Nobody to lasso!")
				return false
			throw_lasso(k, t)
		"swap":
			var t = ahead(k, race)
			if not can_target(t, race):
				k.events.append("msg:Nobody to swap with!")
				return false
			swap(k, t, race)
		"trex":
			if rex != null: return false
			rex = {owner = k, prog = k.progress - 2, lat = k.track_lateral, phase = "run", t = 0.0, target = null, total = 0.0, x = null}
			k.events.append("roar")
	k.item = null
	k.events.append("use:" + id)
	return true

func drop_oil(k: Kart) -> void:
	var prog := safe_spot(k.progress - 3.5)
	var dist := track.wrap_dist(prog)
	var h := track.half_width_at(track.idx(dist))
	var lat := clampf(k.track_lateral, -h + 1.5, h - 1.5)
	var p := track.point_at(dist, lat)
	var mesh := builder.flat_piece(dist, lat, 3.8, 3.8, oil_mat, 0.12)
	root.add_child(mesh)
	slicks.append({id = next_id, dist = dist, lat = lat, x = p.x, y = p.y, z = p.z, owner = k, age = 0.0, mesh = mesh})
	next_id += 1
	while slicks.size() > MAX_OILS: remove_slick(slicks[0])

func remove_slick(s: Dictionary) -> void:
	s.mesh.queue_free()
	slicks.erase(s)

func _build_lasso() -> Dictionary:
	var g := Node3D.new()
	var rope := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 1.0; cm.radial_segments = 6
	rope.mesh = cm
	rope.material_override = TrackBuilder.lit(Color("#c8954a"))
	var rope_holder := Node3D.new()
	rope.rotation.x = PI / 2
	rope.position.z = 0.5
	rope_holder.add_child(rope)
	g.add_child(rope_holder)
	var loop := Node3D.new()
	var coil := Models.model_node("lasso", {height = 1.8, floor = false})
	if coil != null:
		coil.rotation.x = PI / 2
		loop.add_child(coil)
	g.add_child(loop)
	g.visible = false
	root.add_child(g)
	return {model = g, rope = rope_holder, loop = loop}

func throw_lasso(k: Kart, t: Kart) -> void:
	var l = null
	for x in lassos:
		if not x.model.visible:
			l = x
			break
	if l == null:
		l = _build_lasso()
		lassos.append(l)
	l.from = k; l.to = t; l.t = 0.0; l.done = false; l.blocked = false
	l.model.visible = true
	active_lassos.append(l)
	k.events.append("lasso")

func yank(k: Kart, t: Kart, race) -> void:
	var prog := safe_spot(k.progress - 6)
	var h := track.half_width_at(track.idx(track.wrap_dist(prog)))
	var side := -3.0 if k.track_lateral > 0 else 3.0
	var lat := clampf(k.track_lateral + side, -h + 1.5, h - 1.5)
	poof(t)
	t.move_to(track, prog, lat)
	t.speed = max(0.0, k.speed * 0.6)
	t.stun_time = max(t.stun_time, 0.6)
	t.ghost_time = max(t.ghost_time, 0.8)
	race.fix_lap(t)
	race.snap_cam(t)
	poof(t)
	t.events.append("lassoed")
	k.events.append("msg:Yee-haw!")

const SWAP_KEYS = ["x", "z", "y", "vy", "ground_y", "heading", "speed", "lat", "vx", "vz", "track_index", "track_dist",
	"track_lateral", "progress", "last_good", "ramp_prev", "air_time", "pitch", "roll"]

func swap(a: Kart, b: Kart, race) -> void:
	if b.shield_time > 0:
		b.shield_time = 0
		b.events.append("blocked")
		a.events.append("msg:Blocked by a shield!")
		return
	poof(a); poof(b)
	for key in SWAP_KEYS:
		var v = a.get(key)
		a.set(key, b.get(key))
		b.set(key, v)
	a.drifting = false; b.drifting = false
	a.ghost_time = max(a.ghost_time, 0.6)
	b.ghost_time = max(b.ghost_time, 0.6)
	race.fix_lap(a); race.fix_lap(b)
	race.snap_cam(a); race.snap_cam(b)
	poof(a); poof(b)
	a.events.append("swap"); b.events.append("swapped")

func poof(k: Kart, color := Color.WHITE) -> void:
	var p = null
	for x in poofs:
		if not x.mesh.visible:
			p = x
			break
	if p == null:
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.82; tm.outer_radius = 1.18; tm.rings = 24; tm.ring_segments = 6
		mi.mesh = tm
		var m := TrackBuilder.glow(Color.WHITE, 2.0, {alpha = 1.0})
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		p = {mesh = mi, mat = m, t = 0.0}
		poofs.append(p)
	p.t = 0.0
	p.mat.albedo_color = Color(color, 1.0)
	p.mat.emission = color
	p.mesh.position = Vector3(k.x, k.ground_y + k.y + 0.8, k.z)
	p.mesh.visible = true

func rex_target(owner: Kart, race):
	for o in race.order:
		if o != owner and can_target(o, race): return o
	return null

# physics, once per fixed step
func step(dt: float, race) -> void:
	for i in range(slicks.size() - 1, -1, -1):
		var s: Dictionary = slicks[i]
		s.age += dt
		if s.age > OIL_LIFE:
			remove_slick(s)
			continue
		for k in race.karts:
			if k == s.owner and s.age < 1.0: continue
			if k.y > 0.6 or k.ghost_time > 0 or race.fx.is_carried(k): continue
			if (k.x - s.x) ** 2 + (k.z - s.z) ** 2 > 2.1 * 2.1 or abs(k.ground_y - s.y) > 2: continue
			if k.shield_time > 0: continue
			spin_out(k)
			remove_slick(s)
			break

	for i in range(active_lassos.size() - 1, -1, -1):
		var l = active_lassos[i]
		l.t += dt
		if not l.done and l.t >= 0.45:
			l.done = true
			if not can_target(l.to, race): l.blocked = true
			elif l.to.shield_time > 0:
				l.blocked = true
				l.to.shield_time = 0
				l.to.events.append("blocked")
				l.from.events.append("msg:Blocked by a shield!")
			else: yank(l.from, l.to, race)
		if l.t > 0.9:
			l.model.visible = false
			active_lassos.remove_at(i)

	var r = rex
	if r != null:
		r.t += dt
		r.total += dt
		if r.phase == "run":
			r.target = rex_target(r.owner, race)
			if r.target == null or r.total > 30:
				r.phase = "leave"
				r.t = 0.0
			else:
				r.prog += REX_SPEED * dt
				r.lat += (r.target.track_lateral - r.lat) * min(1.0, 3 * dt)
				if r.prog >= r.target.progress - 5:
					r.phase = "jump"
					r.t = 0.0
					r.jx = r.x if r.x != null else r.target.x
					r.jz = r.z if r.x != null else r.target.z
					r.jy = r.y if r.x != null else r.target.ground_y
		elif r.phase == "jump":
			if r.t >= 0.5:
				var t = r.target
				if t != null and not t.finished and not race.fx.is_carried(t):
					if t.shield_time > 0:
						t.shield_time = 0
						t.events.append("blocked")
					else: stomp(t)
					poof(t, Color("#c5e17a"))
				r.phase = "stay"
				r.t = 0.0
		elif r.phase == "stay":
			if r.t > 0.7:
				r.phase = "leave"
				r.t = 0.0
		elif r.phase == "leave":
			if r.t > 0.6:
				rex = null
				rex_model.visible = false

func cpu_wants(k: Kart, race) -> bool:
	if k.item == null:
		k.ai_hold = 0
		return false
	k.ai_hold += 1.0 / 120.0
	var h := k.ai_hold
	if h < 0.8: return false
	if h > 12 and (k.item == "lasso" or k.item == "swap") and not can_target(ahead(k, race), race):
		k.item = null
		return false
	match k.item:
		"rocket": return h > 1.5 + fmod(k.ai_phase, 2.0)
		"shield":
			var coming: bool = rex != null and rex.target == k and rex.prog > k.progress - 60
			return coming or h > 7
		"oil":
			var close := false
			for o in race.karts:
				if o != k and not o.finished and k.progress - o.progress > 3 and k.progress - o.progress < 25: close = true
			return close or h > 9
		"lasso": return lasso_target(k, race) != null and h > 1.2
		"swap":
			var t = ahead(k, race)
			return can_target(t, race) and (t.progress - k.progress > 15 or h > 5)
		"trex": return rex == null and h > 1.2
	return false

# visuals, once per rendered frame
func animate(dt: float, time: float) -> void:
	for s in slicks:
		s.mesh.visible = s.age < OIL_LIFE - 3 or int(floor(time * 8)) % 2 == 0
	for l in active_lassos:
		var a: Kart = l.from
		var b: Kart = l.to
		var av := Vector3(a.x, a.ground_y + a.y + 1.4, a.z)
		var f: float = min(1.0, l.t / 0.45)
		var bv: Vector3
		var target := Vector3(b.x, b.ground_y + b.y + 1.2, b.z)
		if not l.done or l.blocked:
			var back: float = max(0.0, 1 - (l.t - 0.45) / 0.45) if l.blocked else f
			bv = av.lerp(target, back) + Vector3(0, sin(PI * back) * 3, 0)
		else:
			bv = target
		var m: Node3D = l.model
		m.position = av
		var len: float = max(0.01, av.distance_to(bv))
		if av.distance_to(bv) > 0.02:
			m.look_at(bv, Vector3.UP, true)
		l.rope.scale = Vector3(1, 1, len)
		l.loop.position = Vector3(0, 0, len)
		l.loop.rotation.z = time * 8
		l.loop.scale = Vector3.ONE * (1.2 if (l.done and not l.blocked) else 0.8 + sin(time * 20) * 0.1)
	for p in poofs:
		if not p.mesh.visible: continue
		p.t += dt
		var s: float = 1 + p.t * 9
		p.mesh.scale = Vector3(s, 1, s)
		p.mat.albedo_color.a = max(0.0, 1 - p.t / 0.5)
		if p.t > 0.5: p.mesh.visible = false
	var r = rex
	if r == null:
		rex_model.visible = false
		return
	rex_model.visible = true
	var x: float
	var y: float
	var z: float
	var heading: float
	if r.phase == "run" or (r.phase == "leave" and r.x == null):
		var pt := track.point_at(track.wrap_dist(r.prog), r.lat)
		x = pt.x; y = pt.y; z = pt.z; heading = pt.heading
	elif r.phase == "jump":
		var t: Kart = r.target
		var f: float = min(1.0, r.t / 0.5)
		x = r.jx + (t.x - r.jx) * f
		z = r.jz + (t.z - r.jz) * f
		y = r.jy + (t.ground_y - r.jy) * f + sin(PI * f) * 6
		heading = r.heading if r.has("heading") else t.heading
	else:
		x = r.x; y = r.y; z = r.z; heading = r.heading
		if r.phase == "stay" and r.target != null:
			x = r.target.x; z = r.target.z; y = r.target.ground_y
	r.x = x; r.y = y; r.z = z; r.heading = heading
	var sink: float = r.t * 12 if r.phase == "leave" else 0.0
	rex_model.position = Vector3(x, y - sink, z)
	rex_model.rotation.y = heading
	rex_head.rotation.x = (-0.4 + sin(time * 30) * 0.08) if r.phase == "stay" else sin(time * 11) * 0.1
	if r.phase == "run": rex_model.position.y += abs(sin(time * 22)) * 0.5


# Glowing pads on the road that give a short boost.
class BoostPads:
	var track: Track
	var pads: Array
	func _init(t: Track, root: Node3D, b: TrackBuilder) -> void:
		track = t
		pads = t.def.get("boostPads", [])
		var m := StandardMaterial3D.new()
		m.albedo_texture = Tex.boost_pad()
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 0.45
		for p in pads:
			root.add_child(b.flat_piece(p.at, p.lateral, 4, 6, m, 0.1))
	func check(k: Kart) -> void:
		for p in pads:
			var d := Items.wrap_delta(k.track_dist - p.at, track.length)
			if abs(d) < 3 and abs(k.track_lateral - p.lateral) < 2.4:
				if k.boost_time < 0.6: k.give_boost(1.0)


# Floating item crystals. Drive through one to get an item (fair odds by place).
class ItemBoxes:
	var boxes: Array = []
	func _init(track: Track, root: Node3D) -> void:
		# the approved item pickup: a shimmering soap bubble with a glowing star inside
		var bubble := SphereMesh.new()
		bubble.radius = 1.05
		bubble.height = 2.1
		bubble.radial_segments = 24
		bubble.rings = 12
		var star_mat := StandardMaterial3D.new()
		var star_tex: Texture2D = load("res://textures/star.png")
		star_mat.albedo_texture = star_tex
		star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		star_mat.albedo_color = Color(1.6, 1.5, 1.2)
		var star_q := QuadMesh.new()
		star_q.size = Vector2(1.3, 1.3)
		for at in track.def.get("itemRows", []):
			var h := track.half_width_at(track.idx(at))
			for f in [-0.6, -0.2, 0.2, 0.6]:
				var p := track.point_at(at, f * h)
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.85, 0.95, 1.0, 0.16)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.emission_enabled = true
				m.emission = Color("#6a2cff")
				m.emission_energy_multiplier = 0.35
				m.roughness = 0.02
				m.metallic = 0.5
				m.metallic_specular = 1.0
				m.rim_enabled = true
				m.rim = 1.0
				m.rim_tint = 0.2
				var mi := MeshInstance3D.new()
				mi.mesh = bubble
				mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var st := MeshInstance3D.new()
				st.mesh = star_q
				st.material_override = star_mat
				st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_child(st)
				mi.position = Vector3(p.x, p.y + 1.4, p.z)
				root.add_child(mi)
				boxes.append({mesh = mi, mat = m, x = p.x, y = p.y, z = p.z, respawn = 0.0, hue = randf()})
	static func _octahedron(r: float) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := Vector3(0, r, 0)
		var bot := Vector3(0, -r, 0)
		var ring := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
		for i in 4:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % 4]
			for tri in [[top, a, b], [bot, b, a]]:
				var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
				# Godot's front faces are clockwise, so the outward normal is minus this cross product
				st.set_normal(-n)
				for v in tri: st.add_vertex(v)
		return st.commit()
	func update(dt: float, time: float, karts: Array, roll: Callable, on_pick: Callable) -> void:
		for b in boxes:
			if b.respawn > 0:
				b.respawn -= dt
				b.mesh.visible = b.respawn <= 0
			b.mesh.rotation.y = time * 1.5
			b.mesh.position.y = b.y + 1.4 + sin(time * 2 + b.hue * 6) * 0.25
			b.mat.emission = Color.from_hsv(fmod(time * 0.2 + b.hue, 1.0), 0.7, 0.9) # rainbow shimmer
			if b.respawn > 0: continue
			for k in karts:
				if k.finished: continue
				if (k.x - b.x) ** 2 + (k.z - b.z) ** 2 < 2.2 * 2.2 and abs(k.ground_y + k.y - b.y) < 3:
					b.respawn = 3.0
					b.mesh.visible = false
					if k.item == null and not k.finished:
						k.item = roll.call(k)
						on_pick.call(k)
					break
