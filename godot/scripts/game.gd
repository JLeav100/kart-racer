# Leavitt Lanes: game setup, lobby, race loop, split screen, HUD, results (port of src/main.js).
extends Node

const STEP := 1.0 / 120.0
const MAX_PLAYERS := 4
const MAX_RACERS := 8

var input := InputDevices.new()
var sfx: Sfx
var world: Node3D
var track: Track
var builder: TrackBuilder
var fx: TrackFX
var pads: Items.BoostPads
var boxes: Items.ItemBoxes
var items: Items

var slots: Array = [null, null, null, null]
var cpu_count := 4
var karts: Array = []
var humans: Array = []
var order: Array = []
var lobby_karts: Array = [null, null, null, null]
var state := "lobby"
var time := 0.0
var acc := 0.0
var paused := false
var race_time := 0.0
var last_count := 4
var finish_order: Array = []
var end_timer := 0.0
var results_time := 0.0
var start_timer := 3.0
var final_lap_music := false
var quality := 2 # 2 = best, 1 = faster (for older computers)

# views
var view_root: Control
var views: Array = [] # [{container, viewport, camera, env, cam state}]
var hud_root: Control
var huds: Array = []
var overview: MiniMap
var ui: CanvasLayer
var lobby_ui: Control
var lobby_sig := ""
var pause_ui: Control
var results_ui: Control
var loading_ui: Control
var base_env: Environment
var test := {}

# ======================= setup =======================
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			test[kv[0]] = kv[1] if kv.size() > 1 else "1"
	randomize()
	if test.has("seed"): seed(int(test.seed))
	quality = int(test.get("quality", "2"))
	sfx = Sfx.new()
	add_child(sfx)
	_build_ui_shell()
	await get_tree().process_frame
	await get_tree().process_frame
	_build_world()
	_build_views()
	loading_ui.queue_free()
	enter_lobby()
	if test.has("auto"): _run_autotest()

