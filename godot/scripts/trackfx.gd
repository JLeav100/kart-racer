# Things on a track that move or happen during a race (port of src/trackfx.js):
#  moving hazards, jump ramps, glowing wisp boosts, Batsy the rescue bat, room-by-room light
#  per player's view, and the track's set pieces. All driven by race time.
class_name TrackFX
extends RefCounted

var track: Track
var root: Node3D
var def: Dictionary
var hazards: Array = []
var carries := {} # Kart -> carry state
var bats: Array = []
var wisps: Array = []
var pieces: Array = []
var zones: Array = []
var base := {}
var midnight := false
var hazard_clock := 0.0 # hazard time; runs faster on the final lap ("the manor wakes up")
var hazard_speed := 1.0
var air_rings: Array = [] # glowing rings in the air over the Big Leap: {x, y, z, hit}

func _init(t: Track, r: Node3D, set_pieces: Array) -> void:
	track = t
	root = r
	def = t.def
	pieces = set_pieces
	var th: Dictionary = def.theme
	base = {fog = Color(th.fog), near = th.fogNear, far = th.fogFar, sky = Color(th.skyLight), ground = Color(th.groundLight), i = th.hemiIntensity}
	for z in def.get("ambience", []):
		var zz: Dictionary = z.duplicate()
		zz.fogC = Color(z.fog); zz.skyC = Color(z.sky); zz.groundC = Color(z.ground)
		zones.append(zz)
	for g in def.get("hazards", []):
		for i in g.items.size():
			var it: Dictionary = g.items[i]
			var p := track.point_at(it.at, it.lateral)
			var obj := Creakwood.build_hazard(g.name, i)
			root.add_child(obj)
			var warn: MeshInstance3D = null
			if g.type == "popper":
				# disturbed earth (no glowing circle): a dark mound of soil shows where a grave is about to pop
				warn = Creakwood.cyl(g.r * 0.5, g.r * 0.95, 0.18, 12, TrackBuilder.lit(Color("#4a3424"), {roughness = 1.0}))
				warn.position = Vector3(p.x, p.y + 0.09, p.z)
				warn.visible = false
				warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(warn)
			var ring: MeshInstance3D = null
			if g.has("wave"):
				# the shockwave a landing pumpkin sends out: a glowing ring that rolls outward along the road
				ring = MeshInstance3D.new()
				var tor := TorusMesh.new()
				tor.inner_radius = 0.82; tor.outer_radius = 1.0; tor.rings = 40; tor.ring_segments = 6
				ring.mesh = tor
				var rm := StandardMaterial3D.new()
				rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				rm.cull_mode = BaseMaterial3D.CULL_DISABLED
				rm.albedo_color = Color(1.0, 0.55, 0.15, 0.0)
				ring.material_override = rm
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ring.position = Vector3(p.x, p.y + 0.15, p.z)
				ring.visible = false
				root.add_child(ring)
			hazards.append({group = g, item = it, obj = obj, warn = warn, ring = ring, bx = p.x, by = p.y, bz = p.z, heading = p.heading, state = {}})
	_build_air_rings()
	# the approved wisp art, as a glowing picture that always faces you
	var wm := Creakwood.art_mat("res://textures/wisp.png", 0.7)
	wm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.emission_enabled = false
	var wq := QuadMesh.new()
	wq.size = Vector2(2.6, 2.6)
	for w in def.get("wisps", []):
		var p := track.point_at(w.at, w.lateral)
		var m := MeshInstance3D.new()
		m.mesh = wq
		m.material_override = wm
		m.position = Vector3(p.x, p.y + 1.1, p.z)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		wisps.append({at = w.at, lateral = w.lateral, x = p.x, y = p.y, z = p.z, mesh = m})
	if not wisps.is_empty():
		var p := track.point_at(def.wisps[2].at, def.wisps[2].lateral)
		root.add_child(Creakwood.omni(Color("#bfe9ff"), 2.5, 14.0, Vector3(p.x, p.y + 2, p.z)))
	update_hazards(0.0)

func reset() -> void:
	carries.clear()
	hazard_clock = 0.0
	hazard_speed = 1.0
	for b in bats: b.visible = false

func is_carried(k: Kart) -> bool:
	return carries.has(k)

func pre_step(race_time: float) -> void:
	track.time = max(0.0, race_time)

