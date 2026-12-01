# Outdoor variety around Creakwood Manor (approved scenery concept, 2026-11-30): droopy pines among the dead trees,
# broken wooden fences, pools of ground mist and a little church on a far hill. The new Meshy tree types and props
# (birch, willow, hollow stump, scarecrow, hay wagon, well, crows) join these after the next Meshy credits.
class_name Scenery
extends RefCounted

const TEX := "res://textures/manor/"

static func _cone(top: float, bottom: float, h: float, segs := 9) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top; m.bottom_radius = bottom; m.height = h; m.radial_segments = segs; m.rings = 1
	return m

# A pine with real shape: a tapering trunk and seven tiers of drooping, jagged branch skirts (each tier a ring of
# needle clumps, longer and lower at the tips), darker underneath and lighter at the tips. Three variants.
static func _pine_mesh(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip_c := Color("#3a6a52")
	var mid_c := Color("#24483c")
	var dark_c := Color("#13261f")
	var bark_c := Color("#3a2a1e")
	# trunk
	var tseg := 7
	for k in tseg:
		var a0 := k * TAU / tseg
		var a1 := (k + 1) * TAU / tseg
		var p0 := Vector3(cos(a0) * 0.45, 0, sin(a0) * 0.45)
		var p1 := Vector3(cos(a1) * 0.45, 0, sin(a1) * 0.45)
		var q0 := Vector3(cos(a0) * 0.12, 9.0, sin(a0) * 0.12)
		var q1 := Vector3(cos(a1) * 0.12, 9.0, sin(a1) * 0.12)
		var nrm := Vector3(cos((a0 + a1) / 2), 0.1, sin((a0 + a1) / 2)).normalized()
		for v in [p0, q0, p1, p1, q0, q1]:
			st.set_color(bark_c)
			st.set_normal(nrm)
			st.add_vertex(v)
	var tiers := 7
	var height := 12.0
	for t in tiers:
		var f := float(t) / tiers
		var base_y := 1.6 + f * (height - 2.6)
		var top_y := base_y + 2.4 - f * 0.6
		var R := 4.4 * (1.0 - f * 0.85) + 0.4
		var pts := 14 - t
		var twist := rng.randf() * TAU
		var apex := Vector3(0, top_y, 0)
		var rim := []
		for k in pts * 2:
			var a := twist + k * TAU / (pts * 2)
			var long := k % 2 == 0
			var r := R * (1.0 if long else 0.62) * rng.randf_range(0.9, 1.1)
			var y := base_y - (0.55 if long else 0.0) * (1.0 - f * 0.5) + rng.randf_range(-0.1, 0.1)
			rim.append(Vector3(cos(a) * r, y, sin(a) * r))
		var under := Vector3(0, base_y + 0.5, 0)
		for k in rim.size():
			var a: Vector3 = rim[k]
			var b: Vector3 = rim[(k + 1) % rim.size()]
			var n_top := (b - apex).cross(a - apex).normalized()
			if n_top.y < 0: n_top = -n_top
			n_top = (n_top + Vector3(a.x + b.x, 0, a.z + b.z).normalized() * 0.4).normalized()
			st.set_color(tip_c.lerp(mid_c, f * 0.3)); st.set_normal(n_top); st.add_vertex(a)
			st.set_color(mid_c); st.set_normal(Vector3.UP); st.add_vertex(apex)
			st.set_color(tip_c.lerp(mid_c, f * 0.3)); st.set_normal(n_top); st.add_vertex(b)
			# underside, dark
			st.set_color(dark_c); st.set_normal(Vector3.DOWN); st.add_vertex(a)
			st.set_color(dark_c); st.set_normal(Vector3.DOWN); st.add_vertex(b)
			st.set_color(dark_c.darkened(0.3)); st.set_normal(Vector3.DOWN); st.add_vertex(under)
	# a little spire at the very top
	var tip_top := Vector3(0, height + 1.6, 0)
	for k in 5:
		var a0 := k * TAU / 5
		var a1 := (k + 1) * TAU / 5
		var p0 := Vector3(cos(a0) * 0.5, height + 0.2, sin(a0) * 0.5)
		var p1 := Vector3(cos(a1) * 0.5, height + 0.2, sin(a1) * 0.5)
		for v in [p0, tip_top, p1]:
			st.set_color(tip_c); st.set_normal(Vector3(cos(a0), 0.5, sin(a0)).normalized()); st.add_vertex(v)
	return st.commit()

static func pines(root: Node3D, transforms: Array, rng: RandomNumberGenerator) -> void:
	if transforms.is_empty(): return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var variants := [_pine_mesh(3), _pine_mesh(11), _pine_mesh(27)]
	var groups := [[], [], []]
	for t in transforms:
		var tt: Transform3D = t
		var k := rng.randi() % 3
		var lean := Basis(Vector3(1, 0, 0), rng.randf_range(-0.04, 0.04))
		groups[k].append(Transform3D(tt.basis * lean * Basis.IDENTITY.scaled(Vector3(0.9, 1.0 + rng.randf_range(-0.1, 0.25), 0.9)), tt.origin))
	for k in 3:
		Creakwood.add_instances(root, {mesh = variants[k], material = m, base = Transform3D.IDENTITY}, groups[k], 80.0)

static func extras(b: TrackBuilder, rng: RandomNumberGenerator, is_clear: Callable, outside: Callable) -> void:
	var track := b.track
	var root := b.root
	# ---- broken wooden fences a little way off the road
	var wood := TrackBuilder.lit(Color("#4a3a2c"), {roughness = 0.95})
	var post_ts := []
	var rail_ts := []
	for run in [[20.0, 120.0, 1.0], [1505.0, 1690.0, -1.0], [1520.0, 1680.0, 1.0], [200.0, 280.0, -1.0], [1200.0, 1290.0, 1.0]]:
		var d: float = run[0]
		var side: float = run[2]
		var post_n := 0
		while d < run[1]:
			var i := track.idx(d)
			if track.py[i] > 0.6:
				d += 3.0
				continue
			var p := track.point_at(d, side * (track.wo[i] + 4.5))
			var p2 := track.point_at(d + 3.0, side * (track.wo[track.idx(d + 3.0)] + 4.5))
			if not is_clear.call(p.x, p.z, 2.5) or not outside.call(p.x, p.z):
				d += 3.0
				continue
			var lean := (rng.randf() - 0.5) * 0.35
			post_ts.append(Transform3D(Basis(Vector3(0, 0, 1), lean), Vector3(p.x, 0.6, p.z)))
			post_n += 1
			# a gap every so often, and some rails hanging loose
			if rng.randf() > 0.18:
				var mid := Vector3((p.x + p2.x) / 2, 0, (p.z + p2.z) / 2)
				var ang := atan2(p2.x - p.x, p2.z - p.z)
				for yy in [0.55, 1.05]:
					var droop := 0.0 if rng.randf() > 0.25 else (rng.randf() - 0.5) * 0.9
					rail_ts.append(Transform3D(Basis(Vector3.UP, ang) * Basis(Vector3(1, 0, 0), droop), mid + Vector3(0, yy, 0)))
			d += 3.0
	var post := BoxMesh.new()
	post.size = Vector3(0.22, 1.5, 0.22)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.1, 0.16, 3.1)
	Creakwood.add_instances(root, {mesh = post, material = wood, base = Transform3D.IDENTITY}, post_ts, 80.0)
	Creakwood.add_instances(root, {mesh = rail, material = wood, base = Transform3D.IDENTITY}, rail_ts, 80.0)
	# ---- ground mist pooling in the low places, thickest in the graveyard and the bog
	var mist := StandardMaterial3D.new()
	mist.albedo_texture = load(TEX + "mist.png")
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.albedo_color = Color(0.75, 0.8, 1.0, 0.55)
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# soft standing banks that always face the camera (flat sheets on the ground read as white streaks edge-on),
	# blending softly into the ground and fading away when you drive right up to them
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mist.billboard_keep_scale = true
	mist.proximity_fade_enabled = true
	mist.proximity_fade_distance = 2.0
	mist.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mist.distance_fade_min_distance = 6.0
	mist.distance_fade_max_distance = 22.0
	mist.albedo_color = Color(0.72, 0.78, 1.0, 0.42)
	var mist_ts := []
	var tries := 0
	while mist_ts.size() < 70 and tries < 2000:
		tries += 1
		var d := rng.randf() * track.length
		var i := track.idx(d)
		if track.py[i] > 0.6 or track.indoor[i]: continue
		var heavy := track.in_range(d, 1190.0, 1500.0)
		if not heavy and rng.randf() < 0.55: continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := track.point_at(d, side * (track.wo[i] + 3.0 + rng.randf() * 22.0))
		if not is_clear.call(p.x, p.z, 1.0): continue
		var sc := 9.0 + rng.randf() * 10.0
		mist_ts.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc * 0.32, 1)), Vector3(p.x, -0.25 + sc * 0.12, p.z)))
	var mq := QuadMesh.new()
	mq.size = Vector2(1, 1)
	Creakwood.add_instances(root, {mesh = mq, material = mist, base = Transform3D.IDENTITY}, mist_ts, 120.0)
	# ---- a far hill with a little church, its windows lit
	var hill_c := Vector3(330, -10, -360)
	var hill := Creakwood.sphere(1.0, TrackBuilder.lit(Color("#1c2a2a"), {roughness = 1.0}), 24)
	hill.scale = Vector3(190, 60, 140)
	hill.position = hill_c
	hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hill)
	var church := Node3D.new()
	church.position = hill_c + Vector3(-20, 48, 10)
	church.rotation.y = 0.6
	var stone := TrackBuilder.lit(Color("#3a3a48"), {roughness = 1.0})
	var nave := Creakwood.box(14, 9, 26, stone)
	nave.position.y = 4.5
	church.add_child(nave)
	var nroof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(16, 7, 27)
	nroof.mesh = pm
	nroof.material_override = TrackBuilder.lit(Color("#22302c"))
	nroof.position.y = 12.5
	church.add_child(nroof)
	var tower := Creakwood.box(7, 22, 7, stone)
	tower.position = Vector3(0, 11, 15)
	church.add_child(tower)
	var spire := Creakwood.cyl(0.0, 5.0, 14, 4, TrackBuilder.lit(Color("#22302c")))
	spire.rotation.y = PI / 4
	spire.position = Vector3(0, 29, 15)
	church.add_child(spire)
	var win := TrackBuilder.glow(Color("#ffc870"), 2.5, {no_fog = true})
	for k in 4:
		for s in [-1, 1]:
			var w := Creakwood.box(0.3, 3.2, 1.6, win)
			w.position = Vector3(s * 7.05, 5, -8 + k * 5.5)
			church.add_child(w)
	var tw := Creakwood.box(2.2, 3.4, 0.3, win)
	tw.position = Vector3(0, 16, 18.6)
	church.add_child(tw)
	root.add_child(church)

