# The kids' items, item crystals and boost pads (port of src/items.js; full design in docs/items.md):
#   Rocket Boost, Bubble Shield, Oil Slick, Lasso, Swap, T-Rex Stomp,
#   plus Boomerang Bat, Tumbleweed, Dino Eggs, Ghost Mode, Zombie Hands and Chicken Bomb.
# Aim with the stick: up throws forward, down drops behind. Hold the item button with an item that
# drops behind you (oil, tumbleweed, eggs) and it trails behind you, blocking one hit; let go to drop it.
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
	bat = {name = "Boomerang Bat", icon = "batsy"},
	weed = {name = "Tumbleweed", icon = "tumbleweed"},
	eggs = {name = "Dino Eggs", icon = "dino-eggs"},
	ghost = {name = "Ghost Mode", icon = "ghost"},
	hands = {name = "Zombie Hands", icon = "zombie-hands"},
	chicken = {name = "Chicken Bomb", icon = "chicken"},
}
# items that drop behind you: hold the button to trail them as a guard
const DROPPABLE = {oil = true, weed = true, eggs = true}
const LASSO_RANGE := 70.0
const REX_SPEED := 70.0
const OIL_LIFE := 45.0
const MAX_OILS := 10
const ODDS = {
	first = {rocket = 2, shield = 3, oil = 4, eggs = 3, weed = 2, bat = 1},
	front = {rocket = 3, shield = 2, oil = 3, lasso = 1, eggs = 2, weed = 2, bat = 3, ghost = 1},
	mid = {rocket = 3, shield = 2, oil = 1, lasso = 2, swap = 1, trex = 1, bat = 3, chicken = 2, hands = 2, ghost = 2, eggs = 1},
	back = {rocket = 3, shield = 2, lasso = 3, swap = 3, trex = 2, chicken = 3, hands = 2, ghost = 2},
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
	drop_candy(k)

static func stomp(k: Kart) -> void:
	k.stun_time = max(k.stun_time, 1.8)
	k.squash_time = 1.8
	k.speed *= 0.25
	k.drifting = false
	k.events.append("stomp")
	drop_candy(k)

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
	reset_new()

func roll(k: Kart, race) -> String:
	var n: int = race.karts.size()
	var others := n > 1
	var f := (k.place - 1) / float(n - 1) if n > 1 else 0.0
	var table: Dictionary = ODDS.first if k.place == 1 else (ODDS.front if f < 0.3 else (ODDS.mid if f < 0.65 else ODDS.back))
	var list := []
	for id in table:
		if not others and (id in ["lasso", "swap", "trex", "chicken", "hands", "bat"]): continue
		if id == "trex":
			var busy := rex != null
			for o in race.karts:
				if o.item == "trex" or (o.roll_time > 0 and o.roll_item == "trex"): busy = true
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
	return t != null and not t.finished and not race.fx.is_carried(t) and t.y > -0.5 and t.ghost_time <= 0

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
		"bat": throw_bat(k)
		"weed": drop_weed(k)
		"eggs": drop_egg(k)
		"ghost":
			k.ghost_time = max(k.ghost_time, 4.0)
			k.ghostly_time = 4.0
			k.events.append("msg:Boo! Ghost mode!")
		"hands": zombie_hands(k, race)
		"chicken": chicken_bomb(k, race)
	k.item_held = false
	k.events.append("use:" + id)
	use_up(k)
	return true

func drop_oil(k: Kart) -> void:
	var prog := safe_spot(k.progress + 18.0) if k.aim > 0.5 else safe_spot(k.progress - 3.5)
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
	"track_lateral", "progress", "last_good", "ramp_prev", "air_time", "pitch", "roll", "branch", "b_index", "b_dist", "b_lat", "branch_info"]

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

