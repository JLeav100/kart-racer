# Builds the 3D world for a track: road, curbs, walls, rooms, pillars, start line and arch,
# sky, sun and the shared look (fog, glow, shadows). Port of buildTrackScene in src/track.js,
# with real lighting.
class_name TrackBuilder
extends RefCounted

var track: Track
var root: Node3D
var def: Dictionary
var theme: Dictionary
var sun: DirectionalLight3D
var dynamic_road: Array = [] # [{mesh_instance, builder Callable}] rebuilt while the attic rocks
var _mats := {}
var _flat_mat: StandardMaterial3D

func _init(t: Track, r: Node3D) -> void:
	track = t
	root = r
	def = t.def
	theme = def.theme

# ---------------- materials ----------------
func style_of(key) -> Dictionary:
	var s := theme.duplicate()
	if key != null and def.styles.has(key):
		s.merge(def.styles[key], true)
	return s

func mat(key: String, make: Callable) -> Material:
	if not _mats.has(key): _mats[key] = make.call()
	return _mats[key]

func textured(tex: Texture2D, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# stone blocks for the undersides of raised road and the pillars holding it up (instead of flat color),
# mapped by world position so it fits any size; the vertex color tints it to each section's palette
var _stone_mat: StandardMaterial3D = null
func stone_mat() -> StandardMaterial3D:
	if _stone_mat == null:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.albedo_texture = load("res://textures/manor/crypt_stone.png")
		_stone_mat.vertex_color_use_as_albedo = true
		_stone_mat.uv1_triplanar = true
		_stone_mat.uv1_world_triplanar = true
		_stone_mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
		_stone_mat.roughness = 0.9
		_stone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_stone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _stone_mat

func flat_mat() -> StandardMaterial3D:
	if _flat_mat == null:
		_flat_mat = StandardMaterial3D.new()
		_flat_mat.vertex_color_use_as_albedo = true
		_flat_mat.roughness = 0.9
		_flat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flat_mat

static func lit(color: Color, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = extra.get("roughness", 0.8)
	m.metallic = extra.get("metallic", 0.0)
	if extra.has("emission"):
		m.emission_enabled = true
		m.emission = extra.emission
		m.emission_energy_multiplier = extra.get("energy", 1.0)
	if extra.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = extra.alpha
	if extra.get("double", false): m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# a glowing, unlit material (windows, eyes, candles): glows with the bloom
static func glow(color: Color, energy := 1.5, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if extra.get("double", false): m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if extra.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = extra.alpha
	if extra.get("no_fog", false): m.disable_fog = true
	return m

# ---------------- mesh building ----------------
class MeshAcc:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var material: Material

	func add_quad_strip(rows: Array, normals: Array, uvs: Array, color: Color) -> void:
		# rows: [[a, b], ...] pairs of Vector3; one quad between consecutive rows
		var base := v.size()
		for r in rows.size():
			v.append(rows[r][0]); v.append(rows[r][1])
			n.append(normals[r]); n.append(normals[r])
			uv.append(uvs[r][0]); uv.append(uvs[r][1])
			c.append(color); c.append(color)
		for r in rows.size() - 1:
			var a := base + r * 2
			var nrm: Vector3 = normals[r]
			var p0 := v[a]
			var p1 := v[a + 1]
			var p2 := v[a + 2]
			# Godot draws clockwise triangles as the front: wind so the front faces the normal
			if (p1 - p0).cross(p2 - p0).dot(nrm) < 0:
				idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
			else:
				idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])

	func commit(mesh: ArrayMesh) -> void:
		if idx.is_empty(): return
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

var _acc := {}
func acc_for(key: String, material: Material, accs: Dictionary) -> MeshAcc:
	if not accs.has(key):
		var a := MeshAcc.new()
		a.material = material
		accs[key] = a
	return accs[key]

func y_at(i: int, lat: float) -> float:
	var g := track.ground_at(i * track.spacing, lat)
	return g if is_finite(g) else track.py[i]

# A strip along the track from sample i0 to i1 (inclusive) between two sideways offsets.
# mode "up": a floor/roof (normal up or down); mode "side": a wall (normal toward the road center).
func strip(accs: Dictionary, key: String, material: Material, i0: int, i1: int, off_a: Callable, off_b: Callable,
		y_a: Callable, y_b: Callable, v_scale: float, u_across := false, mode := "up", color := Color.WHITE, down := false) -> void:
	var rows := []
	var normals := []
	var uvs := []
	for s in range(i0, i1 + 1):
		var j := track.ring(s)
		var rx := -track.tz[j]
		var rz := track.tx[j]
		var a: float = off_a.call(j)
		var b: float = off_b.call(j)
		var pa := Vector3(track.px[j] + rx * a, y_a.call(j, a), track.pz[j] + rz * a)
		var pb := Vector3(track.px[j] + rx * b, y_b.call(j, b), track.pz[j] + rz * b)
		rows.append([pa, pb])
		var vv := (s * track.spacing) / v_scale
		uvs.append([Vector2(vv, 0), Vector2(vv, 1)] if u_across else [Vector2(0, vv), Vector2(1, vv)])
		if mode == "up":
			var across := pb - pa
			var fwd := Vector3(track.tx[j], track.slope[j], track.tz[j])
			var nn := fwd.cross(across).normalized()
			if nn.y < 0: nn = -nn
			if down: nn = -nn
			normals.append(nn)
		else:
			var side: float = sign(a) if a != 0 else 1.0
			normals.append(Vector3(-rx * side, 0, -rz * side))
	acc_for(key, material, accs).add_quad_strip(rows, normals, uvs, color)

# A flat piece lying on the road (boost pads, start line, oil): a MeshInstance3D.
func flat_piece(dist: float, lateral: float, w: float, l: float, material: Material, y_off := 0.08) -> MeshInstance3D:
	var segs := maxi(1, int(ceil(l / 1.5)))
	var a := MeshAcc.new()
	a.material = material
	var rows := []
	var normals := []
	var uvs := []
	for s in segs + 1:
		var d := dist - l / 2 + (l * s) / segs
		var p0 := track.point_at(d, lateral - w / 2)
		var p1 := track.point_at(d, lateral + w / 2)
		rows.append([Vector3(p0.x, p0.y + y_off, p0.z), Vector3(p1.x, p1.y + y_off, p1.z)])
		normals.append(Vector3.UP)
		uvs.append([Vector2(0, 1.0 - float(s) / segs), Vector2(1, 1.0 - float(s) / segs)])
	a.add_quad_strip(rows, normals, uvs, Color.WHITE)
	var m := ArrayMesh.new()
	a.commit(m)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# A strip of road paint following a lateral center line c(d), from d0 to d1.
func paint_strip(d0: float, d1: float, c_fn: Callable, half: float, material: Material, y_off := 0.07) -> MeshInstance3D:
	var a := MeshAcc.new()
	a.material = material
	var rows := []
	var normals := []
	var uvs := []
	var segs := maxi(1, int(ceil(d1 - d0)))
	for s in segs + 1:
		var d := d0 + ((d1 - d0) * s) / segs
		var c: float = c_fn.call(d)
		var p0 := track.point_at(d, c - half)
		var p1 := track.point_at(d, c + half)
		rows.append([Vector3(p0.x, p0.y + y_off, p0.z), Vector3(p1.x, p1.y + y_off, p1.z)])
		normals.append(Vector3.UP)
		uvs.append([Vector2(0, (d - d0) / 2), Vector2(1, (d - d0) / 2)])
	a.add_quad_strip(rows, normals, uvs, Color.WHITE)
	var m := ArrayMesh.new()
	a.commit(m)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ---------------- the world ----------------
func build() -> void:
	_build_sun()
	_build_ground()
	_build_road()
	_build_pillars()
	_build_start()

# Direction to the moon in the sky (theme.moonFrom/moonTo: track distances; the moon sits beyond moonTo).
func moon_dir(elevation := -1.0) -> Vector3:
	var a := track.point_at(theme.get("moonFrom", 0.0))
	var b := track.point_at(theme.get("moonTo", 30.0))
	var h := Vector2(b.x - a.x, b.z - a.z).normalized()
	var el: float = theme.get("moonElevation", 0.17) if elevation < 0 else elevation
	return Vector3(h.x, el, h.y).normalized()

func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = Color(theme.sunColor)
	sun.light_energy = theme.sunIntensity * 0.75
	if theme.has("moonTex"):
		# moonlight: shadows fall away from the moon in the sky (a little higher than the moon so shadows stay short)
		var md := moon_dir(0.9)
		sun.look_at_from_position(md * 150.0, Vector3.ZERO, Vector3.UP)
	else:
		# same direction as the web version: light from (-80, 140, 60)
		sun.look_at_from_position(Vector3(-80, 140, 60), Vector3.ZERO, Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.0
	root.add_child(sun)
	# a soft moonlit fill from the other side so shadowed parts are never flat black
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(theme.skyLight)
	fill.light_energy = 0.25
	fill.look_at_from_position(Vector3(90, 60, -80), Vector3.ZERO, Vector3.UP)
	fill.shadow_enabled = false
	fill.light_specular = 0.2
	root.add_child(fill)

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2000, 2000)
	var gi := MeshInstance3D.new()
	gi.mesh = plane
	var m := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.noise = noise
	var grad := Gradient.new()
	grad.set_color(0, Color(theme.groundDark))
	grad.set_color(1, Color(theme.groundLightTone))
	grad.add_point(0.5, Color(theme.ground))
	nt.color_ramp = grad
	m.albedo_texture = nt
	m.uv1_scale = Vector3(120, 120, 1)
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gi.material_override = m
	gi.position.y = -0.25
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gi)

