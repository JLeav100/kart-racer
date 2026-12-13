# The 3D racer: vehicle + seated driver + effects (sparks, boost flame, rocket, shield, player tag).
class_name RacerModel
extends RefCounted

const TAG_LAYER_BASE := 1 # player i's tag is on render layer bit (1 + i); their own camera hides it
const RACER_LAYER := 11    # every racer's own meshes (the contact shadow skips them)
const OWN_LAYER_BASE := 12 # player i's "only I see this" effects (a faint shield) are on bit (12 + i)

var root := Node3D.new()
var body := Node3D.new()
var spin: Node3D = null
var sparks: Array[Sprite3D] = []
var spark_mat: StandardMaterial3D
var spray: Array[CPUParticles3D] = []   # flying drift sparks at the back wheels
var smoke: Array[CPUParticles3D] = []   # tyre smoke while sliding
var wheel_pts: Array[Vector2] = []
var _skid_last: Array[Vector3] = []
var flame: MeshInstance3D
var flame_light: OmniLight3D
var flame_core: MeshInstance3D           # white-hot inner cone
var plume: CPUParticles3D                # rolling fire behind the nozzle
var exhaust_smoke: CPUParticles3D        # grey smoke trail the blast leaves
var _was_boosting := false
var _nozzle := Vector3.ZERO
var _ignite := 0.0                       # a big flash for the first moment of a boost
var rocket: Node3D = null
var shield: MeshInstance3D
var emblem: Node3D = null
var tag: Label3D = null
var wheel_spinners: Array = []
var wheel_steerers: Array = []
# the driver comes alive: leans into turns, glances at racers alongside, cheers when passing, wobbles when hit
var driver: Node3D = null
var driver_pivot: Node3D = null
var rig: RigDriver = null # a driver with a skeleton: hands on the wheel, real reactions
var _glance := 0.0
var _cheer := 0.0
var voice_cue := "" # "pass" or "drop" when the driver cheers or slumps; the game plays the racer's line and clears it
var _last_place := 0
var engine_part: Node3D = null
var lift := 0.0
var own_shield: MeshInstance3D = null
var marker: MeshInstance3D = null
var wings: Node3D = null   # bat wings that unfold over the Big Leap
var _wing_open := 0.0
var _rot := Vector3.ZERO

static var _spark_tex: Texture2D
static var _shadow_tex: Texture2D
static var _flame_mat: StandardMaterial3D
static var _shield_mat: StandardMaterial3D
static var _glass_mat: StandardMaterial3D
static var _lid_mat: StandardMaterial3D
static var _spray_mat: StandardMaterial3D
static var _smoke_mat: StandardMaterial3D
static var _skids: MultiMeshInstance3D = null
static var _skid_next := 0
const SKID_COUNT := 1600

static func radial_texture(inner: Color, outer: Color, size := 64) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t

# a soft round puff: bright middle, long feathered edge (smoke and fire never show a hard circle)
static func _soft_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.78, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t

static func _init_shared() -> void:
	if _spark_tex != null: return
	_spark_tex = radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	_shadow_tex = radial_texture(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = Color("#ffb02e")
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color("#ff9a1e")
	_flame_mat.emission_energy_multiplier = 1.4
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.albedo_color.a = 0.85
	_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_mat = StandardMaterial3D.new()
	# a warm golden bubble, so it never looks like the saucer's clear glass dome
	_shield_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.12)
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.emission_enabled = true
	_shield_mat.emission = Color("#ffc84a")
	_shield_mat.emission_energy_multiplier = 0.7
	_shield_mat.rim_enabled = true
	_shield_mat.rim = 1.0
	_shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.75, 0.96, 1.0, 0.1)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.05
	_glass_mat.metallic = 0.3
	_glass_mat.metallic_specular = 1.0
	_glass_mat.rim_enabled = true
	_glass_mat.rim = 0.25
	_lid_mat = StandardMaterial3D.new()
	_lid_mat.albedo_color = Color("#5b6577")
	_lid_mat.roughness = 0.4
	_lid_mat.metallic = 0.6
	_spray_mat = StandardMaterial3D.new()
	_spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spray_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spray_mat.vertex_color_use_as_albedo = true
	_spray_mat.albedo_texture = _spark_tex
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.albedo_texture = _soft_tex()