# ---------- hazards ----------
func _hazard_position(h: Dictionary, t: float) -> Dictionary:
	var it: Dictionary = h.item
	var g: Dictionary = h.group
	var out: Dictionary = h.state
	if g.type == "hopper":
		var k: float = abs(sin(PI * (t + it.get("phase", 0.0)) / g.period))
		out.x = h.bx; out.z = h.bz; out.h = g.height * k
		out.solid = out.h < g.solidBelow
		if g.has("wave"):
			# time since the last landing; the ring grows from the pumpkin out to wave.r over wave.time seconds
			var age := fposmod(t + it.get("phase", 0.0), g.period)
			var wv: Dictionary = g.wave
			out.wave_on = age < wv.time and t > 0.05
			var f: float = clampf(age / wv.time, 0.0, 1.0)
			out.wave_r = g.r * 0.8 + (wv.r - g.r * 0.8) * (1.0 - (1.0 - f) * (1.0 - f))
			out.wave_a = 1.0 - f
			out.landed = out.wave_on and not out.get("was_on", false)
			out.was_on = out.wave_on
	elif g.type == "orbiter":
		var every: float = g.get("every", 8.0)
		var pause: float = g.get("pause", 1.0)
		var mt: float = floor(t / every) * (every - pause) + min(fmod(t, every), every - pause)
		var a: float = it.get("dir", 1.0) * (TAU * mt / g.period) + it.get("phase", 0.0)
		var R: float = it.get("radius", g.radius)
		out.x = h.bx + cos(a) * R; out.z = h.bz + sin(a) * R; out.h = 0.0
		out.angle = a
		out.frozen = fmod(t, every) > every - pause
		out.solid = true
	elif g.type == "popper":
		var c: float = g.up + g.hold + g.down + g.rest
		var u := fposmod(t - it.get("phase", 0.0), c)
		var f: float
		if u < g.up: f = u / g.up
		elif u < g.up + g.hold: f = 1.0
		elif u < g.up + g.hold + g.down: f = 1.0 - (u - g.up - g.hold) / g.down
		else: f = 0.0
		out.x = h.bx; out.z = h.bz; out.h = f * g.height
		out.warn = u > c - 0.6
		out.solid = out.h > 0.5
	return out

func update_hazards(t: float) -> void:
	for h in hazards:
		var s := _hazard_position(h, t)
		var g: Dictionary = h.group
		h.obj.position = Vector3(s.x, h.by + s.h, s.z)
		if g.type == "orbiter":
			h.obj.rotation.y = h.heading + (0.0 if s.frozen else sin(t * 6 + h.bx) * 0.15) + PI
		elif g.type == "hopper":
			var sq: float = 1.0 - (0.4 - s.h) * 0.6 if s.h < 0.4 else 1.0
			h.obj.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
			h.obj.rotation.y = h.heading + PI
			if h.ring != null:
				h.ring.visible = s.wave_on
				if s.wave_on:
					h.ring.scale = Vector3(s.wave_r, 1.0 + s.wave_a * 1.5, s.wave_r)
					(h.ring.material_override as StandardMaterial3D).albedo_color.a = 0.85 * s.wave_a
				if s.landed and sfx != null:
					sfx.play_at("bump", Vector3(s.x, h.by, s.z), 0.7, 30.0)
		elif g.type == "popper":
			h.obj.visible = s.h > 0.02
			h.obj.position.y = h.by - g.height + s.h
			h.obj.rotation.y = h.heading
			if h.warn != null: h.warn.visible = s.warn or s.h > 0.02

