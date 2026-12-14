# The redesigned Creakwood Manor (approved concepts, 2026-11-30): the real manor model as the building you drive
# into, the gates and front doors, the grand Entrance Hall, the Portrait Gallery, the Clock Tower's big gears and
# pendulum, and the Attic treasure hall. Everything here is scenery; the race itself is unchanged.
# Each build_* function adds nodes under the builder's root and appends per-frame Callables (taking ctx) to pieces.
class_name ManorDecor
extends RefCounted

const TEX := "res://textures/manor/"
const PORTRAITS := ["lady", "knight", "dog", "bride", "opera", "captain", "baron", "cat", "wizard"]
# where the front doors are (track meters) and how big the manor model is drawn
const DOOR_D := 330.0
const MANOR_SCALE := 85.0
# the manor model's front door, in the model's own units (measured from its front view)
const MODEL_DOOR := Vector3(-0.015, -0.53, 0.33)


# ---------------------------------------------------------------- helpers
static func box(w: float, h: float, d: float, m: Material) -> MeshInstance3D:
	return Creakwood.box(w, h, d, m)

static func cyl(top: float, bottom: float, h: float, segs: int, m: Material) -> MeshInstance3D:
	return Creakwood.cyl(top, bottom, h, segs, m)

static func tex_mat(path: String, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.roughness = extra.get("roughness", 0.8)
	m.metallic = extra.get("metallic", 0.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if extra.get("alpha", false):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if extra.get("scissor", false) else BaseMaterial3D.TRANSPARENCY_ALPHA
	if extra.has("emission"):
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = extra.emission
		m.emission_energy_multiplier = extra.get("energy", 1.0)
	if extra.get("unshaded", false): m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if extra.get("double", false): m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if extra.has("uv"): m.uv1_scale = extra.uv
	return m

static func quad(w: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func omni(color: Color, energy: float, rng_m: float, pos: Vector3, fade := 90.0) -> OmniLight3D:
	return Creakwood.omni(color, energy, rng_m, pos, fade)

# A node placed on the track at distance d, lateral offset lat, facing along the road (local +z = forward,
# local -x = right). yoff lifts it above the road surface.
static func on_road(track: Track, d: float, lat: float, yoff := 0.0) -> Node3D:
	var p := track.point_at(d, lat)
	var n := Node3D.new()
	n.position = Vector3(p.x, track.ground_at(d, lat) + yoff, p.z)
	n.rotation.y = p.heading
	return n

# facing angle for something standing at the side `side` (+1 right, -1 left) so its front (+z) faces the road
static func face_road(track: Track, d: float, side: float) -> float:
	var p := track.point_at(d)
	return p.heading + (PI / 2 if side > 0 else -PI / 2)

static func outer_of(track: Track, def: Dictionary, d: float) -> float:
	var z = track.zone_at(def.interiors, d)
	return z.get("outer", 0.0) if z != null else 0.0

# A machined clockwork gear lying in the XY plane (axis = local Z): involute-style teeth with chamfered tips,
# a thick rim with a raised lip on both faces, tapered spokes, a stepped hub with bolts and an axle.
static func gear(radius: float, teeth: int, thick: float, m: Material, hub_m: Material) -> Node3D:
	var g := Node3D.new()
	var face_m: StandardMaterial3D = m.duplicate()
	face_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge_m: StandardMaterial3D = face_m.duplicate()
	edge_m.albedo_color = face_m.albedo_color.darkened(0.25)
	edge_m.roughness = 0.45
	var depth := radius * 0.1
	var rim_in := radius - depth - radius * 0.14
	var hz := thick / 2
	# tooth outline: root, flank, chamfer, flat top, chamfer, flank
	var outline := PackedVector2Array()
	var prof := [[0.0, 0.0], [0.14, 0.0], [0.27, 0.8], [0.33, 1.0], [0.55, 1.0], [0.61, 0.8], [0.74, 0.0]]
	for t in teeth:
		var step := TAU / teeth
		for f in prof:
			var a: float = t * step + f[0] * step
			outline.append(Vector2(cos(a), sin(a)) * (radius - depth + depth * f[1]))
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := outline.size()
	for k in n:
		var a := outline[k]
		var b := outline[(k + 1) % n]
		var ia := a.normalized() * rim_in
		var ib := b.normalized() * rim_in
		for zf in [1.0, -1.0]:
			var z: float = hz * zf
			var q := [Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(ib.x, ib.y, z), Vector3(ia.x, ia.y, z)]
			for o in ([0, 1, 2, 0, 2, 3] if zf < 0 else [0, 2, 1, 0, 3, 2]):
				faces.set_normal(Vector3(0, 0, zf))
				faces.add_vertex(q[o])
		var side_n := Vector3(b.y - a.y, -(b.x - a.x), 0).normalized()
		if side_n.dot(Vector3(a.x + b.x, a.y + b.y, 0)) < 0: side_n = -side_n
		var e := [Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, -hz)]
		for o in [0, 1, 2, 0, 2, 3]:
			edges.set_normal(side_n)
			edges.add_vertex(e[o])
	# rim inner wall and the raised lip on both faces
	var segs := teeth * 3
	var lip_w := radius * 0.05
	var lip_h := thick * 0.18
	for k in segs:
		var a0 := k * TAU / segs
		var a1 := (k + 1) * TAU / segs
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var w := [Vector3(d0.x * rim_in, d0.y * rim_in, hz + lip_h), Vector3(d1.x * rim_in, d1.y * rim_in, hz + lip_h),
			Vector3(d1.x * rim_in, d1.y * rim_in, -hz - lip_h), Vector3(d0.x * rim_in, d0.y * rim_in, -hz - lip_h)]
		for o in [0, 2, 1, 0, 3, 2]:
			edges.set_normal(-Vector3(d0.x, d0.y, 0))
			edges.add_vertex(w[o])
		for zf in [1.0, -1.0]:
			var z: float = (hz + lip_h) * zf
			var r0 := rim_in
			var r1 := rim_in + lip_w
			var q := [Vector3(d0.x * r1, d0.y * r1, z), Vector3(d1.x * r1, d1.y * r1, z), Vector3(d1.x * r0, d1.y * r0, z), Vector3(d0.x * r0, d0.y * r0, z)]
			for o in ([0, 1, 2, 0, 2, 3] if zf < 0 else [0, 2, 1, 0, 3, 2]):
				faces.set_normal(Vector3(0, 0, zf))
				faces.add_vertex(q[o])
			var ow := [Vector3(d0.x * r1, d0.y * r1, z), Vector3(d1.x * r1, d1.y * r1, z), Vector3(d1.x * r1, d1.y * r1, hz * zf), Vector3(d0.x * r1, d0.y * r1, hz * zf)]
			for o in [0, 1, 2, 0, 2, 3]:
				edges.set_normal(Vector3(d0.x, d0.y, 0))
				edges.add_vertex(ow[o])
	var mesh := ArrayMesh.new()
	faces.commit(mesh)
	edges.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, face_m)
	mi.set_surface_override_material(1, edge_m)
	g.add_child(mi)
	# tapered spokes (wide at the hub, slim at the rim)
	var spokes := 5 if radius < 6 else 6
	var hub_r := radius * 0.22
	for sp_i in spokes:
		var arm := Node3D.new()
		arm.rotation.z = sp_i * TAU / spokes
		var len_s := rim_in - hub_r + 0.1
		var sp := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = radius * 0.045; pm.bottom_radius = radius * 0.085; pm.height = len_s; pm.radial_segments = 6
		sp.mesh = pm
		sp.material_override = face_m
		sp.scale = Vector3(1.0, 1.0, 0.55 * thick / (radius * 0.085) if radius * 0.085 > 0.55 * thick else 1.0)
		sp.position.y = hub_r + len_s / 2 - 0.05
		arm.add_child(sp)
		g.add_child(arm)
	# stepped hub, flange, ring of bolts and the axle
	var hub := cyl(hub_r, hub_r, thick * 1.5, 24, face_m)
	hub.rotation.x = PI / 2
	g.add_child(hub)
	var flange := cyl(hub_r * 0.72, hub_r * 0.8, thick * 1.9, 24, edge_m)
	flange.rotation.x = PI / 2
	g.add_child(flange)
	for bi in 6:
		var ba := bi * TAU / 6
		for zf in [1.0, -1.0]:
			var bolt := cyl(radius * 0.022, radius * 0.022, 0.12, 6, hub_m)
			bolt.rotation.x = PI / 2
			bolt.position = Vector3(cos(ba) * hub_r * 0.86, sin(ba) * hub_r * 0.86, zf * (thick * 0.75 + 0.04))
			g.add_child(bolt)
	var axle := cyl(hub_r * 0.3, hub_r * 0.3, thick * 3.2, 16, hub_m)
	axle.rotation.x = PI / 2
	g.add_child(axle)
	return g

# The manor model is far bigger than the rooms behind its front door, so the parts of it that would poke into the
# Entrance Hall are cut away by this shader (anything inside the hall's boxes is skipped; the hall walls hide the cut).
const MANOR_SHADER := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform mat4 clips[24];
uniform int clip_count = 0;
// a road path: (x, z, half width, floor y) per point; anything over it, up to ceil_h above its floor, is skipped
uniform vec4 path[48];
uniform float path_ceil[48];
uniform int path_count = 0;
uniform float white_cut_y = -100000.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	for (int i = 0; i + 1 < path_count; i++) {
		vec2 a = path[i].xy; vec2 b = path[i + 1].xy;
		vec2 ab = b - a; vec2 ap = wpos.xz - a;
		float rt = dot(ap, ab) / max(dot(ab, ab), 1e-4);
		// nothing in front of the front door is cut (the facade around it stays whole)
		if (i == 0 && rt < 0.0) continue;
		float t = clamp(rt, 0.0, 1.0);
		float dist = length(ap - ab * t);
		float hw = mix(path[i].z, path[i + 1].z, t);
		float fy = mix(path[i].w, path[i + 1].w, t);
		float top = mix(path_ceil[i], path_ceil[i + 1], t);
		if (dist < hw && wpos.y > fy - 0.8 && wpos.y < fy + top) discard;
	}
	for (int i = 0; i < clip_count; i++) {
		vec3 l = (clips[i] * vec4(wpos, 1.0)).xyz;
		if (abs(l.x) < 1.0 && abs(l.y) < 1.0 && abs(l.z) < 1.0) discard;
	}
	vec3 c = texture(albedo_tex, UV).rgb;
	// the mausoleum's baked-in white mist heap is removed below this height
	if (wpos.y < white_cut_y && min(c.r, min(c.g, c.b)) > 0.62) discard;
	ALBEDO = c;
	ROUGHNESS = 0.72;
	EMISSION = c * emission_color * emission_energy;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
"""

static func manor_material(track: Track, def: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = MANOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo_tex", Models.info("manor").texture)
	m.set_shader_parameter("emission_color", Color("#b8ff6a"))
	m.set_shader_parameter("emission_energy", 0.10)
	# the hall's floor plan along the road (Entrance Hall and Portrait Gallery), every 4 m
	var pts := []
	var ceils := []
	var d := DOOR_D + 0.2
	while pts.size() < 48:
		var z = track.zone_at(def.interiors, min(d, DOOR_D + 400.0))
		if z == null: break
		var i := track.idx(d)
		var p := track.point_at(d)
		pts.append(Vector4(p.x, p.z, track.wo[i] + z.get("outer", 0.0) + 0.4, track.py[i]))
		ceils.append(float(z.roofH) + 0.3)
		d += 4.0
	var n := pts.size()
	while pts.size() < 48:
		pts.append(Vector4.ZERO)
		ceils.append(0.0)
	m.set_shader_parameter("path", pts)
	m.set_shader_parameter("path_ceil", PackedFloat32Array(ceils))
	m.set_shader_parameter("path_count", n)
	n = 0
	m.set_shader_parameter("clip_count", n)
	return m

# A model drawn with the clip shader: anything inside the given boxes (world transforms of unit cubes) is skipped.
static func clipped_material(model_id: String, boxes: Array, emission := Color(0, 0, 0), energy := 0.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = MANOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo_tex", Models.info(model_id).texture)
	m.set_shader_parameter("emission_color", emission)
	m.set_shader_parameter("emission_energy", energy)
	var mats := []
	for bx in boxes:
		if mats.size() >= 24: break
		mats.append(Projection((bx as Transform3D).affine_inverse()))
	var n := mats.size()
	while mats.size() < 24: mats.append(Projection.IDENTITY)
	m.set_shader_parameter("clips", mats)
	m.set_shader_parameter("clip_count", n)
	return m

# Boxes along a road from d0 to d1 covering its width (plus extra) from y_lo to y_hi above the road.
static func corridor_boxes(track: Track, d0: float, d1: float, seg: float, extra: float, y_lo: float, y_hi: float) -> Array:
	var out := []
	var d := d0
	while d < d1 - 0.01:
		var e: float = min(d + seg, d1)
		var a := track.point_at(clampf(d, 0.0, track.length), 0)
		var c := track.point_at(clampf(e, 0.0, track.length), 0)
		var wmax := 0.0
		var dd := d
		while dd <= e:
			wmax = max(wmax, track.wo[track.idx(clampf(dd, 0.0, track.length))])
			dd += 1.0
		var y0: float = min(a.y, c.y) + y_lo
		var y1: float = max(a.y, c.y) + y_hi
		var mid := Vector3((a.x + c.x) / 2, (y0 + y1) / 2, (a.z + c.z) / 2)
		var fwd := Vector3(c.x - a.x, 0, c.z - a.z)
		var basis := Basis(Vector3.UP, atan2(fwd.x, fwd.z)) * Basis.from_scale(Vector3(wmax + extra, (y1 - y0) / 2, fwd.length() / 2 + 0.8))
		out.append(Transform3D(basis, mid))
		d = e
	return out

# a flat half circle (the flat side down), facing +z
static func half_disc(r: float, m: Material, segs := 24) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in segs:
		var a0 := PI * k / segs
		var a1 := PI * (k + 1) / segs
		for v in [Vector3.ZERO, Vector3(cos(a1) * r, sin(a1) * r, 0), Vector3(cos(a0) * r, sin(a0) * r, 0)]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2(v.x / r * 0.5 + 0.5, 1.0 - v.y / r))
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi

# A Victorian iron lantern (base at the origin, about 1.9 m tall at sc 1): moulded base, four glowing glass panes
# between corner posts, a candle flame inside, a two-step roof with a finial and a hanging ring.
static func victorian_lantern(sc: float, light := true, flames: Array = []) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * sc
	var iron := TrackBuilder.lit(Color("#1c1a22"), {metallic = 0.6, roughness = 0.4})
	var glass := TrackBuilder.glow(Color("#ffc46a"), 1.6)
	var base := cyl(0.32, 0.22, 0.12, 4, iron)
	base.rotation.y = PI / 4
	base.position.y = 0.06
	n.add_child(base)
	var base2 := box(0.5, 0.06, 0.5, iron)
	base2.position.y = 0.15
	n.add_child(base2)
	for k in 4:
		var a := k * PI / 2
		var dirv := Vector3(sin(a), 0, cos(a))
		var pane := box(0.36, 0.7, 0.02, glass)
		pane.position = dirv * 0.21 + Vector3(0, 0.55, 0)
		pane.rotation.y = a
		n.add_child(pane)
		# a thin cross bar on each pane
		var bar := box(0.36, 0.03, 0.03, iron)
		bar.position = dirv * 0.225 + Vector3(0, 0.62, 0)
		bar.rotation.y = a
		n.add_child(bar)
		var cpost := box(0.05, 0.78, 0.05, iron)
		cpost.position = Vector3(sin(a + PI / 4), 0, cos(a + PI / 4)) * 0.3 + Vector3(0, 0.56, 0)
		n.add_child(cpost)
	var cap := box(0.56, 0.06, 0.56, iron)
	cap.position.y = 0.95
	n.add_child(cap)
	var roof := cyl(0.06, 0.42, 0.34, 4, iron)
	roof.rotation.y = PI / 4
	roof.position.y = 1.15
	n.add_child(roof)
	var roof2 := cyl(0.0, 0.14, 0.22, 4, iron)
	roof2.rotation.y = PI / 4
	roof2.position.y = 1.42
	n.add_child(roof2)
	var ball := Creakwood.sphere(0.05, iron, 8)
	ball.position.y = 1.56
	n.add_child(ball)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.06; tor.outer_radius = 0.09
	ring.mesh = tor
	ring.material_override = iron
	ring.rotation.x = PI / 2
	ring.position.y = 1.68
	n.add_child(ring)
	# the candle and its flame inside
	var candle := cyl(0.05, 0.05, 0.2, 8, TrackBuilder.lit(Color("#f1e6cc")))
	candle.position.y = 0.28
	n.add_child(candle)
	var f := Node3D.new()
	f.position.y = 0.45
	var fo := Creakwood.sphere(0.06, TrackBuilder.glow(Color("#ff9a30"), 5.0), 8)
	fo.scale = Vector3(1, 2.0, 1)
	f.add_child(fo)
	var halo := quad(0.9, 0.9, halo_material())
	f.add_child(halo)
	n.add_child(f)
	flames.append({n = f, ph = randf() * 10.0})
	if light:
		var l := omni(Color("#ffb45a"), 3.0, 16.0, Vector3(0, 0.6, 0), 160.0)
		n.add_child(l)
	return n

# A wall bracket (scroll arm) that a lantern hangs from: the arm sticks out along +z from the origin.
static func lantern_bracket(length: float) -> Node3D:
	var n := Node3D.new()
	var iron := TrackBuilder.lit(Color("#1c1a22"), {metallic = 0.6, roughness = 0.4})
	var plate := box(0.5, 0.9, 0.1, iron)
	n.add_child(plate)
	var arm := box(0.08, 0.08, length, iron)
	arm.position = Vector3(0, 0.3, length / 2)
	n.add_child(arm)
	var brace := box(0.06, 0.06, length * 0.8, iron)
	brace.position = Vector3(0, -0.05, length * 0.38)
	brace.rotation.x = 0.55
	n.add_child(brace)
	var curl := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.12; tor.outer_radius = 0.17
	curl.mesh = tor
	curl.material_override = iron
	curl.rotation.z = PI / 2
	curl.position = Vector3(0, 0.12, length * 0.55)
	n.add_child(curl)
	return n

# A detailed gable porch roof (front = +z): slate shingle rows on both slopes, a carved scalloped bargeboard,
# a ridge cap with a finial spike, a round vent in the gable end and carved brackets under the eaves.
static func porch_roof(w: float, depth: float, h: float) -> Node3D:
	var n := Node3D.new()
	var slate_a := TrackBuilder.lit(Color("#2c4a40"), {roughness = 0.8})
	var slate_b := TrackBuilder.lit(Color("#24403a"), {roughness = 0.8})
	var trim := TrackBuilder.lit(Color("#d8cfc0"), {roughness = 0.7})
	var dark := TrackBuilder.lit(Color("#1e2a28"), {roughness = 0.8})
	var half := w / 2
	var slope := atan2(h, half)
	var slope_len := sqrt(half * half + h * h)
	var rows := int(slope_len / 0.55)
	for side in [-1.0, 1.0]:
		var plane := Node3D.new()
		plane.position = Vector3(side * half / 2, h / 2, 0)
		plane.rotation.z = -side * slope
		n.add_child(plane)
		var under := box(slope_len + 0.4, 0.15, depth, dark)
		plane.add_child(under)
		for r in rows:
			var x := -slope_len / 2 + (r + 0.5) * slope_len / rows
			var sh := box(slope_len / rows + 0.14, 0.12, depth + 0.4, slate_a if r % 2 == 0 else slate_b)
			sh.position = Vector3(side * -x, 0.12 + 0.02 * (r % 2), 0)
			sh.rotation.z = side * 0.06
			plane.add_child(sh)
	var ridge := box(0.35, 0.35, depth + 0.5, dark)
	ridge.position = Vector3(0, h + 0.1, 0)
	ridge.rotation.z = PI / 4
	n.add_child(ridge)
	var spike := cyl(0.0, 0.18, 1.8, 6, TrackBuilder.lit(Color("#1c1a22"), {metallic = 0.6, roughness = 0.4}))
	spike.position = Vector3(0, h + 1.1, depth / 2)
	n.add_child(spike)
	# gable end: a dark triangle, a round glowing vent, and the carved bargeboard along both slopes
	var gable := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(w - 0.4, h - 0.2, 0.3)
	gable.mesh = pm
	gable.material_override = TrackBuilder.lit(Color("#4a3a5a"), {roughness = 0.85})
	gable.position = Vector3(0, (h - 0.2) / 2, depth / 2 - 0.2)
	n.add_child(gable)
	var vent := cyl(0.9, 0.9, 0.2, 24, TrackBuilder.glow(Color("#b8ff6a"), 1.4))
	vent.rotation.x = PI / 2
	vent.position = Vector3(0, h * 0.42, depth / 2 - 0.02)
	n.add_child(vent)
	var vent_ring := cyl(1.1, 1.1, 0.16, 24, trim)
	vent_ring.rotation.x = PI / 2
	vent_ring.position = Vector3(0, h * 0.42, depth / 2 - 0.08)
	n.add_child(vent_ring)
	for k in 2:
		var spoke := box(0.12, 1.8, 0.1, trim)
		spoke.rotation.z = k * PI / 2
		spoke.position = Vector3(0, h * 0.42, depth / 2 + 0.05)
		n.add_child(spoke)
	for side in [-1.0, 1.0]:
		var board := Node3D.new()
		board.position = Vector3(side * half / 2, h / 2 - 0.25, depth / 2 + 0.15)
		board.rotation.z = -side * slope
		n.add_child(board)
		var bb := box(slope_len + 0.2, 0.45, 0.12, trim)
		board.add_child(bb)
		var scallops := int(slope_len / 0.6)
		for k in scallops:
			var sc := cyl(0.24, 0.24, 0.1, 12, trim)
			sc.rotation.x = PI / 2
			sc.position = Vector3(-slope_len / 2 + (k + 0.5) * slope_len / scallops, -0.28, 0)
			board.add_child(sc)
	# carved brackets under the eaves on both sides
	for side in [-1.0, 1.0]:
		for zz in [-depth / 2 + 0.6, depth / 2 - 0.6]:
			var br := MeshInstance3D.new()
			var bp := PrismMesh.new()
			bp.size = Vector3(1.0, 1.0, 0.25)
			br.mesh = bp
			br.material_override = trim
			br.rotation.z = PI if side > 0 else PI
			br.position = Vector3(side * (half - 0.8), -0.5, zz)
			n.add_child(br)
	return n

# ---------------------------------------------------------------- the manor and its front door
static func build_entrance(b: TrackBuilder, pieces: Array) -> Dictionary:
	var track := b.track
	var root := b.root
	var p := track.point_at(DOOR_D)
	var ri := track.idx(DOOR_D)
	var road_y: float = track.py[ri]
	var half: float = track.wo[ri]
	# holder at the doorway: local +z points back toward the karts coming in, local x = their left
	var holder := Node3D.new()
	holder.position = Vector3(p.x, road_y, p.z)
	holder.rotation.y = p.heading + PI
	root.add_child(holder)
	var info := {}
	var flames := []
	# --- the approved manor model, standing on its rock with its front door on the road
	if Models.has("manor"):
		var mn := Models.model_node("manor", {scale = MANOR_SCALE, floor = false})
		(mn.get_meta("mesh") as MeshInstance3D).material_override = manor_material(track, b.def)
		# its rock's flat top sits just under the floor, its front just behind the doorway
		mn.position = Vector3(-MODEL_DOOR.x * MANOR_SCALE, -MODEL_DOOR.y * MANOR_SCALE - 1.6, -MODEL_DOOR.z * MANOR_SCALE + 0.6)
		holder.add_child(mn)
		info.manor = mn
		if OS.get_environment("NO_MANOR") == "1": mn.visible = false
		# its windows light the grounds a little
		holder.add_child(omni(Color("#b8ff6a"), 4.0, 70.0, Vector3(0, 40, 30), 500.0))
	# --- the grand doorway: a stone surround that covers the model's old mouth, a porch roof, lanterns
	var stone := TrackBuilder.lit(Color("#5c5868"), {roughness = 0.9})
	var dark_stone := TrackBuilder.lit(Color("#3a3644"), {roughness = 0.9})
	var siding := tex_mat(TEX + "siding.png", {uv = Vector3(4, 4, 1)})
	var trim := TrackBuilder.lit(Color("#24413a"), {roughness = 0.7})
	var door_w := half * 2
	var door_h := 11.0
	# the face behind the doors, up to the top of the old mouth (about 25 m)
	var face_h := 27.0
	var room_half: float = half + b.def.interiors[0].outer + 1.2
	for s in [-1.0, 1.0]:
		var side_w := room_half - half
		var col := box(side_w, face_h, 2.2, siding)
		col.position = Vector3(s * (half + side_w / 2), face_h / 2 - 0.3, 0.4)
		holder.add_child(col)
		# stone pillars either side of the doors
		var pil := box(1.8, door_h + 2.5, 1.8, stone)
		pil.position = Vector3(s * (half + 1.6), (door_h + 2.5) / 2, 2.4)
		holder.add_child(pil)
		var pil_cap := box(2.3, 0.6, 2.3, dark_stone)
		pil_cap.position = Vector3(s * (half + 1.6), door_h + 2.8, 2.4)
		holder.add_child(pil_cap)
	var above := box(door_w, face_h - door_h, 2.2, siding)
	above.position = Vector3(0, door_h + (face_h - door_h) / 2 - 0.3, 0.4)
	holder.add_child(above)
	# arched transom over the doors (glowing warm glass) and a round window up high
	var transom := half_disc(half - 0.6, TrackBuilder.glow(Color("#ffc870"), 1.6))
	transom.position = Vector3(0, door_h + 1.0, 1.55)
	transom.scale = Vector3(1, 0.55, 1)
	holder.add_child(transom)
	var tframe := half_disc(half + 0.2, TrackBuilder.lit(Color("#24413a"), {roughness = 0.7}))
	tframe.position = Vector3(0, door_h + 1.0, 1.52)
	tframe.scale = Vector3(1, 0.6, 1)
	holder.add_child(tframe)
	for k in 5:
		var spoke := box(0.25, (half - 0.6) * 0.55, 0.2, TrackBuilder.lit(Color("#24413a")))
		var a := PI * (k + 1) / 6.0
		spoke.position = Vector3(cos(a) * (half - 0.6) * 0.5, door_h + 1.0 + sin(a) * (half - 0.6) * 0.55 * 0.5, 1.6)
		spoke.rotation.z = a - PI / 2
		holder.add_child(spoke)
	var lintel := box(door_w + 1.4, 1.0, 2.6, trim)
	lintel.position = Vector3(0, door_h + 0.5, 1.7)
	holder.add_child(lintel)
	var rw := cyl(3.2, 3.2, 0.3, 28, TrackBuilder.glow(Color("#b8ff6a"), 1.3))
	rw.rotation.x = PI / 2
	rw.position = Vector3(0, 20.5, 1.6)
	holder.add_child(rw)
	var rw_frame := cyl(3.9, 3.9, 0.4, 28, trim)
	rw_frame.rotation.x = PI / 2
	rw_frame.position = Vector3(0, 20.5, 1.5)
	holder.add_child(rw_frame)
	for k in 4:
		var bar := box(0.35, 7.4, 0.5, trim)
		bar.rotation.z = k * PI / 4
		bar.position = Vector3(0, 20.5, 1.8)
		holder.add_child(bar)
	# a pointed gable roof over the porch
	var roof := porch_roof(door_w + 14, 9.5, 7.0)
	roof.position = Vector3(0, door_h + 4.8, 5.3)
	holder.add_child(roof)
	for s in [-1.0, 1.0]:
		# turned porch columns on stone plinths, with capitals
		var ph_c: float = door_h + 4.8
		var plinth := box(1.8, 1.4, 1.8, stone)
		plinth.position = Vector3(s * (half + 5.5), 0.5, 9.0)
		holder.add_child(plinth)
		var col_s := cyl(0.5, 0.62, ph_c - 2.4, 16, trim)
		col_s.position = Vector3(s * (half + 5.5), 1.2 + (ph_c - 2.4) / 2, 9.0)
		holder.add_child(col_s)
		for ring_y in [1.35, ph_c * 0.55, ph_c - 1.3]:
			var ring_c := cyl(0.72, 0.72, 0.25, 16, trim)
			ring_c.position = Vector3(s * (half + 5.5), ring_y, 9.0)
			holder.add_child(ring_c)
		var capital := box(1.6, 0.5, 1.6, trim)
		capital.position = Vector3(s * (half + 5.5), ph_c - 0.9, 9.0)
		holder.add_child(capital)
		# Victorian lanterns hanging from scroll brackets beside the doors
		var brk := lantern_bracket(1.6)
		brk.position = Vector3(s * (half + 2.8), door_h - 0.5, 1.6)
		holder.add_child(brk)
		var lan := victorian_lantern(1.5, true, flames)
		lan.position = Vector3(s * (half + 2.8), door_h - 3.1, 2.8)
		holder.add_child(lan)
	# a carved door frame with a keystone
	for s in [-1.0, 1.0]:
		var casing := box(0.7, door_h + 0.4, 0.5, trim)
		casing.position = Vector3(s * (half + 0.35), (door_h + 0.4) / 2, 1.0)
		holder.add_child(casing)
	var keystone := box(1.4, 1.6, 0.6, stone)
	keystone.position = Vector3(0, door_h + 1.0 + (half - 0.6) * 0.55, 1.75)
	holder.add_child(keystone)
	# --- the big double front doors, hinged at the sides; they swing open into the hall as racers arrive
	var door_mat := TrackBuilder.lit(Color("#3a2030"), {roughness = 0.6})
	var panel_mat := TrackBuilder.lit(Color("#2a1422"), {roughness = 0.6})
	var iron := TrackBuilder.lit(Color("#1a1a20"), {metallic = 0.6, roughness = 0.4})
	var leaves := []
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * half, 0, 0.9)
		var leaf := Node3D.new()
		var slab := box(half, door_h - 0.2, 0.45, door_mat)
		slab.position = Vector3(-s * half / 2, (door_h - 0.2) / 2, 0)
		leaf.add_child(slab)
		# raised panels with moulded frames (three tall rows, two columns), the top pair arched
		var moulding := TrackBuilder.lit(Color("#4a2a3c"), {roughness = 0.5})
		for row in 3:
			for c in 2:
				var pw: float = half * 0.36
				var ph2: float = (door_h - 1.6) / 3 - 0.6
				var cx: float = -s * (half * 0.27 + c * half * 0.44)
				var cy: float = 0.8 + row * (door_h - 1.6) / 3 + (door_h - 1.6) / 6
				for fside in [[0.0, ph2 / 2 + 0.1, pw + 0.3, 0.16], [0.0, -ph2 / 2 - 0.1, pw + 0.3, 0.16], [pw / 2 + 0.1, 0.0, 0.16, ph2 + 0.3], [-pw / 2 - 0.1, 0.0, 0.16, ph2 + 0.3]]:
					var fr := box(fside[2], fside[3], 0.14, moulding)
					fr.position = Vector3(cx + fside[0], cy + fside[1], 0.27)
					leaf.add_child(fr)
				var pn := box(pw, ph2, 0.1, panel_mat)
				pn.position = Vector3(cx, cy, 0.26)
				leaf.add_child(pn)
				var raised := box(pw * 0.7, ph2 * 0.8, 0.08, door_mat)
				raised.position = Vector3(cx, cy, 0.33)
				leaf.add_child(raised)
				if row == 2:
					var arch := cyl(pw / 2, pw / 2, 0.1, 16, panel_mat)
					arch.rotation.x = PI / 2
					arch.position = Vector3(cx, cy + ph2 / 2, 0.26)
					leaf.add_child(arch)
		# long iron strap hinges ending in curls, with rows of studs
		for yb in [1.6, door_h / 2, door_h - 1.8]:
			var strap := box(half * 0.75, 0.3, 0.12, iron)
			strap.position = Vector3(-s * half * 0.38, yb, 0.36)
			leaf.add_child(strap)
			var curl := MeshInstance3D.new()
			var ct := TorusMesh.new()
			ct.inner_radius = 0.18; ct.outer_radius = 0.28
			curl.mesh = ct
			curl.material_override = iron
			curl.rotation.x = PI / 2
			curl.position = Vector3(-s * half * 0.78, yb + 0.12, 0.38)
			leaf.add_child(curl)
			for st_i in 6:
				var stud := Creakwood.sphere(0.09, iron, 6)
				stud.position = Vector3(-s * (0.3 + st_i * half * 0.12), yb, 0.44)
				leaf.add_child(stud)
		# a knocker: a lion-ish face plate with a heavy ring, and a keyhole plate
		var plate := cyl(0.42, 0.42, 0.1, 16, iron)
		plate.rotation.x = PI / 2
		plate.position = Vector3(-s * (half - 1.0), 5.6, 0.36)
		leaf.add_child(plate)
		var face := Creakwood.sphere(0.3, TrackBuilder.lit(Color("#c8963c"), {metallic = 0.8, roughness = 0.35}), 10)
		face.scale = Vector3(1, 1, 0.5)
		face.position = Vector3(-s * (half - 1.0), 5.6, 0.45)
		leaf.add_child(face)
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.32; tor.outer_radius = 0.45
		ring.mesh = tor
		ring.material_override = TrackBuilder.lit(Color("#c8963c"), {metallic = 0.8, roughness = 0.35})
		ring.rotation.x = PI / 2
		ring.position = Vector3(-s * (half - 1.0), 5.05, 0.5)
		leaf.add_child(ring)
		var kp := box(0.3, 0.6, 0.06, iron)
		kp.position = Vector3(-s * (half - 0.45), 4.2, 0.36)
		leaf.add_child(kp)
		hinge.add_child(leaf)
		holder.add_child(hinge)
		leaves.append({h = hinge, s = s})
	var open := [0.0]
	pieces.append(func(ctx):
		var want := 0.0
		for k in ctx.karts:
			if track.in_range(k.track_dist, DOOR_D - 90.0, DOOR_D + 12.0): want = 1.0
		open[0] = move_toward(open[0], want, ctx.dt * (0.9 if want > 0 else 0.35))
		var e: float = open[0] * open[0] * (3.0 - 2.0 * open[0])
		for lf in leaves:
			# swing out toward the karts, ending flat along the sides of the porch (nothing pokes into the hall)
			lf.h.rotation.y = lf.s * e * 1.55
		flicker(flames, ctx.time))
	# --- the drive: iron gates on stone pillars with lanterns, and a spiked fence up to the porch
	var gd := 292.0
	var gi := track.idx(gd)
	var gate_iron := TrackBuilder.lit(Color("#15141c"), {metallic = 0.5, roughness = 0.45})
	for s in [-1.0, 1.0]:
		var gp := track.point_at(gd, s * (track.wo[gi] + 1.0))
		var gy: float = track.py[gi]
		var pillar := Node3D.new()
		pillar.position = Vector3(gp.x, -0.25, gp.z)
		pillar.rotation.y = gp.heading
		var ph: float = gy + 7.0
		var pb := box(2.4, ph, 2.4, stone)
		pb.position.y = ph / 2
		pillar.add_child(pb)
		var pc := box(3.0, 0.6, 3.0, dark_stone)
		pc.position.y = ph + 0.3
		pillar.add_child(pc)
		var lantern := victorian_lantern(1.6, false, flames)
		lantern.position.y = ph + 0.6
		pillar.add_child(lantern)
		pillar.add_child(omni(Color("#ffb45a"), 3.5, 20.0, Vector3(0, ph + 1.6, 0), 200.0))
		# stone ball and moulding details on the pillar
		var band := box(2.7, 0.35, 2.7, dark_stone)
		band.position.y = ph * 0.35
		pillar.add_child(band)
		var pl_base := box(2.9, 0.8, 2.9, dark_stone)
		pl_base.position.y = 0.4
		pillar.add_child(pl_base)
		# the open gate leaf, swung back along the outside of the wall
		var leaf := Node3D.new()
		leaf.position = Vector3(s * -1.2, gy, 0)
		var lw := 7.0
		for k in 12:
			var bar := box(0.14, 4.6, 0.14, gate_iron)
			bar.position = Vector3(0, 2.3, 0.4 + k * lw / 12.0)
			leaf.add_child(bar)
			var tip := cyl(0.0, 0.16, 0.5, 4, gate_iron)
			tip.position = Vector3(0, 4.85, 0.4 + k * lw / 12.0)
			leaf.add_child(tip)
		for yy in [0.6, 2.4, 4.2]:
			var rail := box(0.16, 0.16, lw, gate_iron)
			rail.position = Vector3(0, yy, 0.4 + lw / 2)
			leaf.add_child(rail)
		pillar.add_child(leaf)
		root.add_child(pillar)
	# spiked iron fence along the drive
	var fence_ts := []
	var tip_ts := []
	var dd := gd + 3.0
	while dd < DOOR_D - 9:
		var i := track.idx(dd)
		for s in [-1, 1]:
			var fp := track.point_at(dd, s * (track.wo[i] + 0.6))
			var top: float = track.py[i] + 2.6
			fence_ts.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, top + 0.25, 1)), Vector3(fp.x, -0.25 + (top + 0.25) / 2, fp.z)))
			tip_ts.append(Transform3D(Basis.IDENTITY, Vector3(fp.x, top + 0.2, fp.z)))
		dd += 1.2
	var fbar := BoxMesh.new()
	fbar.size = Vector3(0.12, 1, 0.12)
	Creakwood.add_instances(root, {mesh = fbar, material = gate_iron, base = Transform3D.IDENTITY}, fence_ts, 1000.0)
	var ftip := CylinderMesh.new()
	ftip.top_radius = 0.0; ftip.bottom_radius = 0.14; ftip.height = 0.45; ftip.radial_segments = 4
	Creakwood.add_instances(root, {mesh = ftip, material = gate_iron, base = Transform3D.IDENTITY}, tip_ts, 1000.0)
	return info

# ---------------------------------------------------------------- the Entrance Hall (grand foyer)
static func build_foyer(b: TrackBuilder, pieces: Array) -> void:
	var track := b.track
	var root := b.root
	var def := b.def
	var z: Dictionary = def.interiors[0]
	# red runner with gold edges down the middle (the safe lane)
	var carpet: Dictionary = def.safeBands[1]
	var runner := tex_mat(TEX + "runner_red.png", {roughness = 1.0})
	root.add_child(b.paint_strip(z.from + 1, carpet.to + 5, func(_d): return 0.0, 3.2, runner, 0.06))
	# tall arched moonlit windows on both walls
	var win_m := tex_mat(TEX + "window_arch.png", {alpha = true, emission = Color(0.75, 0.85, 1.0), energy = 1.4, unshaded = true})
	var d: float = z.from + 12.0
	var k := 0
	while d < z.to - 20:
		for s in [-1.0, 1.0]:
			var i := track.idx(d)
			# stood a little off the curved wall and kept below the cornice, so the whole arch shows
			if s < 0 and d > HighRoad.ENTRY[0] - 3 and d < HighRoad.LANE_END + 3: continue # (the staircase lane)
			var lat: float = s * (track.wo[i] + z.outer - 0.3)
			var w := on_road(track, d, lat, 5.9)
			w.rotation.y = face_road(track, d, s)
			var q := quad(2.9, 6.6, win_m)
			w.add_child(q)
			root.add_child(w)
			if k % 2 == 0:
				var ml := omni(Color("#9ab0ff"), 1.6, 12.0, Vector3(0, 0, 2.0), 120.0)
				ml.shadow_enabled = false
				w.add_child(ml)
		d += 11.0
		k += 1
	# chandeliers hang from the ceiling (the approved Meshy chandelier)
	var chandeliers := []
	for cd in [352.0, 375.0, 398.0]:
		var p := track.point_at(cd)
		var pivot := Node3D.new()
		pivot.position = Vector3(p.x, p.y + z.roofH, p.z)
		pivot.rotation.y = p.heading
		var chain := box(0.15, 2.0, 0.15, TrackBuilder.lit(Color("#2a2a2a")))
		chain.position.y = -1.0
		pivot.add_child(chain)
		var cm := Models.model_node("chandelier", {height = 4.2, floor = false, extra = {emission = Color("#ffd27a"), emission_energy = 0.6}})
		if cm != null:
			cm.position.y = -4.2
			pivot.add_child(cm)
		var cl := omni(Color("#ffc870"), 4.5, 24.0, Vector3(0, -4.8, 0))
		cl.shadow_enabled = false
		pivot.add_child(cl)
		root.add_child(pivot)
		chandeliers.append(pivot)
	pieces.append(func(ctx):
		for c in chandeliers.size():
			chandeliers[c].rotation.z = sin(ctx.time * TAU / 4 + c) * 0.08)
	# the sweeping double staircase: up both sides of the hall to a balcony over the doorway to the gallery
	var wood := TrackBuilder.lit(Color("#3a2216"), {roughness = 0.6})
	var red := TrackBuilder.lit(Color("#9a1424"), {roughness = 1.0})
	var gold := TrackBuilder.lit(Color("#c9a24a"), {metallic = 0.6, roughness = 0.35})
	var s0 := HighRoad.STAIRS[0]
	var s1 := HighRoad.STAIRS[1]
	var top_h := 6.6
	var steps := 22
	var step_ts := []
	var tread_ts := []
	var post_ts := []
	for s in [-1.0, 1.0]:
		for n in steps:
			var f := float(n) / steps
			var sd := s0 + (s1 - s0) * f
			var i := track.idx(sd)
			var lat: float = s * (track.wo[i] + z.outer * 0.5)
			var p := track.point_at(sd, lat)
			var base_y: float = track.ground_at(sd, 0)
			var h := top_h * (f + 1.0 / steps) if s > 0 else top_h * f + 0.05 # (left: the drivable stairs, under the carpet)
			var run := (s1 - s0) / steps
			var basis := Basis(Vector3.UP, p.heading)
			step_ts.append(Transform3D(basis.scaled(Vector3(z.outer - 1.2, h, run + 0.05)), Vector3(p.x, base_y + h / 2, p.z)))
			if s < 0: continue # the drivable side draws its own carpet, banister and posts (high_road.gd)
			tread_ts.append(Transform3D(basis.scaled(Vector3(z.outer * 0.5, 0.06, run * 0.9)), Vector3(p.x, base_y + h + 0.03, p.z)))
			# banister posts on the road side
			var bp := track.point_at(sd, s * (track.wo[i] + 0.7))
			post_ts.append(Transform3D(basis.scaled(Vector3(1, 1.1, 1)), Vector3(bp.x, base_y + h + 0.55, bp.z)))
		if s < 0: continue
		# the handrail: a long thin box along the slope
		var ra := track.point_at(s0, s * (track.wo[track.idx(s0)] + 0.7))
		var rb := track.point_at(s1, s * (track.wo[track.idx(s1)] + 0.7))
		var ya: float = track.ground_at(s0, 0) + top_h / steps + 1.15
		var yb: float = track.ground_at(s1, 0) + top_h + 1.15
		var a3 := Vector3(ra.x, ya, ra.z)
		var b3 := Vector3(rb.x, yb, rb.z)
		var rail := box(0.25, 0.22, a3.distance_to(b3), gold)
		rail.position = (a3 + b3) / 2
		root.add_child(rail)
		rail.look_at(b3, Vector3.UP)
		# a newel post with a glowing lamp at the bottom
		var np := box(0.6, 1.8, 0.6, wood)
		np.position = Vector3(ra.x, track.ground_at(s0, 0) + 0.9, ra.z)
		root.add_child(np)
		var lamp := Creakwood.sphere(0.4, TrackBuilder.glow(Color("#ffd27a"), 2.5), 12)
		lamp.position = np.position + Vector3(0, 1.3, 0)
		root.add_child(lamp)
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	Creakwood.add_instances(root, {mesh = unit, material = wood, base = Transform3D.IDENTITY}, step_ts, 1000.0)
	Creakwood.add_instances(root, {mesh = unit, material = red, base = Transform3D.IDENTITY}, tread_ts, 1000.0)
	var baluster := CylinderMesh.new()
	baluster.top_radius = 0.07; baluster.bottom_radius = 0.1; baluster.height = 1.0; baluster.radial_segments = 6
	Creakwood.add_instances(root, {mesh = baluster, material = wood, base = Transform3D.IDENTITY}, post_ts, 1000.0)
	# the balcony across the end of the hall
	var bd := (HighRoad.STAIRS[1] + HighRoad.LANDING_END) / 2.0 - 1.0 # across the hall between the two landings
	var bi := track.idx(bd)
	var bpnt := track.point_at(bd)
	var bal := Node3D.new()
	bal.position = Vector3(bpnt.x, track.py[bi] + top_h, bpnt.z)
	bal.rotation.y = bpnt.heading
	var span: float = (track.wo[bi] + z.outer) * 2
	var slab := box(span, 0.6, 4.0, wood)
	slab.position.y = -0.3
	bal.add_child(slab)
	var trimb := box(span, 0.3, 0.2, gold)
	trimb.position = Vector3(0, -0.1, -2.05)
	bal.add_child(trimb)
	var brail := box(span, 0.22, 0.25, gold)
	brail.position = Vector3(0, 1.15, -1.9)
	bal.add_child(brail)
	var bpost_ts := []
	var x := -span / 2 + 0.4
	while x < span / 2:
		bpost_ts.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.55, -1.9)))
		x += 0.7
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = baluster
	bmm.instance_count = bpost_ts.size()
	for n in bpost_ts.size(): bmm.set_instance_transform(n, bpost_ts[n])
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = bmm
	bmi.material_override = wood
	bal.add_child(bmi)
	# a portrait of the lady of the house over the balcony
	var lady := tex_mat(TEX + "portraits/lady.png", {alpha = true, scissor = true})
	var lq := quad(3.6, 3.8, lady)
	lq.position = Vector3(0, 2.6, 1.3)
	lq.rotation.y = PI
	bal.add_child(lq)
	root.add_child(bal)
	# the wall above the doorway from the tall hall into the lower gallery
	var gd: float = def.interiors[1].from
	var gp := track.point_at(gd)
	var gi := track.idx(gd)
	var gwall := box((track.wo[gi] + z.outer) * 2 + 1, z.roofH - 7.0 + 0.4, 0.8, b._tex_mat(TEX + "foyer_wall.png"))
	gwall.position = Vector3(gp.x, track.py[gi] + 7.0 + (z.roofH - 7.0) / 2, gp.z)
	gwall.rotation.y = gp.heading
	root.add_child(gwall)
	# where the foyer is wider than the gallery: a wall across the end on each side
	for s in [-1.0, 1.0]:
		var wfrom: float = track.wo[gi] + def.interiors[1].outer
		var wto: float = track.wo[gi] + z.outer
		if wto <= wfrom: continue
		var ep := track.point_at(gd, s * (wfrom + wto) / 2)
		var ew := box(wto - wfrom + 0.4, 7.4, 0.8, b._tex_mat(TEX + "foyer_wall.png"))
		ew.position = Vector3(ep.x, track.py[gi] + 3.7, ep.z)
		ew.rotation.y = gp.heading
		root.add_child(ew)

# ---------------------------------------------------------------- the Portrait Gallery
static func build_gallery(b: TrackBuilder, pieces: Array) -> void:
	var track := b.track
	var root := b.root
	var def := b.def
	var z: Dictionary = def.interiors[1]
	var runner := tex_mat(TEX + "runner_purple.png", {roughness = 1.0})
	root.add_child(b.paint_strip(z.from + 0.5, z.to - 0.5, func(_d): return 0.0, 2.6, runner, 0.06))
	# nine different portraits in their own frames, mixed sizes, never the same one twice in a row
	var mats := {}
	for name in PORTRAITS:
		var t: Texture2D = load(TEX + "portraits/%s.png" % name)
		# shown exactly as painted: unshaded and outside the fog, so the candlelight and haze never wash them out
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.albedo_color = Color(1.25, 1.2, 1.15) if name in ["cat", "bride"] else Color(1.05, 1.02, 1.0)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mats[name] = {m = m, aspect = float(t.get_width()) / t.get_height()}
	var sizes := [3.6, 3.0, 3.4, 3.1, 3.3, 3.2, 3.0, 3.5, 3.3]
	var order_l := [0, 1, 2, 3, 4, 5, 6, 7, 8]
	var order_r := [5, 8, 1, 6, 3, 0, 7, 2, 4]
	var d: float = z.from + 6.0
	var n := 0
	var table_spots := []
	while d < z.to - 5:
		for s in [-1.0, 1.0]:
			var at: float = d + (5.0 if s > 0 else 0.0)
			if at > z.to - 5: continue
			if s < 0 and at > SecretPassage.FROM - 2 and at < SecretPassage.TO + 2: continue # the secret bookcases
			var i := track.idx(at)
			var idx_list: Array = order_r if s > 0 else order_l
			var pi: int = idx_list[n % 9]
			var name: String = PORTRAITS[pi]
			var h: float = sizes[pi]
			var w: float = h * mats[name].aspect
			var lat: float = s * (track.wo[i] + z.outer - 0.4) # clear of the curved wall and its pilasters
			var node := on_road(track, at, lat, 4.0 + (0.2 if n % 2 else -0.1))
			node.rotation.y = face_road(track, at, s)
			node.add_child(quad(w, h, mats[name].m))
			root.add_child(node)
			table_spots.append({d = at + 5.0 * (1 if s > 0 else -1) * 0.5, s = s})
		d += 10.0
		n += 1
	# candle side tables between the portraits, with flickering candlelight
	var wood := TrackBuilder.lit(Color("#3e2618"), {roughness = 0.55})
	var wax := TrackBuilder.lit(Color("#f4ecd8"), {roughness = 0.8})
	var flame := TrackBuilder.glow(Color("#ffb040"), 3.5)
	var candles := []
	var all_flames := []
	var t_n := 0
	for spot in table_spots:
		var at: float = spot.d
		if at < z.from + 4 or at > z.to - 4: continue
		if spot.s < 0 and at > SecretPassage.FROM - 2 and at < SecretPassage.TO + 2: continue
		var i := track.idx(at)
		var lat: float = spot.s * (track.wo[i] + z.outer * 0.55)
		var tb := on_road(track, at, lat, 0.0)
		tb.rotation.y = face_road(track, at, spot.s)
		var top := box(1.6, 0.12, 0.8, wood)
		top.position.y = 1.0
		tb.add_child(top)
		for lx in [-0.65, 0.65]:
			for lz in [-0.3, 0.3]:
				var leg := box(0.1, 1.0, 0.1, wood)
				leg.position = Vector3(lx, 0.5, lz)
				tb.add_child(leg)
		var flames_here := candelabra(tb, Vector3(0, 1.06, 0), 1.5)
		all_flames.append_array(flames_here)
		if t_n % 2 == 0:
			var l := omni(Color("#ffb05a"), 2.2, 9.0, Vector3(0, 1.8, 0.4), 70.0)
			l.shadow_enabled = false
			tb.add_child(l)
			candles.append({l = l, ph = t_n * 1.7})
		root.add_child(tb)
		t_n += 1
	pieces.append(func(ctx):
		for c in candles:
			c.l.light_energy = 2.0 + sin(ctx.time * 9.0 + c.ph) * 0.25 + sin(ctx.time * 23.0 + c.ph * 2.0) * 0.15
		flicker(all_flames, ctx.time))
	# two small chandeliers down the hall
	for cd in [455.0, 500.0]:
		var p := track.point_at(cd)
		var cm := Models.model_node("chandelier", {height = 2.6, floor = false, extra = {emission = Color("#ffd27a"), emission_energy = 0.6}})
		if cm != null:
			cm.position = Vector3(p.x, p.y + z.roofH - 2.8, p.z)
			cm.rotation.y = p.heading
			root.add_child(cm)
		root.add_child(omni(Color("#ffc070"), 3.0, 18.0, Vector3(p.x, p.y + z.roofH - 3.2, p.z)))

# A brass three-armed candelabra standing at pos (its base on the surface): candles with wax drips and soft flames.
# Returns the flames so a per-frame piece can make them flicker.
static func candelabra(parent: Node3D, pos: Vector3, sc: float) -> Array:
	var brass := TrackBuilder.lit(Color("#c8963c"), {metallic = 0.85, roughness = 0.3})
	var wax := TrackBuilder.lit(Color("#f1e6cc"), {roughness = 0.7})
	var holder := Node3D.new()
	holder.position = pos
	holder.scale = Vector3.ONE * sc
	parent.add_child(holder)
	var base := cyl(0.12, 0.22, 0.08, 16, brass)
	base.position.y = 0.04
	holder.add_child(base)
	var knob := Creakwood.sphere(0.07, brass, 10)
	knob.position.y = 0.14
	holder.add_child(knob)
	var stem := cyl(0.03, 0.04, 0.5, 10, brass)
	stem.position.y = 0.4
	holder.add_child(stem)
	var flames := []
	for k in 3:
		var x := (k - 1) * 0.26
		var top := 0.68 + (0.1 if k == 1 else 0.0)
		if k != 1:
			# curved arm: a short bar out and a little upturned post
			var arm := box(0.26, 0.035, 0.035, brass)
			arm.position = Vector3(x / 2, 0.62, 0)
			holder.add_child(arm)
			var post := cyl(0.02, 0.02, 0.08, 8, brass)
			post.position = Vector3(x, 0.66, 0)
			holder.add_child(post)
		var cup := cyl(0.07, 0.04, 0.05, 12, brass)
		cup.position = Vector3(x, top + 0.02, 0)
		holder.add_child(cup)
		var ch := 0.32 - absf(x) * 0.25
		var c := cyl(0.035, 0.04, ch, 10, wax)
		c.position = Vector3(x, top + 0.05 + ch / 2, 0)
		holder.add_child(c)
		for dr in 2:
			var drip := Creakwood.sphere(0.018, wax, 6)
			drip.scale = Vector3(1, 2.4, 1)
			drip.position = Vector3(x + (0.03 if dr == 0 else -0.025), top + 0.05 + ch * (0.7 - dr * 0.3), 0.02 * (1 - dr * 2))
			holder.add_child(drip)
		var wick := box(0.008, 0.04, 0.008, TrackBuilder.lit(Color("#1a1410")))
		wick.position = Vector3(x, top + 0.07 + ch, 0)
		holder.add_child(wick)
		var f := Node3D.new()
		f.position = Vector3(x, top + 0.12 + ch, 0)
		var outer := Creakwood.sphere(0.045, TrackBuilder.glow(Color("#ff9a30"), 4.0), 8)
		outer.scale = Vector3(1, 2.2, 1)
		f.add_child(outer)
		var core := Creakwood.sphere(0.022, TrackBuilder.glow(Color("#fff2c0"), 6.0), 6)
		core.scale = Vector3(1, 1.8, 1)
		core.position.y = -0.02
		f.add_child(core)
		var halo := quad(0.5, 0.5, halo_material())
		halo.position.y = 0.02
		f.add_child(halo)
		holder.add_child(f)
		flames.append({n = f, ph = randf() * 10.0})
	return flames

static var _halo_mat: StandardMaterial3D
static func halo_material() -> StandardMaterial3D:
	if _halo_mat == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var a := clampf(1.0 - r, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 0.75, 0.4, a * a * 0.8))
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		m.no_depth_test = false
		_halo_mat = m
	return _halo_mat

static func flicker(flames: Array, time: float) -> void:
	for f in flames:
		var w: float = sin(time * 11.0 + f.ph) * 0.12 + sin(time * 27.0 + f.ph * 3.0) * 0.08
		f.n.scale = Vector3(1.0 - w * 0.5, 1.0 + w, 1.0 - w * 0.5)
		f.n.rotation.z = sin(time * 7.0 + f.ph) * 0.08

# ---------------------------------------------------------------- the Clock Tower's gears and pendulum
static func build_tower(b: TrackBuilder, pieces: Array, C: Vector2) -> void:
	var track := b.track
	var root := b.root
	var brass := TrackBuilder.lit(Color("#c8953a"), {metallic = 0.75, roughness = 0.32, emission = Color("#3a2200"), energy = 0.6})
	var copper := TrackBuilder.lit(Color("#b8643a"), {metallic = 0.7, roughness = 0.35, emission = Color("#2a1000"), energy = 0.5})
	var iron := TrackBuilder.lit(Color("#2a2630"), {metallic = 0.6, roughness = 0.4})
	var gears := []
	# gears right beside the road, all the way up the corkscrew: on the inside (standing off the core)
	# and on the outside (on the tower wall), turning so their teeth mesh with their neighbours
	# true when a gear of radius r at pos would poke up into the attic (whose floor sits right above the tower top)
	var under_attic := func(pos: Vector3, r: float) -> bool:
		var dq := 812.0
		while dq < 900.0:
			var qi := track.idx(dq)
			var q := track.point_at(dq)
			if Vector2(q.x - pos.x, q.z - pos.z).length() < r + track.wo[qi] + 7.0 and pos.y + r > track.py[qi] - 1.5:
				return true
			dq += 3.0
		return false
	var d := 545.0
	var n := 0
	while d < 780.0:
		var i := track.idx(d)
		var p := track.point_at(d)
		var road_y: float = track.py[i]
		var ang := atan2(p.x - C.x, p.z - C.y)
		var r_road := Vector2(p.x - C.x, p.z - C.y).length()
		var inner := n % 2 == 0
		var R := 5.0 if inner else 5.5
		# clear of the rail below and of the core / outer pillars beside (they used to sink into both)
		var rr: float = (r_road - track.wo[i] - 1.2) if inner else (r_road + track.wo[i] + 0.9)
		var holder := Node3D.new()
		holder.position = Vector3(C.x + sin(ang) * rr, road_y + R + 1.6, C.y + cos(ang) * rr)
		holder.rotation.y = ang
		if under_attic.call(holder.position, R):
			d += 21.0
			n += 1
			continue
		var g := gear(R, 16 if inner else 20, 1.0, brass if n % 3 else copper, iron)
		holder.add_child(g)
		root.add_child(holder)
		var spd := (0.5 if inner else -0.4) * (1.0 if n % 4 < 2 else 1.3)
		gears.append({g = g, spd = spd})
		# a smaller gear meshing with each outer one
		if not inner:
			var r2 := 2.6
			var h2 := Node3D.new()
			var off := R + r2 - 0.8
			h2.position = holder.position + Vector3(0, R * 0.2, 0) + Vector3(cos(ang), 0, -sin(ang)) * off * 0.9 + Vector3(0, off * 0.42, 0)
			h2.rotation.y = ang
			if not under_attic.call(h2.position, r2):
				var g2 := gear(r2, 10, 0.8, brass, iron)
				h2.add_child(g2)
				root.add_child(h2)
				gears.append({g = g2, spd = -spd * R / r2})
		d += 21.0
		n += 1
	# huge slow gears high up on the core, seen across the tower
	for k in 4:
		var a := k * TAU / 4 + 0.7
		var holder := Node3D.new()
		holder.position = Vector3(C.x + sin(a) * 14.6, 30.0 + (k % 2) * 6.0, C.y + cos(a) * 14.6)
		# keep them out of the attic above (one used to poke up through its floor)
		if under_attic.call(holder.position, 8.8):
			holder.position.y -= 14.0
		holder.rotation.y = a
		var g := gear(8.0, 26, 1.2, copper if k % 2 else brass, iron)
		holder.add_child(g)
		root.add_child(holder)
		gears.append({g = g, spd = 0.15 * (1 if k % 2 else -1)})
	# the giant pendulum: it swings across the road with its face toward the racers, ticks like a grandfather clock,
	# and its bob sweeps low enough to knock you into a spin, so you time your run under it
	var pd := 735.0
	var pi := track.idx(pd)
	var pp := track.point_at(pd)
	var road_top: float = track.py[pi]
	var pivot_y := road_top + 26.0
	var bob_r := 3.8
	var low := bob_r + 0.1 # bob center above the road at the bottom of the swing
	var rod_len := pivot_y - (road_top + low)
	var pend := Node3D.new()
	pend.position = Vector3(pp.x, pivot_y, pp.z)
	pend.rotation.y = pp.heading
	root.add_child(pend)
	var arm := Node3D.new() # the swinging part, pivoting about the road's forward axis
	pend.add_child(arm)
	var gold := TrackBuilder.lit(Color("#ffcf3a"), {metallic = 0.85, roughness = 0.22, emission = Color("#5a3a00"), energy = 0.7})
	for sx in [-0.5, 0.5]:
		var rod := box(0.34, rod_len - bob_r, 0.45, brass)
		rod.position = Vector3(sx, -(rod_len - bob_r) / 2, 0)
		arm.add_child(rod)
	var bob := Node3D.new()
	bob.position.y = -rod_len
	arm.add_child(bob)
	# the disc faces the racers (axis along the road)
	var disc := cyl(bob_r, bob_r, 1.0, 48, gold)
	disc.rotation.x = PI / 2
	bob.add_child(disc)
	var rim := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = bob_r - 0.25; tor.outer_radius = bob_r + 0.25
	tor.rings = 40
	rim.mesh = tor
	rim.material_override = copper
	rim.rotation.x = PI / 2
	bob.add_child(rim)
	for zf in [1.0, -1.0]:
		var boss := cyl(bob_r * 0.45, bob_r * 0.55, 0.3, 32, copper)
		boss.rotation.x = PI / 2
		boss.position.z = zf * 0.45
		bob.add_child(boss)
		var star := gear(bob_r * 0.38, 12, 0.12, brass, iron)
		star.position.z = zf * 0.62
		bob.add_child(star)
	# a warning glow so it reads in the dark
	var bl := omni(Color("#ffc060"), 2.5, 9.0, Vector3.ZERO, 120.0)
	bob.add_child(bl)
	# the beam and brackets it hangs from
	var beam := box(32.0, 1.4, 1.6, iron)
	beam.position = Vector3(0, 0.6, 0)
	pend.add_child(beam)
	var pivot_hub := cyl(0.9, 0.9, 2.2, 20, brass)
	pivot_hub.rotation.x = PI / 2
	pend.add_child(pivot_hub)
	var swing_amp := 0.5
	var period := 3.0
	var tick := [0]
	var pivot_world := pend.position
	pieces.append(func(ctx):
		for gg in gears: gg.g.rotation.z = ctx.time * gg.spd
		var ph: float = ctx.time * TAU / period
		var ang: float = sin(ph) * swing_amp
		arm.rotation.z = ang
		# tick at each end of the swing, alternating tick and tock
		var half_n := int(floor((ctx.time / period) * 2.0 + 0.25))
		if half_n != tick[0]:
			tick[0] = half_n
			if ctx.sfx != null: ctx.sfx.play_at("clocktick" if half_n % 2 == 0 else "clocktock", Vector3(pivot_world.x, road_top + 4.0, pivot_world.z), 3.2, 120.0)
		# where the bob is in the world
		var side: float = sin(ang) * rod_len # along the road's local x
		var drop: float = cos(ang) * rod_len
		var bob_pos: Vector3 = pivot_world + pend.transform.basis.x * side + Vector3(0, -drop, 0)
		for k in ctx.karts:
			var ky: float = k.ground_y + k.y
			if abs(ky + 0.6 - bob_pos.y) > bob_r + 0.6: continue
			var dx: float = k.x - bob_pos.x
			var dz: float = k.z - bob_pos.z
			var rr: float = bob_r * 0.75 + k.stats.radius
			if dx * dx + dz * dz > rr * rr: continue
			if k.get_meta("pendulum_t", -10.0) > ctx.race_time: continue
			k.set_meta("pendulum_t", ctx.race_time + 1.5)
			if k.shield_time > 0 or k.ghostly_time > 0 or k.ghost_time > 0:
				k.events.append("bump")
				continue
			# knocked the way the bob is swinging, into a spin
			var vel: float = cos(ph) * swing_amp * TAU / period * rod_len
			var push: Vector3 = pend.transform.basis.x * signf(vel) * 6.0
			k.apply_impulse(push.x, push.z)
			k.speed *= 0.45
			k.spin_time = max(k.spin_time, 1.0); k.stun_time = max(k.stun_time, 0.9)
			k.drifting = false
			k.events.append("bonk")
			k.events.append("slip"))
	# the back of the big clock face, glowing on the tower wall
	var cb := tex_mat(TEX + "clock_back.png", {alpha = true, emission = Color(1.0, 0.8, 0.5), energy = 1.2, unshaded = true})
	var ca := atan2(50 - C.x, 0 - C.y)
	var face := quad(22.0, 22.0, cb)
	face.position = Vector3(C.x + sin(ca) * 44.5, 34.0, C.y + cos(ca) * 44.5)
	face.rotation.y = ca + PI
	root.add_child(face)
	root.add_child(omni(Color("#ffb060"), 4.0, 40.0, Vector3(C.x + sin(ca) * 38.0, 30.0, C.y + cos(ca) * 38.0), 160.0))

# A wooden treasure chest (front = local +z): planked body with brass corners and a lock plate. Open chests have
# their lid thrown back and a heap of coins rising out of them.
# put a node at a spot with a turn (and an optional backward lean), for one-line placement
static func _at(n: Node3D, pos: Vector3, yaw := 0.0, lean := 0.0) -> Node3D:
	n.position = pos
	n.rotation = Vector3(lean, yaw, 0)
	return n

# A child's rocking horse: dappled cream body, red saddle, curved rockers. Faces +x.
static func rocking_horse(sc: float) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * sc
	var body_m := TrackBuilder.lit(Color("#e8dcc4"), {roughness = 0.6})
	var mane_m := TrackBuilder.lit(Color("#6a4a30"), {roughness = 0.9})
	var saddle_m := TrackBuilder.lit(Color("#a02a24"), {roughness = 0.5})
	var wood_m := TrackBuilder.lit(Color("#5a3a20"), {roughness = 0.7})
	var gold_m := TrackBuilder.lit(Color("#d8a840"), {metallic = 0.7, roughness = 0.35})
	# two curved rockers
	for sz in [-0.22, 0.22]:
		for k in 7:
			var u := (k - 3) / 3.0
			var seg := box(0.34, 0.07, 0.07, wood_m)
			seg.position = Vector3(u * 0.95, 0.06 + u * u * 0.18, sz)
			seg.rotation.z = u * 0.38
			n.add_child(seg)
	# legs splayed onto the rockers
	for lx in [-0.42, 0.42]:
		for sz in [-0.14, 0.14]:
			var leg := cyl(0.04, 0.05, 0.52, 8, body_m)
			leg.position = Vector3(lx * 1.05, 0.38, sz * 1.3)
			leg.rotation = Vector3(-sz * 0.6, 0, -lx * 0.5)
			n.add_child(leg)
	var body := Creakwood.sphere(0.5, body_m, 14)
	body.scale = Vector3(1.0, 0.42, 0.36)
	body.position = Vector3(0, 0.72, 0)
	n.add_child(body)
	var neck := cyl(0.11, 0.16, 0.5, 10, body_m)
	neck.position = Vector3(0.42, 0.98, 0)
	neck.rotation.z = -0.6
	n.add_child(neck)
	var head := box(0.36, 0.17, 0.17, body_m)
	head.position = Vector3(0.66, 1.18, 0)
	head.rotation.z = -0.5
	n.add_child(head)
	for sz in [-0.06, 0.06]:
		var ear := cyl(0.0, 0.04, 0.1, 6, body_m)
		ear.position = Vector3(0.55, 1.33, sz)
		n.add_child(ear)
	var mane := box(0.42, 0.08, 0.06, mane_m)
	mane.position = Vector3(0.42, 1.08, 0)
	mane.rotation.z = -0.65
	n.add_child(mane)
	var tail := cyl(0.02, 0.07, 0.4, 8, mane_m)
	tail.position = Vector3(-0.55, 0.65, 0)
	tail.rotation.z = -0.7
	n.add_child(tail)
	var saddle := box(0.34, 0.06, 0.4, saddle_m)
	saddle.position = Vector3(-0.02, 0.92, 0)
	n.add_child(saddle)
	var trim := box(0.36, 0.03, 0.42, gold_m)
	trim.position = Vector3(-0.02, 0.89, 0)
	n.add_child(trim)
	for sz in [-0.18, 0.18]:
		var spot := Creakwood.sphere(0.07, TrackBuilder.lit(Color("#b8a888")), 6)
		spot.position = Vector3(-0.25, 0.75, sz)
		n.add_child(spot)
	return n

# A tailor's dress form on a tripod stand.
static func dress_form() -> Node3D:
	var n := Node3D.new()
	var cloth := TrackBuilder.lit(Color("#a88a62"), {roughness = 0.95})
	var wood := TrackBuilder.lit(Color("#3a2614"), {roughness = 0.7})
	for k in 3:
		var a := k * TAU / 3
		var leg := box(0.06, 0.06, 0.7, wood)
		leg.position = Vector3(cos(a) * 0.28, 0.1, sin(a) * 0.28)
		leg.rotation.y = -a + PI / 2
		n.add_child(leg)
	var pole := cyl(0.035, 0.035, 1.2, 8, wood)
	pole.position.y = 0.7
	n.add_child(pole)
	var hips := cyl(0.3, 0.36, 0.3, 16, cloth)
	hips.scale = Vector3(1, 1, 0.75)
	hips.position.y = 1.35
	n.add_child(hips)
	var waist := cyl(0.36, 0.26, 0.35, 16, cloth)
	waist.scale = Vector3(1, 1, 0.75)
	waist.position.y = 1.67
	n.add_child(waist)
	var chest := Creakwood.sphere(0.36, cloth, 14)
	chest.scale = Vector3(1, 0.9, 0.72)
	chest.position.y = 2.0
	n.add_child(chest)
	var neck := cyl(0.06, 0.1, 0.2, 10, cloth)
	neck.position.y = 2.38
	n.add_child(neck)
	var knob := Creakwood.sphere(0.06, wood, 8)
	knob.position.y = 2.52
	n.add_child(knob)
	return n

# A brass bird cage with a domed top and a hanging ring; meant to hang from the rafters.
static func bird_cage(brass: Material) -> Node3D:
	var n := Node3D.new()
	var hook := cyl(0.015, 0.015, 1.2, 4, brass)
	hook.position.y = 0.6
	n.add_child(hook)
	var cage := Node3D.new()
	cage.position.y = -1.1
	n.add_child(cage)
	var base := cyl(0.45, 0.45, 0.08, 18, brass)
	cage.add_child(base)
	var ring := cyl(0.42, 0.42, 0.04, 18, brass)
	ring.position.y = 0.9
	cage.add_child(ring)
	for k in 14:
		var a := k * TAU / 14
		var bar := cyl(0.012, 0.012, 0.9, 4, brass)
		bar.position = Vector3(cos(a) * 0.42, 0.45, sin(a) * 0.42)
		cage.add_child(bar)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42; sm.height = 0.84; sm.is_hemisphere = true; sm.radial_segments = 14; sm.rings = 4
	dome.mesh = sm
	var wire := (brass as StandardMaterial3D).duplicate()
	wire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wire.albedo_color.a = 0.35
	dome.material_override = wire
	dome.position.y = 0.9
	cage.add_child(dome)
	var perch := cyl(0.015, 0.015, 0.7, 4, brass)
	perch.rotation.z = PI / 2
	perch.position.y = 0.4
	cage.add_child(perch)
	return n

# A table lamp with a glowing red fringed shade (casts a warm red light).
static func table_lamp() -> Node3D:
	var n := Node3D.new()
	var brass := TrackBuilder.lit(Color("#c8963c"), {metallic = 0.8, roughness = 0.3})
	var shade_m := TrackBuilder.glow(Color("#e0503a"), 1.6)
	var base := cyl(0.12, 0.2, 0.08, 14, brass)
	base.position.y = 0.04
	n.add_child(base)
	var vase := Creakwood.sphere(0.14, brass, 12)
	vase.scale = Vector3(1, 1.3, 1)
	vase.position.y = 0.24
	n.add_child(vase)
	var stem := cyl(0.025, 0.025, 0.35, 8, brass)
	stem.position.y = 0.5
	n.add_child(stem)
	var shade := cyl(0.17, 0.34, 0.34, 16, shade_m)
	shade.position.y = 0.78
	n.add_child(shade)
	var fringe := cyl(0.35, 0.36, 0.05, 16, TrackBuilder.lit(Color("#d8a840")))
	fringe.position.y = 0.6
	n.add_child(fringe)
	var l := omni(Color("#ff7a50"), 2.0, 6.0, Vector3(0, 0.7, 0), 60.0)
	l.shadow_enabled = false
	n.add_child(l)
	return n

# An old painting in a heavy gold frame, leaning against something (stands on its bottom edge, faces +z).
static func picture_frame(h: float, portrait: String) -> Node3D:
	var n := Node3D.new()
	var t: Texture2D = load(TEX + "portraits/%s.png" % portrait)
	var aspect := float(t.get_width()) / t.get_height() if t != null else 0.75
	var w := h * aspect
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.8
	m.albedo_color = Color(0.85, 0.82, 0.78)
	var back := box(w * 0.9, h * 0.9, 0.06, TrackBuilder.lit(Color("#2a1c10")))
	back.position = Vector3(0, h / 2, -0.04)
	n.add_child(back)
	var pic := quad(w, h, m)
	pic.position = Vector3(0, h / 2, 0.0)
	n.add_child(pic)
	return n

# A hurricane oil lantern standing on something, with a real flickering flame. Returns the flames.
static func oil_lantern(parent: Node3D, pos: Vector3) -> Array:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var iron := TrackBuilder.lit(Color("#3a3028"), {metallic = 0.5, roughness = 0.45})
	var brass := TrackBuilder.lit(Color("#c8963c"), {metallic = 0.8, roughness = 0.3})
	var base := cyl(0.2, 0.22, 0.14, 12, brass)
	base.position.y = 0.07
	holder.add_child(base)
	var glass_m := StandardMaterial3D.new()
	glass_m.albedo_color = Color(1.0, 0.85, 0.55, 0.35)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_m.emission_enabled = true
	glass_m.emission = Color(1.0, 0.7, 0.3)
	glass_m.emission_energy_multiplier = 0.8
	var glass := Creakwood.sphere(0.17, glass_m, 12)
	glass.scale = Vector3(1, 1.5, 1)
	glass.position.y = 0.38
	holder.add_child(glass)
	for k in 4:
		var a := k * TAU / 4
		var wire := box(0.025, 0.55, 0.025, iron)
		wire.position = Vector3(cos(a) * 0.19, 0.4, sin(a) * 0.19)
		holder.add_child(wire)
	var cap := cyl(0.08, 0.2, 0.12, 12, iron)
	cap.position.y = 0.7
	holder.add_child(cap)
	var handle := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.14; tor.outer_radius = 0.17; tor.rings = 14; tor.ring_segments = 4
	handle.mesh = tor
	handle.material_override = iron
	handle.rotation.x = PI / 2
	handle.position.y = 0.86
	holder.add_child(handle)
	var fl := Node3D.new()
	fl.position.y = 0.36
	var fo := Creakwood.sphere(0.06, TrackBuilder.glow(Color("#ffb040"), 5.0), 8)
	fo.scale = Vector3(1, 1.8, 1)
	fl.add_child(fo)
	var halo := quad(0.9, 0.9, halo_material())
	fl.add_child(halo)
	holder.add_child(fl)
	var l := omni(Color("#ffaa50"), 1.6, 5.0, Vector3(0, 0.5, 0), 50.0)
	l.shadow_enabled = false
	holder.add_child(l)
	return [{n = fl, ph = pos.x * 3.1 + pos.z * 1.7 + randf() * 6.0}]

static func treasure_chest(w: float, h: float, dep: float, col: Color, brass: Material, open: bool, gold: Material, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := TrackBuilder.lit(col, {roughness = 0.75})
	var plank := TrackBuilder.lit(col.darkened(0.3), {roughness = 0.8})
	var body := box(w, h, dep, wood)
	body.position.y = h / 2
	n.add_child(body)
	for py in [h * 0.33, h * 0.66]:
		var line := box(w + 0.02, 0.04, dep + 0.02, plank)
		line.position.y = py
		n.add_child(line)
	for sx in [-1.0, 1.0]:
		var band := box(0.12, h + 0.03, dep + 0.04, brass)
		band.position = Vector3(sx * (w / 2 - 0.25), h / 2, 0)
		n.add_child(band)
		for sz in [-1.0, 1.0]:
			var corner := box(0.16, 0.16, 0.16, brass)
			corner.position = Vector3(sx * w / 2, h - 0.06, sz * dep / 2)
			n.add_child(corner)
	var lock := box(0.3, 0.38, 0.06, brass)
	lock.position = Vector3(0, h * 0.78, dep / 2 + 0.03)
	n.add_child(lock)
	# the curved lid, hinged at the back
	var lid := Node3D.new()
	lid.position = Vector3(0, h, -dep / 2)
	var lid_body := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = dep / 2; lc.bottom_radius = dep / 2; lc.height = w; lc.radial_segments = 16
	lid_body.mesh = lc
	lid_body.material_override = wood
	lid_body.rotation.z = PI / 2
	lid_body.scale = Vector3(0.45, 1.0, 1.0) # flattened half-round lid
	lid_body.position = Vector3(0, 0, dep / 2)
	lid.add_child(lid_body)
	for sx in [-1.0, 1.0]:
		var lb := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = dep / 2 + 0.03; tm.bottom_radius = dep / 2 + 0.03; tm.height = 0.12; tm.radial_segments = 16
		lb.mesh = tm
		lb.material_override = brass
		lb.rotation.z = PI / 2
		lb.scale = Vector3(0.47, 1.0, 1.0)
		lb.position = Vector3(sx * (w / 2 - 0.25), 0, dep / 2)
		lid.add_child(lb)
	if open:
		lid.rotation.x = -1.95
		var heap := coin_heap(min(w, dep) * 0.62, 0.55, 140, gold, rng, Vector3(0, h - 0.05, 0))
		heap.scale = Vector3(w / dep, 1.0, 1.0)
		n.add_child(heap)
	n.add_child(lid)
	return n

static var _coin_mesh: CylinderMesh
# A heap of gold coins: a smooth gold mound covered with individual coins lying at random angles (one draw call).
static func coin_heap(radius: float, height: float, count: int, gold: Material, rng: RandomNumberGenerator, at: Vector3) -> Node3D:
	if _coin_mesh == null:
		_coin_mesh = CylinderMesh.new()
		_coin_mesh.top_radius = 0.13; _coin_mesh.bottom_radius = 0.13; _coin_mesh.height = 0.035; _coin_mesh.radial_segments = 12; _coin_mesh.rings = 1
	var n := Node3D.new()
	n.position = at
	var mound_m: StandardMaterial3D = (gold as StandardMaterial3D).duplicate()
	mound_m.albedo_color = mound_m.albedo_color.darkened(0.25)
	var mound := Creakwood.sphere(1.0, mound_m, 16)
	mound.scale = Vector3(radius * 0.92, max(0.02, height * 0.92), radius * 0.92)
	n.add_child(mound)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _coin_mesh
	mm.instance_count = count
	for c in count:
		var r := radius * sqrt(rng.randf()) * 1.05
		var a := rng.randf() * TAU
		var x := cos(a) * r
		var z := sin(a) * r
		var f := clampf(1.0 - (r / radius) * (r / radius), 0.0, 1.0)
		var y := height * sqrt(f) + 0.02
		var slope := atan2(height * 2.0 * r / max(0.01, radius * radius), 1.0)
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.5, 0.5) + slope * 0.5)
		mm.set_instance_transform(c, Transform3D(bs, Vector3(x, y, z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = gold
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n

# ---------------------------------------------------------------- the Attic treasure hall
static func build_attic(b: TrackBuilder, pieces: Array) -> void:
	var track := b.track
	var root := b.root
	var def := b.def
	var az: Dictionary = def.interiors[2]
	var wood := TrackBuilder.lit(Color("#4a3420"), {roughness = 0.8})
	var dark_wood := TrackBuilder.lit(Color("#2e2014"), {roughness = 0.8})
	var gold := tex_mat(TEX + "gold.png", {metallic = 0.8, roughness = 0.3, emission = Color(0.6, 0.45, 0.1), energy = 0.35})
	var gold_solid := TrackBuilder.lit(Color("#e8b030"), {metallic = 0.85, roughness = 0.25, emission = Color("#5a3a00"), energy = 0.6})
	var trunk_m := tex_mat(TEX + "trunk.png", {roughness = 0.7})
	var strap := TrackBuilder.lit(Color("#2a1a10"), {roughness = 0.6})
	var brass := TrackBuilder.lit(Color("#c8953a"), {metallic = 0.7, roughness = 0.35})
	var sheet := TrackBuilder.lit(Color("#d8d4cc"), {roughness = 1.0})
	var movers := [] # {n, d, lat, y}: things that tilt with the rocking floor
	var add_mover := func(n: Node3D, d: float, lat: float, y := 0.0) -> void:
		root.add_child(n)
		movers.append({n = n, d = d, lat = lat, y = y})
	# rafters along the slanted roof, collar beams across, a ridge beam
	var d: float = az.from + 1.5
	while d < az.to - 1:
		var i := track.idx(d)
		var W: float = track.wo[i] + az.outer
		var holder := Node3D.new()
		for s in [-1.0, 1.0]:
			var a := Vector3(-s * W, az.wallH, 0)
			var c := Vector3(0, az.roofH, 0)
			var raf := box(0.45, 0.6, a.distance_to(c), wood)
			raf.position = (a + c) / 2 - Vector3(0, 0.35, 0)
			raf.rotation.y = s * PI / 2
			raf.rotation.z = 0.0
			raf.rotation_order = EULER_ORDER_YXZ
			raf.rotation.x = -atan2(az.roofH - az.wallH, W)
			holder.add_child(raf)
		var collar := box(W * 1.1, 0.45, 0.4, dark_wood)
		collar.position.y = az.wallH + (az.roofH - az.wallH) * 0.45
		holder.add_child(collar)
		add_mover.call(holder, d, 0.0, 0.0)
		d += 4.0
	# hanging Edison bulbs on long cords, dim and warm, so the treasure glows out of the gloom
	var bulb_mat: StandardMaterial3D = TrackBuilder.glow(Color("#ffd27a"), 4.0)
	var bulbs := []
	d = az.from + 5.0
	var bk := 0
	while d < az.to - 3:
		for lat_b in ([0.0] if bk % 2 == 0 else [-4.0, 4.0]):
			var bulb := Node3D.new()
			var drop := (3.4 + (bk % 3) * 0.5) if lat_b == 0.0 else 2.2
			var cord := box(0.04, drop, 0.04, strap)
			cord.position.y = -drop / 2
			bulb.add_child(cord)
			var cap := cyl(0.1, 0.12, 0.22, 10, brass)
			cap.position.y = -drop - 0.05
			bulb.add_child(cap)
			var bs := Creakwood.sphere(0.24, bulb_mat, 12)
			bs.scale = Vector3(1, 1.25, 1)
			bs.position.y = -drop - 0.38
			bulb.add_child(bs)
			var bh := quad(1.6, 1.6, halo_material())
			bh.position.y = -drop - 0.38
			bulb.add_child(bh)
			var bl := omni(Color("#ffc070"), 2.2, 12.0, Vector3(0, -drop - 0.5, 0))
			bl.shadow_enabled = false
			bulb.add_child(bl)
			add_mover.call(bulb, d, lat_b, az.roofH - 0.4 - absf(lat_b) * 0.5)
			bulbs.append(bulb)
		d += 8.0
		bk += 1
	# big round windows letting in cold moonlight, in thick carved frames
	var port := tex_mat(TEX + "porthole_moon.png", {alpha = true, emission = Color(0.55, 0.65, 0.9), energy = 0.9, unshaded = true})
	var frame_m := TrackBuilder.lit(Color("#3a2614"), {roughness = 0.7})
	d = az.from + 9.0
	var pk := 0
	while d < az.to - 4:
		var s := 1.0 if pk % 2 else -1.0
		var i := track.idx(d)
		var lat: float = s * (track.wo[i] + az.outer - 0.08)
		var pn := Node3D.new()
		var q := quad(4.2, 4.2, port)
		q.rotation.y = PI / 2 * s
		pn.add_child(q)
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 2.0; tor.outer_radius = 2.35; tor.rings = 28; tor.ring_segments = 8
		ring.mesh = tor
		ring.material_override = frame_m
		ring.rotation = Vector3(0, 0, PI / 2)
		pn.add_child(ring)
		var ml := omni(Color("#7a98ff"), 2.6, 14.0, Vector3(s * 2.0, -0.5, 0), 80.0)
		ml.shadow_enabled = false
		pn.add_child(ml)
		add_mover.call(pn, d, lat, 3.6)
		d += 14.0
		pk += 1
	# cobwebs in the corners where the rafters meet the walls, and draped between the beams
	var web_m := tex_mat(TEX + "cobweb.png", {alpha = true, unshaded = true, double = true})
	web_m.albedo_color = Color(0.85, 0.85, 0.95, 0.55)
	d = az.from + 3.5
	var wk := 0
	while d < az.to - 3:
		var i := track.idx(d)
		var W: float = track.wo[i] + az.outer
		var s := -1.0 if wk % 2 == 0 else 1.0
		var wn := Node3D.new()
		var web := quad(3.2, 3.2, web_m)
		# anchored in the corner between the wall top and the sloping roof
		web.position = Vector3(1.6, -1.6, 0)
		if s < 0:
			web.scale.x = -1
			web.position.x = -1.6
		wn.add_child(web)
		add_mover.call(wn, d + 2.0, s * (W - 0.3), az.wallH + 1.5)
		if wk % 3 == 1:
			var wn2 := Node3D.new()
			var web2 := quad(2.6, 2.6, web_m)
			web2.rotation.y = PI / 2
			web2.position = Vector3(0, -1.3, 1.3)
			wn2.add_child(web2)
			add_mover.call(wn2, d + 2.0, -s * W * 0.5, az.wallH + (az.roofH - az.wallH) * 0.42)
		d += 4.0
		wk += 1
	# the treasure (like the approved concept): walls of stacked trunks and chests along both sides, all facing the
	# road, open chests overflowing with real coins, coins spilling down onto the floor by the rail, candle lanterns,
	# and the attic's forgotten things: rocking horses, dress forms, bird cages, red-shaded lamps, old paintings
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var chest_cols := [Color("#6a4226"), Color("#2f4a34"), Color("#5a2a26"), Color("#4a3624"), Color("#3a3a4a")]
	var flames := []
	var portraits := ["baron", "captain", "cat", "dog", "knight", "opera", "wizard"]
	# back row: tall stacks of trunks against the walls, packed close together, with odd things on top
	for s in [-1.0, 1.0]:
		d = az.from + 2.0 + (1.2 if s > 0 else 0.0)
		var bkk := 0
		while d < az.to - 2.0:
			var i := track.idx(d)
			var w := rng.randf_range(1.7, 2.4)
			var stack := Node3D.new()
			var hgt := 0.0
			var levels := rng.randi_range(2, 4)
			for lv in levels:
				var cw := w - lv * 0.2 + rng.randf_range(-0.1, 0.1)
				var ch := rng.randf_range(0.75, 1.05)
				var c := treasure_chest(cw, ch, rng.randf_range(1.0, 1.3), chest_cols[rng.randi() % chest_cols.size()], brass, false, null, rng)
				c.position = Vector3(rng.randf_range(-0.12, 0.12), hgt, rng.randf_range(-0.1, 0.1))
				c.rotation.y = rng.randf_range(-0.12, 0.12)
				stack.add_child(c)
				hgt += ch + (0.5 if lv == 0 else 0.4)
			match bkk % 6:
				0: flames.append_array(candelabra(stack, Vector3(0, hgt, 0), 1.6).slice(1, 2))
				2: stack.add_child(_at(rocking_horse(0.9), Vector3(0, hgt, 0), PI / 2 * (1 if rng.randf() < 0.5 else -1) * 0.6))
				3: stack.add_child(_at(picture_frame(1.6, portraits[rng.randi() % portraits.size()]), Vector3(0, hgt, 0.1), 0.0, -0.18))
				4: flames.append_array(oil_lantern(stack, Vector3(0.3, hgt, 0.2)))
				5: stack.add_child(_at(coin_heap(0.6, 0.35, 40, gold_solid, rng, Vector3.ZERO), Vector3(0, hgt, 0.1)))
			stack.rotation.y = s * PI / 2
			add_mover.call(stack, d, s * (track.wo[i] + az.outer * 0.72), 0.0)
			d += w + 0.2
			bkk += 1
	# bird cages hanging from the rafters over the back rows
	d = az.from + 12.0
	var ck := 0
	while d < az.to - 6:
		var s := 1.0 if ck % 2 == 0 else -1.0
		var i := track.idx(d)
		var cg := bird_cage(brass)
		add_mover.call(cg, d, s * (track.wo[i] + az.outer * 0.62), az.wallH + 2.2)
		bulbs.append(cg)
		d += 19.0
		ck += 1
	# front row: open treasure chests, coin heaps, rocking horses, dress forms, covered tables with red lamps
	d = az.from + 4.0
	var k := 0
	while d < az.to - 4:
		for s in [-1.0, 1.0]:
			var at: float = d + (2.6 if s > 0 else 0.0)
			if at > az.to - 4: continue
			var i := track.idx(at)
			var lat: float = s * (track.wo[i] + az.outer * 0.36)
			var kind := (k * 2 + (1 if s > 0 else 0)) % 6
			var n := Node3D.new()
			match kind:
				0, 3:
					var c := treasure_chest(2.2, 1.05, 1.4, chest_cols[(k * 3 + int(s)) % chest_cols.size()], brass, true, gold_solid, rng)
					n.add_child(c)
					# coins spilling down the front and across the floor toward the road
					n.add_child(coin_heap(1.4, 0.45, 90, gold_solid, rng, Vector3(0, 0, 1.4)))
					n.add_child(coin_heap(1.0, 0.14, 36, gold_solid, rng, Vector3(0.7, 0, 2.7)))
					var gl := omni(Color("#ffcf5a"), 2.4, 7.0, Vector3(0, 2.0, 1.2), 60.0)
					gl.shadow_enabled = false
					n.add_child(gl)
				1:
					n.add_child(coin_heap(2.0, 1.1, 280, gold_solid, rng, Vector3.ZERO))
					var cup := cyl(0.32, 0.12, 0.5, 14, gold_solid)
					cup.position = Vector3(0.4, 1.15, 0.2)
					n.add_child(cup)
					var stem := cyl(0.05, 0.22, 0.45, 10, gold_solid)
					stem.position = Vector3(0.4, 0.72, 0.2)
					n.add_child(stem)
					for gi in 4:
						var gem := Creakwood.sphere(0.16, TrackBuilder.glow([Color("#ff3a5a"), Color("#3aa0ff"), Color("#4aff8a"), Color("#c060ff")][gi], 1.6), 4)
						gem.position = Vector3(rng.randf_range(-1.0, 1.0), 0.85 - absf(rng.randf_range(-0.4, 0.4)), rng.randf_range(-0.7, 0.9))
						n.add_child(gem)
					flames.append_array(oil_lantern(n, Vector3(-1.4, 0, 0.6)))
				2:
					# a table under a dust sheet with a red-shaded lamp and a candle on it
					var lump := cyl(1.0, 1.25, 1.2, 16, sheet)
					lump.scale = Vector3(1.0, 1.0, 0.7)
					lump.position.y = 0.6
					n.add_child(lump)
					var top := cyl(1.05, 1.0, 0.12, 16, sheet)
					top.scale = Vector3(1.0, 1.0, 0.7)
					top.position.y = 1.25
					n.add_child(top)
					n.add_child(_at(table_lamp(), Vector3(-0.35, 1.31, 0)))
					flames.append_array(candelabra(n, Vector3(0.5, 1.31, 0.1), 1.2))
				4:
					n.add_child(_at(rocking_horse(1.5), Vector3.ZERO, 0.35 * s))
					n.add_child(coin_heap(0.8, 0.2, 40, gold_solid, rng, Vector3(1.2, 0, 1.2)))
				5:
					n.add_child(_at(dress_form(), Vector3(-0.6, 0, -0.3)))
					n.add_child(_at(picture_frame(2.0, portraits[(k + 3) % portraits.size()]), Vector3(0.9, 0, -0.4), 0.2, -0.2))
					var tr := treasure_chest(1.4, 0.8, 1.0, chest_cols[k % chest_cols.size()], brass, false, null, rng)
					tr.position = Vector3(0.9, 0, 0.6)
					n.add_child(tr)
			n.rotation.y = s * PI / 2 + rng.randf_range(-0.12, 0.12)
			add_mover.call(n, at, lat, 0.0)
			# the approved attic props model (rocking chair, lamp, boxes) now and then
			if kind == 2 and Models.has("attic-props"):
				var am := Models.model_node("attic-props", {height = 2.2, yaw = -s * PI / 2})
				var ap := Node3D.new()
				ap.add_child(am)
				add_mover.call(ap, at + 3.0, s * (track.wo[i] + az.outer * 0.4), 0.0)
		d += 5.2
		k += 1
	# loose coins scattered on the floor along the rail, like the concept
	var sp_d: float = az.from + 3.0
	while sp_d < az.to - 3:
		for s in [-1.0, 1.0]:
			if rng.randf() < 0.55:
				var i := track.idx(sp_d)
				var cn := coin_heap(rng.randf_range(0.5, 0.9), 0.05, rng.randi_range(10, 22), gold_solid, rng, Vector3.ZERO)
				add_mover.call(cn, sp_d + rng.randf_range(-1.0, 1.0), s * (track.wo[i] + 0.6), 0.0)
		sp_d += 3.0
	pieces.append(func(ctx): flicker(flames, ctx.time))
	# loose coins on the floor by the rail
	pieces.append(func(ctx):
		for k2 in bulbs.size(): bulbs[k2].rotation.z = sin(ctx.time * 2.0 + k2) * 0.2
		for mv in movers:
			var p := track.point_at(mv.d, mv.lat)
			var rock := track.rock_angle(mv.d)
			var base := Vector3(p.x, track.ground_at(mv.d, mv.lat), p.z)
			mv.n.position = base
			var bas := Basis(Vector3.UP, p.heading) * Basis(Vector3(0, 0, 1), -rock)
			mv.n.transform.basis = bas * Basis(Vector3.UP, mv.n.get_meta("yaw", 0.0))
			if mv.y != 0.0: mv.n.position += bas * Vector3(0, mv.y, 0))
	# remember each mover's own turn (set above) so the per-frame update keeps it
	for mv in movers:
		mv.n.set_meta("yaw", mv.n.rotation.y)