# look = the ride builder's picks: {engine, wheels, paint} (ids from Roster.ENGINES / WHEELS / PAINTS)
func _init(character: Dictionary, vehicle: Dictionary, player_index := -1, look := {}) -> void:
	_init_shared()
	root.add_child(body)
	var c: Dictionary = vehicle.model
	var tint: Color = Color.WHITE.lerp(character.color, 0.6)
	var finish := {roughness = 0.45, metallic = 0.15}
	var paint := Roster.paint(look.get("paint", "classic"))
	if paint.has("tint"):
		tint = paint.tint
		finish = {roughness = paint.get("roughness", 0.45), metallic = paint.get("metallic", 0.15)}
	var vm := Models.model_node(vehicle.id, {length = c.get("length"), width = c.get("width"), yaw = c.yaw, tint = tint,
		extra = finish} if c.has("length") else {width = c.width, yaw = c.yaw, tint = tint, extra = finish})
	if vm != null:
		body.add_child(vm)
		if vehicle.id == "saucer": spin = vm.get_meta("mesh")
	# the engine and wheels you picked, so every choice shows on the ride
	var wh := RideParts.wheels_node(look.get("wheels", "standard"), vehicle.id)
	body.add_child(wh.node)
	wheel_spinners = wh.spinners
	wheel_steerers = wh.steerers
	lift = wh.lift
	body.position.y = lift
	engine_part = RideParts.engine_node(look.get("engine", "putt"), c.exhaust, vehicle.id)
	body.add_child(engine_part)
	if vm != null: body.move_child(wh.node, 0)
	if c.has("dome"):
		var r: float = c.dome.x
		var y: float = c.dome.y
		var dome := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r; sm.height = r * 2; sm.is_hemisphere = true; sm.radial_segments = 32; sm.rings = 12
		dome.mesh = sm
		dome.material_override = _glass_mat
		dome.position.y = y
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lid := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r + 0.03; cm.bottom_radius = r + 0.03; cm.height = 0.06; cm.radial_segments = 32
		lid.mesh = cm
		lid.material_override = _lid_mat
		lid.position.y = y - 0.02
		body.add_child(lid)
		body.add_child(dome)
	if RigDriver.available(character.id):
		rig = RigDriver.new(character.id, vehicle.id, character.seated, RigDriver.CUT.get(character.id, 0.42))
		driver = rig
	else:
		driver = Models.model_node(character.id, {height = character.seated})
	if driver != null:
		# a pivot at the seat, so the driver turns and leans from the hips
		driver_pivot = Node3D.new()
		driver_pivot.position = c.seat
		if c.has("driver_scale"): driver.scale = Vector3.ONE * c.driver_scale
		driver_pivot.add_child(driver)
		body.add_child(driver_pivot)

	# soft contact shadow under the racer (real shadows come from the sun)
	var sh := Decal.new()
	sh.texture_albedo = _shadow_tex
	sh.size = Vector3(3.0, 0.9, 3.6)
	# the shadow lands on the road only: on the racer's own body it showed as a black blob on the back
	sh.cull_mask = 0xFFFFF & ~(1 << RACER_LAYER)
	sh.position.y = 0.0
	sh.modulate = Color(1, 1, 1, 0.8)
	sh.upper_fade = 0.5
	sh.lower_fade = 0.5
	root.add_child(sh)

	spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mat.albedo_texture = _spark_tex
	for p in c.sparks:
		var s := Sprite3D.new()
		s.texture = _spark_tex
		s.pixel_size = 0.018
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.transparent = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.modulate = Color(2, 2, 2)
		s.position = Vector3(p.x, 0.25, p.y)
		s.visible = false
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(s)
		sparks.append(s)
		wheel_pts.append(p)
		_skid_last.append(Vector3.INF)
		spray.append(_make_spray(Vector3(p.x, 0.2, p.y)))
		smoke.append(_make_smoke(Vector3(p.x, 0.15, p.y)))

	flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0; cone.bottom_radius = 0.2; cone.height = 1.4; cone.radial_segments = 12
	flame.mesh = cone
	flame.material_override = _flame_mat
	flame.rotation.x = -PI / 2 # tip points backwards (-z)
	var exhaust_at: Vector3 = engine_part.get_meta("nozzle", c.exhaust)
	flame.position = exhaust_at + Vector3(0, 0, -0.6)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visible = false
	body.add_child(flame)
	flame_light = OmniLight3D.new()
	flame_light.light_color = Color("#ffa040")
	flame_light.light_energy = 2.5
	flame_light.omni_range = 5.0
	flame_light.position = exhaust_at + Vector3(0, 0.3, -0.8)
	flame_light.visible = false
	body.add_child(flame_light)

	# the rocket blast: a white-hot core inside the colored cone, rolling fire and a smoke trail
	flame_core = MeshInstance3D.new()
	var core := CylinderMesh.new()
	core.top_radius = 0.0; core.bottom_radius = 0.1; core.height = 0.9; core.radial_segments = 10
	flame_core.mesh = core
	var core_mat := _flame_mat.duplicate() as StandardMaterial3D
	core_mat.albedo_color = Color(1.0, 0.93, 0.6, 0.95)
	core_mat.emission = Color(1.0, 0.85, 0.4)
	core_mat.emission_energy_multiplier = 1.5
	flame_core.material_override = core_mat
	flame_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame_core.visible = false
	body.add_child(flame_core)
	plume = _make_plume()
	exhaust_smoke = _make_exhaust_smoke()

	# (the strapped-on rocket model is no longer shown on boosts: from behind it read as a big black ball;
	#  the flame now comes straight out of the engine you picked)
	if false and Models.has("rocket"):
		rocket = Node3D.new()
		var rm := Models.model_node("rocket", {height = 1.8, floor = false})
		rm.rotation.x = PI / 2 # nose forward
		rocket.add_child(rm)
		rocket.position = c.exhaust + Vector3(0, 0.75, 0.3)
		rocket.visible = false
		body.add_child(rocket)
		flame.position = rocket.position + Vector3(0, 0, -0.9 - 0.6)
		flame.scale = Vector3(0.6, 0.85, 0.6)
	flame_core.rotation.x = -PI / 2
	_place_blast()

	shield = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 2.0; sp.height = 4.0
	shield.mesh = sp
	shield.material_override = _shield_mat
	shield.position.y = 0.9
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.visible = false
	root.add_child(shield)
	if Models.has("shield"):
		emblem = Models.model_node("shield", {height = 0.7, floor = false})
		emblem.position.y = 1.5
		shield.add_child(emblem)

	_tag_racer_layer()
	if player_index >= 0:
		# everyone else sees your full bubble; from your own camera it is a faint shimmer so you can still see the road
		for n in [shield] + shield.find_children("*", "VisualInstance3D", true, false):
			(n as VisualInstance3D).layers = 1 << (TAG_LAYER_BASE + player_index)
		own_shield = MeshInstance3D.new()
		var osm := SphereMesh.new()
		osm.radius = 2.0; osm.height = 4.0
		own_shield.mesh = osm
		var om := _shield_mat.duplicate() as StandardMaterial3D
		om.albedo_color = Color(1.0, 0.85, 0.4, 0.03)
		om.emission_energy_multiplier = 0.15
		om.rim = 0.6
		own_shield.material_override = om
		own_shield.position.y = 0.9
		own_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		own_shield.layers = 1 << (OWN_LAYER_BASE + player_index)
		own_shield.visible = false
		root.add_child(own_shield)
		tag = Label3D.new()
		tag.text = "P%d" % (player_index + 1)
		tag.font = load("res://fonts/LilitaOne-Regular.ttf")
		tag.font_size = 72
		tag.outline_size = 18
		tag.modulate = Color.WHITE
		tag.outline_modulate = Roster.PLAYER_COLORS[player_index]
		# a fixed size on screen: readable far away, never a giant label when the racer is right in front of you
		tag.pixel_size = 0.0011
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = true
		tag.position.y = 2.9
		tag.layers = 1 << (TAG_LAYER_BASE + player_index)
		root.add_child(tag)