func poof(k, color := Color.WHITE) -> void:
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
			elif l.to.shield_time > 0 or l.to.bolt_time > 0:
				l.blocked = true
				l.to.shield_time = 0
				l.to.events.append("blocked")
				l.from.events.append("msg:Blocked by a shield!")
			elif l.to.item_held and DROPPABLE.has(l.to.item):
				l.blocked = true
				use_up(l.to)
				l.to.item_held = false
				l.to.events.append("blocked")
				l.from.events.append("msg:Blocked!")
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
				if t != null and not t.finished and not race.fx.is_carried(t) and t.ghost_time <= 0:
					if t.shield_time > 0 or t.bolt_time > 0:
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
	step_new(dt, race)

func cpu_wants(k: Kart, race) -> bool:
	if k.item == null:
		k.ai_hold = 0
		k.item_held = false
		return false
	k.ai_hold += 1.0 / 120.0
	var h := k.ai_hold
	# Wolf and T-Rex racers trail droppable items behind them as a guard
	var smart: int = k.skill.get("items", 0) if not k.skill.is_empty() else 0
	k.item_held = smart >= 1 and DROPPABLE.has(k.item)
	if h < 0.8: return false
	if h > 12 and (k.item in ["lasso", "swap", "chicken"]) and not can_target(ahead(k, race), race):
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
		"bat":
			var t = ahead(k, race)
			return (can_target(t, race) and t.progress - k.progress < 70 and h > 1.0) or h > 6
		"weed", "eggs":
			var close := false
			for o in race.karts:
				if o != k and not o.finished and k.progress - o.progress > 3 and k.progress - o.progress < 30: close = true
			return (close and h > 1.5) or h > (14.0 if smart >= 1 else 8.0)
		"hands": return h > 1.5
		"chicken": return can_target(ahead(k, race), race) and h > 1.0
		"ghost":
			var coming: bool = (rex != null and rex.target == k) or not chickens.filter(func(c): return c.target == k).is_empty()
			return coming or h > 4
	return false

# visuals, once per rendered frame
func animate(dt: float, time: float) -> void:
	animate_new(dt, time)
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
	if r.phase == "run" or (r.phase != "jump" and r.x == null):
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


# ======================================================================
# The new power-ups: Boomerang Bat, Tumbleweed, Dino Eggs, Ghost Mode, Zombie Hands, Chicken Bomb.
# Every hit is short and silly (about a second), never a crash.
# ======================================================================
const BAT_SPEED := 55.0
const CHICKEN_SPEED := 48.0

var bat_list: Array = []
var weeds: Array = []
var dinos: Array = []
var hand_list: Array = []
var chickens: Array = []

func _free_list(list: Array) -> void:
	for e in list:
		if is_instance_valid(e.node): e.node.queue_free()
	list.clear()

func reset_new() -> void:
	for l in [bat_list, weeds, dinos, hand_list, chickens]: _free_list(l)

# What happens when a thrown or dropped item reaches a racer: "pass" (ghost or carried),
# "blocked" (shield, or an item held behind them) or "hit".
func hit_kart(t: Kart, kind: String, race) -> String:
	if t.ghost_time > 0 or race.fx.is_carried(t) or t.finished: return "pass"
	if t.bolt_time > 0: return "blocked"
	if t.shield_time > 0:
		t.shield_time = 0
		t.events.append("blocked")
		return "blocked"
	if t.item_held and DROPPABLE.has(t.item):
		use_up(t)
		t.item_held = false
		t.events.append("blocked")
		t.events.append("msg:Your item blocked it!")
		return "blocked"
	var msg := ""
	match kind:
		"bat":
			t.stun_time = max(t.stun_time, 0.9); t.spin_time = 0.8; t.speed *= 0.55; msg = "Bonked by a bat!"
		"weed":
			t.stun_time = max(t.stun_time, 1.0); t.spin_time = 0.9; t.speed *= 0.5; msg = "Tangled in a tumbleweed!"
		"dino":
			t.stun_time = max(t.stun_time, 0.6); t.speed *= 0.6; msg = "Dino bump!"
		"hand":
			t.stun_time = max(t.stun_time, 0.7); t.speed *= 0.5; msg = "Grabbed by zombie hands!"
		"chicken":
			t.stun_time = max(t.stun_time, 1.0); t.spin_time = 0.9; t.speed *= 0.5; msg = "Feathered!"
	t.drifting = false
	t.events.append("bonk")
	t.events.append("hit:" + kind)
	t.events.append("msg:" + msg)
	drop_candy(t)
	return "hit"