func _collide_hazards(k: Kart, dt: float) -> void:
	if k.ghost_time > 0: return
	var ky := k.ground_y + k.y
	for h in hazards:
		var s: Dictionary = h.state
		if s.get("wave_on", false) and abs(ky - h.by) < 3:
			# driving into a pumpkin's shockwave knocks you into a wobble. Any hop clears it (you only need to be
			# off the ground as the ring passes), or go round it on the far side of the road.
			var wd := Vector2(k.x - s.x, k.z - s.z).length()
			var band: float = 0.55 + k.stats.radius
			var wkey: String = h.group.name + "_wave"
			if abs(wd - s.wave_r) < band and wd > h.group.r and k.hazard_immune.get(wkey, 0.0) <= 0:
				k.hazard_immune[wkey] = 1.2
				# decided once, as the ring reaches you: if you're in the air (or mid-hop), it rolls under you
				if k.y >= 0.15 or k.hop_time < 0.45:
					pass
				elif k.shield_time > 0:
					k.events.append("bump")
				else:
					# a shorter, lighter knock than hitting the pumpkin itself
					k.spin_time = max(k.spin_time, 0.5); k.stun_time = max(k.stun_time, 0.35)
					k.speed *= 0.8
					k.drifting = false
					k.events.append("slip")
					k.events.append("hit:" + h.group.name)
		if not s.solid: continue
		if abs(ky - h.by) > 3: continue
		var g: Dictionary = h.group
		var dx: float = k.x - s.x
		var dz: float = k.z - s.z
		var r: float = g.r + k.stats.radius
		var d2 := dx * dx + dz * dz
		if d2 >= r * r: continue
		var d := sqrt(d2)
		if d == 0: d = 0.01
		var nx := dx / d
		var nz := dz / d
		k.x += nx * (r - d); k.z += nz * (r - d)
		if k.hazard_immune.get(g.name, 0.0) > 0: continue
		k.hazard_immune[g.name] = 1.0
		if k.shield_time > 0:
			k.events.append("bump")
			continue
		k.speed *= g.slow
		k.apply_impulse(nx * g.push, nz * g.push)
		if g.get("spin", false):
			# a proper spin-out (the suits of armor in the Entrance Hall)
			k.spin_time = max(k.spin_time, 0.9); k.stun_time = max(k.stun_time, 0.8)
			k.drifting = false
			k.events.append("slip")
		k.events.append("bonk")
		k.events.append("hit:" + g.name)
	for key in k.hazard_immune.keys(): k.hazard_immune[key] -= dt

# physics, once per fixed step (after the karts moved)
func step(dt: float, race_time: float, karts: Array) -> void:
	if race_time > 0: hazard_clock += dt * hazard_speed
	var t: float = hazard_clock
	update_hazards(t)
	for k in karts:
		if carries.has(k):
			_update_carry(k, dt)
			continue
		k.ghost_time = max(0.0, k.ghost_time - dt)
		_collide_hazards(k, dt)
		# launch ramps
		var prev: float = k.ramp_prev if k.ramp_prev != null else k.track_dist
		for r in def.get("ramps", []):
			var a: float = prev - r.at
			var b: float = k.track_dist - r.at
			if abs(a - b) < 20 and a < 0 and b >= 0 and k.y < 1.5 and k.speed > 0:
				var lip := track.point_at(r.at, 0)
				k.heading = lip.heading
				k.lat = 0
				# no free speed: how far you fly is up to how fast you hit the lip (the Big Leap needs a boost)
				k.speed = max(k.speed, r.get("minSpeed", 0.0))
				k.glide = r.get("glide", false)
				k.glide_speed = k.speed
				k.glide_rings = 0
				for ring in air_rings: ring.hit.erase(k)
				k.vy = r.vy
				k.y = max(k.y, 0.06)
				k.events.append("launch")
				if OS.has_feature("debug") and OS.get_cmdline_user_args().has("--leaplog"): print("LEAP %s speed=%.1f boost=%.2f lat=%.1f" % [k.name, k.speed, k.boost_time, k.track_lateral])
		k.ramp_prev = k.track_dist
		# over a gap you fly straight
		var wi := track.ring(k.track_index)
		if track.gap[wi] and k.y > 0.1:
			# with bat wings out the stick leans you a little left or right (to line up with the air rings)
			var want: float = atan2(track.tx[wi], track.tz[wi]) + (-k.steer_in * 0.22 if k.glide else 0.0)
			var dh := wrapf(want - k.heading, -PI, PI)
			k.heading += dh * min(1.0, (5.0 if k.glide else 12.0) * dt)
		if k.glide:
			for ring in air_rings:
				if ring.hit.has(k): continue
				var dx: float = k.x - ring.x
				var dz: float = k.z - ring.z
				var dyr: float = k.ground_y + k.y + 0.8 - ring.y
				if dx * dx + dz * dz < 3.2 * 3.2 and abs(dyr) < 2.6:
					ring.hit[k] = true
					k.glide_rings += 1
					k.events.append("ring")
		# wisps
		for w in wisps:
			if (k.x - w.x) ** 2 + (k.z - w.z) ** 2 < 2.2 * 2.2 and abs(k.ground_y + k.y - w.y) < 3:
				if k.wisp_cool.get(w.at, -1.0) < race_time:
					k.wisp_cool[w.at] = race_time + 4
					k.boost_time = min(1.2, k.boost_time + 0.35)
					k.events.append("wisp")
		var in_gap := track.gap[wi] == 1
		if k.y < 0.2 and k.y > -0.5 and not in_gap: k.last_good = k.track_dist
		# rescue: fell into a gap, got past a wall, or a computer driver got stuck
		var rescue_at = null
		var lg: float = k.last_good if k.last_good != null else k.track_dist
		if k.y < -4:
			var gz = track.zone_at(def.get("gaps"), k.track_dist)
			rescue_at = gz.respawnAt if gz != null else lg
			if gz != null: k.events.append("fall:gap")
		elif k.branch == null and abs(k.track_lateral) > track.wall_limit(k.track_index, k.track_lateral) + 3:
			rescue_at = lg
		elif k.branch != null and abs(k.b_lat) > k.branch.wall_offset_at(k.b_index) + 3:
			rescue_at = lg
		var auto_driven: bool = not k.is_human or k.assist or k.finished
		if race_time > 3 and auto_driven and abs(k.speed) < 1.5: k.stuck_time += dt
		else: k.stuck_time = 0
		if k.stuck_time > 4:
			rescue_at = lg + 4
			k.stuck_time = 0
		if rescue_at != null: start_carry(k, rescue_at)