func _build_road() -> void:
	var n := track.count
	var breaks := {0: true, n: true}
	for d in range(0, n, 110): breaks[d] = true
	var add_zone := func(z):
		breaks[clampi(track.idx(z.from), 0, n)] = true
		breaks[clampi(track.idx(z.to), 0, n)] = true
	for key in ["interiors", "gaps", "surfaces", "wallGaps"]:
		for z in def.get(key, []): add_zone.call(z)
	if def.has("rocking"): add_zone.call(def.rocking)
	var deck_at := func(i: int) -> bool: return track.over[i] == 1 or track.py[i] >= 6
	for i in range(1, n):
		if deck_at.call(i) != deck_at.call(i - 1): breaks[i] = true
	var cuts: Array = breaks.keys()
	cuts.sort()

	var static_accs := {}
	for c in cuts.size() - 1:
		var i0: int = cuts[c]
		var i1: int = cuts[c + 1]
		if i1 <= i0: continue
		var mid := (i0 + i1) / 2
		if track.gap[mid]: continue
		var d_mid := mid * track.spacing
		var rocking: bool = def.has("rocking") and track.in_range(d_mid, def.rocking.from, def.rocking.to)
		if rocking:
			var mi := MeshInstance3D.new()
			root.add_child(mi)
			var fn := func():
				var accs := {}
				_chunk(accs, i0, i1, mid, d_mid, deck_at.call(mid), true)
				var am := ArrayMesh.new()
				for a in accs.values(): a.commit(am)
				mi.mesh = am
			fn.call()
			dynamic_road.append(fn)
		else:
			_chunk(static_accs, i0, i1, mid, d_mid, deck_at.call(mid), false)
	var mesh := ArrayMesh.new()
	for a in static_accs.values(): a.commit(mesh)
	var road := MeshInstance3D.new()
	road.mesh = mesh
	root.add_child(road)