# Take one use of the kart's item away (Dino Eggs have three).
func use_up(k: Kart) -> void:
	k.item_count -= 1
	if k.item_count <= 0:
		k.item = null
		k.item_count = 0

func _spot(prog: float, lat: float) -> Dictionary:
	var d := track.wrap_dist(prog)
	var h := track.half_width_at(track.idx(d))
	var l := clampf(lat, -h + 1.2, h - 1.2)
	var p := track.point_at(d, l)
	p.lat = l
	p.hw = h
	return p

func _near(k: Kart, x: float, y: float, z: float, r: float) -> bool:
	return (k.x - x) ** 2 + (k.z - z) ** 2 < r * r and abs(k.ground_y + k.y - y) < 3.0

func throw_bat(k: Kart) -> void:
	var dir := -1.0 if k.aim < -0.5 else 1.0
	var n := Node3D.new()
	var m := Models.model_node("batsy", {width = 2.2, floor = false})
	if m != null: n.add_child(m)
	n.set_meta("rock", m)
	root.add_child(n)
	bat_list.append({owner = k, prog = k.progress + dir * 3, lat = k.track_lateral, dir = dir, phase = "out", gone = 0.0, hits = [], t = 0.0, node = n, x = k.x, y = k.ground_y + 1.2, z = k.z, heading = k.heading})

func drop_weed(k: Kart) -> void:
	var fwd := k.aim > 0.5
	var prog := k.progress + 7.0 if fwd else safe_spot(k.progress - 4.0)
	var n := _weed_node()
	root.add_child(n)
	weeds.append({owner = k, prog = prog, base = k.track_lateral, v = 20.0 if fwd else -9.0, t = 0.0, node = n, x = k.x, y = k.ground_y, z = k.z, heading = k.heading})

func drop_egg(k: Kart) -> void:
	var fwd := k.aim > 0.5
	var prog := safe_spot(k.progress + 18.0) if fwd else safe_spot(k.progress - 3.5)
	var n := Node3D.new()
	var egg := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45; sm.height = 1.2
	egg.mesh = sm
	egg.material_override = TrackBuilder.lit(Color("#f3ead2"))
	egg.position.y = 0.6
	n.add_child(egg)
	for i in 5:
		var spot := MeshInstance3D.new()
		var ss := SphereMesh.new()
		ss.radius = 0.12; ss.height = 0.24
		spot.mesh = ss
		spot.material_override = TrackBuilder.lit(Color("#5fb04a"))
		var a := i * 1.3
		spot.position = Vector3(cos(a) * 0.4, 0.4 + (i % 3) * 0.25, sin(a) * 0.4)
		n.add_child(spot)
	var dino := Models.model_node("trex", {height = 1.7})
	if dino != null:
		dino.visible = false
		n.add_child(dino)
	n.set_meta("egg", [egg] + n.get_children().slice(1, 6))
	n.set_meta("dino", dino)
	root.add_child(n)
	dinos.append({owner = k, prog = prog, lat = k.track_lateral, dir = 1.0 if randf() < 0.5 else -1.0, t = 0.0, node = n, x = k.x, y = k.ground_y, z = k.z, heading = k.heading})