# Air rings over a gliding jump. Each ring sits on the flight path of a boosted kart (about 35 m/s off the lip),
# shifted left or right, so you steer the bat wings through them; every ring adds to the boost when you land.
func _build_air_rings() -> void:
	var list: Array = def.get("airRings", [])
	if list.is_empty() or def.get("ramps", []).is_empty(): return
	var r: Dictionary = def.ramps[0]
	var path := {}
	var d: float = r.at
	var y := track.center_y(r.at)
	var vy: float = r.vy
	var sp := 35.0
	while d < r.at + 80.0:
		d += sp * 0.01
		vy -= (Kart.GLIDE_G if vy < 0 else 22.0) * 0.01
		y += vy * 0.01
		path[int(d)] = y
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.45, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.45, 1.0)
	mat.emission_energy_multiplier = 2.5
	for a in list:
		var at: float = a.at
		var p := track.point_at(at, a.lateral)
		var ry: float = path.get(int(at), track.center_y(at) + 3.0) + 0.6
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 2.6; tor.outer_radius = 3.1; tor.rings = 40; tor.ring_segments = 10
		ring.mesh = tor
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(p.x, ry, p.z)
		ring.rotation = Vector3(PI / 2, p.heading, 0)
		ring.rotation_order = EULER_ORDER_YXZ
		root.add_child(ring)
		var glow := OmniLight3D.new()
		glow.light_color = mat.albedo_color; glow.light_energy = 1.5; glow.omni_range = 8.0
		glow.position = ring.position
		root.add_child(glow)
		air_rings.append({x = p.x, y = ry, z = p.z, hit = {}, mesh = ring})

func _build_bat() -> Node3D:
	var g := Node3D.new()
	var m := Models.model_node("batsy", {width = 5.0, floor = false})
	if m != null: g.add_child(m)
	g.set_meta("rock", m)
	g.visible = false
	root.add_child(g)
	return g

func start_carry(k: Kart, dist: float) -> void:
	var bat: Node3D = null
	for b in bats:
		if not b.visible:
			bat = b
			break
	if bat == null:
		bat = _build_bat()
		bats.append(bat)
	bat.visible = true
	var to := track.point_at(dist, 0)
	carries[k] = {t = 0.0, bat = bat, dist = dist, from = {x = k.x, y = k.ground_y + k.y, z = k.z, heading = k.heading}, to = to}
	k.drifting = false; k.speed = 0; k.lat = 0; k.vy = 0
	k.branch = null
	k.events.append("rescue")