func _tag_racer_layer() -> void:
	for n in body.find_children("*", "VisualInstance3D", true, false):
		if n is GeometryInstance3D: (n as VisualInstance3D).layers = 1 << RACER_LAYER

var _see_through := 0.0
var _trail: Node3D = null
var _trail_id = null

func _make_trail(id: String) -> Node3D:
	var n: Node3D
	match id:
		"weed":
			n = Items._weed_node()
			n.scale = Vector3.ONE * 0.6
		"eggs":
			n = Node3D.new()
			var egg := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.32; sm.height = 0.85
			egg.mesh = sm
			egg.material_override = TrackBuilder.lit(Color("#f3ead2"))
			egg.position.y = 0.42
			n.add_child(egg)
		_:
			n = Node3D.new()
			var blob := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.7; cm.bottom_radius = 0.7; cm.height = 0.12
			blob.mesh = cm
			blob.material_override = TrackBuilder.lit(Color("#2a1840"), {roughness = 0.05, metallic = 0.5})
			blob.position.y = 0.4
			n.add_child(blob)
	return n

# the fire and smoke sit right behind the flame's nozzle (the rocket's tail when it shows, else the exhaust)
func _place_blast() -> void:
	var nozzle: Vector3 = flame.position + Vector3(0, 0, 0.7 * flame.scale.y)
	_nozzle = nozzle
	flame_core.position = nozzle + Vector3(0, 0, -0.45)
	plume.position = nozzle
	exhaust_smoke.position = nozzle + Vector3(0, 0, -1.2)