func zombie_hands(k: Kart, race, at = null) -> void:
	var t = ahead(k, race)
	var prog: float
	if at != null: prog = at
	elif can_target(t, race): prog = t.progress + 30.0
	else: prog = k.progress - 30.0 # in first place the hands pop up behind you
	prog = safe_spot(prog)
	var d := track.wrap_dist(prog)
	var h := track.half_width_at(track.idx(d)) - 1.5
	var slots := []
	for i in 6: slots.append(-h + 2 * h * i / 5.0)
	slots.shuffle()
	for i in 4:
		var p := _spot(prog + randf_range(-1.5, 1.5), slots[i])
		var n := _hand_node()
		n.position = Vector3(p.x, p.y - 2.0, p.z)
		n.rotation.y = p.heading + randf_range(-0.5, 0.5)
		root.add_child(n)
		hand_list.append({owner = k, x = p.x, y = p.y, z = p.z, t = -i * 0.12, node = n, life = 6.0})

func chicken_bomb(k: Kart, race) -> void:
	var t = ahead(k, race)
	var n := Node3D.new()
	var m := Models.model_node("chicken", {height = 1.4})
	if m != null: n.add_child(m)
	root.add_child(n)
	chickens.append({owner = k, target = t if can_target(t, race) else null, prog = k.progress + 2, lat = k.track_lateral, t = 0.0, node = n, x = k.x, y = k.ground_y, z = k.z, heading = k.heading})

static func _weed_node() -> Node3D:
	var n := Node3D.new()
	var ball := Node3D.new()
	var m := TrackBuilder.lit(Color("#b08a4e"), {roughness = 1.0})
	var m2 := TrackBuilder.lit(Color("#8a6a36"), {roughness = 1.0})
	for i in 7:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.7 + (i % 3) * 0.1; tm.outer_radius = tm.inner_radius + 0.09
		tm.rings = 18; tm.ring_segments = 4
		r.mesh = tm
		r.material_override = m if i % 2 == 0 else m2
		r.rotation = Vector3(i * 0.9, i * 1.7, i * 0.45)
		ball.add_child(r)
	ball.position.y = 0.95
	n.add_child(ball)
	n.set_meta("ball", ball)
	return n

static func _hand_node() -> Node3D:
	var n := Node3D.new()
	var skin := TrackBuilder.lit(Color("#7fbf5a"), {roughness = 0.8})
	var sleeve := TrackBuilder.lit(Color("#5a4a6a"), {roughness = 0.9})
	var arm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22; cm.bottom_radius = 0.28; cm.height = 1.2; cm.radial_segments = 10
	arm.mesh = cm
	arm.material_override = sleeve
	arm.position.y = 0.6
	n.add_child(arm)
	var palm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.5, 0.22)
	palm.mesh = bm
	palm.material_override = skin
	palm.position.y = 1.4
	n.add_child(palm)
	for i in 4:
		var f := MeshInstance3D.new()
		var fm := CapsuleMesh.new()
		fm.radius = 0.06; fm.height = 0.42
		f.mesh = fm
		f.material_override = skin
		f.position = Vector3(-0.2 + i * 0.13, 1.82, 0)
		f.rotation.z = (i - 1.5) * 0.12
		n.add_child(f)
	var thumb := MeshInstance3D.new()
	var tmh := CapsuleMesh.new()
	tmh.radius = 0.065; tmh.height = 0.36
	thumb.mesh = tmh
	thumb.material_override = skin
	thumb.position = Vector3(0.36, 1.45, 0)
	thumb.rotation.z = -0.9
	n.add_child(thumb)
	return n