func _update_carry(k: Kart, dt: float) -> void:
	var c: Dictionary = carries[k]
	c.t += dt
	var T := 1.6
	var from: Dictionary = c.from
	var to: Dictionary = c.to
	var x: float
	var y: float
	var z: float
	var heading: float
	if c.t < 0.4:
		x = from.x; z = from.z; y = from.y - c.t * 3; heading = from.heading
	else:
		var f := Track.smooth(clampf((c.t - 0.4) / 1.0, 0, 1))
		var start_y: float = from.y - 1.2
		x = from.x + (to.x - from.x) * f
		z = from.z + (to.z - from.z) * f
		y = start_y + (to.y - start_y) * f + sin(PI * f) * 5
		var dh := wrapf(to.heading - from.heading, -PI, PI)
		heading = from.heading + dh * f
	k.x = x; k.z = z; k.ground_y = y; k.y = 0; k.heading = heading
	var bat: Node3D = c.bat
	var swoop: float = (0.4 - c.t) * 12 if c.t < 0.4 else 0.0
	bat.position = Vector3(x - sin(heading) * swoop, y + 2.3 + swoop * 0.6, z - cos(heading) * swoop)
	bat.rotation.y = heading
	var flap := sin(c.t * 28) * 0.7
	var rock = bat.get_meta("rock")
	if rock != null:
		rock.rotation.z = flap * 0.25
		rock.position.y = abs(flap) * 0.3
	if c.t >= T:
		var p := track.project(to.x, to.z, to.index)
		var d: float = p.dist - k.track_dist
		if d > track.length / 2: d -= track.length
		if d < -track.length / 2: d += track.length
		k.progress += d
		k.track_index = p.index; k.track_dist = p.dist; k.track_lateral = p.lateral
		k.x = to.x; k.z = to.z; k.heading = to.heading
		k.ground_y = track.ground_at(p.dist, p.lateral)
		if not is_finite(k.ground_y): k.ground_y = to.y
		k.y = 0; k.vy = 0; k.ground_ok = true
		k.speed = 12; k.lat = 0; k.ramp_prev = p.dist
		k.ghost_time = 1.5
		k.last_good = p.dist
		bat.visible = false
		carries.erase(k)

# visuals, once per rendered frame
var sfx = null # set by the game, so set pieces can make sounds in the world

func animate(dt: float, time: float, race_time: float, humans: Array, karts: Array) -> void:
	for w in wisps:
		w.mesh.position.y = w.y + 1.1 + sin(time * 3 + w.at) * 0.3
	var laps: int = def.laps
	midnight = false
	for h in humans:
		if h.lap >= laps and not h.finished: midnight = true
	var ctx := {dt = dt, time = time, race_time = race_time, humans = humans, karts = karts, midnight = midnight, sfx = sfx}
	for p in pieces: p.call(ctx)

# The look of a room for one player's view: fog color/distance, ambient light (and the gallery blackout).
func ambience_for(k) -> Dictionary:
	var fog_c: Color = base.fog
	var near: float = base.near
	var far: float = base.far
	var sky: Color = base.sky
	var inten: float = base.i
	if k != null and not zones.is_empty():
		var d: float = k.track_dist
		var zi := -1
		for i in zones.size():
			if track.in_range(d, zones[i].from, zones[i].to):
				zi = i
				break
		if zi >= 0:
			var z: Dictionary = zones[zi]
			var prev = null
			for o in zones:
				if track.in_range(z.from - 1, o.from, o.to):
					prev = o
					break
			var into := track.wrap_dist(d - z.from)
			var f := Track.smooth(clampf(into / 15.0, 0, 1)) if prev != null else 1.0
			var P: Dictionary = prev if prev != null else {fogC = base.fog, near = base.near, far = base.far, skyC = base.sky, i = base.i}
			fog_c = P.fogC.lerp(z.fogC, f)
			near = P.near + (z.near - P.near) * f
			far = P.far + (z.far - P.far) * f
			sky = P.skyC.lerp(z.skyC, f)
			inten = P.i + (z.i - P.i) * f
		if k.blackout > 0:
			var b := clampf(k.blackout / 0.6, 0, 1)
			var s := sin(PI * b)
			fog_c = fog_c * (1 - 0.8 * s)
			near *= 1 - 0.85 * s
			far = far * (1 - s) + 22 * s
			inten *= 1 - 0.75 * s
	return {fog = fog_c, near = near, far = far, sky = sky, i = inten}