func _fire_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 0.8, 1.0])
	# linear HDR colors: the scene's filmic tone mapping would otherwise wash the fire out to pale yellow
	# the fire cools into light, see-through smoke (a dark tail read as black balls on screen)
	g.colors = PackedColorArray([Color(3.0, 1.5, 0.35, 0.9), Color(2.6, 0.6, 0.05, 0.8), Color(1.5, 0.3, 0.05, 0.5),
		Color(0.55, 0.48, 0.46, 0.16), Color(0.5, 0.48, 0.5, 0.0)])
	return g

func _make_plume() -> CPUParticles3D:
	var e := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var fire_mat := _smoke_mat.duplicate() as StandardMaterial3D # normal blending keeps the fire orange, not a white blob
	q.material = fire_mat
	e.mesh = q
	e.amount = 40
	e.lifetime = 0.45
	e.local_coords = false
	e.emitting = false
	e.direction = Vector3(0, 0.05, -1)
	e.spread = 7
	e.initial_velocity_min = 9.0
	e.initial_velocity_max = 15.0
	e.gravity = Vector3(0, 1.5, 0)
	e.damping_min = 3.0
	e.damping_max = 5.0
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.12
	e.scale_amount_min = 0.7
	e.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.45)); sc.add_point(Vector2(0.4, 1.3)); sc.add_point(Vector2(1, 2.0))
	e.scale_amount_curve = sc
	e.color_ramp = _fire_ramp()
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(e)
	return e

func _make_exhaust_smoke() -> CPUParticles3D:
	var e := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	q.material = _smoke_mat
	e.mesh = q
	e.amount = 36
	e.lifetime = 1.1
	e.local_coords = false
	e.emitting = false
	e.direction = Vector3(0, 0.2, -1)
	e.spread = 14
	e.initial_velocity_min = 2.5
	e.initial_velocity_max = 4.5
	e.gravity = Vector3(0, 1.2, 0)
	e.damping_min = 1.5
	e.damping_max = 2.5
	e.scale_amount_min = 0.8
	e.scale_amount_max = 1.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(1, 2.6))
	e.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0.7, 0.68, 0.7, 0.0), Color(0.7, 0.68, 0.7, 0.0), Color(0.66, 0.65, 0.7, 0.14), Color(0.6, 0.6, 0.66, 0.0)])
	e.color_ramp = g
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(e)
	return e

func _make_spray(at: Vector3) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	q.material = _spray_mat
	e.mesh = q
	e.amount = 16
	e.lifetime = 0.32
	e.local_coords = false
	e.emitting = false
	e.position = at
	e.direction = Vector3(0, 0.9, -1)
	e.spread = 40
	e.initial_velocity_min = 3.0
	e.initial_velocity_max = 7.0
	e.gravity = Vector3(0, -16, 0)
	e.scale_amount_min = 0.6
	e.scale_amount_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1)); sc.add_point(Vector2(1, 0.2))
	e.scale_amount_curve = sc
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(e)
	return e

func _make_smoke(at: Vector3) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.material = _smoke_mat
	e.mesh = q
	e.amount = 10
	e.lifetime = 0.8
	e.local_coords = false
	e.emitting = false
	e.position = at
	e.direction = Vector3(0, 1, -0.6)
	e.spread = 30
	e.initial_velocity_min = 0.6
	e.initial_velocity_max = 1.6
	e.gravity = Vector3(0, 0.8, 0)
	e.scale_amount_min = 0.7
	e.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35)); sc.add_point(Vector2(1, 1.8))
	e.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.93, 0.93, 0.96, 0.3))
	g.set_color(1, Color(0.85, 0.85, 0.9, 0.0))
	e.color_ramp = g
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(e)
	return e

# Dark rubber marks left on the road while drifting. One shared pool for every racer, oldest marks reused first.
static func _skid_pool(parent: Node) -> MultiMeshInstance3D:
	if _skids != null and is_instance_valid(_skids) and _skids.is_inside_tree(): return _skids
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := PlaneMesh.new()
	q.size = Vector2(0.26, 0.62)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 1)
	q.material = m
	mm.mesh = q
	mm.instance_count = SKID_COUNT
	for i in SKID_COUNT:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -1000, 0)))
		mm.set_instance_color(i, Color(0.05, 0.04, 0.05, 0.0))
	_skids = MultiMeshInstance3D.new()
	_skids.multimesh = mm
	_skids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skids.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	parent.add_child(_skids)
	_skid_next = 0
	return _skids