# physics for the new items, once per fixed step
func step_new(dt: float, race) -> void:
	var L := track.length
	for i in range(bat_list.size() - 1, -1, -1):
		var b: Dictionary = bat_list[i]
		b.t += dt
		var owner: Kart = b.owner
		if b.phase == "out":
			b.prog += b.dir * BAT_SPEED * dt
			b.gone += BAT_SPEED * dt
			# swoop toward the nearest racer in front of the bat
			var best = null
			var bd := 30.0
			for k in race.karts:
				if k == owner or b.hits.has(k) or k.finished: continue
				var dd: float = (k.progress - b.prog) * b.dir
				if dd > -1 and dd < bd:
					bd = dd; best = k
			if best != null: b.lat += (best.track_lateral - b.lat) * min(1.0, 5 * dt)
			if b.gone > (110.0 if b.dir > 0 else 70.0): b.phase = "back"
		else:
			var to: float = owner.progress - b.prog
			b.prog += sign(to) * min(abs(to), 65.0 * dt)
			b.lat += (owner.track_lateral - b.lat) * min(1.0, 4 * dt)
		var p := _spot(b.prog, b.lat)
		b.x = p.x; b.y = p.y + 1.3; b.z = p.z; b.heading = p.heading + (PI if (b.phase == "back") == (b.dir > 0) else 0.0)
		var done: bool = b.t > 9.0 or (b.phase == "back" and abs(owner.progress - b.prog) < 3)
		for k in race.karts:
			if done: break
			if k == owner or b.hits.has(k): continue
			if _near(k, b.x, b.y - 1.3, b.z, 2.2):
				var r := hit_kart(k, "bat", race)
				if r == "pass": continue
				b.hits.append(k)
				owner.events.append("msg:Bat bonk!" if r == "hit" else "msg:Blocked!")
				if r == "blocked" or b.hits.size() >= 2: b.phase = "back"
		if done:
			b.node.queue_free()
			bat_list.remove_at(i)
	for i in range(weeds.size() - 1, -1, -1):
		var w: Dictionary = weeds[i]
		w.t += dt
		w.prog += w.v * dt
		var d := track.wrap_dist(w.prog)
		var hw := track.half_width_at(track.idx(d))
		var p := _spot(w.prog, w.base + sin(w.t * 1.7) * hw * 0.55)
		w.x = p.x; w.y = p.y; w.z = p.z; w.heading = p.heading
		var gone: bool = w.t > 14.0 or track.gap[track.idx(d)]
		for k in race.karts:
			if gone: break
			if k == w.owner and w.t < 1.5: continue
			if k.y > 1.0: continue
			if _near(k, w.x, w.y, w.z, 2.0):
				var r := hit_kart(k, "weed", race)
				if r != "pass":
					gone = true
					if r == "hit" and k != w.owner: w.owner.events.append("msg:Tumbleweed got 'em!")
		if gone:
			poof_at(Vector3(w.x, w.y + 1, w.z), Color("#d9b26a"))
			w.node.queue_free()
			weeds.remove_at(i)
	for i in range(dinos.size() - 1, -1, -1):
		var e: Dictionary = dinos[i]
		e.t += dt
		var d := track.wrap_dist(e.prog)
		var hw := track.half_width_at(track.idx(d)) - 1.5
		if e.t > 0.7:
			e.lat += e.dir * 3.2 * dt
			if abs(e.lat) > hw:
				e.lat = sign(e.lat) * hw
				e.dir = -e.dir
		var p := _spot(e.prog, e.lat)
		e.x = p.x; e.y = p.y; e.z = p.z; e.heading = p.heading + e.dir * PI / 2
		var gone: bool = e.t > 12.0
		for k in race.karts:
			if gone: break
			if k == e.owner and e.t < 1.2: continue
			if k.y > 1.2: continue
			if _near(k, e.x, e.y, e.z, 1.8):
				var r := hit_kart(k, "dino", race)
				if r != "pass": gone = true
		if gone:
			poof_at(Vector3(e.x, e.y + 0.8, e.z), Color("#9ad16a"))
			e.node.queue_free()
			dinos.remove_at(i)
	for i in range(hand_list.size() - 1, -1, -1):
		var h: Dictionary = hand_list[i]
		h.t += dt
		var up := clampf(h.t / 0.7, 0, 1) if h.t < h.life - 0.5 else clampf((h.life - h.t) / 0.5, 0, 1)
		h.up = up
		var gone: bool = h.t > h.life
		if up > 0.6:
			for k in race.karts:
				if k.y > 1.0 or k.hazard_immune.get("hands", 0.0) > 0: continue
				if _near(k, h.x, h.y, h.z, 1.5):
					k.hazard_immune["hands"] = 1.0
					var r := hit_kart(k, "hand", race)
					if r != "pass":
						h.life = min(h.life, h.t + 0.5)
						break
		if gone:
			h.node.queue_free()
			hand_list.remove_at(i)
	for i in range(chickens.size() - 1, -1, -1):
		var c: Dictionary = chickens[i]
		c.t += dt
		var t = c.target
		if t != null and not can_target(t, race): t = null
		c.prog += CHICKEN_SPEED * dt
		if t != null: c.lat += (t.track_lateral - c.lat) * min(1.0, 3 * dt)
		var p := _spot(c.prog, c.lat)
		c.x = p.x; c.y = p.y; c.z = p.z; c.heading = p.heading
		var gone: bool = c.t > (10.0 if t != null else 4.0)
		if t != null and c.prog >= t.progress - 1.0:
			var r := hit_kart(t, "chicken", race)
			c.x = t.x; c.y = t.ground_y; c.z = t.z
			if r != "pass":
				gone = true
				if r == "hit": c.owner.events.append("msg:Chicken bomb!")
		if gone:
			poof_at(Vector3(c.x, c.y + 1, c.z), Color("#fff6d8"))
			c.node.queue_free()
			chickens.remove_at(i)