static var _smoke_tex: ImageTexture
# Chimney smoke: many soft, see-through wisps that rise, swell, drift with the wind and fade away.
static func chimney_smoke() -> CPUParticles3D:
	if _smoke_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.frequency = 0.09
		noise.seed = 7
		for y in n:
			for x in n:
				var r := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5).length() / (n / 2.0)
				var a := clampf(1.0 - r, 0.0, 1.0)
				a = a * a * (0.55 + 0.45 * (noise.get_noise_2d(x, y) * 0.5 + 0.5))
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_smoke_tex = ImageTexture.create_from_image(img)
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 5.0
	p.preprocess = 5.0
	var m := StandardMaterial3D.new()
	m.albedo_texture = _smoke_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	q.material = m
	p.mesh = q
	p.direction = Vector3(0, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0.7, 0.25, 0.2) # the night wind carries it off
	p.damping_min = 0.1; p.damping_max = 0.3
	p.angle_min = 0.0; p.angle_max = 360.0
	p.angular_velocity_min = -20.0; p.angular_velocity_max = 20.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 3.2))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.52, 0.62, 0.0))
	g.set_color(1, Color(0.42, 0.42, 0.55, 0.0))
	g.add_point(0.12, Color(0.6, 0.57, 0.68, 0.55))
	g.add_point(0.6, Color(0.5, 0.5, 0.62, 0.3))
	p.color_ramp = g
	return p

# Ground mist rolling out of a doorway (front = +z): low, slow, see-through wisps that spill out and spread.
static func door_mist(width: float) -> CPUParticles3D:
	var p := chimney_smoke()
	p.amount = 40
	p.lifetime = 6.0
	p.preprocess = 6.0
	(p.mesh as QuadMesh).size = Vector2(3.2, 3.2)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width / 2, 0.4, 0.6)
	p.direction = Vector3(0, 0.05, 1)
	p.spread = 30.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -0.05, 0)
	p.damping_min = 0.15; p.damping_max = 0.35
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.7))
	sc.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.75, 0.72, 0.95, 0.0))
	g.set_color(1, Color(0.6, 0.62, 0.85, 0.0))
	g.add_point(0.15, Color(0.8, 0.78, 1.0, 0.45))
	g.add_point(0.65, Color(0.7, 0.72, 0.95, 0.25))
	p.color_ramp = g
	return p
