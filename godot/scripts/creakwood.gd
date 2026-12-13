# Track: "Creakwood Manor" (haunted house). Port of src/tracks/creakwood-manor.js.
# Full design: docs/tracks/haunted-house.md
#
# A lap: Moonrise Gate -> Pumpkin Patch Rollers -> Grinning Door & Musical Chairs Ballroom -> Peekaboo Gallery ->
# Cuckoo Tower Corkscrew -> Rocking Attic -> Rooftop Ridge & the Big Leap -> Banister Slide (over the start) ->
# Popping Graves -> Wisp Bog -> Lantern Lane.
# Points are [x, z, height, width]; other positions are d = meters along the track from the start line.
class_name Creakwood
extends RefCounted

static func definition() -> Dictionary:
	return {
		id = "creakwood-manor", name = "Creakwood Manor", seed = 31, laps = 3, width = 16.0, shoulder = 5.0,
		music = "creakwood",
		points = [
			[0, 0, 0, 16], [60, 0, 0, 16], [115, 2, 0, 16], [155, 20, 1.5, 18], [172, 55, 3.5, 18], [160, 90, 1, 18],
			[172, 125, 3, 18], [165, 155, 3, 16], [140, 172, 3, 12], [110, 178, 3, 24], [80, 172, 3, 24], [55, 178, 3, 20],
			[30, 183, 3, 11], [8, 178, 3, 11],
			[-50, 182, 3, 14], [-71.2, 190.8, 4.5, 14], [-80, 212, 6, 14], [-71.2, 233.2, 7.5, 14], [-50, 242, 9, 14],
			[-28.8, 233.2, 10.5, 14], [-20, 212, 12, 14], [-28.8, 190.8, 13.5, 14], [-50, 182, 15, 14], [-71.2, 190.8, 16.5, 14],
			[-80, 212, 18, 14], [-71.2, 233.2, 19.5, 14], [-50, 242, 21, 14],
			[-20, 243, 21, 14], [5, 240, 21, 14], [30, 225, 21, 14], [38, 200, 21, 12], [38, 175, 21, 12], [38, 160, 21.5, 12],
			[40, 140, 17, 16], [55, 105, 15.5, 16], [65, 70, 13.5, 16], [55, 35, 11, 16], [45, 5, 9.5, 16], [42, -25, 8.5, 16],
			[30, -65, 4, 16], [-5, -108, 0, 16], [-45, -122, 0, 16], [-90, -196, 0, 16], [-146, -206, 0, 16], [-212, -132, 0, 16], # Wisp Bog: a wide loop, so the Mausoleum Run is worth the risk
			[-176, -65, 0, 16], [-140, -18, 0, 16], [-90, -2, 0, 16], [-40, 0, 0, 16],
		],
		# the rooms are a little wider than the road: a low rail is the edge for the karts, and the furniture
		# stands on the floor between the rail and the walls (outer)
		interiors = [
			{from = 330.0, to = 430.0, roofH = 11.0, wallH = 11.0, shoulder = 2.0, outer = 6.0, railH = 0.9, style = "ballroomRoom"},
			{from = 430.0, to = 529.0, roofH = 7.0, wallH = 7.0, shoulder = 2.0, outer = 3.0, railH = 0.8, style = "galleryRoom"},
			{from = 815.0, to = 890.0, roofH = 10.0, wallH = 4.0, shoulder = 2.0, outer = 6.0, railH = 0.8, gable = true, style = "atticRoom"},
		],
		surfaces = [
			{from = 286.0, to = 331.0, style = "drive"}, {from = 331.0, to = 430.0, style = "ballroom"}, {from = 430.0, to = 529.0, style = "gallery"},
			{from = 529.0, to = 811.0, style = "tower"}, {from = 811.0, to = 895.0, style = "attic"},
			{from = 895.0, to = 985.0, style = "roof"}, {from = 985.0, to = 1105.0, style = "banister"},
			{from = 1105.0, to = 1155.0, style = "bridge"}, {from = 1155.0, to = 1200.0, style = "banister"},
			{from = 1203.0, to = 1298.0, style = "graveyard"},
		],
		bank = [{from = 529.0, to = 811.0, deg = 6.0}, {from = 1035.0, to = 1082.0, deg = 10.0}, {from = 1300.0, to = 1607.0, deg = 6.0}],
		rocking = {from = 818.0, to = 862.0, deg = 8.0, period = 6.0},
		# final lap: the Peekaboo Gallery turns upside down and you race along its ceiling
		flip = {from = 438.0, to = 526.0, ramp = 12.0, h = 7.0},
		# The Big Leap: only a boosted kart (boost pad, drift sparks or a rocket) glides far enough to land past 1015.
		gaps = [{from = 963.0, to = 1015.0, respawnAt = 1020.0}],
		ramps = [{at = 962.0, vy = 4.5, glide = true}],
		airRings = [{at = 978.0, lateral = -4.0}, {at = 992.0, lateral = 4.0}, {at = 1005.0, lateral = -2.0}],
		noBrake = [{from = 935.0, to = 963.0}],
		safeBands = [
			{from = 135.0, to = 300.0, half = 2.4, c = 0.0},
			{from = 352.0, to = 424.0, half = 2.9, c = 0.0},
			{from = 1205.0, to = 1295.0, half = 2.5, c = [[1208, 0], [1222, 3], [1249, 3], [1255, -3], [1286, -3], [1295, 0]]},
			{from = 928.0, to = 962.0, half = 1.8, c = 0.0}, # line up on the boost pad before the Big Leap (kept last: ManorDecor uses safeBands[1])
		],
		boostPads = [
			{at = 250.0, lateral = 0.0}, {at = 398.0, lateral = 0.0}, {at = 421.0, lateral = -8.8}, # (421: where the staircase jump lands)
			 {at = 600.0, lateral = -4.0}, {at = 720.0, lateral = -4.0},
			{at = 948.0, lateral = 0.0}, {at = 1075.0, lateral = -3.0}, {at = 1727.0, lateral = 0.0},
		],
		itemRows = [200.0, 434.0, 690.0, 1035.0, 1657.0],
		wisps = [{at = 1420.0, lateral = -4.0}, {at = 1426.0, lateral = -4.0}, {at = 1432.0, lateral = -4.0}, {at = 1438.0, lateral = -4.0}, {at = 1444.0, lateral = -4.0}],
		hazards = [
			{name = "pumpkin", type = "hopper", r = 1.6, slow = 0.75, push = 3.0, spin = true, period = 1.6, height = 2.8, solidBelow = 0.9, wave = {r = 6.5, time = 0.8}, # wave leaves a clear lane on the far side of the road
				items = _items([[150, 5.5], [172, -5.5], [222, 5.5], [240, -5.5], [268, 5.5], [290, -5.5]], "hopper")},
			{name = "chair", type = "orbiter", r = 1.6, slow = 0.6, push = 3.0, spin = true, period = 5.0, radius = 2.0, every = 8.0, pause = 1.0,
				items = _items([[366, -8], [378, 8], [390, -8], [402, 8], [414, -8, 1.5]], "orbiter")},
			{name = "grave", type = "popper", r = 1.3, slow = 0.65, push = 4.0, up = 0.4, hold = 1.2, down = 0.4, rest = 1.2, height = 2.2,
				items = _items([[1228, -2.5], [1228, -6.5], [1237, -2.5], [1246, -2.5], [1246, -6.5], [1264, 2.5], [1264, 6.5], [1273, 2.5], [1282, 2.5], [1282, 6.5]], "popper")},
		],
		ambience = [
			{from = 330.0, to = 430.0, fog = "#2a1c14", near = 50.0, far = 170.0, sky = "#ffdca0", ground = "#2a1a10", i = 1.4},
			{from = 430.0, to = 529.0, fog = "#24141c", near = 35.0, far = 130.0, sky = "#ffc890", ground = "#1a1010", i = 1.1},
			{from = 529.0, to = 812.0, fog = "#2a2030", near = 50.0, far = 220.0, sky = "#ffcf8a", ground = "#2a1c14", i = 1.3},
			{from = 812.0, to = 895.0, fog = "#120c0a", near = 25.0, far = 120.0, sky = "#9aa0c8", ground = "#1a120c", i = 0.8},
			{from = 895.0, to = 1198.0, fog = "#2c3268", near = 120.0, far = 520.0, sky = "#a8b4ff", ground = "#262a40", i = 1.7},
			{from = 1198.0, to = 1617.0, fog = "#1e3036", near = 50.0, far = 230.0, sky = "#9ad8c8", ground = "#16222a", i = 1.3},
		],
		styles = {
			graveyard = {roadTex = "res://textures/manor/dirt.png", roadRepeat = 7.0, texShoulder = true, curbA = "#5a5464", curbB = "#3a3644", shoulder = "#3e2c1e", roadRough = 0.95},
			drive = {roadTex = "res://textures/manor/drive.png", roadRepeat = 8.0, texShoulder = true, curbA = "#8a8494", curbB = "#5a5464", shoulder = "#3a3644", roadRough = 0.85},
			ballroom = {roadTex = "res://textures/manor/foyer_floor.png", roadRepeat = 8.0, roadRough = 0.25, texShoulder = true, curbA = "#c9a24a", curbB = "#2a1a12", shoulder = "#2a1a12"},
			gallery = {roadTex = "res://textures/manor/gallery_floor.png", roadRepeat = 5.0, roadRough = 0.45, texShoulder = true, curbA = "#b8903c", curbB = "#2a1810", shoulder = "#2a1810"},
			tower = {road = "#3a3f5a", roadLine = "#ffc35a", curbA = "#ffc35a", curbB = "#2a2a40", shoulder = "#262a40", wallA = "#2a2c48", wallB = "#3c3f66", under = "#1c1e30"},
			attic = {roadTex = "res://textures/manor/attic_floor.png", roadRepeat = 6.0, roadRough = 0.8, texShoulder = true, curbA = "#5a4028", curbB = "#8a6a48", shoulder = "#4a3622", wallA = "#4a3622", wallB = "#5a4430"},
			roof = {road = "#4a4658", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#2b2238", shoulder = "#3a3448", wallA = "#2b2238", wallB = "#3a3050"},
			banister = {road = "#6a4428", roadLine = "#f2d8a0", planks = true, curbA = "#f2d8a0", curbB = "#4a2c18", shoulder = "#4a2c18", wallA = "#5a3820", wallB = "#6a4428", cap = "#8a5a30", under = "#3a2414"},
			bridge = {road = "#6d6878", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#f4f0e8", shoulder = "#5a5664", wallA = "#7d7584", wallB = "#8d8594", cap = "#a49cae", under = "#4a4654"},
			ballroomRoom = {wall = "#1f3b2c", trim = "#3a1a10", roof = "#2a1410", wallTex = "res://textures/manor/foyer_wall.png", wallRepeat = 4.4,
				roofTex = "res://textures/manor/foyer_ceiling.png", roofRepeat = 9.0, floorTex = "res://textures/manor/foyer_floor.png",
				rail = "#2a1810", railCap = "#c9a24a", outsideTex = "res://textures/manor/siding.png"},
			galleryRoom = {wall = "#3a1e36", trim = "#101810", roof = "#20140e", wallTex = "res://textures/manor/gallery_wall.png", wallRepeat = 3.2,
				roofTex = "res://textures/manor/gallery_ceiling.png", roofRepeat = 7.0, floorTex = "res://textures/manor/gallery_floor.png",
				rail = "#2a1810", railCap = "#b8903c", outsideTex = "res://textures/manor/siding.png"},
			atticRoom = {wall = "#5a4430", trim = "#2a1c10", roof = "#3a2a1c", wallTex = "res://textures/manor/attic_wall.png", wallRepeat = 3.0,
				roofTex = "res://textures/manor/attic_roof.png", floorTex = "res://textures/manor/attic_floor.png",
				rail = "#3a2614", railCap = "#6a4a2a", outsideTex = "res://textures/manor/siding.png"},
		},
		theme = {
			# a deep blue-violet night that matches the cold moon (approved night-sky concept)
			sky = ["#0b0a26", "#232a66", "#4a5294"],
			moonTex = "res://textures/moon.png", moonFrom = 962.0, moonTo = 990.0, moonElevation = 0.16, moonSize = 0.17, halo = "#7f95ff",
			fog = "#2a2f62", fogNear = 80.0, fogFar = 420.0,
			skyLight = "#8e9cff", groundLight = "#22263a", hemiIntensity = 1.6,
			sunColor = "#bccbff", sunIntensity = 1.5,
			ground = "#3f5a3a", groundDark = "#344d30", groundLightTone = "#4b6a44",
			shoulder = "#5b4a3a", road = "#4a4650", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#f4f0e8",
			wallA = "#2d2238", wallB = "#4a3a5c", pillar = "#3a2e44",
			archColor = "#3a2a4a", archModel = "start-arch", bannerBg = "#ff7a1a", bannerText = "#2b1b4a",
		},
	}

# Sliding trunks: heavy travel trunks loose on the Rocking Attic floor. When the floor tilts they slide downhill
# across the road and thump into the rail, then slide back on the next tilt. Watch the tilt and pass on the high
# side, or squeeze through the gap between them. A hit spins you round.
static func _sliding_trunks(track: Track, root: Node3D, pieces: Array) -> void:
	var wood := TrackBuilder.lit(Color("#6a3e1e"), {roughness = 0.75})
	var dark := TrackBuilder.lit(Color("#3a2010"), {roughness = 0.8})
	var brass := TrackBuilder.lit(Color("#c9a04a"), {metallic = 0.8, roughness = 0.3})
	var trunks := []
	var spots := [[830.0, -3.0], [843.0, 4.0], [856.0, -5.0]]
	var movers := []
	track.set_meta("movers", movers)
	for k in spots.size():
		var n := Node3D.new()
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(2.6, 1.3, 1.6)
		body.mesh = bm; body.material_override = wood; body.position.y = 0.65
		n.add_child(body)
		var lid := MeshInstance3D.new()
		var lm := CylinderMesh.new(); lm.top_radius = 0.8; lm.bottom_radius = 0.8; lm.height = 2.6; lm.radial_segments = 16
		lid.mesh = lm; lid.material_override = dark
		lid.rotation.z = PI / 2; lid.position.y = 1.3; lid.scale = Vector3(1, 1, 0.55)
		n.add_child(lid)
		for bx in [-0.9, 0.0, 0.9]:
			var band := MeshInstance3D.new()
			var bb := BoxMesh.new(); bb.size = Vector3(0.18, 1.35, 1.66)
			band.mesh = bb; band.material_override = brass; band.position = Vector3(bx, 0.68, 0)
			n.add_child(band)
		var lock := MeshInstance3D.new()
		var lk := BoxMesh.new(); lk.size = Vector3(0.35, 0.4, 0.1)
		lock.mesh = lk; lock.material_override = brass; lock.position = Vector3(0, 1.0, 0.84)
		n.add_child(lock)
		root.add_child(n)
		trunks.append({n = n, d = float(spots[k][0]), lat = float(spots[k][1]), v = 0.0, thud = 0.0})
	pieces.append(func(ctx):
		var dt: float = min(ctx.dt, 0.05)
		movers.clear()
		for t in trunks:
			var i := track.idx(t.d)
			var lim: float = track.half_width_at(i) - 1.5
			var rock := track.rock_angle(t.d)
			# downhill is toward -lateral when the angle is positive (see Track.ground_at)
			t.v += -sin(rock) * 9.8 * 0.9 * dt
			t.v *= max(0.0, 1.0 - 1.2 * dt)
			t.lat += t.v * dt
			t.thud = max(0.0, t.thud - dt)
			if abs(t.lat) > lim:
				t.lat = signf(t.lat) * lim
				if abs(t.v) > 2.0 and t.thud <= 0.0 and ctx.sfx != null:
					ctx.sfx.play_at("bonk", t.n.position, 0.9, 40.0)
					t.thud = 0.5
				t.v = -t.v * 0.25
			var p := track.point_at(t.d, t.lat)
			t.n.position = Vector3(p.x, track.ground_at(t.d, t.lat), p.z)
			t.n.rotation = Vector3(0, p.heading, rock)
			t.n.rotation_order = EULER_ORDER_YXZ
			movers.append({d = t.d, lat = t.lat, r = 1.4, y = t.n.position.y})
			for k in ctx.karts:
				if k.y > 1.2 or abs(k.ground_y - t.n.position.y) > 2.5: continue # (the tower loops pass right below)
				var dx: float = k.x - p.x
				var dz: float = k.z - p.z
				var rr: float = 1.4 + k.stats.radius
				if dx * dx + dz * dz > rr * rr: continue
				if k.get_meta("trunk_t", -10.0) > ctx.race_time: continue
				k.set_meta("trunk_t", ctx.race_time + 1.2)
				if k.shield_time > 0 or k.ghostly_time > 0 or k.ghost_time > 0:
					k.events.append("bump")
					continue
				# a heavy shove sideways (the trunk's way) and a jolt, but no spin
				k.speed *= 0.75
				k.stun_time = max(k.stun_time, 0.35)
				var side := signf(t.v) if abs(t.v) > 0.5 else (1.0 if k.track_lateral > t.lat else -1.0)
				k.apply_impulse(-cos(p.heading) * side * 7.0, sin(p.heading) * side * 7.0)
				k.drifting = false
				k.events.append("hit:trunk")
				if OS.get_cmdline_user_args().has("--leaplog"): print("TRUNK %s klat=%.1f tlat=%.1f tv=%.1f kd=%.1f td=%.0f sp=%.1f assist=%s" % [k.name, k.track_lateral, t.lat, t.v, k.track_dist, t.d, k.speed, k.assist])
				k.events.append("bonk"))

static func _items(list: Array, type: String) -> Array:
	var out := []
	for i in list.size():
		var e: Array = list[i]
		var it := {at = float(e[0]), lateral = float(e[1])}
		if type == "hopper": it.phase = 0.4 * i
		elif type == "orbiter":
			if e.size() > 2: it.radius = float(e[2])
			it.dir = -1.0 if i % 2 else 1.0
			it.phase = i * 1.3
		elif type == "popper": it.phase = (e[0] - 1228) * 0.05
		out.append(it)
	return out

# ---------- hazard models ----------
static func build_hazard(name: String, i: int) -> Node3D:
	match name:
		"pumpkin":
			var n := Models.model_node("jack-o-lantern", {height = 3.4, extra = {emission = Color("#ff9a3a"), emission_energy = 0.5}})
			if n != null:
				var l := OmniLight3D.new()
				l.light_color = Color("#ff8a2a"); l.light_energy = 1.2; l.omni_range = 6.0; l.position.y = 1.6
				n.add_child(l)
				return n
		"chair":
			# swirling ghosts in the Entrance Hall (the armchairs are gone; suits of armor come with the next Meshy batch)
			var n := Models.model_node("peekaboo-ghost", {height = 3.2, extra = {emission = Color("#9fb8ff"), emission_energy = 0.45}})
			if n != null:
				(n.get_meta("mesh") as Node3D).position.y += 0.4
				return n
		"grave":
			var n := Models.model_node("popping-grave", {height = 2.4, yaw = PI})
			if n != null: return n
	var fallback := MeshInstance3D.new()
	fallback.mesh = BoxMesh.new()
	var holder := Node3D.new()
	holder.add_child(fallback)
	return holder

# ======================================================================
# Static scenery
# ======================================================================
static func decorate(b: TrackBuilder) -> void:
	var track := b.track
	var root := b.root
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# the Mausoleum Run shortcut's road counts as road too (no lamps, pumpkins or trees on it)
	var sc_pts := []
	var sc_def: Dictionary = TrackExtras.DATA.get(b.def.get("id", ""), {}).get("shortcut", {})
	for sp in sc_def.get("points", []): sc_pts.append(Vector2(sp[0], sp[1]))
	var sc_half: float = sc_def.get("width", 0.0) / 2.0 + sc_def.get("shoulder", 0.0) + 1.5
	var is_clear := func(x: float, z: float, margin: float) -> bool:
		if track.clearance(x, z) <= margin: return false
		for k in range(sc_pts.size() - 1):
			var a: Vector2 = sc_pts[k]
			var ab: Vector2 = sc_pts[k + 1] - a
			var t := clampf((Vector2(x, z) - a).dot(ab) / max(ab.length_squared(), 0.001), 0.0, 1.0)
			if (Vector2(x, z) - (a + ab * t)).length() < sc_half + margin: return false
		return true
	# keep trees and props out of the rooms (wider than the road), the manor and the mausoleum
	var room_pts := []
	for z in b.def.interiors:
		var dd: float = z.from
		while dd <= z.to:
			var rp := track.point_at(dd)
			room_pts.append(Vector3(rp.x, rp.z, track.wo[track.idx(dd)] + z.get("outer", 0.0) + 11.0))
			dd += 4.0
	var door := track.point_at(ManorDecor.DOOR_D)
	var manor_c := Vector2(door.x + sin(door.heading) * 30.0, door.z + cos(door.heading) * 30.0)
	var outside_buildings := func(x: float, z: float) -> bool:
		if Vector2(x, z).distance_to(manor_c) < 48.0: return false
		if Vector2(x, z).distance_to(Vector2(-98, -124)) < 30.0: return false
		for rp in room_pts:
			if Vector2(x - rp.x, z - rp.y).length() < rp.z: return false
		return true
	var place := func(count: int, cx: float, cz: float, max_r: float, margin: float) -> Array:
		var spots := []
		var tries := 0
		while spots.size() < count and tries < count * 40:
			tries += 1
			var x := cx + (rng.randf() * 2 - 1) * max_r
			var z := cz + (rng.randf() * 2 - 1) * max_r
			if not is_clear.call(x, z, margin): continue
			if Vector2(x + 50, z - 212).length() < 50: continue # keep the tower clear
			if not outside_buildings.call(x, z): continue
			spots.append(Vector2(x, z))
		return spots

	# spooky trees, in a few groups so each split screen only draws the ones it can see
	var tree = Models.for_instancing("spooky-tree", {height = 10.0})
	var tree_ts := []
	for s in place.call(220, 0, 45, 320, 6):
		var sc := 0.7 + rng.randf() * 0.8
		var bs := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.25, rng.randf() * 6, (rng.randf() - 0.5) * 0.25)).scaled(Vector3.ONE * sc)
		tree_ts.append(Transform3D(bs, Vector3(s.x, -0.25, s.y)))
	# about a third of them become tall droopy pines, so the woods aren't one tree copied everywhere
	var pine_ts := []
	var dead_ts := []
	for k in tree_ts.size():
		if k % 3 == 1: pine_ts.append(tree_ts[k])
		else: dead_ts.append(tree_ts[k])
	add_instances(root, tree, dead_ts, 80.0)
	Scenery.pines(root, pine_ts, rng)
	Scenery.extras(b, rng, is_clear, outside_buildings)

	# gravestone groups
	var grave = Models.for_instancing("gravestones", {height = 2.6})
	var grave_ts := []
	for s in place.call(45, 0, -60, 200, 4.5):
		var bs := Basis.from_euler(Vector3(0, rng.randf() * 6, (rng.randf() - 0.5) * 0.2)).scaled(Vector3(1, 0.8 + rng.randf() * 0.5, 1))
		grave_ts.append(Transform3D(bs, Vector3(s.x, -0.25, s.y)))
	add_instances(root, grave, grave_ts, 60.0)

	# lantern posts and pumpkins just outside the walls where the road is at ground level and outdoors
	var pump = Models.for_instancing("pumpkin-patch", {height = 1.6})
	var post = Models.for_instancing("lantern-post", {height = 4.8, extra = {emission = Color("#ffb050"), emission_energy = 0.25}})
	var pump_ts := []
	var post_ts := []
	var lights := 0
	var d := 0.0
	while d < track.length - 11:
		for side in [-1, 1]:
			var dd: float = d + (11 if side > 0 else 0)
			var i := track.idx(dd)
			if track.py[i] > 0.6 or track.indoor[i]: continue
			var p := track.point_at(dd, side * (track.wo[i] + 2.2))
			if not is_clear.call(p.x, p.z, 1.5): continue
			post_ts.append(Transform3D(Basis.IDENTITY, Vector3(p.x, -0.25, p.z)))
			pump_ts.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.7 + rng.randf() * 0.6)), Vector3(p.x + 1.2, -0.25, p.z + 0.6)))
			# a warm light on every other lantern
			if int(dd / 22) % 2 == 0:
				var l := OmniLight3D.new()
				l.light_color = Color("#ffb45a")
				l.light_energy = 2.2
				l.omni_range = 11.0
				l.omni_attenuation = 1.4
				l.position = Vector3(p.x, 4.0, p.z)
				l.distance_fade_enabled = true
				l.distance_fade_begin = 70.0
				l.distance_fade_length = 20.0
				root.add_child(l)
				lights += 1
		d += 22
	# the pumpkin patch: little pumpkins and hay bales on the hillsides
	var hay_ts := []
	for n in 400:
		if pump_ts.size() >= post_ts.size() + 80 and hay_ts.size() >= 30: break
		var dd := 120 + rng.randf() * 190
		var i := track.idx(dd)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := track.point_at(dd, side * (track.wo[i] + 2 + rng.randf() * 14))
		if not is_clear.call(p.x, p.z, 1.5): continue
		var bs := Basis(Vector3.UP, rng.randf() * 6)
		if rng.randf() < 0.3 and hay_ts.size() < 30:
			hay_ts.append(Transform3D(bs, Vector3(p.x, -0.25 + 0.65, p.z)))
		elif pump_ts.size() < post_ts.size() + 80:
			pump_ts.append(Transform3D(bs.scaled(Vector3.ONE * (0.5 + rng.randf() * 0.9)), Vector3(p.x, -0.25, p.z)))
	add_instances(root, pump, pump_ts, 60.0)
	add_instances(root, post, post_ts, 60.0)
	var hay_box := BoxMesh.new()
	hay_box.size = Vector3(2.2, 1.3, 1.4)
	add_instances(root, {mesh = hay_box, material = TrackBuilder.lit(Color("#c9a24a")), base = Transform3D.IDENTITY}, hay_ts, 60.0)