func _drift_fx(k: Kart) -> void:
	var on_road := k.y < 0.12 and k.drifting
	var tier := k.drift_tier()
	var col: Color = Kart.DRIFT_TIERS[tier].color if tier > 0 else Color(1.0, 0.92, 0.6)
	for i in spray.size():
		var e := spray[i]
		e.emitting = on_road
		if on_road:
			e.color = Color(col.r * 1.35, col.g * 1.35, col.b * 1.35) # strong, readable tier colors (more washed them out to white)
			e.initial_velocity_max = 5.0 + tier * 2.0
			e.scale_amount_max = 1.0 + tier * 0.35
		smoke[i].emitting = on_road and not k.offroad
	if not root.is_inside_tree(): return
	if not on_road:
		for i in _skid_last.size(): _skid_last[i] = Vector3.INF
		return
	var pool := _skid_pool(root.get_parent())
	for i in wheel_pts.size():
		var p: Vector2 = wheel_pts[i]
		var w: Vector3 = body.global_transform * Vector3(p.x, 0.0, p.y)
		w.y = k.ground_y + 0.035
		var last: Vector3 = _skid_last[i]
		if last == Vector3.INF or w.distance_to(last) > 4.0:
			_skid_last[i] = w
			continue
		var seg := w - last
		var dist := Vector2(seg.x, seg.z).length()
		if dist < 0.45: continue
		# one stretched strip from the last mark to here, so the line stays unbroken at any frame rate
		var yaw := atan2(seg.x, seg.z)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(seg.y, dist)) * Basis.from_scale(Vector3(1, 1, (dist + 0.08) / 0.62))
		pool.multimesh.set_instance_transform(_skid_next, Transform3D(b, (w + last) * 0.5))
		pool.multimesh.set_instance_color(_skid_next, Color(0.05, 0.04, 0.06, 0.55 if not k.offroad else 0.3))
		_skid_next = (_skid_next + 1) % SKID_COUNT
		_skid_last[i] = w

# Each engine has its own boost flame color.
func set_flame(color: Color) -> void:
	var m := _flame_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(color, 0.8)
	m.emission = color
	m.emission_energy_multiplier = 1.4
	flame.material_override = m
	flame_light.light_color = color

func set_shadows(on: bool) -> void:
	for n in body.find_children("*", "GeometryInstance3D", true, false):
		if n is MeshInstance3D and n != flame and n != shield:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Something just happened to this racer (the kart's events, passed on by the game before they're cleared).
func react(e: String) -> void:
	if _done:
		return # after the finish line the driver just celebrates (or not); bumps and hits don't interrupt it
	if e == "boost": _kick_in = 1.0
	elif e == "land": _land = 1.0
	elif e == "hopland": _land = max(_land, 0.4)
	elif e in ["slip", "stomp", "lassoed", "swapped"] or e.begins_with("hit:"): _whoa_in = 1.0
	elif e == "bonk": _whoa_in = max(_whoa_in, 0.45) # walls get scraped a lot: a jolt and half-raised arms
	elif e == "bump": _whoa_in = max(_whoa_in, 0.15) # a bump only jolts the head; it happens a lot in a pack
	elif e in ["use:oil", "use:eggs"]: _throw = 0.5; _toss_back = true # dropped behind: a toss over the shoulder
	elif (e.begins_with("use:") and not e in ["use:shield", "use:ghost"]) or e in ["lasso", "swap"]:
		_throw = 0.5; _toss_back = false

static var race_clock := 0.0 # the race clock (negative during the countdown), set by the game each frame
var _kick := 0.0
var _kick_in := 0.0
var _land := 0.0
var _whoa := 0.0
var _whoa_in := 0.0
var _throw := 0.0
var _toss_back := false
var _slump := 0.0
var _party := 0.0
var _done := false
var _react_cd := 0.0     # one shared cooldown for cheers and slumps
var _pending_place := 0  # a place change has to hold for a moment before anyone reacts to it
var _pending_time := 0.0
var _big_cheer := false
var _was_counting := false
var _body_k := 0.0

const CHEER_LEN := 1.1
const SLUMP_LEN := 1.4