func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	track = Track.new(Creakwood.definition())
	builder = TrackBuilder.new(track, world)
	builder.build()
	Creakwood.decorate(builder)
	var pieces := Creakwood.set_pieces(builder)
	fx = TrackFX.new(track, world, pieces)
	pads = Items.BoostPads.new(track, world, builder)
	boxes = Items.ItemBoxes.new(track, world)
	items = Items.new(track, world, builder)
	base_env = _make_env()

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 mid_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }
void sky() {
	float y = EYEDIR.y;
	vec3 c;
	if (y >= 0.0) {
		c = mix(horizon_color, mid_color, smoothstep(0.0, 0.35, y));
		c = mix(c, top_color, smoothstep(0.3, 0.9, y));
		// a few twinkly stars up high
		vec3 cell = floor(EYEDIR * 220.0);
		float s = step(0.9975, hash(cell)) * smoothstep(0.25, 0.6, y);
		c += vec3(s) * (0.6 + 0.4 * sin(TIME * 2.0 + hash(cell) * 30.0));
	} else {
		c = mix(horizon_color * 0.6, ground_color, smoothstep(0.0, 0.2, -y));
	}
	COLOR = c;
}
"""

func _make_env() -> Environment:
	var th: Dictionary = track.def.theme
	var env := Environment.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("top_color", Color(th.sky[0]))
	sm.set_shader_parameter("mid_color", Color(th.sky[1]))
	sm.set_shader_parameter("horizon_color", Color(th.sky[2]))
	sm.set_shader_parameter("ground_color", Color(th.fog))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(th.skyLight)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.6)
	env.set_glow_level(4, 0.3)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(th.fog)
	env.fog_density = 0.85
	env.fog_depth_begin = th.fogNear
	env.fog_depth_end = th.fogFar
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	return env

func _build_views() -> void:
	view_root = Control.new()
	view_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_root)
	move_child(view_root, 0)
	for i in MAX_PLAYERS:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.world_3d = get_viewport().world_3d
		vp.audio_listener_enable_3d = false
		vp.positional_shadow_atlas_size = 2048
		c.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 68
		cam.near = 0.3
		cam.far = 600
		var env := base_env.duplicate()
		cam.environment = env
		cam.cull_mask = 0xFFFFF & ~(1 << (RacerModel.TAG_LAYER_BASE + i)) & ~(1 << 10)
		vp.add_child(cam)
		cam.current = true
		view_root.add_child(c)
		views.append({container = c, viewport = vp, camera = cam, env = env, yaw = 0.0, pos = Vector3.ZERO, fov = 68.0, ready = false})
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)
	move_child(hud_root, 1)
	get_viewport().size_changed.connect(_layout_views)
	_apply_quality()

func _apply_quality() -> void:
	var n: int = max(1, humans.size())
	for i in views.size():
		var vp: SubViewport = views[i].viewport
		var env: Environment = views[i].env
		vp.msaa_3d = Viewport.MSAA_4X if (n <= 2 and quality >= 2) else Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		env.ssao_enabled = quality >= 2 and n <= 2
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.5
		env.glow_enabled = quality >= 1
	builder.sun.directional_shadow_max_distance = 140.0 if n <= 2 else 90.0
	builder.sun.shadow_enabled = quality >= 1

func viewport_rects(n: int) -> Array:
	var S := get_viewport().get_visible_rect().size
	var W := S.x
	var H := S.y
	if n <= 1: return [Rect2(0, 0, W, H)]
	if n == 2: return [Rect2(0, 0, W, H / 2), Rect2(0, H / 2, W, H / 2)]
	var w := W / 2
	var h := H / 2
	return [Rect2(0, 0, w, h), Rect2(w, 0, w, h), Rect2(0, h, w, h), Rect2(w, h, w, h)]

func _layout_views() -> void:
	var n: int = 1 if state == "lobby" else humans.size()
	var rects := viewport_rects(n)
	for i in views.size():
		var v: Dictionary = views[i]
		var on := i < n
		v.container.visible = on
		v.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		if on:
			v.container.position = rects[i].position
			v.container.size = rects[i].size
	for i in huds.size():
		huds[i].position = rects[i].position
		huds[i].size = rects[i].size
	if overview != null:
		var r: Rect2 = rects[3]
		var h := r.size.y * 0.8
		var w: float = min(h * overview.aspect(), r.size.x * 0.9)
		h = w / overview.aspect()
		overview.size = Vector2(w, h)
		overview.position = r.position + (r.size - overview.size) / 2

# ======================= UI shell =======================
func _build_ui_shell() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	loading_ui = ColorRect.new()
	loading_ui.color = Color("#1b1530")
	loading_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := Hud.label("Loading Leavitt Lanes…", 48, Color("#ffb347"))
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_ui.add_child(l)
	ui.add_child(loading_ui)
	lobby_ui = Control.new()
	lobby_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	lobby_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(lobby_ui)
	pause_ui = _overlay()
	results_ui = _overlay()

func _overlay() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.04, 0.02, 0.08, 0.55)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	ui.add_child(c)
	return c

func _card(parent: Control, lines: Array, width := 0.0) -> VBoxContainer:
	for ch in parent.get_children(): ch.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	var sb := Hud.rounded(Color(0.11, 0.063, 0.18, 0.95), 24, Color("#ffb347"), 4)
	sb.content_margin_left = 48; sb.content_margin_right = 48; sb.content_margin_top = 24; sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	if width > 0: panel.custom_minimum_size.x = width
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	for ln in lines: vb.add_child(ln)
	return vb

func _em() -> float:
	var S := get_viewport().get_visible_rect().size
	return clampf(S.x * 0.016, 14, 30)

# a line of text with controller-button chips: parts like ["A", " ready · ", "B", " back"]
func _button_line(parts: Array, size: int, color := Color.WHITE) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	for p in parts:
		if Hud.BTN_COLORS.has(p):
			var chip := Hud.label(p, int(size * 0.85), Color("#2b1b00") if p == "Y" else Color.WHITE, true, 0)
			var sb := Hud.rounded(Hud.BTN_COLORS[p], 100)
			sb.content_margin_left = size * 0.35; sb.content_margin_right = size * 0.35
			chip.add_theme_stylebox_override("normal", sb)
			chip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			hb.add_child(chip)
		else:
			hb.add_child(Hud.label(p, size, color, false, 4))
	return hb

# ======================= LOBBY =======================
func enter_lobby() -> void:
	state = "lobby"
	paused = false
	for k in karts: k.model.root.queue_free()
	karts = []; humans = []; order = []
	for h in huds: h.queue_free()
	huds = []
	if overview != null:
		overview.queue_free()
		overview = null
	for s in slots:
		if s != null: s.ready = false
	start_timer = 3.0
	results_ui.visible = false
	pause_ui.visible = false
	lobby_ui.visible = true
	lobby_sig = ""
	sfx.stop_engines()
	sfx.set_paused(false)
	sfx.set_screens([])
	sfx.play_music("menu")
	fx.reset()
	items.reset()
	views[0].env.fog_depth_begin = track.def.theme.fogNear
	_apply_quality()
	_layout_views()
	for i in MAX_PLAYERS: refresh_lobby_kart(i)

func refresh_lobby_kart(i: int) -> void:
	var s = slots[i]
	var old = lobby_karts[i]
	if old != null and s != null and old.character == Roster.CHARACTERS[s.char] and old.vehicle == Roster.VEHICLES[s.veh]: return
	if old != null:
		old.model.root.queue_free()
		lobby_karts[i] = null
	if s == null: return
	var k := Kart.new({character = Roster.CHARACTERS[s.char], vehicle = Roster.VEHICLES[s.veh]})
	k.model = RacerModel.new(k.character, k.vehicle)
	k.place_on_grid(track, -6, (1.5 - i) * 3.6)
	world.add_child(k.model.root)
	k.model.sync(k, 0, time)
	lobby_karts[i] = k

func update_lobby(dt: float) -> void:
	for i in slots.size():
		if slots[i] != null and input.dropped(slots[i].device_id):
			slots[i] = null
			sfx.play("back")
			refresh_lobby_kart(i)
	var joined := 0
	for s in slots: if s != null: joined += 1
	for id in input.ids():
		var idx := -1
		for i in slots.size():
			if slots[i] != null and slots[i].device_id == id: idx = i
		if idx < 0:
			if input.pressed(id, "confirm"):
				var free := slots.find(null)
				if free >= 0:
					var used := {}
					for o in slots: if o != null: used[o.char] = true
					var ch := free % Roster.CHARACTERS.size()
					while used.has(ch): ch = (ch + 1) % Roster.CHARACTERS.size()
					slots[free] = {device_id = id, char = ch, veh = 0, assist = false, ready = false}
					joined += 1
					cpu_count = min(cpu_count, MAX_RACERS - joined)
					sfx.play("join")
					refresh_lobby_kart(free)
			continue
		var s: Dictionary = slots[idx]
		if input.pressed(id, "assist"):
			s.assist = not s.assist
			sfx.play("select")
		if input.pressed(id, "item"):
			cpu_count = (cpu_count + 1) % (MAX_RACERS - joined + 1)
			sfx.play("select")
		if input.pressed(id, "start"):
			for o in slots: if o != null: o.ready = true
			start_timer = 0
		if not s.ready:
			var step := -1 if input.pressed(id, "left") else (1 if input.pressed(id, "right") else 0)
			if step != 0:
				var taken := {}
				for o in slots: if o != null and o != s: taken[o.char] = true
				var c: int = s.char
				for n in Roster.CHARACTERS.size():
					c = posmod(c + step, Roster.CHARACTERS.size())
					if not taken.has(c): break
				s.char = c
				sfx.play("select")
			if input.pressed(id, "up"):
				s.veh = posmod(s.veh - 1, Roster.VEHICLES.size()); sfx.play("select")
			if input.pressed(id, "down"):
				s.veh = posmod(s.veh + 1, Roster.VEHICLES.size()); sfx.play("select")
			if input.pressed(id, "confirm"):
				s.ready = true; sfx.play("ready")
			elif input.pressed(id, "back"):
				slots[idx] = null; sfx.play("back")
		elif input.pressed(id, "back"):
			s.ready = false; sfx.play("back")
		refresh_lobby_kart(idx)

	var any := false
	var all_ready := true
	for s in slots:
		if s != null:
			any = true
			if not s.ready: all_ready = false
	all_ready = any and all_ready
	if all_ready:
		start_timer -= dt
		if start_timer <= 0:
			start_race()
			return
	else:
		start_timer = 3.0

	# lobby camera: in front of the start line, looking back at the racers
	var cam: Camera3D = views[0].camera
	var p := track.point_at(8, sin(time * 0.4) * 1.5)
	cam.position = Vector3(p.x, p.y + 2.4, p.z)
	var q := track.point_at(-6, 0)
	cam.look_at(Vector3(q.x, q.y - 0.2, q.z))
	cam.fov = 55
	_apply_ambience(0, null)
	fx.animate(dt, time, 0, [], [])
	for k in lobby_karts: if k != null: k.model.sync(k, dt, time)
	draw_lobby(all_ready)

func draw_lobby(all_ready: bool) -> void:
	var sig := str(slots) + str(cpu_count) + str(all_ready) + str(int(ceil(start_timer))) + str(get_viewport().get_visible_rect().size)
	for s in slots:
		if s != null: sig += input.label(s.device_id)
	if sig == lobby_sig: return
	lobby_sig = sig
	for ch in lobby_ui.get_children(): ch.queue_free()
	var em := _em()
	var S := get_viewport().get_visible_rect().size
	# dark fades at the top and bottom so text reads over the 3D scene
	for top in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.07, 0.04, 0.12, 0.88))
		g.set_color(1, Color(0.07, 0.04, 0.12, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		var tr := TextureRect.new()
		tr.texture = gt
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = Vector2(S.x, S.y * (0.32 if top else 0.55))
		tr.position = Vector2(0, 0 if top else S.y * 0.45)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lobby_ui.add_child(tr)
	var top_box := VBoxContainer.new()
	top_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_box.position = Vector2(0, S.y * 0.02)
	top_box.size = Vector2(S.x, S.y * 0.3)
	lobby_ui.add_child(top_box)
	var logo := TextureRect.new()
	logo.texture = load("res://icons/logo-large.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, S.y * 0.2)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_child(logo)
	var sub := Hud.label("Track: %s · %d laps" % [track.def.name, track.def.laps], int(em * 1.1), Color.WHITE, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_box.add_child(sub)

	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", int(em * 0.4))
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", int(S.x * 0.012))
	for i in MAX_PLAYERS: slot_row.add_child(_slot_panel(i, em, S))
	bottom.add_child(slot_row)
	if all_ready:
		var st := Hud.label("Starting in %d…" % int(ceil(start_timer)), int(em * 2), Color("#ffe27a"))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bottom.add_child(st)
	bottom.add_child(_button_line(["Computer racers: %d   (press " % cpu_count, "X", " to change)"], int(em)))
	bottom.add_child(_button_line(["Stick: pick racer and ride  ·  ", "A", " ready  ·  ", "B", " back  ·  Race starts when everyone is ready"], int(em * 0.8), Color(1, 1, 1, 0.85)))
	bottom.add_child(_button_line(["Driving: ", "A", "/RT gas  ·  ", "B", "/LT brake  ·  bumper = hop & drift  ·  ", "X", " use item  ·  Menu = pause  ·  F = full screen"], int(em * 0.7), Color(1, 1, 1, 0.8)))
	lobby_ui.add_child(bottom)
	bottom.size = Vector2(S.x * 0.94, 0)
	await get_tree().process_frame
	if is_instance_valid(bottom):
		bottom.position = Vector2(S.x * 0.03, S.y - bottom.size.y - S.y * 0.03)

func _slot_panel(i: int, em: float, S: Vector2) -> Control:
	var pc: Color = Roster.PLAYER_COLORS[i]
	var s = slots[i]
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, em * 8)
	var bg := Color(0.08, 0.05, 0.13, 0.85)
	if s != null and s.ready: bg = bg.lerp(pc, 0.35)
	var sb := Hud.rounded(bg, int(em), pc, int(max(3.0, em * 0.2)))
	sb.content_margin_left = em * 0.6; sb.content_margin_right = em * 0.6; sb.content_margin_top = em * 0.5; sb.content_margin_bottom = em * 0.5
	if s == null:
		sb.bg_color.a = 0.6
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", int(em * 0.25))
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(Hud.label("P%d" % (i + 1), int(em * 1.6), pc))
	if s != null:
		var dev := Hud.label("  " + input.label(s.device_id), int(em * 0.7), Color(1, 1, 1, 0.7), false, 0)
		head.add_child(dev)
	vb.add_child(head)
	if s == null:
		vb.add_child(_button_line(["Press ", "A", " to join"], int(em * 1.15)))
		var h := Hud.label("Keyboard: Space or Enter", int(em * 0.75), Color(1, 1, 1, 0.7), false, 0)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(h)
		return panel
	var c: Dictionary = Roster.CHARACTERS[s.char]
	var v: Dictionary = Roster.VEHICLES[s.veh]
	var pic_row := HBoxContainer.new()
	pic_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pic_row.add_theme_constant_override("separation", int(em * 0.4))
	var arrow_l := Hud.label("◀" if not s.ready else " ", int(em * 1.2), Color(1, 1, 1, 0.6))
	pic_row.add_child(arrow_l)
	var pic := TextureRect.new()
	pic.texture = Roster.portrait(c.id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(em * 3.6, em * 3.6)
	var clip := PanelContainer.new()
	var csb := Hud.rounded(Color(0.2, 0.15, 0.3, 1), int(em * 0.6))
	clip.add_theme_stylebox_override("panel", csb)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip.add_child(pic)
	pic_row.add_child(clip)
	var arrow_r := Hud.label("▶" if not s.ready else " ", int(em * 1.2), Color(1, 1, 1, 0.6))
	pic_row.add_child(arrow_r)
	vb.add_child(pic_row)
	var nm := Hud.label(c.name, int(em * 1.25))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	var vr := HBoxContainer.new()
	vr.alignment = BoxContainer.ALIGNMENT_CENTER
	var vic := TextureRect.new()
	vic.texture = Roster.portrait(v.id)
	vic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vic.custom_minimum_size = Vector2(em * 1.6, em * 1.6)
	vr.add_child(Hud.label("▲ " if not s.ready else "", int(em * 0.7), Color(1, 1, 1, 0.5)))
	vr.add_child(vic)
	vr.add_child(Hud.label(" " + v.name + (" ▼" if not s.ready else ""), int(em), Color.WHITE, false))
	vb.add_child(vr)
	var asst := _button_line(["Y", " Driving helper: " + ("ON" if s.assist else "OFF")], int(em * 0.85), Color("#ffe27a") if s.assist else Color(1, 1, 1, 0.75))
	vb.add_child(asst)
	if s.ready:
		var rd := Hud.label("READY!", int(em * 1.4))
		rd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(rd)
	else:
		vb.add_child(_button_line(["Press ", "A", " when ready"], int(em * 0.9)))
	return panel

# ======================= RACE =======================
func start_race() -> void:
	for i in MAX_PLAYERS:
		if lobby_karts[i] != null: lobby_karts[i].model.root.queue_free()
		lobby_karts[i] = null
	lobby_ui.visible = false
	var hs := []
	for i in slots.size():
		if slots[i] != null:
			var h: Dictionary = slots[i].duplicate()
			h.index = i
			hs.append(h)
	var used := {}
	for h in hs: used[h.char] = true
	var cpu_chars := []
	for i in Roster.CHARACTERS.size():
		if not used.has(i): cpu_chars.append(i)
	var cpus := []
	for i in cpu_count:
		var ci: int = cpu_chars[i % cpu_chars.size()] if not cpu_chars.is_empty() else i % Roster.CHARACTERS.size()
		var k := Kart.new({name = Roster.CHARACTERS[ci].name, character = Roster.CHARACTERS[ci], vehicle = Roster.VEHICLES[randi() % Roster.VEHICLES.size()]})
		k.ai_lane = (randf() * 2 - 1) * 4
		k.ai_phase = randf() * 10
		k.base_scale = 0.9 + randf() * 0.06
		cpus.append(k)
	humans = []
	for h in hs:
		var k := Kart.new({name = "P%d" % (h.index + 1), character = Roster.CHARACTERS[h.char], vehicle = Roster.VEHICLES[h.veh],
			is_human = true, player_index = h.index, device_id = h.device_id, assist = h.assist})
		humans.append(k)
	karts = cpus + humans
	for i in karts.size():
		var k: Kart = karts[i]
		k.model = RacerModel.new(k.character, k.vehicle, k.player_index if k.is_human else -1)
		var row := i / 2
		var col := i % 2
		k.place_on_grid(track, -8 - row * 7 - col * 3, 3.6 if col else -3.6)
		k.item_prev = false
		world.add_child(k.model.root)
		k.model.sync(k, 0, 0)
	race_time = -3.6
	last_count = 4
	finish_order = []
	end_timer = 0
	final_lap_music = false
	state = "race"
	paused = false
	for b in boxes.boxes:
		b.respawn = 0
		b.mesh.visible = true
	fx.reset()
	items.reset()
	order = karts.duplicate()
	order.sort_custom(func(a, b): return a.progress > b.progress)
	for i in order.size(): order[i].place = i + 1
	for i in humans.size():
		views[i].ready = false
		views[i].camera.fov = 68
	sfx.stop_music()
	sfx.set_paused(false)
	sfx.set_screens(humans)
	sfx.start_engines(humans)
	_build_huds()
	_apply_quality()
	_layout_views()

func _build_huds() -> void:
	for h in huds: h.queue_free()
	huds = []
	for k in humans:
		var h := Hud.new()
		hud_root.add_child(h)
		h.setup(k, track, self)
		huds.append(h)
	if overview != null: overview.queue_free()
	overview = null
	if humans.size() == 3:
		overview = MiniMap.new()
		overview.setup(track, self)
		hud_root.add_child(overview)

func flash(k: Kart, text: String, seconds := 1.6) -> void:
	var i := humans.find(k)
	if i >= 0: huds[i].flash(text, seconds)

func step_race(dt: float) -> void:
	race_time += dt
	var can_drive := race_time >= 0
	var L := track.length
	var laps: int = track.def.laps
	fx.pre_step(race_time)
	var best_human := -INF
	for h in humans: best_human = max(best_human, h.progress)
	for k in karts:
		if fx.is_carried(k): continue
		var ctl: Dictionary
		# a player whose controller drops out mid-race is driven by the computer until the finish
		if k.is_human and not k.finished and not test.has("botplayers") and not input.dropped(k.device_id):
			var raw := input.state(k.device_id)
			var r := {steer = raw.steer, gas = raw.gas_amt, brake = raw.brake_amt, drift = raw.drift, item = raw.item}
			ctl = AI.assist_control(k, track, r) if k.assist else r
		else:
			ctl = AI.cpu_control(k, track, race_time)
			if not k.is_human:
				var ahead: float = k.progress - best_human
				k.speed_scale = k.base_scale * (0.9 if ahead > 50 else (1.07 if ahead < -80 else 1.0))
		if can_drive and k.item != null and not k.finished:
			var wants: bool = (ctl.item and not k.item_prev) if (k.is_human and not test.has("botplayers")) else items.cpu_wants(k, self)
			if wants: items.use(k, self)
		k.item_prev = ctl.item
		k.update(dt, track, ctl, can_drive)
		pads.check(k)
	fx.step(dt, race_time, karts)
	items.step(dt, self)
	collide_karts()
	boxes.update(dt, race_time, karts, func(k): return items.roll(k, self), func(k): if k.is_human: sfx.play("pickup", k))
	for k in karts:
		if k.finished: continue
		var lap: int = max(1, int(floor(k.progress / L)) + 1)
		if k.progress >= laps * L:
			k.finished = true
			k.finish_time = race_time
			finish_order.append(k)
			if k.is_human:
				var first := finish_order.size() == 1
				sfx.play("win" if first else "finish", k)
				input.rumble(k.device_id, 0.6, 0.6, 400)
		elif lap > k.lap:
			k.lap = lap
			if k.is_human and lap > 1:
				flash(k, "Final lap!" if lap == laps else "Lap %d" % lap)
				sfx.play("finallap" if lap == laps else "lap", k)
				if lap == laps and not final_lap_music:
					final_lap_music = true
					sfx.music_tempo(1.08)
		k.lap = max(k.lap, lap)
		if k.is_human and not k.assist:
			k.wrong_way_time = k.wrong_way_time + dt if (k.facing_dot < -0.3 and abs(k.speed) > 2) else 0.0
	order = karts.duplicate()
	order.sort_custom(func(a, b):
		if a.finished and b.finished: return a.finish_time < b.finish_time
		if a.finished != b.finished: return a.finished
		return a.progress > b.progress)
	for i in order.size(): order[i].place = i + 1
	var all_done := not humans.is_empty()
	for h in humans: if not h.finished: all_done = false
	if all_done:
		end_timer += dt
		if end_timer > 3 and state == "race": show_results()

func fix_lap(k: Kart) -> void:
	var lap: int = max(1, int(floor(k.progress / track.length)) + 1)
	if lap < k.lap: k.lap = lap

func snap_cam(k: Kart) -> void:
	var i := humans.find(k)
	if i >= 0: views[i].ready = false

func collide_karts() -> void:
	var ks := karts
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var a: Kart = ks[i]
			var b: Kart = ks[j]
			if a.ghost_time > 0 or b.ghost_time > 0 or fx.is_carried(a) or fx.is_carried(b): continue
			if abs(a.ground_y + a.y - b.ground_y - b.y) > 3: continue
			var dx := a.x - b.x
			var dz := a.z - b.z
			var r: float = a.stats.radius + b.stats.radius
			var d2 := dx * dx + dz * dz
			if d2 >= r * r or d2 < 1e-6: continue
			var d := sqrt(d2)
			var nx := dx / d
			var nz := dz / d
			var ov := r - d
			var a_s := a.shield_time > 0
			var b_s := b.shield_time > 0
			var wa := 0.5
			var wb := 0.5
			if a_s and not b_s: wa = 0; wb = 1
			if b_s and not a_s: wa = 1; wb = 0
			a.x += nx * ov * wa; a.z += nz * ov * wa
			b.x -= nx * ov * wb; b.z -= nz * ov * wb
			var vrel := (a.vx - b.vx) * nx + (a.vz - b.vz) * nz
			if vrel < 0:
				var imp := -vrel * 0.9
				a.apply_impulse(nx * imp * wa * 2, nz * imp * wa * 2)
				b.apply_impulse(-nx * imp * wb * 2, -nz * imp * wb * 2)
				if a_s and not b_s: b.apply_impulse(-nx * 6, -nz * 6)
				if b_s and not a_s: a.apply_impulse(nx * 6, nz * 6)
				if imp > 3:
					a.events.append("bump"); b.events.append("bump")

func handle_events() -> void:
	for k in karts:
		if k.is_human:
			for e in k.events:
				match e:
					"boost": sfx.play("boost", k); input.rumble(k.device_id, 0.3, 0.7, 250)
					"bonk": sfx.play("bonk", k); input.rumble(k.device_id, 0.8, 0.4, 150)
					"bump": sfx.play("bump", k, 0.7); input.rumble(k.device_id, 0.5, 0.3, 100)
					"land": sfx.play("land", k); input.rumble(k.device_id, 0.6, 0.3, 120)
					"launch": sfx.play("spring", k); sfx.play("boost", k, 0.6); input.rumble(k.device_id, 0.3, 0.6, 200)
					"wisp": sfx.play("wisp", k)
					"rescue": sfx.play("rescue", k); flash(k, "Batsy to the rescue!", 1.6)
					"slip": sfx.play("slip", k); flash(k, "Oil slick!", 1.4); input.rumble(k.device_id, 0.7, 0.5, 400)
					"stomp": sfx.play("stomp", k); flash(k, "STOMP!", 1.6); input.rumble(k.device_id, 1, 1, 500)
					"lassoed": sfx.play("yanked", k); flash(k, "Lassoed!", 1.4); input.rumble(k.device_id, 0.6, 0.6, 300)
					"lasso": sfx.play("lasso", k)
					"swap": sfx.play("swap", k); flash(k, "Swap!", 1.2)
					"swapped": sfx.play("swap", k); flash(k, "Swapped!", 1.4)
					"blocked": sfx.play("blocked", k); flash(k, "Shield saved you!", 1.4)
					"shield": sfx.play("shield", k)
					"roar": sfx.play("roar", k)
					"use:oil": sfx.play("oil", k)
					_:
						if e.begins_with("msg:"): flash(k, e.substr(4), 1.3)
						elif e.begins_with("spark"):
							sfx.play(e, k)
							input.rumble(k.device_id, 0.1, 0.4, 60)
		k.events.clear()

func update_hud(dt: float) -> void:
	for h in huds: h.refresh(dt, self)
	if race_time < 0:
		var n := int(ceil(-race_time))
		if n < last_count and n <= 3: sfx.countdown(n)
		last_count = n
	elif last_count > 0:
		sfx.countdown(0)
		last_count = 0
		sfx.play_music(track.def.get("music", "creakwood"))
	# a T-rex warning thump for whoever it is chasing
	var r = items.rex
	for i in humans.size():
		var k: Kart = humans[i]
		var coming: bool = r != null and r.phase == "run" and r.target == k and r.owner != k
		if coming and not huds[i].has_meta("rex"):
			huds[i].set_meta("rex", true)
			sfx.play("rexsteps", k)
		elif not coming and huds[i].has_meta("rex"):
			huds[i].remove_meta("rex")

func _sorted_results() -> Array:
	var o := karts.duplicate()
	o.sort_custom(func(a, b):
		if a.finished and b.finished: return a.finish_time < b.finish_time
		if a.finished != b.finished: return a.finished
		return a.progress > b.progress)
	return o

func show_results() -> void:
	state = "results"
	results_time = 0
	sfx.stop_engines()
	sfx.play_music("podium")
	var em := _em()
	var lines := []
	var t := Hud.label("Race results", int(em * 2.2), Color("#ffb347"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.append(t)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", int(em * 0.9))
	grid.add_theme_constant_override("v_separation", int(em * 0.2))
	var res := _sorted_results()
	for i in res.size():
		var k: Kart = res[i]
		grid.add_child(Hud.label("%d%s" % [i + 1, Hud.ordinal_suffix(i + 1)], int(em * 1.1), Color("#ffe27a")))
		var who := Hud.label("P%d" % (k.player_index + 1) if k.is_human else "CPU", int(em * 0.9), Color.WHITE, true, 0)
		var sb := Hud.rounded(Roster.PLAYER_COLORS[k.player_index] if k.is_human else Color("#555555"), 8)
		sb.content_margin_left = 8; sb.content_margin_right = 8
		who.add_theme_stylebox_override("normal", sb)
		grid.add_child(who)
		var pic := TextureRect.new()
		pic.texture = Roster.portrait(k.character.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(em * 1.6, em * 1.6)
		grid.add_child(pic)
		grid.add_child(Hud.label(k.character.name, int(em * 1.1), Color.WHITE, false))
		var tt := "—"
		if k.finished: tt = "%d:%05.2f" % [int(k.finish_time / 60), fmod(k.finish_time, 60.0)]
		grid.add_child(Hud.label(tt, int(em * 1.0), Color(1, 1, 1, 0.85), false))
	lines.append(grid)
	lines.append(_button_line(["A", " race again  ·  ", "B", " back to the lobby"], int(em * 0.9), Color(1, 1, 1, 0.85)))
	_card(results_ui, lines)
	results_ui.visible = true

func update_results(dt: float) -> void:
	results_time += dt
	if results_time < 1.5: return
	for k in humans:
		if input.pressed(k.device_id, "confirm"):
			results_ui.visible = false
			restart_race()
			return
		if input.pressed(k.device_id, "back"):
			enter_lobby()
			return

func restart_race() -> void:
	for k in karts: k.model.root.queue_free()
	karts = []
	start_race()

func update_pause() -> void:
	var who = null
	for k in humans:
		if input.pressed(k.device_id, "start"): who = k
	var esc = input.any_pressed("start")
	if not paused:
		if who != null or esc != null:
			paused = true
			sfx.set_paused(true)
			sfx.play("pause")
			var em := _em()
			var t := Hud.label("Paused", int(em * 2.2), Color("#ffb347"))
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_card(pause_ui, [t, _button_line(["A", " keep racing"], int(em * 1.1)), _button_line(["B", " quit to the lobby"], int(em * 1.1)),
				_button_line(["Y", " graphics: " + ("Best" if quality >= 2 else "Faster")], int(em * 0.9), Color(1, 1, 1, 0.8))])
			pause_ui.visible = true
		return
	if input.any_pressed("start") != null or input.any_pressed("confirm") != null:
		paused = false
		sfx.set_paused(false)
		sfx.play("unpause")
		pause_ui.visible = false
		return
	for k in humans:
		if input.pressed(k.device_id, "confirm") or input.pressed(k.device_id, "start"):
			paused = false
			sfx.set_paused(false)
			sfx.play("unpause")
			pause_ui.visible = false
			return
		if input.pressed(k.device_id, "back"):
			sfx.set_paused(false)
			enter_lobby()
			return
		if input.pressed(k.device_id, "assist"):
			quality = 1 if quality >= 2 else 2
			_apply_quality()
			paused = false
			update_pause_menu_refresh()
			return

func update_pause_menu_refresh() -> void:
	# re-open the pause card so it shows the new graphics setting
	paused = false
	pause_ui.visible = false
	var em := _em()
	var t := Hud.label("Paused", int(em * 2.2), Color("#ffb347"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card(pause_ui, [t, _button_line(["A", " keep racing"], int(em * 1.1)), _button_line(["B", " quit to the lobby"], int(em * 1.1)),
		_button_line(["Y", " graphics: " + ("Best" if quality >= 2 else "Faster")], int(em * 0.9), Color(1, 1, 1, 0.8))])
	pause_ui.visible = true
	paused = true

# ======================= cameras =======================
func update_cam(i: int, k: Kart, dt: float) -> void:
	if i == 0 and has_meta("free_cam"): return
	var v: Dictionary = views[i]
	var cam: Camera3D = v.camera
	if not v.ready: v.yaw = k.heading
	var d := wrapf(k.heading - v.yaw, -PI, PI)
	v.yaw += d * min(1.0, (4.5 if k.drifting else 6.0) * dt)
	var dist := 7.2
	var h := 3.1
	var tx: float = k.x - sin(v.yaw) * dist
	var tz: float = k.z - cos(v.yaw) * dist
	var ky: float = k.ground_y + max(k.y, -6.0)
	if not v.ready:
		v.pos = Vector3(tx, h + k.ground_y, tz)
		v.ready = true
	var r: float = min(1.0, 12 * dt)
	v.pos.x += (tx - v.pos.x) * r
	v.pos.z += (tz - v.pos.z) * r
	v.pos.y += (h + ky - v.pos.y) * min(1.0, 8 * dt)
	cam.position = v.pos
	var look := Vector3(k.x + sin(v.yaw) * 4, ky + 1.1, k.z + cos(v.yaw) * 4)
	if cam.position.distance_to(look) > 0.01: cam.look_at(look)
	var target_fov: float = 68 + max(0.0, k.speed) * 0.18 + (8.0 if k.boost_time > 0 else 0.0)
	v.fov += (target_fov - v.fov) * min(1.0, 4 * dt)
	cam.fov = v.fov
	_apply_ambience(i, k)

func _apply_ambience(i: int, k) -> void:
	var a := fx.ambience_for(k)
	var env: Environment = views[i].env
	env.fog_light_color = a.fog
	env.fog_depth_begin = a.near
	env.fog_depth_end = a.far
	env.ambient_light_color = a.sky
	env.ambient_light_energy = a.i * 0.34
	views[i].camera.far = max(160.0, a.far + 60.0)

# ======================= FRAME =======================
func _process(delta: float) -> void:
	if views.is_empty(): return
	var dt: float = min(0.1, delta)
	if test.has("fixeddt"): dt = float(test.fixeddt)
	time += dt
	input.poll()
	if Input.is_physical_key_pressed(KEY_F) and not get_meta("fdown", false):
		set_meta("fdown", true)
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif not Input.is_physical_key_pressed(KEY_F):
		set_meta("fdown", false)
	if state == "lobby":
		update_lobby(dt)
		return
	if state == "race": update_pause()
	if state == "lobby": return
	if not paused:
		acc += dt
		while acc >= STEP:
			step_race(STEP)
			acc -= STEP
		if state == "results": update_results(dt)
	if state == "lobby": return
	if not paused:
		for k in karts: k.model.sync(k, dt, time)
		for i in humans.size(): update_cam(i, humans[i], dt)
		fx.animate(dt, time, race_time, humans, karts)
		items.animate(dt, time)
		builder.animate_dynamic()
		if state == "race": sfx.update_engines()
	handle_events()
	update_hud(dt)

# ======================= automated test runs =======================
# godot --path godot -- --auto=race --players=4 --cpus=4 --seconds=40 --shots=/tmp/shots --botplayers
func _run_autotest() -> void:
	var mode: String = test.auto
	var shots: String = test.get("shots", "")
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	var np := int(test.get("players", "1"))
	for i in np:
		input.fake["t%d" % i] = InputDevices.empty_state()
	input.poll()
	for i in np:
		slots[i] = {device_id = "t%d" % i, char = (i * 3) % Roster.CHARACTERS.size(), veh = i % 3, assist = test.has("assist"), ready = false}
	cpu_count = int(test.get("cpus", "4"))
	if mode == "lobby":
		for i in np: refresh_lobby_kart(i)
		await _wait(1.0)
		await _shot(shots, "lobby")
		get_tree().quit()
		return
	start_race()
	if mode == "sim":
		# physics only, as fast as possible: a whole race with every racer driven by the computer
		var t_start := Time.get_ticks_msec()
		var rescues := 0
		var events := {}
		while state == "race" and race_time < float(test.get("seconds", "400")):
			step_race(STEP)
			for k in karts:
				for e in k.events: events[e] = events.get(e, 0) + 1
				k.events.clear()
		print("SIM wall_ms=%d race_time=%.1f state=%s" % [Time.get_ticks_msec() - t_start, race_time, state])
		print("SIM events ", events)
		for k in _sorted_results():
			print("  %s %-10s %-10s place=%d lap=%d finished=%s time=%.1f" % ["P" if k.is_human else "C", k.character.name, k.vehicle.id, k.place, k.lap, k.finished, k.finish_time])
		get_tree().quit()
		return
	var secs := float(test.get("seconds", "20"))
	var shot_every := float(test.get("every", "5"))
	var next_shot := 0.0
	var t0 := Time.get_ticks_msec()
	var frames := 0
	var warp := test.has("warp") # skip ahead with physics only, render occasionally
	while race_time < secs and state != "results":
		if warp:
			for n in 120: step_race(STEP)
			for k in karts: k.model.sync(k, 0.1, time)
			for i in humans.size():
				views[i].ready = false
				update_cam(i, humans[i], 0.1)
		await get_tree().process_frame
		frames += 1
		if shots != "" and race_time >= next_shot:
			await _shot(shots, "race_%03d" % int(race_time + 3.6))
			next_shot += shot_every
		if test.has("tour") and race_time > 0:
			for spot in test.tour.split(","):
				if spot.begins_with("c:"):
					# free camera shot: c:x:y:z:tx:ty:tz
					var v: PackedStringArray = spot.substr(2).split(":")
					fx.animate(0.016, time, race_time, humans, karts)
					set_meta("free_cam", true)
					views[0].camera.far = 3000
					views[0].camera.look_at_from_position(Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5])))
					await get_tree().process_frame
					await _shot(shots, "cam_%s" % spot.replace(":", "_"))
					continue
				if has_meta("free_cam"): remove_meta("free_cam")
				for k in humans:
					k.move_to(track, float(spot), 0)
					k.speed = 20
				for n in 90:
					step_race(STEP)
					for k in karts: k.model.sync(k, STEP, time)
					for i in humans.size(): update_cam(i, humans[i], STEP if n > 0 else 1.0)
				fx.animate(0.016, time, race_time, humans, karts)
				await get_tree().process_frame
				await _shot(shots, "tour_%s" % spot)
			break
		if test.has("teleport") and race_time > 0 and not has_meta("tp"):
			set_meta("tp", true)
			for k in humans: k.move_to(track, float(test.teleport), 0)
	var ms := Time.get_ticks_msec() - t0
	print("AUTOTEST frames=%d ms=%d fps=%.1f race_time=%.1f state=%s" % [frames, ms, frames * 1000.0 / max(1, ms), race_time, state])
	for k in _sorted_results():
		print("  %s %s place=%d lap=%d progress=%.0f finished=%s time=%.1f" % ["P" if k.is_human else "C", k.character.name, k.place, k.lap, k.progress, k.finished, k.finish_time])
	if shots != "": await _shot(shots, "final")
	get_tree().quit()

func _wait(s: float) -> void:
	var end := time + s
	while time < end: await get_tree().process_frame

func _shot(dir: String, name: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(dir.path_join(name + ".jpg"), 0.85)
