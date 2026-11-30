# Candy pickups that read as candy: a wrapped peppermint, a swirl lollipop and a candy corn.
# Each kind is a list of parts [mesh, material, local transform] so extras.gd can draw them with MultiMeshes.
class_name CandyArt
extends RefCounted

const KINDS := 3

static var _parts: Array = []

# A two-color spiral, like a peppermint or a lollipop.
static func swirl_texture(a: Color, b: Color, arms := 6, size := 128) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var px := (x + 0.5) / size * 2.0 - 1.0
			var py := (y + 0.5) / size * 2.0 - 1.0
			var r := sqrt(px * px + py * py)
			var ang := atan2(py, px) + r * 4.2
			var stripe := fposmod(ang / TAU * arms, 1.0)
			# soft edge between stripes so it doesn't shimmer
			var w := smoothstep(0.40, 0.48, stripe) * (1.0 - smoothstep(0.90, 0.98, stripe))
			var c := a.lerp(b, w)
			# a little shine toward the middle
			c = c.lerp(Color.WHITE, (1.0 - min(1.0, r)) * 0.12)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# A round flat disc facing +z / -z with the texture mapped straight on, and a plain rim.
static func disc_mesh(radius: float, thick: float, segs := 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [1.0, -1.0]:
		var zf: float = thick * 0.5 * face
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var pts := [Vector2.ZERO, Vector2(cos(a0), sin(a0)), Vector2(cos(a1), sin(a1))]
			if face < 0: pts = [pts[0], pts[2], pts[1]]
			for p in pts:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(0.5 + p.x * 0.5 * face, 0.5 - p.y * 0.5))
				# the face bulges a little, like a hard sweet
				var bulge: float = (1.0 - p.length_squared()) * thick * 0.35 * face
				st.add_vertex(Vector3(p.x * radius, p.y * radius, zf + bulge))
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var n0 := Vector3(cos(a0), sin(a0), 0)
		var n1 := Vector3(cos(a1), sin(a1), 0)
		var h := thick * 0.5
		var quad := [[n0, h], [n1, h], [n1, -h], [n0, h], [n1, -h], [n0, -h]]
		for q in quad:
			st.set_normal(q[0])
			st.set_uv(Vector2(0.5 + q[0].x * 0.49, 0.5 - q[0].y * 0.49))
			st.add_vertex(q[0] * radius + Vector3(0, 0, q[1]))
	return st.commit()

# A pleated wrapper end: narrow at the candy, fanning out, with crinkly folds.
static func wrapper_mesh(length: float, flare: float, folds := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := folds * 2
	var rings := [[0.0, 0.08], [length * 0.35, 0.06], [length, flare]]
	for ri in rings.size() - 1:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var pts := []
			for rr in [rings[ri], rings[ri + 1]]:
				for a in [a0, a1]:
					# every other point pokes out a bit: that's the pleat
					var idx := int(round(a / TAU * n)) % n
					var rad: float = rr[1] * (1.0 if idx % 2 == 0 else 0.72)
					pts.append(Vector3(rr[0], cos(a) * rad, sin(a) * rad))
			var tris := [[pts[0], pts[2], pts[1]], [pts[1], pts[2], pts[3]]]
			for t in tris:
				var nrm: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				for v in t:
					st.set_normal(nrm)
					st.add_vertex(v)
	return st.commit()

static func _shiny(color: Color, tex: Texture2D = null, glow := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if tex != null: m.albedo_texture = tex
	m.roughness = 0.12
	m.metallic_specular = 0.9
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.rim_enabled = true
	m.rim = 0.4
	# a soft glow so it still reads at night, without washing out the colors
	m.emission_enabled = true
	m.emission = color if tex == null else Color.WHITE
	if tex != null: m.emission_texture = tex
	m.emission_energy_multiplier = glow
	return m

static func _wrapper_mat(color: Color) -> StandardMaterial3D:
	var m := _shiny(color, null, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.82
	m.metallic = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# parts(kind) -> Array of [Mesh, Material, Transform3D]. Sizes are about 1.2 m across so they're easy to spot.
static func parts(kind: int) -> Array:
	if _parts.is_empty(): _build()
	return _parts[kind % KINDS]

static func _build() -> void:
	# 0: wrapped peppermint, red and white, with clear pink wrapper ends
	var mint_tex := swirl_texture(Color("#fffaf4"), Color("#e8203a"), 6)
	var mint := disc_mesh(0.48, 0.3)
	var wrap := wrapper_mesh(0.55, 0.36)
	var wmat := _wrapper_mat(Color("#ff8fc8"))
	var knot := SphereMesh.new()
	knot.radius = 0.1; knot.height = 0.2; knot.radial_segments = 8; knot.rings = 4
	var kmat := _shiny(Color("#ff6fb0"), null, 0.3)
	_parts.append([
		[mint, _shiny(Color.WHITE, mint_tex), Transform3D.IDENTITY],
		[wrap, wmat, Transform3D(Basis.IDENTITY, Vector3(0.45, 0, 0))],
		[wrap, wmat, Transform3D(Basis(Vector3.UP, PI), Vector3(-0.45, 0, 0))],
		[knot, kmat, Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0))],
		[knot, kmat, Transform3D(Basis.IDENTITY, Vector3(-0.5, 0, 0))],
	])
	# 1: candy corn, the Halloween favorite: yellow base, orange middle, white tip
	var base := CylinderMesh.new()
	base.bottom_radius = 0.42; base.top_radius = 0.33; base.height = 0.36; base.radial_segments = 16
	var mid := CylinderMesh.new()
	mid.bottom_radius = 0.33; mid.top_radius = 0.19; mid.height = 0.36; mid.radial_segments = 16
	var tip := CylinderMesh.new()
	tip.bottom_radius = 0.19; tip.top_radius = 0.03; tip.height = 0.3; tip.radial_segments = 16
	var flat := Basis.from_scale(Vector3(1.0, 1.0, 0.55)) # candy corn is flatter front to back
	_parts.append([
		[base, _shiny(Color("#ffd23a"), null, 0.3), Transform3D(flat, Vector3(0, -0.33, 0))],
		[mid, _shiny(Color("#ff7a1a"), null, 0.3), Transform3D(flat, Vector3(0, 0.03, 0))],
		[tip, _shiny(Color("#fff6e8"), null, 0.3), Transform3D(flat, Vector3(0, 0.36, 0))],
	])
	# 2: swirl lollipop, purple and orange, on a white stick
	var pop_tex := swirl_texture(Color("#ffb02e"), Color("#8a3cff"), 5)
	var pop := disc_mesh(0.55, 0.2)
	var stick := CylinderMesh.new()
	stick.top_radius = 0.045; stick.bottom_radius = 0.045; stick.height = 0.7; stick.radial_segments = 8
	_parts.append([
		[pop, _shiny(Color.WHITE, pop_tex), Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0))],
		[stick, TrackBuilder.lit(Color("#f4f1ea"), {roughness = 0.5}), Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0))],
	])