func _animate_driver(k: Kart, dt: float, time: float) -> void:
	if driver_pivot == null: return
	_done = k.finished
	# place reactions: a cheer when you pass someone (a big two-armed one for taking the lead), slumped shoulders
	# when someone passes you. Not in the opening scramble, only once the new place has held for a moment
	# (two karts side by side swap places constantly), and only now and then: one shared cooldown.
	_react_cd = max(0.0, _react_cd - dt)
	var racing: bool = not k.finished and abs(k.speed) > 6.0 and race_clock > 4.0
	if _last_place == 0: _last_place = k.place
	if k.place != _last_place:
		if k.place != _pending_place:
			_pending_place = k.place
			_pending_time = 0.0
		_pending_time += dt
		if _pending_time >= 0.6:
			if racing and _react_cd <= 0 and _whoa <= 0.3:
				if k.place < _last_place:
					_cheer = CHEER_LEN; _slump = 0.0; _big_cheer = k.place == 1; voice_cue = "pass"
				else:
					_slump = SLUMP_LEN; _cheer = 0.0; voice_cue = "drop"
				_react_cd = 6.0
			_last_place = k.place
	else:
		_pending_place = 0
	if k.spin_time > 0.2 or k.stun_time > 0.2: _whoa_in = max(_whoa_in, 0.6)
	# podium finishers celebrate; everyone else gives a little wave at the finish
	_party += ((1.0 if k.finished and k.place <= 3 else (0.35 if k.finished else 0.0)) - _party) * min(1.0, 3.0 * dt)
	# the countdown: crouched forward, rocking with the revs; GO shoves everyone back into the seat
	var counting := race_clock < 0.0
	if _was_counting and not counting: _kick_in = 1.0
	_was_counting = counting
	var ready: float = 1.0 if counting and race_clock > -3.5 else 0.0
	# reactions snap toward their target over a few frames, never in a single frame
	_whoa = move_toward(_whoa, _whoa_in, dt * 12.0) if _whoa_in > _whoa else _whoa
	_whoa_in = 0.0 if _whoa >= _whoa_in - 0.001 else _whoa_in
	_kick = move_toward(_kick, _kick_in, dt * 10.0) if _kick_in > _kick else _kick
	_kick_in = 0.0 if _kick >= _kick_in - 0.001 else _kick_in
	_cheer = max(0.0, _cheer - dt)
	_whoa = max(0.0, _whoa - dt * 1.4)
	_kick = max(0.0, _kick - dt * 2.5)
	_land = max(0.0, _land - dt * 4.0)
	_throw = max(0.0, _throw - dt)
	_slump = max(0.0, _slump - dt)
	var slump_f: float = clampf(_slump / 0.3, 0.0, 1.0) * clampf((SLUMP_LEN - _slump) / 0.15, 0.0, 1.0) if _slump > 0 else 0.0
	var cheer_f: float = clampf(_cheer / 0.2, 0.0, 1.0) * clampf((CHEER_LEN - _cheer) / 0.1, 0.0, 1.0) if _cheer > 0 else 0.0
	# glance at whoever is right alongside (Kart.glance is set by the game each frame), otherwise look ahead.
	# In a drift, look into the corner. In the countdown, size up the racer next to you.
	var want: float = k.glance
	if k.drifting: want = k.drift_dir * -0.15
	if ready > 0: want = sin(time * 0.9 + k.x) * 0.3
	want = clampf(want, -0.3, 0.3) # small turns: big swivels looked odd on a seated model
	_glance += (want - _glance) * min(1.0, 5.0 * dt)
	var speed_f: float = clampf(abs(k.speed) / 25.0, 0.0, 1.0)
	var r := Vector3.ZERO
	r.y = _glance
	# lean into the turn (into the slide in a drift), lean forward when boosting
	r.z = k.steer_vis * 0.16 * speed_f
	r.x = (-0.1 if k.boost_time > 0 else 0.0) + clampf(-k.vy * 0.03, -0.12, 0.12)
	var pos := Vector3.ZERO
	# engine shake, a squat on landing, rocking with the revs on the start line
	pos.y = sin(time * 31.0 + k.x) * 0.012 * speed_f - 0.09 * sin(_land * PI)
	pos.y += ready * (0.025 * sin(time * 14.0) if k.gas_in > 0.5 else 0.0)
	if cheer_f > 0:
		# a bounce and a wiggle: "got 'em!"
		var c := 1.0 - _cheer / CHEER_LEN
		pos.y += abs(sin(c * PI * 4)) * 0.08 * cheer_f
		r.z += sin(c * PI * 5) * 0.12 * cheer_f
	if _party > 0.01: pos.y += abs(sin(time * 6.0)) * 0.06 * _party
	if not driver_pivot.has_meta("seat_y"): driver_pivot.set_meta("seat_y", driver_pivot.position.y)
	_body_k = 1.0
	if rig != null:
		# the skeleton does the leaning, looking, steering and reactions; the whole body still bounces with
		# hops, landings and cheers, and rocks back when hit
		rig.pose(k, dt, time, {glance = _glance, cheer = cheer_f, big = _big_cheer, whoa = clampf(_whoa, 0.0, 1.0),
			throw = _throw, back = _toss_back, kick = _kick, slump = slump_f, celebrate = _party, ready = ready})
		r.y = 0.0
		r.z *= 0.5
		r.x += 0.1 * _whoa
		_body_k = rig.body_k # small-armed racers (Chicken, Alien) also react with the whole body
	if _body_k > 0:
		# no skeleton (the Ghost), or arms too small to read: the whole body does the reacting
		r.y += (sin(time * 22.0) * 0.3 * _whoa + sin(time * 7.0) * 0.2 * slump_f) * _body_k
		var own := 1.0 if rig == null else 0.3 # a rigged spine already leans; don't fold the racer in half
		r.x += (0.2 * _whoa - 0.22 * _kick + 0.25 * slump_f * own + 0.12 * ready * own) * _body_k
		r.z += sin(time * 13.0) * 0.15 * _whoa * _body_k
		pos.y += (0.14 * _whoa * abs(sin(time * 9.0)) - 0.08 * slump_f + 0.1 * cheer_f * abs(sin(time * 14.0))) * _body_k
		if _throw > 0: r.y += sin((1.0 - _throw / 0.5) * PI) * -0.35 * _body_k # a twist as it flings the item
	driver_pivot.rotation = r
	driver_pivot.position.y = float(driver_pivot.get_meta("seat_y")) + pos.y

