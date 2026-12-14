# A little stage in its own 3D world: a racer in their ride on a turntable, lit like a showroom.
# The lobby gives each player one, so every choice (racer, ride, engine, wheels, paint) shows up right away.
# Also used by the automated tests to render garage pictures and the engine/wheel icons.
class_name Showroom
extends SubViewport

var cam := Camera3D.new()
var stage := Node3D.new()
var turntable := Node3D.new()
var model: RacerModel = null
var spin := 0.0
var spin_speed := 0.55
var model_key := ""
var accent := Color.WHITE
var _ring_mat: StandardMaterial3D

func _init(px := Vector2i(640, 400), bg := Color(0, 0, 0, 0)) -> void:
	size = px
	own_world_3d = true
	transparent_bg = bg.a < 0.01
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR if bg.a > 0.01 else Environment.BG_CLEAR_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9d4ff")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	cam.environment = env
	cam.fov = 30
	add_child(cam)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.look_at_from_position(Vector3(3, 6, 5), Vector3.ZERO, Vector3.UP)
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.7
	rim.light_color = Color("#9fb8ff")
	rim.look_at_from_position(Vector3(-4, 3, -5), Vector3.ZERO, Vector3.UP)
	add_child(rim)
	add_child(stage)
	# the turntable: a dark disc with a glowing edge in the player's color
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.35; cm.bottom_radius = 2.45; cm.height = 0.16; cm.radial_segments = 48
	disc.mesh = cm
	disc.material_override = TrackBuilder.lit(Color("#231a38"), {roughness = 0.35, metallic = 0.3})
	disc.position.y = -0.08
	stage.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.36; tm.outer_radius = 2.48; tm.rings = 48
	ring.mesh = tm
	_ring_mat = TrackBuilder.lit(Color.WHITE, {emission = Color.WHITE, energy = 1.6})
	ring.material_override = _ring_mat
	ring.position.y = -0.02
	stage.add_child(ring)
	stage.add_child(turntable)
	frame(Vector3(0, 0.75, 0), 6.6, 0.32)

# point the camera at the middle of the ride from a little above
func frame(target: Vector3, dist: float, pitch: float, yaw := 0.0) -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.look_at_from_position(target + dir * dist, target, Vector3.UP)

# frame the whole turntable for a picture of this shape (wide pictures need the camera less far back)
func fit(aspect: float) -> void:
	var dist: float = 6.9 if aspect >= 1.5 else 6.9 * 1.5 / max(aspect, 0.6)
	frame(Vector3(0, 0.3, 0), dist, 0.3)

func set_accent(c: Color) -> void:
	accent = c
	_ring_mat.albedo_color = c
	_ring_mat.emission = c

# show this racer + ride + parts; rebuilt only when something changed
func show_ride(character: Dictionary, vehicle: Dictionary, look: Dictionary) -> void:
	var key := str(character.id) + "|" + str(vehicle.id) + "|" + str(look)
	if key == model_key: return
	model_key = key
	if model != null: model.root.queue_free()
	model = RacerModel.new(character, vehicle, -1, look)
	turntable.add_child(model.root)
	model.pose()

func pulse() -> void:
	# a quick hop when something changes, so the eye goes to it
	if model != null: model.root.set_meta("hop", 0.25)

func _process(dt: float) -> void:
	spin += dt * spin_speed
	turntable.rotation.y = spin
	if model != null:
		var h: float = model.root.get_meta("hop", 0.0)
		if h > 0:
			h = max(0.0, h - dt)
			model.root.set_meta("hop", h)
			model.root.position.y = sin((0.25 - h) / 0.25 * PI) * 0.35
		else:
			model.root.position.y = 0.0
