# The Meshy models (godot/models/<id>.glb, made by godot/tools/make_godot_models.py from art/models).
# Each file is one textured mesh. model_node() returns it scaled, turned and sitting on the floor,
# like modelMesh() in the web game.
class_name Models
extends RefCounted

static var _cache := {}
static var _mats := {}

static func info(id: String):
	if _cache.has(id): return _cache[id]
	var path := "res://models/%s.glb" % id
	if not ResourceLoader.exists(path):
		push_warning("model missing: " + id)
		_cache[id] = null
		return null
	var scene: Node = load(path).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = mi.mesh
	var src := mesh.surface_get_material(0)
	if src == null: src = mi.get_active_material(0)
	var tex: Texture2D = src.albedo_texture if src is BaseMaterial3D else null
	var out := {mesh = mesh, texture = tex, aabb = mesh.get_aabb()}
	scene.free()
	_cache[id] = out
	return out

static func has(id: String) -> bool:
	return info(id) != null

# One material per model + tint (+ extra settings), shared by every copy.
static func material(id: String, tint = null, extra := {}) -> StandardMaterial3D:
	var key := id + "|" + str(tint) + "|" + str(extra)
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = info(id).texture
	m.roughness = extra.get("roughness", 0.72)
	m.metallic = extra.get("metallic", 0.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# a soft rim light gives the clean cartoon look
	m.rim_enabled = extra.get("rim", true)
	m.rim = 0.35
	m.rim_tint = 0.6
	if tint != null: m.albedo_color = tint
	if extra.has("emission"):
		m.emission_enabled = true
		m.emission = extra.emission
		m.emission_energy_multiplier = extra.get("emission_energy", 1.0)
		m.emission_texture = info(id).texture
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if extra.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = extra.alpha
	_mats[key] = m
	return m

# opts: height / length / width (scale so the model is this tall / long (z after turning) / wide),
#       yaw (radians, turn so the model faces +z), floor (default true: bottom at y = 0), tint, extra (material)
static func model_node(id: String, opts := {}) -> Node3D:
	var m = info(id)
	if m == null: return null
	var aabb: AABB = m.aabb
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh
	mi.material_override = material(id, opts.get("tint"), opts.get("extra", {}))
	var yaw: float = opts.get("yaw", 0.0)
	var turned: bool = abs(sin(yaw)) > 0.7
	var len := aabb.size.x if turned else aabb.size.z
	var wid := aabb.size.z if turned else aabb.size.x
	var s := 1.0
	if opts.has("height"): s = opts.height / aabb.size.y
	elif opts.has("length"): s = opts.length / len
	elif opts.has("width"): s = opts.width / wid
	elif opts.has("scale"): s = opts.scale
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * s
	if opts.get("floor", true): mi.position.y = -aabb.position.y * s
	if opts.has("shadows") and not opts.shadows: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.add_child(mi)
	holder.set_meta("mesh", mi)
	holder.set_meta("scale", s)
	holder.set_meta("height", aabb.size.y * s)
	return holder

# Mesh + transform for MultiMesh copies (many in one draw call): {mesh, material, base: Transform3D, size}
static func for_instancing(id: String, opts := {}):
	var m = info(id)
	if m == null: return null
	var aabb: AABB = m.aabb
	var s: float = opts.height / aabb.size.y if opts.has("height") else opts.get("scale", 1.0)
	var b := Basis(Vector3.UP, opts.get("yaw", 0.0)).scaled(Vector3.ONE * s)
	var base := Transform3D(b, Vector3(0, -aabb.position.y * s, 0))
	return {mesh = m.mesh, material = material(id, opts.get("tint"), opts.get("extra", {})), base = base, size = aabb.size * s}