# the podium: arms up and pumping (or a happy bob for the Ghost)
func celebrate(dt: float, time: float, amount: float) -> void:
	if rig != null:
		rig.pose({}, dt, time, {celebrate = amount})
	elif driver_pivot != null:
		driver_pivot.rotation = Vector3(-0.15 * amount, sin(time * 4.0) * 0.4 * amount, sin(time * 6.0) * 0.12 * amount)

# a resting pose for the lobby showroom: no effects, wheels still
func pose() -> void:
	body.rotation = Vector3.ZERO
	if rig != null: rig.pose({}, 0.0, 0.0)
	for s in sparks: s.visible = false

# Two scalloped bat wings (dark violet skin, glowing purple rim) that fold out from the sides of the ride.
func _make_wings() -> Node3D:
	var holder := Node3D.new()
	holder.position.y = 1.3
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#2a1840")
	skin.roughness = 0.6
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.emission_enabled = true
	skin.emission = Color("#5a2a9a")
	skin.emission_energy_multiplier = 0.6
	var rim := StandardMaterial3D.new()
	rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.albedo_color = Color(0.85, 0.55, 1.0)
	# outline of one wing: leading edge out to the tip, then the scalloped trailing edge back to the body
	var outline := [Vector2(0, 0.5), Vector2(1.4, 0.9), Vector2(2.6, 0.7), Vector2(3.4, 0.1), Vector2(2.7, -0.9),
		Vector2(2.1, -0.4), Vector2(1.5, -1.2), Vector2(0.9, -0.6), Vector2(0.3, -1.0), Vector2(0, -0.6)]
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position.x = 0.7 * side
		holder.add_child(pivot)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for i in range(1, outline.size() - 1):
			for v in [outline[0], outline[i], outline[i + 1]]:
				st.add_vertex(Vector3(v.x * side, 0, v.y))
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = skin
		pivot.add_child(m)
		# finger bones along the wing
		for tip in [outline[3], outline[4], outline[6], outline[8]]:
			var bone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			var ln: float = (tip as Vector2).length()
			cm.top_radius = 0.04; cm.bottom_radius = 0.07; cm.height = ln
			bone.mesh = cm
			bone.material_override = rim
			var dir := Vector3(tip.x * side, 0, tip.y).normalized()
			bone.position = dir * ln / 2 + Vector3(0, 0.03, 0)
			bone.basis = Basis(Quaternion(Vector3.UP, dir))
			pivot.add_child(bone)
		pivot.set_meta("side", side)
	holder.visible = false
	root.add_child(holder)
	return holder

func _sync_wings(k: Kart, dt: float, time: float) -> void:
	var want := 1.0 if k.glide else 0.0
	if want > 0 and wings == null: wings = _make_wings()
	if wings == null: return
	_wing_open = move_toward(_wing_open, want, dt * (5.0 if want > 0 else 3.0))
	wings.visible = _wing_open > 0.01
	if not wings.visible: return
	for pivot in wings.get_children():
		var side: float = pivot.get_meta("side")
		pivot.scale = Vector3(max(0.05, _wing_open), 1, 1)
		# a slow flap, plus a tilt into the turn when you steer
		pivot.rotation.z = side * (sin(time * 7.0) * 0.22 * _wing_open + 0.15) - k.steer_in * 0.25