func _tex_mat(path: String, rough := 0.85) -> Material:
	return mat("tex|" + path, func(): return textured(load(path), rough))

func _chunk(accs: Dictionary, i0: int, i1: int, mid: int, d_mid: float, deck: bool, rocking: bool) -> void:
	var surf = track.zone_at(def.get("surfaces"), d_mid)
	var skey = surf.style if surf != null else null
	var st := style_of(skey)
	var sk := str(skey)
	var interior = track.zone_at(def.get("interiors"), d_mid)
	var road_m: Material
	if st.has("roadTex"): road_m = _tex_mat(st.roadTex, st.get("roadRough", 0.6))
	else: road_m = mat("road|" + sk, func(): return textured(Tex.road(st), 0.8))
	var curb_m := mat("curb|" + sk, func(): return textured(Tex.curb(st), 0.7))
	var wall_m: Material
	var ist := {}
	if interior != null:
		ist = def.styles[interior.style]
		if ist.has("wallTex"): wall_m = _tex_mat(ist.wallTex, 0.9)
		else: wall_m = mat("iwall|" + interior.style, func(): return textured(Tex.interior_wall(ist), 0.9))
	else:
		wall_m = mat("wall|" + sk, func(): return textured(Tex.wall(st), 0.85))
	var flat := flat_mat()
	var hwf := func(i): return track.hw[i]
	var wof := func(i): return track.wo[i]
	var cw := track.curb_width
	var road_y := func(i, lat): return y_at(i, lat) + 0.03
	var cy := func(i, lat): return y_at(i, lat) + 0.04
	var sy := func(i, lat): return y_at(i, lat) + 0.02
	var rkey: String = "road|" + (st.roadTex if st.has("roadTex") else sk)
	strip(accs, rkey, road_m, i0, i1, func(i): return -track.hw[i], hwf, road_y, road_y, st.get("roadRepeat", 10.0))
	strip(accs, "curb|" + sk, curb_m, i0, i1, func(i): return -track.hw[i] - cw, func(i): return -track.hw[i], cy, cy, 3.0)
	strip(accs, "curb|" + sk, curb_m, i0, i1, hwf, func(i): return track.hw[i] + cw, cy, cy, 3.0)
	if st.has("roadTex") and st.get("texShoulder", false):
		strip(accs, rkey, road_m, i0, i1, func(i): return -track.wo[i], func(i): return -track.hw[i] - cw, sy, sy, st.get("roadRepeat", 10.0))
		strip(accs, rkey, road_m, i0, i1, func(i): return track.hw[i] + cw, wof, sy, sy, st.get("roadRepeat", 10.0))
	else:
		strip(accs, "flat", flat, i0, i1, func(i): return -track.wo[i], func(i): return -track.hw[i] - cw, sy, sy, 10.0, false, "up", Color(st.shoulder))
		strip(accs, "flat", flat, i0, i1, func(i): return track.hw[i] + cw, wof, sy, sy, 10.0, false, "up", Color(st.shoulder))
	var wall_top: float = interior.wallH if interior != null else 1.2
	# rooms can be wider than the drivable road: a low rail at the road's edge (the real wall for the karts),
	# then a strip of floor for furniture and the room's walls further out
	var outer: float = interior.get("outer", 0.0) if interior != null else 0.0
	var bottom := func(i, lat): return y_at(i, lat) - 0.9 if (deck or rocking) else -0.3
	var top := func(i, lat): return y_at(i, lat) + wall_top
	# room walls start at the floor so their wallpaper and wainscot line up with it
	var wall_bottom := (func(i, lat): return y_at(i, lat) - (0.9 if rocking else 0.02)) if (interior != null and ist.has("wallTex")) else bottom
	var wkey: String = ("iwall|" + interior.style) if interior != null else ("wall|" + sk)
	var rail_m: Material = null
	if outer > 0:
		rail_m = _tex_mat(ist.railTex, 0.7) if ist.has("railTex") else mat("rail|" + interior.style, func(): return lit(Color(ist.get("rail", "#2a1810")), {roughness = 0.5}))
	for side in [-1.0, 1.0]:
		# no wall where a shortcut branches off (wallGaps: {from, to, side})
		var gapped := false
		for wg in def.get("wallGaps", []):
			if wg.side == side and track.in_range(d_mid, wg.from, wg.to): gapped = true
		if gapped: continue
		var off := func(i): return side * track.wo[i]
		if outer > 0:
			var rail_h: float = interior.get("railH", 1.0)
			var rtop := func(i, lat): return y_at(i, lat) + rail_h
			strip(accs, "rail|" + interior.style, rail_m, i0, i1, off, off, sy, rtop, 2.0, true, "side")
			var cap := func(i, lat): return y_at(i, lat) + rail_h + 0.02
			strip(accs, "flat", flat, i0, i1, func(i): return side * (track.wo[i] - 0.18), func(i): return side * (track.wo[i] + 0.18), cap, cap, 4.0, false, "up", Color(ist.get("railCap", "#c9a24a")))
			var floor_m: Material = _tex_mat(ist.floorTex, 0.6) if ist.has("floorTex") else road_m
			strip(accs, "floor|" + str(ist.get("floorTex", rkey)), floor_m, i0, i1, off, func(i): return side * (track.wo[i] + outer), sy, sy, st.get("roadRepeat", 10.0))
			off = func(i): return side * (track.wo[i] + outer)
		strip(accs, wkey, wall_m, i0, i1, off, off, wall_bottom, top, ist.get("wallRepeat", 4.0), true, "side")
		if interior == null:
			var cap_y := func(i, lat): return y_at(i, lat) + wall_top + 0.02
			strip(accs, "flat", flat, i0, i1, func(i): return side * track.wo[i] - 0.35, func(i): return side * track.wo[i] + 0.35, cap_y, cap_y, 4.0, false, "up", Color(st.get("cap", st.wallB)))
		elif ist.has("outsideTex"):
			# the outside of the room: house siding, so the rooms read as parts of the manor from outside
			var out_off := func(i): return side * (track.wo[i] + outer + 0.3)
			var out_top := func(i, lat): return y_at(i, lat) + wall_top + 0.4
			strip(accs, "out|" + ist.outsideTex, _tex_mat(ist.outsideTex, 0.85), i0, i1, out_off, out_off, bottom, out_top, 6.0, true, "side")
	if deck or rocking or track.py[mid] > 1.5:
		var uy := func(i, lat): return y_at(i, lat) - 0.9
		strip(accs, "under|stone", stone_mat(), i0, i1, func(i): return -track.wo[i] - outer - 0.3, func(i): return track.wo[i] + outer + 0.3, uy, uy, 10.0, false, "up", Color(st.get("under", "#2a2230")).lightened(0.35), true)
	if interior != null:
		var W := func(i): return track.wo[i] + outer + 0.2
		var roof_m: Material = _tex_mat(ist.roofTex, 0.9) if ist.has("roofTex") else flat
		var roof_key: String = ("roof|" + ist.roofTex) if ist.has("roofTex") else "flat"
		var roof_col := Color(ist.roof)
		if interior.get("gable", false):
			# a slanted attic roof: from the top of each wall up to a ridge over the middle of the road
			var eave := func(i, lat): return y_at(i, lat) + wall_top
			var ridge := func(i, lat): return y_at(i, 0.0) + interior.roofH
			for side in [-1.0, 1.0]:
				strip(accs, roof_key, roof_m, i0, i1, func(i): return side * W.call(i), func(i): return 0.0, eave, ridge, 3.0, false, "up", roof_col, true)
		else:
			var ry := func(i, lat): return y_at(i, lat) + interior.roofH
			strip(accs, roof_key, roof_m, i0, i1, func(i): return -W.call(i), W, ry, ry, ist.get("roofRepeat", 10.0), false, "up", roof_col, true)