# MultiMesh copies, grouped into cells of `cell` meters so off-screen groups are skipped.
static func add_instances(root: Node3D, model, transforms: Array, cell: float) -> void:
	if model == null or transforms.is_empty(): return
	var groups := {}
	for t in transforms:
		var key := Vector2i(int(floor(t.origin.x / cell)), int(floor(t.origin.z / cell)))
		if not groups.has(key): groups[key] = []
		groups[key].append(t)
	for list in groups.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = model.mesh
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k] * model.base)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = model.material
		root.add_child(mmi)

# ======================================================================
const MANOR_YAW := 0.0 # turn so the model's front door faces the road

# Set pieces: the manor, the tower and everything that moves (visual only)
# ======================================================================
static func box(w: float, h: float, dd: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, dd)
	mi.mesh = bm
	mi.material_override = m
	return mi

static func cyl(top: float, bottom: float, h: float, segs: int, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top; cm.bottom_radius = bottom; cm.height = h; cm.radial_segments = segs; cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	return mi

static func sphere(r: float, m: Material, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r; sm.height = r * 2; sm.radial_segments = segs; sm.rings = segs / 2
	mi.mesh = sm
	mi.material_override = m
	return mi

# an unlit-looking, glowing picture with see-through edges (for the approved 2D art: moon, clock, wisps)
static func art_mat(path: String, glow_energy := 1.0, no_fog := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t: Texture2D = load(path)
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission_texture = t
	m.emission = Color.WHITE
	m.emission_energy_multiplier = glow_energy
	m.roughness = 1.0
	m.disable_fog = no_fog
	return m

static func disc(r: float, m: Material) -> MeshInstance3D:
	# a flat circle facing +z
	var mi := cyl(r, r, 0.05, 32, m)
	mi.rotation.x = PI / 2
	return mi

static func omni(color: Color, energy: float, rng_m: float, pos: Vector3, fade := 90.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng_m
	l.position = pos
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = 20.0
	return l

# facing angle for something on a wall at `side` (+1 right, -1 left) so it faces the road
static func face_in(p: Dictionary, side: float) -> float:
	return atan2(side * p.tz, -side * p.tx)

static func set_pieces(b: TrackBuilder) -> Array:
	var track := b.track
	var root := b.root
	var def := b.def
	var pieces: Array = [] # Callables taking ctx
	var lit := TrackBuilder.lit
	var glow := TrackBuilder.glow
	var crossed := func(k: Kart, dd: float) -> bool:
		var key := str(dd)
		var prev = k.pd.get(key)
		k.pd[key] = k.track_dist
		return prev != null and prev < dd and k.track_dist >= dd and k.track_dist - prev < 30
	var near := func(k: Kart, from: float, to: float) -> bool: return track.in_range(k.track_dist, from, to)

	# ---------- a house front with a doorway for the road ----------
	var facade := func(dd: float, opts: Dictionary) -> Dictionary:
		var p := track.point_at(dd)
		var i := track.idx(dd)
		var half: float = track.wo[i] + 0.5
		var base_y: float = track.py[i]
		var width: float = opts.get("width", 70.0)
		var height: float = opts.get("height", 16.0)
		var door_h: float = opts.doorH
		var g := Node3D.new()
		var m := lit.call(Color(opts.get("color", "#3d2f4a")))
		var side := width / 2 - half
		var top := base_y + height
		var bottom := base_y - 1.2 if opts.get("fromRoad", false) else -0.3
		for s in [-1, 1]:
			var bx := box(side, top - bottom, 1.5, m)
			bx.position = Vector3(s * (half + side / 2), (top + bottom) / 2, 0)
			g.add_child(bx)
		var lintel := box(half * 2, top - (base_y + door_h), 1.5, m)
		lintel.position = Vector3(0, (top + base_y + door_h) / 2, 0)
		g.add_child(lintel)
		if base_y > 0.2 and not opts.get("fromRoad", false):
			var under := box(half * 2, base_y + 0.3, 1.5, m)
			under.position = Vector3(0, (base_y - 0.3) / 2, 0)
			g.add_child(under)
		var roof := cyl(0.0, width * 0.55, 10, 4, lit.call(Color("#2c4a40")))
		roof.rotation.y = PI / 4
		roof.scale = Vector3(1, 1, 0.12)
		var roof_holder := Node3D.new()
		roof_holder.add_child(roof)
		roof_holder.position = Vector3(0, top + 5, 0)
		g.add_child(roof_holder)
		g.position = Vector3(p.x, 0, p.z)
		g.rotation.y = p.heading + (PI if opts.get("flip", false) else 0.0)
		root.add_child(g)
		return {g = g, base_y = base_y, half = half, top = top}

	# ======== the manor itself (approved model) with its gates, porch and opening front doors ========
	ManorDecor.build_entrance(b, pieces)

	# ======== the manor body: pointy roofs and lit windows along the indoor rooms ========
	var roof_ts := []
	var win_ts := []
	for z in def.interiors:
		var dd: float = z.from + 6
		var zo: float = z.get("outer", 0.0)
		while dd < z.to - 4:
			if track.in_range(dd, ManorDecor.DOOR_D - 2.0, ManorDecor.DOOR_D + 80.0):
				dd += 14
				continue
			var i := track.idx(dd)
			var p := track.point_at(dd)
			var blocked := false
			var j := 0
			while j < track.count and not blocked:
				if track.py[j] >= track.py[i] + 8:
					if Vector2(track.px[j] - p.x, track.pz[j] - p.z).length() < track.wo[j] + track.wo[i] + 2: blocked = true
				j += 3
			if not blocked:
				var r: float = track.wo[i] + zo + 1.5
				roof_ts.append(Transform3D(Basis(Vector3.UP, p.heading + PI / 4).scaled(Vector3(r * 1.42, 6, r * 1.42)), Vector3(p.x, track.py[i] + z.roofH + 3.8, p.z)))
			for s in [-1, 1]:
				var w := track.point_at(dd + 5, s * (track.wo[i] + zo + 0.42))
				win_ts.append(Transform3D(Basis(Vector3.UP, face_in(w, -s)), Vector3(w.x, track.py[i] + z.roofH * 0.55, w.z)))
			dd += 14
	var roof_mesh := CylinderMesh.new()
	roof_mesh.top_radius = 0.0; roof_mesh.bottom_radius = 0.5 * sqrt(2.0); roof_mesh.height = 1.0; roof_mesh.radial_segments = 4; roof_mesh.rings = 1
	add_instances(root, {mesh = roof_mesh, material = lit.call(Color("#2c4a40")), base = Transform3D.IDENTITY}, roof_ts, 100.0)
	var win_mesh := QuadMesh.new()
	win_mesh.size = Vector2(2, 3)
	add_instances(root, {mesh = win_mesh, material = glow.call(Color("#b8ff6a"), 1.4, {double = true}), base = Transform3D.IDENTITY}, win_ts, 100.0)

	# ======== the Entrance Hall: grand foyer with a double staircase ========
	ManorDecor.build_foyer(b, pieces)

	# ======== Peekaboo Gallery: portraits, peekaboo ghosts, blackout ========
	ManorDecor.build_gallery(b, pieces)
	# Lunging wall ghosts: each hides in the wall, then peeks out glowing and moaning (the warning), then lunges
	# across the edge of the lane and floats back. Touching one while it is out spins you round. They take turns,
	# so there is always a safe gap if you watch the glow.
	var ghosts := []
	var gds := [446.0, 461.0, 476.0, 492.0, 507.0, 521.0]
	for k in gds.size():
		var dd: float = gds[k]
		var s := 1.0 if k % 2 else -1.0
		var i := track.idx(dd)
		var inner := track.point_at(dd, s * (track.hw[i] - 3.4))
		var outer := track.point_at(dd, s * (track.wo[i] + def.interiors[1].outer + 0.9))
		var g := Node3D.new()
		var gm := Models.model_node("peekaboo-ghost", {height = 3.6, floor = false, extra = {emission = Color("#8fa8ff"), emission_energy = 0.35}})
		if gm != null:
			gm.position.y = 0.6
			g.add_child(gm)
		var gl := omni(Color("#9ab8ff"), 0.0, 9.0, Vector3(0, 2.0, 0), 80.0)
		gl.shadow_enabled = false
		g.add_child(gl)
		g.rotation.y = face_in(inner, s)
		root.add_child(g)
		ghosts.append({g = g, gl = gl, d = dd, inner = inner, outer = outer, y = track.py[i] + 2.2, ph = k * 0.9, moaned = false, yaw = g.rotation.y})
	var GH_CYCLE := 3.6
	pieces.append(func(ctx):
		for gh in ghosts:
			var u: float = fposmod(ctx.time + gh.ph, GH_CYCLE)
			var out := 0.0
			var gl_e := 0.0
			if u < 1.8:
				gh.moaned = false
			elif u < 2.5:
				# the warning: peeks out a little, wobbles, glows brighter and moans
				var w: float = (u - 1.8) / 0.7
				out = 0.12 * w
				gl_e = w * 4.0
				if not gh.moaned:
					gh.moaned = true
					if ctx.sfx != null: ctx.sfx.play_at("ghost", Vector3(gh.inner.x, gh.y, gh.inner.z), 1.4, 45.0)
			elif u < 2.8:
				out = 0.12 + 0.88 * Track.smooth((u - 2.5) / 0.3)
				gl_e = 4.0
			elif u < 3.3:
				out = 1.0
				gl_e = 3.0
			else:
				out = 1.0 - Track.smooth((u - 3.3) / 0.3)
				gl_e = 3.0 * out
			gh.gl.light_energy = gl_e
			var wob: float = sin(ctx.time * 18.0) * 0.12 if (u > 1.8 and u < 2.5) else 0.0
			var pos := Vector3(gh.outer.x + (gh.inner.x - gh.outer.x) * out, gh.y + sin(ctx.time * 3 + gh.ph) * 0.2, gh.outer.z + (gh.inner.z - gh.outer.z) * out)
			# (turned over with the room on the final lap)
			gh.g.transform = track.flip_xf(gh.d) * Transform3D(Basis.from_euler(Vector3(0, gh.yaw, wob)), pos)
			if out < 0.55: continue
			for k in ctx.karts:
				var dx: float = k.x - pos.x
				var dz: float = k.z - pos.z
				var rr: float = 1.7 + k.stats.radius
				if dx * dx + dz * dz > rr * rr: continue
				if k.get_meta("ghost_hit_t", -10.0) > ctx.race_time: continue
				k.set_meta("ghost_hit_t", ctx.race_time + 1.5)
				if k.shield_time > 0 or k.ghostly_time > 0 or k.ghost_time > 0:
					k.events.append("bump")
					continue
				k.speed *= 0.6
				k.spin_time = max(k.spin_time, 0.8); k.stun_time = max(k.stun_time, 0.7)
				k.drifting = false
				k.events.append("bonk")
				k.events.append("slip")
		for h in ctx.humans:
			if crossed.call(h, 490.0): h.blackout = 0.6
			elif h.blackout > 0: h.blackout = max(0.0, h.blackout - ctx.dt))

	# ======== Cuckoo Tower: core with gears and pendulum, pillar shell, clock, cuckoo ========
	var C := Vector2(-50, 212)
	var core := cyl(14, 14, 44, 32, lit.call(Color("#3a3150")))
	core.position = Vector3(C.x, 22 - 0.3, C.y)
	root.add_child(core)
	# outer shell: pillars and a pointy roof
	var shell_ts := []
	for k in 32:
		var a := k / 32.0 * TAU
		var x := C.x + sin(a) * 45
		var z := C.y + cos(a) * 45
		if track.clearance(x, z) > 1.5: shell_ts.append(Transform3D(Basis.IDENTITY, Vector3(x, 18 - 0.3, z)))
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(2, 36, 2)
	add_instances(root, {mesh = pillar_mesh, material = lit.call(Color("#2e2440")), base = Transform3D.IDENTITY}, shell_ts, 1000.0)
	var ring := cyl(46.5, 46.5, 2, 48, lit.call(Color("#2e2440"), {double = true}))
	(ring.mesh as CylinderMesh).cap_top = false
	(ring.mesh as CylinderMesh).cap_bottom = false
	ring.position = Vector3(C.x, 35, C.y)
	root.add_child(ring)
	var troof := cyl(0, 49, 18, 16, lit.call(Color("#2c4a40")))
	troof.position = Vector3(C.x, 45, C.y)
	root.add_child(troof)
	var spire := cyl(0, 2, 10, 6, lit.call(Color("#2c4a40")))
	spire.position = Vector3(C.x, 58, C.y)
	root.add_child(spire)
	# tower lights so the corkscrew glows from inside
	for k in 4:
		var a := k * TAU / 4 + 0.4
		root.add_child(omni(Color("#ffc27a"), 3.0, 30.0, Vector3(C.x + sin(a) * 25, 12 + k * 3, C.y + cos(a) * 25), 140.0))
	ManorDecor.build_tower(b, pieces, C)
	# the big clock face, looking toward the start line
	# the approved clock art (bat-wing frame, skull, cracked glowing face); the hands are real and move
	var clock_mat := art_mat("res://textures/clock.png", 0.3)
	clock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clock_mat.emission_enabled = false
	var clock := Node3D.new()
	var CH := 30.0
	var cq := QuadMesh.new()
	cq.size = Vector2(CH * 452.0 / 587.0, CH)
	var cqi := MeshInstance3D.new()
	cqi.mesh = cq
	cqi.material_override = clock_mat
	cqi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# shift the picture so the middle of its clock face sits on the hands' pivot
	cqi.position = Vector3((0.5 - 266.0 / 603.0) * cq.size.x, (412.0 / 783.0 - 0.5) * CH, 0)
	clock.add_child(cqi)
	var hand_mat := lit.call(Color("#1a1020"))
	var hour_hand := Node3D.new()
	var hh := box(0.8, 5, 0.2, hand_mat); hh.position.y = 2.5; hour_hand.add_child(hh)
	var min_hand := Node3D.new()
	var mh := box(0.5, 7.5, 0.2, hand_mat); mh.position.y = 3.75; min_hand.add_child(mh)
	hour_hand.position.z = 0.15; min_hand.position.z = 0.2
	clock.add_child(hour_hand)
	clock.add_child(min_hand)
	var ca := atan2(50 - C.x, 0 - C.y)
	clock.position = Vector3(C.x + sin(ca) * 49.2, 44, C.y + cos(ca) * 49.2)
	clock.rotation = Vector3(0, ca, 0)
	root.add_child(clock)
	# the clock sits in a proper dormer built out from the tower roof: a deep housing with a carved frame,
	# a steep little roof with a finial, corner posts down to the tower's ring beam and diagonal braces
	var house_m := lit.call(Color("#2e2440"), {roughness = 0.85})
	var frame_m := lit.call(Color("#c9a24a"), {metallic = 0.6, roughness = 0.4})
	var trim_m := lit.call(Color("#1e1a2a"), {roughness = 0.8})
	var hw := CH * 452.0 / 587.0 / 2 + 1.2
	var dormer := Node3D.new()
	dormer.position = clock.position
	dormer.rotation.y = ca
	root.add_child(dormer)
	var housing := box(hw * 2, CH + 2.0, 9.0, house_m)
	housing.position = Vector3(0, 0, -4.7)
	dormer.add_child(housing)
	for fr in [[0.0, CH / 2 + 1.0, hw * 2 + 1.0, 1.0], [0.0, -CH / 2 - 1.0, hw * 2 + 1.0, 1.0], [hw + 0.5, 0.0, 1.0, CH + 3.0], [-hw - 0.5, 0.0, 1.0, CH + 3.0]]:
		var f := box(fr[2], fr[3], 1.2, frame_m)
		f.position = Vector3(fr[0], fr[1], -0.3)
		dormer.add_child(f)
	var droof := MeshInstance3D.new()
	var dpm := PrismMesh.new()
	dpm.size = Vector3(hw * 2 + 3.0, 7.0, 11.0)
	droof.mesh = dpm
	droof.material_override = lit.call(Color("#2c4a40"), {roughness = 0.8})
	droof.position = Vector3(0, CH / 2 + 1.5 + 3.5, -4.2)
	dormer.add_child(droof)
	var dspike := cyl(0, 0.5, 4.0, 6, trim_m)
	dspike.position = Vector3(0, CH / 2 + 1.5 + 9.0, 0.6)
	dormer.add_child(dspike)
	for sx in [-1.0, 1.0]:
		var post := box(1.2, 16.0, 1.2, trim_m)
		post.position = Vector3(sx * hw, -CH / 2 - 8.0, -1.0)
		dormer.add_child(post)
		var brace := box(0.8, 12.0, 0.8, trim_m)
		brace.position = Vector3(sx * hw * 0.6, -CH / 2 - 5.0, -1.2)
		brace.rotation.z = sx * 0.5
		dormer.add_child(brace)
	var sill := box(hw * 2 + 3.0, 1.0, 3.0, trim_m)
	sill.position = Vector3(0, -CH / 2 - 1.6, 0.4)
	dormer.add_child(sill)
	# the cuckoo pops out of a door in the core when a player goes by
	var cd := 760.0
	var cp := track.point_at(cd)
	var cang := atan2(cp.x - C.x, cp.z - C.y)
	var cholder := Node3D.new()
	cholder.position = Vector3(C.x, cp.y + 3.5, C.y)
	cholder.rotation.y = cang
	var cuckoo := Node3D.new()
	var cmod := Models.model_node("cuckoo", {height = 5.5, floor = false})
	if cmod != null: cuckoo.add_child(cmod)
	var arm := box(0.5, 0.5, 6, lit.call(Color("#c9a24a")))
	arm.position.z = -3.5
	cuckoo.add_child(arm)
	cholder.add_child(cuckoo)
	var cdoor := box(5, 5, 0.5, lit.call(Color("#5a3a20")))
	cdoor.position = Vector3(0, 0, 14.2)
	cholder.add_child(cdoor)
	root.add_child(cholder)
	var pop := [-1.0]
	pieces.append(func(ctx):
		min_hand.rotation.z = -ctx.time * 0.5
		hour_hand.rotation.z = -ctx.time * 0.5 / 12
		clock_mat.albedo_color = Color("#ff8080") if ctx.midnight else Color.WHITE
		if pop[0] < 0:
			for h in ctx.humans:
				if crossed.call(h, cd - 22) or (ctx.midnight and crossed.call(h, cd - 21)): pop[0] = 0.0
		var out := 0.0
		if pop[0] >= 0:
			pop[0] += ctx.dt
			var t: float = pop[0]
			out = t / 0.25 if t < 0.25 else (1.0 if t < 1.4 else max(0.0, 1 - (t - 1.4) / 0.5))
			if t > 2: pop[0] = -1.0
		cuckoo.position.z = 13 + out * 6
		cuckoo.rotation.z = sin(ctx.time * 20) * 0.15 if out > 0.9 else 0.0
		cdoor.rotation.y = out * 1.2)

	# ======== Rocking Attic: rafters, swinging bulbs, props that tilt with the floor ========
	var az: Dictionary = def.interiors[2]
	ManorDecor.build_attic(b, pieces)
	facade.call(az.from, {width = 46.0, height = az.roofH + 3.0, doorH = az.wallH + 1.5, color = "#3a3346", fromRoad = true})
	facade.call(az.to, {width = 46.0, height = az.roofH + 3.0, doorH = az.wallH + 1.5, color = "#3a3346", flip = true, fromRoad = true})
	_sliding_trunks(track, root, pieces)
	HeadlessRider.build(track, root, pieces) # final lap, Lantern Lane

	# ======== Rooftop Ridge: chimneys with smoke, the Boo Moon ========
	# soft wisps of smoke curling out of the chimneys and drifting off on the wind
	for cdef in [[918.0, -1], [936.0, 1], [952.0, -1]]:
		var i := track.idx(cdef[0])
		var p := track.point_at(cdef[0], cdef[1] * (track.wo[i] + 1.6))
		var top: float = track.py[i] + 6
		var bottom: float = track.py[i] - 2
		var c := Models.model_node("chimney", {height = top - bottom + 2})
		if c != null:
			c.position = Vector3(p.x, bottom, p.z)
			c.rotation.y = p.heading
			root.add_child(c)
		var sm := Scenery.chimney_smoke()
		sm.position = Vector3(p.x, top, p.z)
		root.add_child(sm)
	# (the moon is painted into the sky now, so it never moves: see the sky shader in game.gd)

	# ======== Popping Graves: glowing safe path, iron fence ========
	# (no painted path any more: a glowing green strip on the road read as a mystery lane. CPUs and the driving helper
	# still know the safe line from def.safeBands.)
	var fence_ts := []
	var dd6 := 1200.0
	while dd6 < 1300:
		var i := track.idx(dd6)
		for s in [-1, 1]:
			var p := track.point_at(dd6, s * (track.wo[i] + 1))
			fence_ts.append(Transform3D(Basis.IDENTITY, Vector3(p.x, max(-0.25, track.py[i] - 0.3) + 1.1, p.z)))
		dd6 += 2.5
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.2, 2.2, 0.2)
	add_instances(root, {mesh = post_mesh, material = lit.call(Color("#1a1a22"), {metallic = 0.5, roughness = 0.5}), base = Transform3D.IDENTITY}, fence_ts, 1000.0)
	for k in 4:
		var p := track.point_at(1215 + k * 25)
		root.add_child(omni(Color("#9ab4ff"), 1.6, 14.0, Vector3(p.x, p.y + 4, p.z)))
	# the cemetery the dirt path runs through: rows of old headstones on both sides
	var g_inst = Models.for_instancing("gravestones", {height = 2.2})
	if g_inst != null:
		var g_ts := []
		var grng := RandomNumberGenerator.new()
		grng.seed = 1201
		var dg := 1202.0
		while dg < 1300:
			var i := track.idx(dg)
			for s in [-1, 1]:
				for row in 2:
					var lat: float = s * (track.wo[i] + 2.6 + row * 3.6 + grng.randf_range(-0.4, 0.4))
					var p := track.point_at(dg + row * 1.7, lat)
					if track.clearance(p.x, p.z) < 1.5: continue
					var bs := Basis(Vector3.UP, p.heading + (PI / 2 if s > 0 else -PI / 2) + grng.randf_range(-0.25, 0.25))
					bs = bs * Basis(Vector3(1, 0, 0), grng.randf_range(-0.12, 0.12))
					g_ts.append(Transform3D(bs.scaled(Vector3.ONE * grng.randf_range(0.8, 1.15)), Vector3(p.x, max(-0.25, track.py[i] - 0.3), p.z)))
			dg += 4.2
		add_instances(root, g_inst, g_ts, 200.0)

	# ======== Pumpkin Patch: glowing seeds mark the safe middle lane ========
	var seed_ts := []
	var dd7 := 138.0
	while dd7 < 300:
		var p := track.point_at(dd7, 0)
		seed_ts.append(Transform3D(Basis(Vector3.UP, p.heading) * Basis.from_scale(Vector3(1, 0.3, 1.6)), Vector3(p.x, p.y + 0.1, p.z)))
		dd7 += 3
	var seed_mesh := SphereMesh.new()
	seed_mesh.radius = 0.3; seed_mesh.height = 0.6; seed_mesh.radial_segments = 8; seed_mesh.rings = 4
	add_instances(root, {mesh = seed_mesh, material = glow.call(Color("#ffe14a"), 2.0), base = Transform3D.IDENTITY}, seed_ts, 1000.0)

	# ======== Wisp Bog: pond, drifting will-o'-wisps, bubbles, the mausoleum ========
	var best := Vector2.ZERO
	var bc := 0.0
	for x in range(-150, -69, 4):
		for z in range(-140, -69, 4):
			var c := track.clearance(x, z)
			if c > bc:
				bc = c
				best = Vector2(x, z)
	var pond_r: float = max(8.0, bc - 6)
	var pond := cyl(pond_r, pond_r, 0.1, 48, lit.call(Color("#1c3a3a"), {emission = Color("#0a2a2a"), roughness = 0.05, metallic = 0.3}))
	pond.position = Vector3(best.x, -0.2, best.y)
	root.add_child(pond)
	# (the approved mausoleum model is the Mausoleum Run's door now: see extras.gd)
	var wisp_mat := art_mat("res://textures/wisp.png", 0.7, true)
	wisp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wisp_mat.emission_enabled = false
	var wisp_q := QuadMesh.new()
	wisp_q.size = Vector2(1.8, 1.8)
	var wisps := []
	for k in 12:
		var w := MeshInstance3D.new()
		w.mesh = wisp_q
		w.material_override = wisp_mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(w)
		wisps.append({n = w, a = k / 12.0 * TAU, r = pond_r * (0.4 + (k % 3) * 0.2), s = 0.2 + (k % 4) * 0.07})
	var wl := omni(Color("#9adfff"), 2.0, 20.0, Vector3(best.x, 2, best.y))
	root.add_child(wl)
	var bubbles := []
	var bub_mat := lit.call(Color("#5a9a8a"), {emission = Color("#103a30"), roughness = 0.1})
	for k in 6:
		var a := k * 2.1
		var rr := pond_r * (0.35 + (k % 3) * 0.2)
		var bm := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 1; hs.height = 2; hs.is_hemisphere = true; hs.radial_segments = 12; hs.rings = 6
		bm.mesh = hs
		bm.material_override = bub_mat
		root.add_child(bm)
		bubbles.append({n = bm, x = best.x + cos(a) * rr, z = best.y + sin(a) * rr, ph = k / 6.0})
	pieces.append(func(ctx):
		for w in wisps:
			var a: float = w.a + ctx.time * w.s
			w.n.position = Vector3(best.x + cos(a) * w.r, 1.5 + sin(ctx.time * 2 + w.a * 3) * 0.6, best.y + sin(a) * w.r)
		for bb in bubbles:
			var fr := fmod(ctx.time * 0.5 + bb.ph, 1.0)
			bb.n.position = Vector3(bb.x, -0.25, bb.z)
			bb.n.scale = Vector3.ONE * (0.2 + fr * 0.9)
			bb.n.visible = fr < 0.95)

	# grandstands full of cheering ghosts on both sides of the start line: three tiers each, under a striped canopy
	var crowd_i = Models.for_instancing("ghost-crowd", {height = 3.4, extra = {emission = Color("#8fa8ff"), emission_energy = 0.3}})
	if crowd_i != null:
		var tiers := []
		var stand_wood := lit.call(Color("#4a3222"), {roughness = 0.8})
		var stand_dark := lit.call(Color("#2a1c14"), {roughness = 0.8})
		var canopy_a := lit.call(Color("#6a2a8a"), {roughness = 0.7})
		var canopy_b := lit.call(Color("#e0882a"), {roughness = 0.7})
		for side in [-1.0, 1.0]:
			# pick a spot near the start where no other part of the track passes over the stand
			var mid_d := 38.0
			for cand in [38.0, 60.0, 18.0, 80.0, 100.0, 120.0]:
				var cand_p := track.point_at(cand, side * (track.wo[track.idx(cand)] + 8.0))
				var blocked := false
				for j in range(0, track.count, 2):
					var dj: float = abs(j * track.spacing - cand)
					dj = min(dj, track.length - dj)
					if dj > 40.0 and Vector2(track.px[j] - cand_p.x, track.pz[j] - cand_p.z).length() < 22.0 + track.wo[j]:
						blocked = true
						break
				if not blocked:
					mid_d = cand
					break
			var mi := track.idx(mid_d)
			var sp := track.point_at(mid_d, side * (track.wo[mi] + 4.0))
			var stand := Node3D.new()
			stand.position = Vector3(sp.x, -0.25, sp.z)
			# local +z faces the road, local x runs along it
			stand.rotation.y = sp.heading + (-PI / 2 if side < 0 else PI / 2)
			root.add_child(stand)
			var length := 30.0
			for t in 3:
				var ty := 0.9 + t * 1.5
				var tz := -t * 2.6
				var step := box(length, ty, 2.6, stand_wood if t % 2 == 0 else stand_dark)
				step.position = Vector3(0, ty / 2, tz)
				stand.add_child(step)
				var tier := Node3D.new()
				tier.position = Vector3(0, ty, tz)
				stand.add_child(tier)
				var ts := []
				var n_c := 6
				for c in n_c:
					var x := -length / 2 + (c + 0.5) * length / n_c + (0.6 if t % 2 else -0.6)
					ts.append(Transform3D(Basis(Vector3.UP, sin(c * 3.1 + t) * 0.12), Vector3(x, 0, 0)))
				add_instances(tier, crowd_i, ts, 1000.0)
				tiers.append({n = tier, y = ty, ph = t * 0.7 + side})
			# back wall, posts and a striped canopy
			var back := box(length, 6.4, 0.4, stand_dark)
			back.position = Vector3(0, 3.2, -7.8)
			stand.add_child(back)
			for px in [-length / 2, 0.0, length / 2]:
				for pz in [1.4, -7.6]:
					var post := box(0.4, 10.5, 0.4, stand_dark)
					post.position = Vector3(px, 5.25, pz)
					stand.add_child(post)
			var stripes := 10
			for k2 in stripes:
				var st := box(length / stripes, 0.25, 10.0, canopy_a if k2 % 2 == 0 else canopy_b)
				st.position = Vector3(-length / 2 + (k2 + 0.5) * length / stripes, 10.6, -3.1)
				st.rotation.x = -0.12
				stand.add_child(st)
			# little pennants along the canopy edge
			for k2 in 15:
				var pen := cyl(0.0, 0.35, 0.8, 3, canopy_b if k2 % 2 else canopy_a)
				pen.rotation.x = PI
				pen.position = Vector3(-length / 2 + (k2 + 0.5) * length / 15, 10.0, 1.95)
				stand.add_child(pen)
			stand.add_child(omni(Color("#ffd8a0"), 2.0, 22.0, Vector3(0, 9.0, 2.0), 160.0))
		pieces.append(func(ctx):
			for tr in tiers: tr.n.position.y = tr.y + abs(sin(ctx.time * 4.0 + tr.ph)) * 0.25)
	return pieces
