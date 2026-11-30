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
			[30, -65, 4, 16], [-5, -108, 0, 16], [-45, -122, 0, 16], [-85, -152, 0, 16], [-135, -155, 0, 16], [-172, -118, 0, 16],
			[-176, -65, 0, 16], [-140, -18, 0, 16], [-90, -2, 0, 16], [-40, 0, 0, 16],
		],
		interiors = [
			{from = 330.0, to = 430.0, roofH = 10.0, wallH = 10.0, shoulder = 2.0, style = "ballroomRoom"},
			{from = 430.0, to = 529.0, roofH = 7.0, wallH = 7.0, shoulder = 2.0, style = "galleryRoom"},
			{from = 815.0, to = 890.0, roofH = 6.0, wallH = 6.0, shoulder = 2.0, style = "atticRoom"},
		],
		surfaces = [
			{from = 300.0, to = 430.0, style = "ballroom"}, {from = 430.0, to = 529.0, style = "gallery"},
			{from = 529.0, to = 811.0, style = "tower"}, {from = 811.0, to = 895.0, style = "attic"},
			{from = 895.0, to = 985.0, style = "roof"}, {from = 985.0, to = 1105.0, style = "banister"},
			{from = 1105.0, to = 1155.0, style = "bridge"}, {from = 1155.0, to = 1200.0, style = "banister"},
		],
		bank = [{from = 529.0, to = 811.0, deg = 6.0}, {from = 1035.0, to = 1082.0, deg = 10.0}, {from = 1300.0, to = 1490.0, deg = 6.0}],
		rocking = {from = 818.0, to = 862.0, deg = 8.0, period = 6.0},
		gaps = [{from = 963.0, to = 979.0, respawnAt = 992.0}],
		ramps = [{at = 962.0, minSpeed = 25.0, vy = 4.5}],
		noBrake = [{from = 935.0, to = 963.0}],
		safeBands = [
			{from = 135.0, to = 300.0, half = 2.4, c = 0.0},
			{from = 352.0, to = 424.0, half = 2.9, c = 0.0},
			{from = 1205.0, to = 1295.0, half = 2.5, c = [[1208, 0], [1222, 3], [1249, 3], [1255, -3], [1286, -3], [1295, 0]]},
		],
		boostPads = [
			{at = 250.0, lateral = 0.0}, {at = 398.0, lateral = 0.0}, {at = 600.0, lateral = -4.0}, {at = 720.0, lateral = -4.0},
			{at = 948.0, lateral = 0.0}, {at = 1075.0, lateral = -3.0}, {at = 1610.0, lateral = 0.0},
		],
		itemRows = [200.0, 470.0, 690.0, 1010.0, 1540.0],
		wisps = [{at = 1380.0, lateral = -4.0}, {at = 1386.0, lateral = -4.0}, {at = 1392.0, lateral = -4.0}, {at = 1398.0, lateral = -4.0}, {at = 1404.0, lateral = -4.0}],
		hazards = [
			{name = "pumpkin", type = "hopper", r = 1.6, slow = 0.75, push = 3.0, period = 1.6, height = 2.8, solidBelow = 0.9,
				items = _items([[150, 5.5], [172, -5.5], [222, 5.5], [240, -5.5], [268, 5.5], [290, -5.5]], "hopper")},
			{name = "chair", type = "orbiter", r = 1.6, slow = 0.7, push = 4.0, period = 5.0, radius = 2.0, every = 8.0, pause = 1.0,
				items = _items([[366, -8], [378, 8], [390, -8], [402, 8], [414, -8, 1.5]], "orbiter")},
			{name = "grave", type = "popper", r = 1.3, slow = 0.65, push = 4.0, up = 0.4, hold = 1.2, down = 0.4, rest = 1.2, height = 2.2,
				items = _items([[1228, -2.5], [1228, -6.5], [1237, -2.5], [1246, -2.5], [1246, -6.5], [1264, 2.5], [1264, 6.5], [1273, 2.5], [1282, 2.5], [1282, 6.5]], "popper")},
		],
		ambience = [
			{from = 330.0, to = 430.0, fog = "#3a2410", near = 40.0, far = 160.0, sky = "#ffd27a", ground = "#3a2010", i = 1.4},
			{from = 430.0, to = 529.0, fog = "#1c2a22", near = 30.0, far = 120.0, sky = "#7affb0", ground = "#101810", i = 0.9},
			{from = 529.0, to = 812.0, fog = "#1a2040", near = 40.0, far = 200.0, sky = "#8fa8ff", ground = "#1a1430", i = 1.2},
			{from = 812.0, to = 895.0, fog = "#2e241c", near = 30.0, far = 130.0, sky = "#e0c090", ground = "#2a2018", i = 1.1},
			{from = 895.0, to = 1198.0, fog = "#5a4a7a", near = 120.0, far = 500.0, sky = "#d0c8ff", ground = "#3a2a3a", i = 1.8},
			{from = 1198.0, to = 1500.0, fog = "#2a3a2a", near = 50.0, far = 220.0, sky = "#a0ffb0", ground = "#1a2a1a", i = 1.3},
		],
		styles = {
			ballroom = {road = "#7a3a2a", roadLine = "#e8c070", planks = true, curbA = "#e8c070", curbB = "#5a2a1a", shoulder = "#4a2418"},
			gallery = {road = "#2e3a34", roadLine = "#7affb0", curbA = "#7affb0", curbB = "#1c2a22", shoulder = "#1c2420"},
			tower = {road = "#3a3f5a", roadLine = "#ffc35a", curbA = "#ffc35a", curbB = "#2a2a40", shoulder = "#262a40", wallA = "#2a2c48", wallB = "#3c3f66", under = "#1c1e30"},
			attic = {road = "#7a5a3a", roadLine = null, planks = true, curbA = "#5a4028", curbB = "#8a6a48", shoulder = "#4a3622", wallA = "#4a3622", wallB = "#5a4430"},
			roof = {road = "#4a4658", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#2b2238", shoulder = "#3a3448", wallA = "#2b2238", wallB = "#3a3050"},
			banister = {road = "#6a4428", roadLine = "#f2d8a0", planks = true, curbA = "#f2d8a0", curbB = "#4a2c18", shoulder = "#4a2c18", wallA = "#5a3820", wallB = "#6a4428", cap = "#8a5a30", under = "#3a2414"},
			bridge = {road = "#6d6878", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#f4f0e8", shoulder = "#5a5664", wallA = "#7d7584", wallB = "#8d8594", cap = "#a49cae", under = "#4a4654"},
			ballroomRoom = {wall = "#6a2a3a", warmStripe = true, trim = "#3a1a10", roof = "#2a1410"},
			galleryRoom = {wall = "#24382e", stripeDark = 0.25, trim = "#101810", roof = "#0e1410"},
			atticRoom = {wall = "#5a4430", stripeDark = 0.3, trim = "#2a1c10", roof = "#3a2a1c"},
		},
		theme = {
			sky = ["#2b1b4a", "#6b3a78", "#e0825a"],
			fog = "#4a2f5e", fogNear = 80.0, fogFar = 380.0,
			skyLight = "#b9a6ff", groundLight = "#3a2a2a", hemiIntensity = 1.6,
			sunColor = "#ffd9b0", sunIntensity = 1.6,
			ground = "#3f5a3a", groundDark = "#344d30", groundLightTone = "#4b6a44",
			shoulder = "#5b4a3a", road = "#4a4650", roadLine = "#f2e6c8", curbA = "#ff7a1a", curbB = "#f4f0e8",
			wallA = "#2d2238", wallB = "#4a3a5c", pillar = "#3a2e44",
			archColor = "#3a2a4a", archModel = "start-arch", bannerBg = "#ff7a1a", bannerText = "#2b1b4a",
		},
	}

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
			var n := Models.model_node("armchair", {height = 3.6})
			if n != null: return n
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
	var is_clear := func(x: float, z: float, margin: float) -> bool: return track.clearance(x, z) > margin
	var place := func(count: int, cx: float, cz: float, max_r: float, margin: float) -> Array:
		var spots := []
		var tries := 0
		while spots.size() < count and tries < count * 40:
			tries += 1
			var x := cx + (rng.randf() * 2 - 1) * max_r
			var z := cz + (rng.randf() * 2 - 1) * max_r
			if not is_clear.call(x, z, margin): continue
			if Vector2(x + 50, z - 212).length() < 50: continue # keep the tower clear
			spots.append(Vector2(x, z))
		return spots

	# spooky trees, in a few groups so each split screen only draws the ones it can see
	var tree = Models.for_instancing("spooky-tree", {height = 10.0})
	var tree_ts := []
	for s in place.call(220, 0, 45, 320, 6):
		var sc := 0.7 + rng.randf() * 0.8
		var bs := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.25, rng.randf() * 6, (rng.randf() - 0.5) * 0.25)).scaled(Vector3.ONE * sc)
		tree_ts.append(Transform3D(bs, Vector3(s.x, -0.25, s.y)))
	add_instances(root, tree, tree_ts, 80.0)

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

	# ======== the Grinning Door ========
	var f: Dictionary = facade.call(331.0, {width = 80.0, height = 17.0, doorH = 10.0, color = "#3e3a4e"})
	var eye_mat: StandardMaterial3D = glow.call(Color("#c8ff5a"), 2.0)
	var pupils := []
	for s in [-1, 1]:
		var eye := disc(3.2, eye_mat)
		eye.position = Vector3(s * 13, f.base_y + 13.5, -0.8)
		f.g.add_child(eye)
		var pupil := disc(1.2, lit.call(Color("#1a1020")))
		pupil.position = Vector3(s * 13, f.base_y + 13.3, -0.9)
		f.g.add_child(pupil)
		pupils.append(pupil)
		var eye_light := omni(Color("#c8ff5a"), 3.0, 14.0, Vector3(s * 13, f.base_y + 13.5, -3), 160.0)
		f.g.add_child(eye_light)
	var jaw := Node3D.new()
	var tooth_mat := lit.call(Color("#f4f0e0"), {roughness = 0.4})
	var n_t := int(floor(f.half * 2 / 2.2))
	for t in n_t:
		var tooth := cyl(0.9, 0.0, 1.6, 4, tooth_mat)
		tooth.position = Vector3(-f.half + 1.1 + t * 2.2, -0.8, -0.9)
		jaw.add_child(tooth)
	jaw.position.y = f.base_y + 10
	f.g.add_child(jaw)
	var porch := box(f.half * 2 + 6, 0.6, 6, lit.call(Color("#5a4a3a")))
	porch.position = Vector3(0, f.base_y - 0.25, 3.5)
	f.g.add_child(porch)
	pieces.append(func(ctx):
		jaw.position.y = f.base_y + 10.2 + abs(sin(ctx.time * PI / 2)) * 1.5
		eye_mat.albedo_color = Color("#ff3030") if ctx.midnight else Color("#c8ff5a")
		eye_mat.emission = eye_mat.albedo_color
		for pu in pupils: pu.position.x = sign(pu.position.x) * 13 + sin(ctx.time * 0.7) * 1.2)

	# ======== the manor body: pointy roofs and lit windows along the indoor rooms ========
	var roof_ts := []
	var win_ts := []
	for z in def.interiors:
		var dd: float = z.from + 6
		while dd < z.to - 4:
			var i := track.idx(dd)
			var p := track.point_at(dd)
			var blocked := false
			var j := 0
			while j < track.count and not blocked:
				if track.py[j] >= track.py[i] + 8:
					if Vector2(track.px[j] - p.x, track.pz[j] - p.z).length() < track.wo[j] + track.wo[i] + 2: blocked = true
				j += 3
			if not blocked:
				var r: float = track.wo[i] + 1.5
				roof_ts.append(Transform3D(Basis(Vector3.UP, p.heading + PI / 4).scaled(Vector3(r * 1.42, 6, r * 1.42)), Vector3(p.x, track.py[i] + z.roofH + 3, p.z)))
			for s in [-1, 1]:
				var w := track.point_at(dd + 5, s * (track.wo[i] + 0.12))
				win_ts.append(Transform3D(Basis(Vector3.UP, face_in(w, -s)), Vector3(w.x, track.py[i] + z.roofH * 0.55, w.z)))
			dd += 14
	var roof_mesh := CylinderMesh.new()
	roof_mesh.top_radius = 0.0; roof_mesh.bottom_radius = 0.5 * sqrt(2.0); roof_mesh.height = 1.0; roof_mesh.radial_segments = 4; roof_mesh.rings = 1
	add_instances(root, {mesh = roof_mesh, material = lit.call(Color("#2c4a40")), base = Transform3D.IDENTITY}, roof_ts, 100.0)
	var win_mesh := QuadMesh.new()
	win_mesh.size = Vector2(2, 3)
	add_instances(root, {mesh = win_mesh, material = glow.call(Color("#b8ff6a"), 1.4, {double = true}), base = Transform3D.IDENTITY}, win_ts, 100.0)

	# ======== ballroom: red carpet safe lane, chandeliers, tall windows ========
	var carpet: Dictionary = def.safeBands[1]
	var carpet_mat := lit.call(Color("#c0182a"), {emission = Color("#3a0008"), roughness = 1.0})
	root.add_child(b.paint_strip(carpet.from - 4, carpet.to + 4, func(_d): return 0.0, 3, carpet_mat, 0.06))
	var chandeliers := []
	for dd in [368.0, 390.0, 412.0]:
		var p := track.point_at(dd)
		var pivot := Node3D.new()
		pivot.position = Vector3(p.x, p.y + 10, p.z)
		pivot.rotation.y = p.heading
		var chain := box(0.15, 2.5, 0.15, lit.call(Color("#2a2a2a")))
		chain.position.y = -1.25
		pivot.add_child(chain)
		var cm := Models.model_node("chandelier", {height = 4.5, floor = false, extra = {emission = Color("#ffd27a"), emission_energy = 0.6}})
		if cm != null:
			cm.position.y = -4.5
			pivot.add_child(cm)
		var cl := omni(Color("#ffc870"), 4.0, 22.0, Vector3(0, -5, 0))
		cl.shadow_enabled = false
		pivot.add_child(cl)
		root.add_child(pivot)
		chandeliers.append(pivot)
	var bw_ts := []
	var dd2 := 340.0
	while dd2 < 428:
		for s in [-1, 1]:
			var i := track.idx(dd2)
			var p := track.point_at(dd2, s * (track.wo[i] - 0.1))
			bw_ts.append(Transform3D(Basis(Vector3.UP, face_in(p, s)), Vector3(p.x, track.py[i] + 5.2, p.z)))
		dd2 += 9
	var bwin := QuadMesh.new()
	bwin.size = Vector2(2.4, 6)
	add_instances(root, {mesh = bwin, material = glow.call(Color("#ffe6a0"), 1.4, {double = true}), base = Transform3D.IDENTITY}, bw_ts, 100.0)
	pieces.append(func(ctx):
		for k in chandeliers.size():
			chandeliers[k].rotation.z = sin(ctx.time * TAU / 3 + k) * 0.17)

	# the wall above the doorway from the tall ballroom into the lower gallery
	var gd: float = def.interiors[1].from
	var gp := track.point_at(gd)
	var gi := track.idx(gd)
	var gwall := box(track.wo[gi] * 2 + 3, 3.6, 0.8, lit.call(Color("#5a2434")))
	gwall.position = Vector3(gp.x, track.py[gi] + 7 + 1.7, gp.z)
	gwall.rotation.y = gp.heading
	root.add_child(gwall)

	# ======== Peekaboo Gallery: portraits, peekaboo ghosts, blackout ========
	var portrait = Models.for_instancing("portrait", {height = 3.4})
	var frame_ts := []
	var dd3 := 436.0
	while dd3 < 526:
		for s in [-1, 1]:
			var at: float = dd3 + (4 if s > 0 else 0)
			var i := track.idx(at)
			var p := track.point_at(at, s * (track.wo[i] - 0.08))
			frame_ts.append(Transform3D(Basis(Vector3.UP, face_in(p, s)), Vector3(p.x, track.py[i] + 3.4, p.z)))
		dd3 += 8
	if portrait != null:
		var aabb: AABB = Models.info("portrait").aabb
		var sc: float = 3.4 / aabb.size.y
		# centered on the frame spot, a little off the wall
		portrait.base = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(0, -(aabb.position.y + aabb.size.y / 2) * sc, 0.12 - aabb.position.z * sc))
		add_instances(root, portrait, frame_ts, 100.0)
	# green gallery lamps
	for k in 4:
		var p := track.point_at(445 + k * 25)
		root.add_child(omni(Color("#7affb0"), 2.5, 16.0, Vector3(p.x, p.y + 5.5, p.z)))
	var ghosts := []
	for k in 3:
		var dd: float = [455.0, 480.0, 505.0][k]
		var s := 1.0 if k % 2 else -1.0
		var i := track.idx(dd)
		var inner := track.point_at(dd, s * (track.wo[i] - 0.3))
		var outer := track.point_at(dd, s * (track.wo[i] + 1.8))
		var g := Node3D.new()
		var gm := Models.model_node("peekaboo-ghost", {height = 3.6, floor = false, extra = {emission = Color("#8fa8ff"), emission_energy = 0.35}})
		if gm != null:
			gm.position.y = 0.6
			g.add_child(gm)
		g.rotation.y = face_in(inner, s)
		root.add_child(g)
		ghosts.append({g = g, d = dd, inner = inner, outer = outer, y = track.py[i] + 2.6, out = 0.0})
	pieces.append(func(ctx):
		for gh in ghosts:
			var close := false
			for h in ctx.humans:
				if near.call(h, gh.d - 25, gh.d + 2): close = true
			gh.out += ((1.0 if close else 0.0) - gh.out) * min(1.0, ctx.dt * 6)
			gh.g.position = Vector3(gh.outer.x + (gh.inner.x - gh.outer.x) * gh.out, gh.y + sin(ctx.time * 3) * 0.2, gh.outer.z + (gh.inner.z - gh.outer.z) * gh.out)
		for h in ctx.humans:
			if crossed.call(h, 490.0): h.blackout = 0.6
			elif h.blackout > 0: h.blackout = max(0.0, h.blackout - ctx.dt))

	# ======== Cuckoo Tower: core with gears and pendulum, pillar shell, clock, cuckoo ========
	var C := Vector2(-50, 212)
	var core := cyl(14, 14, 44, 32, lit.call(Color("#3a3150")))
	core.position = Vector3(C.x, 22 - 0.3, C.y)
	root.add_child(core)
	var gear_mat := lit.call(Color("#8a6a2a"), {emission = Color("#3a2400"), metallic = 0.6, roughness = 0.35})
	var tooth_m := lit.call(Color("#ffb02a"), {emission = Color("#6a3a00"), metallic = 0.5, roughness = 0.35})
	var gears := []
	for gdef in [[0.3, 7, 5, 0.5], [1.4, 12, 4, 0.8], [2.6, 9, 6, -0.4], [3.7, 16, 4.5, 0.6], [4.8, 20, 5.5, -0.5], [5.7, 27, 4, 0.9]]:
		var ang: float = gdef[0]
		var r: float = gdef[2]
		var g := Node3D.new()
		var dsk := cyl(r, r, 0.8, 24, gear_mat)
		dsk.rotation.x = PI / 2
		g.add_child(dsk)
		for t in 10:
			var a := t / 10.0 * TAU
			var tooth := box(1, 1, 0.9, tooth_m)
			tooth.position = Vector3(cos(a) * (r + 0.4), sin(a) * (r + 0.4), 0)
			tooth.rotation.z = a
			g.add_child(tooth)
		var hub := cyl(r * 0.25, r * 0.25, 1.2, 12, tooth_m)
		hub.rotation.x = PI / 2
		g.add_child(hub)
		var holder := Node3D.new()
		holder.position = Vector3(C.x + sin(ang) * 14.5, gdef[1], C.y + cos(ang) * 14.5)
		holder.rotation.y = ang
		holder.add_child(g)
		root.add_child(holder)
		gears.append({g = g, spd = gdef[3]})
	var pend := Node3D.new()
	var pa := 2.0
	pend.position = Vector3(C.x + sin(pa) * 15, 30, C.y + cos(pa) * 15)
	pend.rotation.y = pa
	var rod := box(0.3, 14, 0.3, lit.call(Color("#c9a24a"), {metallic = 0.7, roughness = 0.3}))
	rod.position.y = -7
	var bob := cyl(2, 2, 0.6, 24, lit.call(Color("#ffcf3a"), {emission = Color("#5a3a00"), metallic = 0.7, roughness = 0.25}))
	bob.rotation.x = PI / 2
	bob.position.y = -14
	pend.add_child(rod)
	pend.add_child(bob)
	root.add_child(pend)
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
		root.add_child(omni(Color("#9fb4ff"), 3.0, 30.0, Vector3(C.x + sin(a) * 25, 12 + k * 3, C.y + cos(a) * 25), 140.0))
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
	clock.position = Vector3(C.x + sin(ca) * 47.5, 44, C.y + cos(ca) * 47.5)
	clock.rotation_order = EULER_ORDER_YXZ
	clock.rotation = Vector3(-0.35, ca, 0)
	root.add_child(clock)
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
		for g in gears: g.g.rotation.z = ctx.time * g.spd
		pend.rotation.z = sin(ctx.time * TAU / 3) * 0.45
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
	var bulbs := []
	var beam_ts := []
	var bulb_mat: StandardMaterial3D = glow.call(Color("#ffe6a0"), 3.0)
	var dd4: float = az.from + 3
	while dd4 < az.to:
		var i := track.idx(dd4)
		var p := track.point_at(dd4)
		var y: float = track.py[i] + az.roofH - 0.4
		beam_ts.append(Transform3D(Basis(Vector3.UP, p.heading).scaled(Vector3(track.wo[i] * 2, 1, 1)), Vector3(p.x, y, p.z)))
		if fmod(dd4 - az.from, 12.0) < 6:
			var bulb := Node3D.new()
			bulb.position = Vector3(p.x, y, p.z)
			bulb.rotation.y = p.heading
			var bs := sphere(0.3, bulb_mat, 12)
			bs.position.y = -0.7
			bulb.add_child(bs)
			var bl := omni(Color("#ffd08a"), 2.0, 9.0, Vector3(0, -0.9, 0))
			bulb.add_child(bl)
			root.add_child(bulb)
			bulbs.append(bulb)
		dd4 += 6
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(1, 0.5, 0.6)
	add_instances(root, {mesh = beam_mesh, material = lit.call(Color("#4a3420")), base = Transform3D.IDENTITY}, beam_ts, 1000.0)
	var rk: Dictionary = def.rocking
	var props := []
	var dd5: float = rk.from + 4
	while dd5 < rk.to - 2:
		for s in [-1, 1]:
			var g := Node3D.new()
			var am := Models.model_node("attic-props", {height = 2.2, yaw = -s * PI / 2})
			if am != null: g.add_child(am)
			root.add_child(g)
			props.append({g = g, d = dd5 + (4 if s > 0 else 0), lat = s * (track.wo[track.idx(dd5)] - 0.7)})
		dd5 += 9
	pieces.append(func(ctx):
		for k in bulbs.size(): bulbs[k].rotation.z = sin(ctx.time * 2.2 + k) * 0.3
		for pr in props:
			var p := track.point_at(pr.d, pr.lat)
			pr.g.position = Vector3(p.x, p.y, p.z)
			pr.g.rotation = Vector3(0, p.heading, 0)
			pr.g.rotate_object_local(Vector3(0, 0, 1), -track.rock_angle(pr.d)))
	facade.call(az.from, {width = 40.0, height = 9.0, doorH = az.roofH, color = "#3d2f4a", fromRoad = true})
	facade.call(az.to, {width = 34.0, height = 9.0, doorH = az.roofH, color = "#3d2f4a", flip = true, fromRoad = true})

	# ======== Rooftop Ridge: chimneys with smoke, the Boo Moon ========
	var smoke := []
	var smoke_mat := lit.call(Color("#d8d0e8"), {alpha = 0.7})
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
		for k in 2:
			var puff := sphere(1, smoke_mat, 10)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(puff)
			smoke.append({puff = puff, x = p.x, y = top, z = p.z, ph = k / 2.0})
	var lip := track.point_at(962)
	var ahead := track.point_at(990)
	var dir := Vector2(ahead.x - lip.x, ahead.z - lip.z).normalized()
	# the approved Boo Moon art: a huge cratered full moon with bats and drifting clouds, always facing you
	var moon := Node3D.new()
	var moon_mat := art_mat("res://textures/moon.png", 0.55, true)
	moon_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.emission_enabled = false
	var mq := QuadMesh.new()
	mq.size = Vector2(130, 130)
	var mqi := MeshInstance3D.new()
	mqi.mesh = mq
	mqi.material_override = moon_mat
	mqi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.add_child(mqi)
	moon.position = Vector3(lip.x + dir.x * 430, 40, lip.z + dir.y * 430)
	root.add_child(moon)
	moon.look_at(Vector3(lip.x, 40, lip.z), Vector3.UP, true)
	var moon_light := DirectionalLight3D.new()
	moon_light.light_color = Color("#c8d0ff")
	moon_light.light_energy = 0.0
	moon_light.look_at_from_position(moon.position, Vector3(lip.x, 20, lip.z), Vector3.UP)
	root.add_child(moon_light)
	var rise := [0.0]
	pieces.append(func(ctx):
		for s in smoke:
			var fr := fmod(ctx.time * 0.35 + s.ph, 1.0)
			s.puff.position = Vector3(s.x + fr * 2, s.y + fr * 7, s.z)
			s.puff.scale = Vector3.ONE * (0.6 + fr * 1.8)
		var want := 0.0
		for h in ctx.humans:
			if near.call(h, 925, 990): want = 1.0
		rise[0] += (want - rise[0]) * min(1.0, ctx.dt * 1.2)
		moon.position.y = 20 + rise[0] * 110
		moon_light.light_energy = rise[0] * 0.5)

	# ======== Popping Graves: glowing safe path, iron fence ========
	var band: Dictionary = def.safeBands[2]
	var path_mat: StandardMaterial3D = glow.call(Color("#58ff8a"), 0.5, {alpha = 0.28})
	root.add_child(b.paint_strip(band.from, band.to, func(dd): return track.safe_lane(dd).c, 2.5, path_mat, 0.07))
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
		root.add_child(omni(Color("#58ff8a"), 2.0, 14.0, Vector3(p.x, p.y + 4, p.z)))

	# ======== Pumpkin Patch: glowing seeds mark the safe middle lane ========
	var seed_ts := []
	var dd7 := 138.0
	while dd7 < 300:
		var p := track.point_at(dd7, 0)
		seed_ts.append(Transform3D(Basis(Vector3.UP, p.heading).scaled(Vector3(1, 0.3, 1.6)), Vector3(p.x, p.y + 0.1, p.z)))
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
	# the approved Meshy mausoleum, big and on the pond's edge nearest the road so you pass right by it
	var mz := Node3D.new()
	var to_road := track.point_at(1392)
	var mpos := best
	var step := Vector2(to_road.x - best.x, to_road.z - best.y).normalized()
	while track.clearance(mpos.x + step.x, mpos.y + step.y) > 17.0: mpos += step
	var island := cyl(12, 13, 0.6, 24, lit.call(Color("#3a4a30")))
	mz.add_child(island)
	var maus := Models.model_node("mausoleum", {height = 22.0})
	if maus != null: mz.add_child(maus)
	mz.add_child(omni(Color("#7dff9a"), 4.0, 24.0, Vector3(0, 5, 9)))
	mz.position = Vector3(mpos.x, -0.2, mpos.y)
	mz.rotation.y = atan2(to_road.x - mpos.x, to_road.z - mpos.y)
	root.add_child(mz)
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

	# ======== the haunted manor itself (the approved Meshy model): a tall crooked house on a floating
	# rock, floating beyond the Grinning Door ========
	if Models.has("manor"):
		var MH := 90.0
		# it floats high over the grounds, straight ahead as you race up to the Grinning Door, so you see it
		# from the start line and grow closer to it all the way in
		var look_from := track.point_at(300.0)
		var spot := Vector2(look_from.x + sin(look_from.heading) * 115.0, look_from.z + cos(look_from.heading) * 115.0)
		if true:
			var mn := Models.model_node("manor", {height = MH, extra = {emission = Color("#b8ff6a"), emission_energy = 0.12}})
			# hover just above any road under it
			var under := 0.0
			for j in range(0, track.count, 2):
				if Vector2(track.px[j] - spot.x, track.pz[j] - spot.y).length() < 30.0 + track.wo[j]: under = max(under, track.py[j] + 8.0)
			mn.position = Vector3(spot.x, max(under, 4.0), spot.y)
			# face the road coming toward the door
			mn.rotation.y = atan2(look_from.x - spot.x, look_from.z - spot.y) + MANOR_YAW
			root.add_child(mn)
			root.add_child(omni(Color("#b8ff6a"), 5.0, 60.0, Vector3(spot.x, 40, spot.y) + Vector3(look_from.x - spot.x, 0, look_from.z - spot.y).normalized() * 30, 400.0))
			var bob_base := mn.position.y
			pieces.append(func(ctx): mn.position.y = bob_base + sin(ctx.time * 0.4) * 1.2)
	# a cheering ghost crowd by the start line
	var crowd := Models.model_node("ghost-crowd", {height = 4.5, extra = {emission = Color("#8fa8ff"), emission_energy = 0.3}})
	if crowd != null:
		var cp2 := track.point_at(40, -(track.wo[track.idx(40)] + 6))
		crowd.position = Vector3(cp2.x, -0.25, cp2.z)
		crowd.rotation.y = cp2.heading - PI / 2
		root.add_child(crowd)
		var crowd_base := crowd.position.y
		pieces.append(func(ctx): crowd.position.y = crowd_base + abs(sin(ctx.time * 4)) * 0.3)
	return pieces