# visuals for the new items, once per rendered frame
func animate_new(dt: float, time: float) -> void:
	for b in bat_list:
		b.node.position = Vector3(b.x, b.y + sin(time * 9) * 0.25, b.z)
		b.node.rotation.y = b.heading
		var rock = b.node.get_meta("rock")
		if rock != null: rock.rotation.z = sin(time * 30) * 0.3
	for w in weeds:
		w.node.position = Vector3(w.x, w.y + abs(sin(time * 6)) * 0.4, w.z)
		w.node.rotation.y = w.heading
		w.node.get_meta("ball").rotation.x += dt * w.v * 0.9
	for e in dinos:
		e.node.position = Vector3(e.x, e.y, e.z)
		e.node.rotation.y = e.heading
		var hatched: bool = e.t > 0.7
		for m in e.node.get_meta("egg"): m.visible = not hatched
		if not hatched: e.node.rotation.z = sin(time * 30) * 0.15
		else: e.node.rotation.z = 0
		var dino = e.node.get_meta("dino")
		if dino != null:
			dino.visible = hatched
			dino.position.y = abs(sin(time * 14)) * 0.15
	for h in hand_list:
		var up: float = h.get("up", 0.0)
		h.node.position = Vector3(h.x, h.y - 2.0 + up * 2.0, h.z)
		h.node.rotation.z = sin(time * 7 + h.x) * 0.25 * up
	for c in chickens:
		c.node.position = Vector3(c.x, c.y + abs(sin(time * 18)) * 0.5, c.z)
		c.node.rotation.y = c.heading

func poof_at(pos: Vector3, color: Color) -> void:
	var fake := {x = pos.x, z = pos.z, ground_y = pos.y - 0.8, y = 0.0}
	poof(fake, color)

# the new items on the mini map: [{x, z, color, r}]
func map_marks() -> Array:
	var out := []
	for b in bat_list: out.append({x = b.x, z = b.z, color = Color("#b48cff"), r = 3.0})
	for w in weeds: out.append({x = w.x, z = w.z, color = Color("#d9b26a"), r = 3.0})
	for e in dinos: out.append({x = e.x, z = e.z, color = Color("#9ad16a"), r = 3.0})
	for h in hand_list: out.append({x = h.x, z = h.z, color = Color("#7fbf5a"), r = 2.5})
	for c in chickens: out.append({x = c.x, z = c.z, color = Color("#ffffff"), r = 3.0})
	return out

# ---------------- candy ----------------
# Candy pickups on the road. Each one raises your top speed a little (up to 10). A hit drops 3.
static func drop_candy(k: Kart) -> void:
	if k.candy <= 0: return
	var lose: int = min(3, k.candy)
	k.candy -= lose
	k.events.append("msg:Dropped %d candy!" % lose)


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
						k.item_count = 3 if k.item == "eggs" else 1
						on_pick.call(k)
					break