func _build_pillars() -> void:
	var n := track.count
	var spots := []
	for i in range(0, n, 14):
		if track.gap[i] or track.indoor[i] or track.py[i] < 6: continue
		for side in [-1, 1]:
			var p := track.point_at(i * track.spacing, side * (track.wo[i] - 0.8))
			var blocked := false
			for j in range(0, n, 2):
				if track.py[j] > track.py[i] - 3: continue
				var dx: float = p.x - track.px[j]
				var dz: float = p.z - track.pz[j]
				var lim: float = track.wo[j] + 1.5
				if dx * dx + dz * dz < lim * lim:
					blocked = true
					break
			if not blocked: spots.append(Vector3(p.x, p.z, p.y - 0.9))
	if spots.is_empty(): return
	var box := BoxMesh.new()
	box.size = Vector3(1.2, 1, 1.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = spots.size()
	for k in spots.size():
		var s: Vector3 = spots[k]
		var h := s.z + 0.3
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(1, h, 1)), Vector3(s.x, -0.3 + h / 2, s.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var pm := stone_mat().duplicate() as StandardMaterial3D
	pm.vertex_color_use_as_albedo = false
	pm.albedo_color = Color(theme.get("pillar", theme.wallA)).lightened(0.45)
	mmi.material_override = pm
	root.add_child(mmi)

func _build_start() -> void:
	var cm := textured(Tex.checker(), 0.6)
	root.add_child(flat_piece(0, 0, track.hw[0] * 2, 2.5, cm, 0.1))
	var arch := Node3D.new()
	var ap := track.point_at(0, 0)
	arch.position = Vector3(ap.x, ap.y, ap.z)
	arch.rotation.y = ap.heading + PI
	root.add_child(arch)
	var banner_w: float = 2 * track.wo[0] + 2.6
	var banner := Node3D.new()
	var bm := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(banner_w, 2.6, 0.6)
	bm.mesh = bb
	bm.material_override = lit(Color(theme.bannerBg), {emission = Color(theme.bannerBg), energy = 0.35})
	banner.add_child(bm)
	for f in [-1, 1]:
		var lbl := Label3D.new()
		lbl.text = "LEAVITT LANES"
		lbl.font = load("res://fonts/LilitaOne-Regular.ttf")
		lbl.font_size = 200
		lbl.pixel_size = 0.0105
		lbl.modulate = Color(theme.bannerText)
		lbl.outline_size = 0
		lbl.position.z = f * 0.31
		lbl.rotation.y = 0.0 if f > 0 else PI
		lbl.shaded = true
		banner.add_child(lbl)
	if theme.has("archModel") and Models.has(theme.archModel):
		var am := Models.model_node(theme.archModel, {width = (2 * track.wo[0] + 2) / 0.72})
		arch.add_child(am)
		banner.position.y = am.get_meta("height") * 0.62
		banner.scale = Vector3.ONE * 0.8
	else:
		banner.position.y = 8
	arch.add_child(banner)

func animate_dynamic() -> void:
	for fn in dynamic_road: fn.call()