func sync(k: Kart, dt: float, time: float) -> void:
	_sync_wings(k, dt, time)
	for w in wheel_spinners: (w as Node3D).rotation.x += k.speed * dt / 0.5
	for w in wheel_steerers: (w as Node3D).rotation.y = -k.wheel_vis
	_animate_driver(k, dt, time)
	var st := k.stats
	var bob: float = st.hover + sin(time * 3 + k.x) * 0.12 if st.hover > 0 else 0.0
	var r := _rot
	r.x += (k.pitch - r.x) * min(1.0, 10 * dt)
	r.z += (k.roll - r.z) * min(1.0, 10 * dt)
	r.y = k.heading
	_rot = r
	root.rotation_order = EULER_ORDER_YXZ
	root.transform = k.vis_xf * Transform3D(Basis.from_euler(r, EULER_ORDER_YXZ), Vector3(k.x, k.ground_y + k.y + bob, k.z))
	body.rotation_order = EULER_ORDER_YXZ
	var br := Vector3.ZERO
	br.y = k.slip + k.spin_time * PI * 4
	br.z = k.steer_vis * st.lean * min(1.0, abs(k.speed) / 10.0)
	br.x = -clampf(k.vy * 0.02, -0.06, 0.06)
	body.rotation = br
	var sq := min(1.0, k.squash_time / 0.3) if k.squash_time > 0 else 0.0
	body.scale = Vector3(1 + 0.45 * sq, 1 - 0.7 * sq, 1 + 0.45 * sq)
	# the hop: a quick stretch on takeoff, like a spring
	if sq == 0.0 and k.hop_time < 0.12:
		var hs: float = sin(k.hop_time / 0.12 * PI) * 0.1
		body.scale = Vector3(1 - hs * 0.5, 1 + hs, 1 - hs * 0.5)
	if spin != null: spin.rotation.y += dt * 4
	var tier := k.drift_tier()
	var show_sparks := k.drifting and k.y < 0.5
	for s in sparks:
		s.visible = show_sparks
		if show_sparks:
			var col: Color = Kart.DRIFT_TIERS[tier].color
			s.modulate = Color(col.r * 1.4, col.g * 1.4, col.b * 1.4)
			var sc := (0.9 + tier * 0.3 if tier > 0 else 0.35) * (0.75 + randf() * 0.5)
			s.scale = Vector3.ONE * sc
	_drift_fx(k)
	var boosting: bool = k.boost_time > 0
	if boosting and not _was_boosting: _ignite = 0.35
	_was_boosting = boosting
	_ignite = max(0.0, _ignite - dt)
	flame.visible = boosting
	flame_core.visible = boosting
	flame_light.visible = boosting
	plume.emitting = boosting
	exhaust_smoke.emitting = boosting and k.y < 2.0
	if boosting:
		# a roaring, flickering blast; extra long and bright for the first moment (the "whoomph")
		var kick: float = 1.0 + 0.8 * (_ignite / 0.35)
		var base := 0.85 if rocket != null else 1.0
		var fl := 0.85 + randf() * 0.3
		flame.scale.y = base * fl * kick * 1.25
		flame_core.scale = Vector3(1, (0.8 + randf() * 0.4) * kick, 1)
		# grow backwards from the nozzle, never forwards into the ride
		flame.position = _nozzle + Vector3(0, 0, -0.7 * flame.scale.y)
		flame_core.position = _nozzle + Vector3(0, 0, -0.45 * flame_core.scale.y)
		flame_light.light_energy = (1.0 + randf() * 0.6) * kick
		flame_light.omni_range = 5.0 + 2.0 * kick
	if rocket != null: rocket.visible = boosting
	shield.visible = k.shield_time > 0
	if own_shield != null: own_shield.visible = shield.visible
	if shield.visible:
		_shield_mat.albedo_color.a = 0.1 + sin(time * 10) * 0.04
		if emblem != null: emblem.rotation.y = time * 2.5
	# blink while in ghost mode after a rescue; the Ghost Mode item makes you see-through instead
	body.visible = not (k.ghost_time > 0 and k.ghostly_time <= 0) or int(floor(time * 12)) % 2 == 0
	var see_through: float = 0.6 + sin(time * 6) * 0.1 if k.ghostly_time > 0 else 0.0
	if see_through != _see_through:
		_see_through = see_through
		for n in body.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).transparency = see_through
	# an item held behind you as a guard
	var want_trail = k.item if k.item_held else null
	if want_trail != _trail_id:
		if _trail != null: _trail.queue_free()
		_trail = null
		_trail_id = want_trail
		if want_trail != null:
			_trail = _make_trail(want_trail)
			root.add_child(_trail)
	if _trail != null:
		_trail.position = Vector3(0, 0.1 + sin(time * 8) * 0.08, -2.2)
	# Frankie's Bolt: big and crackling
	var big: float = 1.35 if k.bolt_time > 0 else 1.0
	root.scale = root.scale.lerp(Vector3.ONE * big, min(1.0, 8 * dt))
