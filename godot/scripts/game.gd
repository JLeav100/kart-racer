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
var extras: TrackExtras

var slots: Array = [null, null, null, null]
var cpu_count := 4
var cpu_level := 1 # index in AI.SKILL_ORDER: Pup, Wolf, T-Rex
var karts: Array = []
var humans: Array = []
var order: Array = []
var showrooms: Array = [null, null, null, null] # each player's turntable in the lobby
var lobby_bars: Array = []
var menu := {}  # the open settings / pause / "controller disconnected" menu ({} = none)
var cup := {}   # the cup being raced: entrants, points, round (see new_cup)
var save: SaveData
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
	save = SaveData.new(test.has("auto"))
	quality = int(test.get("quality", str(save.quality)))
	cpu_count = save.cpu_count
	cpu_level = save.cpu_level
	if test.has("laps"): save.laps = int(test.laps)
	if test.has("cup"): save.cup_races = int(test.cup)
	sfx = Sfx.new()
	add_child(sfx)
	_build_ui_shell()
	await get_tree().process_frame
	await get_tree().process_frame
	_build_world()
	_build_views()
	loading_ui.queue_free()
	_apply_volumes()
	enter_lobby()
	if test.has("auto"): _run_autotest()

func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	var def := Creakwood.definition()
	TrackExtras.prepare(def)
	track = Track.new(def)
	builder = TrackBuilder.new(track, world)
	builder.build()
	Creakwood.decorate(builder)
	var pieces := Creakwood.set_pieces(builder)
	fx = TrackFX.new(track, world, pieces)
	fx.sfx = sfx
	pads = Items.BoostPads.new(track, world, builder)
	boxes = Items.ItemBoxes.new(track, world)
	items = Items.new(track, world, builder)
	extras = TrackExtras.new(track, world, builder)
	base_env = _make_env()

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 mid_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color;
uniform vec3 moon_dir = vec3(0.0, 0.17, 1.0);
uniform float moon_size = 0.14;
uniform vec3 halo_color : source_color = vec3(0.55, 0.65, 1.0);
uniform sampler2D moon_tex : source_color, filter_linear_mipmap;
uniform bool has_moon = false;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 5; k++) { v += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
void sky() {
	float y = EYEDIR.y;
	vec3 md = normalize(moon_dir);
	float mdot = dot(EYEDIR, md);
	vec3 c;
	if (y >= -0.02) {
		float yy = max(y, 0.0);
		c = mix(horizon_color, mid_color, smoothstep(0.0, 0.3, yy));
		c = mix(c, top_color, smoothstep(0.25, 0.85, yy));
		// stars, fading out near the horizon and around the moon
		vec3 cell = floor(EYEDIR * 260.0);
		float h = hash(cell);
		float s = step(0.9965, h) * smoothstep(0.06, 0.35, yy) * smoothstep(0.92, 0.80, mdot);
		c += vec3(0.85, 0.9, 1.0) * s * (0.55 + 0.45 * sin(TIME * 1.7 + h * 40.0));
		// the moon's frame: q is in moon radii, x to the right, y up
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), md));
		vec3 up = cross(md, right);
		float mr = moon_size * 0.5;
		vec2 q = vec2(dot(EYEDIR, right), dot(EYEDIR, up)) / mr;
		float dm = length(q);
		bool near_moon = has_moon && mdot > 0.0 && dm < 7.0;
		// soft glow around the moon (wide and pale, like the concept)
		if (has_moon && mdot > 0.0) {
			float g = exp(-max(dm - 1.0, 0.0) * 1.6) * 0.42 + exp(-max(dm - 1.0, 0.0) * 0.35) * 0.16;
			c += halo_color * g * step(1.0, dm) + halo_color * pow(max(mdot, 0.0), 8.0) * 0.08;
		}
		// thin wispy clouds drifting across the sky, lit silver near the moon
		vec2 cp = EYEDIR.xz / (yy + 0.12) * 1.3 + vec2(TIME * 0.02, TIME * 0.004);
		float cl = smoothstep(0.52, 0.78, fbm(cp)) * smoothstep(0.0, 0.12, yy) * (1.0 - smoothstep(0.55, 0.9, yy));
		vec3 cloud_col = mix(mid_color * 1.4, halo_color * 1.1, pow(max(mdot, 0.0), 4.0));
		c = mix(c, cloud_col, cl * 0.5);
		if (near_moon) {
			// the moon: pale blue-white with soft grey-blue seas and a few gentle craters
			if (dm < 1.0) {
				float seas = smoothstep(0.45, 0.75, fbm(q * 1.6 + vec2(3.1, 7.4)));
				vec3 mc = mix(vec3(0.93, 0.96, 1.0), vec3(0.70, 0.76, 0.90), seas * 0.75);
				for (int k = 0; k < 7; k++) {
					vec2 cc = vec2(hash2(vec2(float(k), 1.3)), hash2(vec2(float(k), 7.9))) * 1.3 - 0.65;
					float cr = 0.07 + hash2(vec2(float(k), 4.2)) * 0.12;
					float dd = length(q - cc) / cr;
					mc *= 1.0 - 0.12 * smoothstep(1.0, 0.7, dd) + 0.06 * smoothstep(0.9, 1.0, dd) * step(dd, 1.1);
				}
				float limb = sqrt(max(0.0, 1.0 - dm * dm));
				mc *= 0.86 + 0.14 * limb;
				c = mix(c, mc * 1.25, smoothstep(1.0, 0.975, dm));
			}
			// clouds sliding across the face of the moon, dark with silver edges
			vec2 wq = vec2(q.x * 0.55 - TIME * 0.06, q.y * 2.4);
			float w = fbm(wq + vec2(0.0, 2.0));
			float band = smoothstep(0.55, 0.72, w) * smoothstep(2.2, 0.0, abs(q.y + 0.2 * sin(q.x * 0.7 + TIME * 0.02)));
			float edge = smoothstep(0.55, 0.62, w) - smoothstep(0.62, 0.75, w);
			vec3 wcol = mix(mid_color * 0.75, top_color * 0.9, 0.5) + halo_color * edge * 0.9 * exp(-max(dm - 1.0, 0.0));
			c = mix(c, wcol, band * 0.85);
			// bats flapping in loops around the moon
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float sp = 0.22 + 0.08 * fk;
				float ph = TIME * sp + fk * 1.9;
				float R = 1.25 + 0.45 * fk;
				vec2 bp = vec2(cos(ph) * R, sin(ph * 1.3 + fk) * R * 0.45 + 0.15 * sin(TIME * 2.0 + fk));
				float dir = -sin(ph) >= 0.0 ? 1.0 : -1.0;
				float bs = 0.16 + 0.03 * mod(fk, 2.0);
				vec2 lp = (q - bp) / bs;
				lp.x *= dir;
				float flap = sin(TIME * 13.0 + fk * 2.3);
				float ax = abs(lp.x);
				float body = step(length(lp * vec2(2.4, 1.3)), 0.32);
				float ears = step(abs(ax - 0.07), 0.04) * step(0.18, lp.y) * step(lp.y, 0.34 - ax);
				float top = 0.1 + flap * 0.55 * ax - 0.1 * ax;
				float bot = top - 0.30 * (1.0 - ax) - 0.06 + 0.07 * abs(sin(ax * 9.4));
				float wing = step(0.08, ax) * step(ax, 1.0) * step(bot, lp.y) * step(lp.y, top);
				float bat = max(max(body, ears), wing);
				c = mix(c, vec3(0.03, 0.025, 0.06), bat);
			}
		}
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
	if th.has("moonTex"):
		sm.set_shader_parameter("has_moon", true)
		sm.set_shader_parameter("moon_tex", load(th.moonTex))
		sm.set_shader_parameter("moon_dir", builder.moon_dir())
		sm.set_shader_parameter("moon_size", th.get("moonSize", 0.14))
		sm.set_shader_parameter("halo_color", Color(th.get("halo", "#8ca0ff")))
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
		var mask := 0xFFFFF & ~(1 << (RacerModel.TAG_LAYER_BASE + i)) & ~(1 << 10)
		for j in MAX_PLAYERS:
			if j != i: mask &= ~(1 << (RacerModel.OWN_LAYER_BASE + j))
		cam.cull_mask = mask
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
	var n: int = 1 if state in ["lobby", "podium"] else humans.size()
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
		if i >= rects.size(): break
		huds[i].position = rects[i].position
		huds[i].size = rects[i].size
	if overview != null and rects.size() > 3:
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
# Each player's panel: a turntable with their ride, then five rows (Racer, Ride, Engine, Wheels, Paint) shown as
# pictures, then six big stat bars that flash green or red on whatever the last change moved.
const LOBBY_ROWS := 5

func enter_lobby() -> void:
	state = "lobby"
	paused = false
	menu = {}
	cup = {}
	_clear_podium()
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
	for c in lobby_ui.get_children(): c.queue_free() # the old showroom pictures went with the race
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

func _new_slot(id: String, free: int) -> Dictionary:
	var used := {}
	for o in slots: if o != null: used[o.char] = true
	var ch := free % Roster.CHARACTERS.size()
	while used.has(ch): ch = (ch + 1) % Roster.CHARACTERS.size()
	return {device_id = id, char = ch, veh = 0, eng = 0, whl = 0, paint = 0, row = 0, assist = false, ready = false,
		prev_bars = {}, flash = {}, flash_t = 0.0}

func _slot_look(s: Dictionary) -> Dictionary:
	return {engine = Roster.ENGINES[s.eng].id, wheels = Roster.WHEELS[s.whl].id, paint = Roster.PAINTS[s.get("paint", 0)].id}

func update_lobby(dt: float) -> void:
	if not menu.is_empty():
		update_menu(dt)
		_lobby_camera(dt)
		return
	for i in slots.size():
		if slots[i] != null and input.dropped(slots[i].device_id):
			slots[i] = null
			sfx.play("back")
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
					slots[free] = _new_slot(id, free)
					joined += 1
					cpu_count = min(cpu_count, MAX_RACERS - joined)
					sfx.play("join")
			elif input.pressed(id, "start"):
				open_settings(id)
				return
			continue
		var s: Dictionary = slots[idx]
		if input.pressed(id, "start"):
			# Menu opens the settings (it no longer starts the race for everyone)
			open_settings(id)
			return
		if input.pressed(id, "assist"):
			s.assist = not s.assist
			sfx.play("select")
		# the computer racers' count and level belong to the first player in the lobby, and lock once they're ready
		var host: bool = idx == _host_slot() and not s.ready
		if host and input.pressed(id, "item"):
			cpu_count = (cpu_count + 1) % (MAX_RACERS - joined + 1)
			sfx.play("select")
		if host and input.pressed(id, "drift") and not input.pressed(id, "confirm"):
			cpu_level = (cpu_level + 1) % AI.SKILL_ORDER.size()
			sfx.play("select")
		if not s.ready:
			if input.pressed(id, "up"):
				s.row = posmod(s.row - 1, LOBBY_ROWS); sfx.play("tick")
			if input.pressed(id, "down"):
				s.row = posmod(s.row + 1, LOBBY_ROWS); sfx.play("tick")
			var step := -1 if input.pressed(id, "left") else (1 if input.pressed(id, "right") else 0)
			if step != 0:
				var before := Roster.bars(s.char, s.veh, s.eng, s.whl)
				match s.row:
					0:
						var taken := {}
						for o in slots: if o != null and o != s: taken[o.char] = true
						var c: int = s.char
						for n in Roster.CHARACTERS.size():
							c = posmod(c + step, Roster.CHARACTERS.size())
							if not taken.has(c): break
						s.char = c
					1: s.veh = posmod(s.veh + step, Roster.VEHICLES.size())
					2: s.eng = posmod(s.eng + step, Roster.ENGINES.size())
					3: s.whl = posmod(s.whl + step, Roster.WHEELS.size())
					4:
						# locked paint jobs are skipped; the tip line says how to unlock the rest
						var p: int = s.paint
						for n in Roster.PAINTS.size():
							p = posmod(p + step, Roster.PAINTS.size())
							if save.paint_unlocked(Roster.PAINTS[p]): break
						s.paint = p
				var after := Roster.bars(s.char, s.veh, s.eng, s.whl)
				var fl := {}
				for key in Roster.STAT_KEYS:
					if after[key] != before[key]: fl[key] = after[key] - before[key]
				s.flash = fl
				s.flash_t = 1.6
				sfx.play("select")
				if showrooms[idx] != null: showrooms[idx].pulse()
			if input.pressed(id, "confirm"):
				s.ready = true; sfx.play("ready")
			elif input.pressed(id, "back"):
				slots[idx] = null; sfx.play("back")
		elif input.pressed(id, "back"):
			s.ready = false; sfx.play("back")
	for s in slots:
		if s != null and s.flash_t > 0:
			s.flash_t = max(0.0, s.flash_t - dt)
			if s.flash_t == 0: s.flash = {}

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
			new_cup()
			start_race()
			return
	else:
		start_timer = 3.0
	_lobby_camera(dt)
	draw_lobby(all_ready)
	for b in lobby_bars: if is_instance_valid(b): b.queue_redraw()

func _host_slot() -> int:
	for i in slots.size():
		if slots[i] != null: return i
	return -1

func _lobby_camera(dt: float) -> void:
	# behind the panels: the start line at night, the camera drifting slowly
	var cam: Camera3D = views[0].camera
	var p := track.point_at(8, sin(time * 0.4) * 1.5)
	cam.position = Vector3(p.x, p.y + 2.4, p.z)
	var q := track.point_at(-6, 0)
	cam.look_at(Vector3(q.x, q.y - 0.2, q.z))
	cam.fov = 55
	_apply_ambience(0, null)
	fx.animate(dt, time, 0, [], [])

func _lobby_subtitle() -> String:
	var t := "%s  ·  %d lap%s" % [track.def.name, save.laps, "" if save.laps == 1 else "s"]
	t += "  ·  " + ("single races" if save.cup_races == 1 else "%d-race cup" % save.cup_races)
	if not save.items_on: t += "  ·  no items"
	return t

func _records_line() -> String:
	var r := save.record(track.def.id)
	var parts := []
	if r.has("best_lap"): parts.append("Best lap %s (%s)" % [SaveData.fmt_time(r.best_lap), r.best_lap_by])
	if r.has("best_race"): parts.append("Best race %s (%s)" % [SaveData.fmt_time(r.best_race), r.best_race_by])
	var tr := save.total_trophies()
	if tr.gold + tr.silver + tr.bronze > 0: parts.append("Trophies: %d gold, %d silver, %d bronze" % [tr.gold, tr.silver, tr.bronze])
	return "   ·   ".join(parts)

func draw_lobby(all_ready: bool) -> void:
	var sig := str(cpu_count) + str(cpu_level) + str(all_ready) + str(int(ceil(start_timer))) + str(get_viewport().get_visible_rect().size)
	for s in slots:
		if s == null: sig += "-"; continue
		sig += "%s|%d%d%d%d%d%d%s%s" % [s.device_id, s.char, s.veh, s.eng, s.whl, s.paint, s.row, s.ready, s.assist] + input.label(s.device_id)
	# keep each showroom showing the player's current ride
	for i in MAX_PLAYERS:
		var s = slots[i]
		if s != null and showrooms[i] != null:
			showrooms[i].show_ride(Roster.CHARACTERS[s.char], Roster.VEHICLES[s.veh], _slot_look(s))
	if sig == lobby_sig: return
	lobby_sig = sig
	for ch in lobby_ui.get_children(): ch.queue_free()
	lobby_bars = []
	var em := _em()
	var S := get_viewport().get_visible_rect().size
	# dark fades at the top and bottom so text reads over the 3D scene
	for top in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.07, 0.04, 0.12, 0.9))
		g.set_color(1, Color(0.07, 0.04, 0.12, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		var tr := TextureRect.new()
		tr.texture = gt
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = Vector2(S.x, S.y * (0.25 if top else 0.85))
		tr.position = Vector2(0, 0 if top else S.y * 0.15)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lobby_ui.add_child(tr)
	# top: logo on the left, track and settings in the middle, records under them
	var logo := TextureRect.new()
	logo.texture = load("res://icons/logo-large.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(S.y * 0.26, S.y * 0.13)
	logo.position = Vector2(S.x * 0.015, S.y * 0.01)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_ui.add_child(logo)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 0)
	top_box.position = Vector2(S.x * 0.2, S.y * 0.025)
	top_box.size = Vector2(S.x * 0.6, 0)
	lobby_ui.add_child(top_box)
	var sub := Hud.label(_lobby_subtitle(), int(em * 1.15), Color.WHITE, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_box.add_child(sub)
	var rec := _records_line()
	if rec != "":
		var rl := Hud.label(rec, int(em * 0.7), Color("#ffe27a"), false, 4)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top_box.add_child(rl)

	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", int(em * 0.35))
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", int(S.x * 0.01))
	for i in MAX_PLAYERS: slot_row.add_child(_slot_panel(i, em, S))
	bottom.add_child(slot_row)
	if all_ready:
		var st := Hud.label("Starting in %d…" % int(ceil(start_timer)), int(em * 1.6), Color("#ffe27a"))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bottom.add_child(st)
	var lvl: Dictionary = AI.SKILLS[AI.SKILL_ORDER[cpu_level]]
	var lvl_desc = {pup = "easy", wolf = "races hard", trex = "very hard"}
	var host := _host_slot()
	var who := ("P%d: " % (host + 1)) if host >= 0 else ""
	bottom.add_child(_button_line([who, "X", " Computer racers: %d     Bumper: level %s (%s)     " % [cpu_count, lvl.name, lvl_desc[lvl.id]], "Menu", " Settings"], int(em * 0.9)))
	lobby_ui.add_child(bottom)
	bottom.size = Vector2(S.x * 0.97, 0)
	await get_tree().process_frame
	if is_instance_valid(bottom):
		bottom.position = Vector2(S.x * 0.015, S.y - bottom.size.y - S.y * 0.02)

# one choice row: a picture, then the name with arrows when it is the row being changed
func _choice_row(icon, text: String, active: bool, em: float, pc: Color, swatch = null) -> Control:
	var pc_ := PanelContainer.new()
	var sb := Hud.rounded(Color(pc, 0.42) if active else Color(1, 1, 1, 0.05), int(em * 0.35))
	sb.content_margin_left = em * 0.25; sb.content_margin_right = em * 0.25; sb.content_margin_top = em * 0.06; sb.content_margin_bottom = em * 0.06
	pc_.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", int(em * 0.3))
	pc_.add_child(hb)
	var box := em * 1.25
	if swatch != null:
		var sw := Panel.new()
		sw.custom_minimum_size = Vector2(box, box)
		sw.add_theme_stylebox_override("panel", Hud.rounded(swatch, int(box * 0.5), Color(1, 1, 1, 0.8), 2))
		hb.add_child(sw)
	elif icon != null:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(box, box)
		hb.add_child(tr)
	var l := Hud.label(("◀  " + text + "  ▶") if active else text, int(em * (0.82 if active else 0.75)), Color.WHITE if active else Color(1, 1, 1, 0.82), not active, 4)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	hb.add_child(l)
	return pc_

# six big stat bars, one per line; the last change shows in green (better) or red (worse) for a moment
func _stat_bars(i: int, em: float, pc: Color) -> Control:
	var s: Dictionary = slots[i]
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", int(em * 0.12))
	for key in Roster.STAT_KEYS:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", int(em * 0.3))
		var l := Hud.label(Roster.STAT_NAMES[key], int(em * 0.68), Color(1, 1, 1, 0.92), false, 3)
		l.custom_minimum_size.x = em * 4.3
		hb.add_child(l)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0, em * 0.62)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var col := pc.lightened(0.2)
		bar.draw.connect(func():
			var ss = slots[i]
			if ss == null: return
			var b := Roster.bars(ss.char, ss.veh, ss.eng, ss.whl)
			var val: int = b[key]
			var d: int = ss.flash.get(key, 0)
			var w := bar.size.x
			var h := bar.size.y
			var seg := w / 10.0
			var blink: float = 0.8 + 0.2 * sin(time * 14.0) if ss.flash_t > 0 else 1.0
			for n in 10:
				var r := Rect2(n * seg + 1.5, 0, seg - 3, h)
				var c := Color(1, 1, 1, 0.12)
				if n < val: c = col
				if d > 0 and n >= val - d and n < val: c = Color(0.35, 1.0, 0.5, blink)
				if d < 0 and n >= val and n < val - d: c = Color(1.0, 0.3, 0.3, 0.75 * blink)
				bar.draw_rect(r, c))
		hb.add_child(bar)
		lobby_bars.append(bar)
		vb.add_child(hb)
	return vb

func _slot_panel(i: int, em: float, S: Vector2) -> Control:
	var pc: Color = Roster.PLAYER_COLORS[i]
	var s = slots[i]
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color(0.08, 0.05, 0.13, 0.88)
	if s != null and s.ready: bg = bg.lerp(pc, 0.3)
	var sb := Hud.rounded(bg, int(em * 0.8), pc, int(max(3.0, em * 0.16)))
	sb.content_margin_left = em * 0.45; sb.content_margin_right = em * 0.45; sb.content_margin_top = em * 0.35; sb.content_margin_bottom = em * 0.4
	if s == null: sb.bg_color.a = 0.55
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", int(em * 0.16))
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(Hud.label("P%d" % (i + 1), int(em * 1.3), pc))
	if s != null:
		var c0: Dictionary = Roster.CHARACTERS[s.char]
		head.add_child(Hud.label("  " + c0.name, int(em * 1.0), Color.WHITE, true, 4))
	vb.add_child(head)
	# the turntable picture (or an empty stage)
	var stage_h := S.y * 0.2
	if s == null:
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, stage_h * 0.4)
		vb.add_child(spacer)
		vb.add_child(_button_line(["Press ", "A", " to join"], int(em * 1.1)))
		var spacer2 := Control.new()
		spacer2.custom_minimum_size = Vector2(0, stage_h * 0.4)
		vb.add_child(spacer2)
		if showrooms[i] != null:
			showrooms[i].queue_free()
			showrooms[i] = null
		return panel
	if showrooms[i] == null:
		var sr := Showroom.new(Vector2i(480, 300))
		sr.set_accent(pc)
		add_child(sr)
		showrooms[i] = sr
		sr.show_ride(Roster.CHARACTERS[s.char], Roster.VEHICLES[s.veh], _slot_look(s))
	var tex := TextureRect.new()
	tex.texture = showrooms[i].get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(0, stage_h)
	vb.add_child(tex)
	var c: Dictionary = Roster.CHARACTERS[s.char]
	var v: Dictionary = Roster.VEHICLES[s.veh]
	var e: Dictionary = Roster.ENGINES[s.eng]
	var w: Dictionary = Roster.WHEELS[s.whl]
	var pt: Dictionary = Roster.PAINTS[s.paint]
	var row: int = s.row
	var act := func(r): return row == r and not s.ready
	vb.add_child(_choice_row(Roster.portrait(c.id), c.name, act.call(0), em, pc))
	vb.add_child(_choice_row(Roster.portrait(v.id), v.name, act.call(1), em, pc))
	vb.add_child(_choice_row(Roster.part_icon("engine", e.id), e.name, act.call(2), em, pc))
	vb.add_child(_choice_row(Roster.part_icon("wheels", w.id), w.name, act.call(3), em, pc))
	var sw: Color = pt.get("tint", Color.WHITE.lerp(c.color, 0.6))
	vb.add_child(_choice_row(null, pt.name, act.call(4), em, pc, sw))
	var tip_text := ""
	match row:
		0: tip_text = Roster.class_of(c.id).name + " racer: " + {light = "quick off the line", medium = "good at everything", heavy = "pushes others around"}[Roster.CHARACTER_CLASS.get(c.id, "medium")]
		1: tip_text = {kart = "Steady and grippy", bike = "Nimble, leans into turns", saucer = "Floats over grass"}[v.id]
		2: tip_text = e.desc
		3: tip_text = w.desc
		4:
			var locked := 0
			for p in Roster.PAINTS: if not save.paint_unlocked(p): locked += 1
			tip_text = pt.desc if locked == 0 else "%s  ·  %d more to unlock in cups" % [pt.desc, locked]
	var tip := Hud.label(tip_text if not s.ready else " ", int(em * 0.62), Color(1, 1, 1, 0.7), false, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.clip_text = true
	vb.add_child(tip)
	vb.add_child(_stat_bars(i, em, pc))
	var asst := _button_line(["Y", " Helper: " + ("ON" if s.assist else "OFF")], int(em * 0.8), Color("#ffe27a") if s.assist else Color(1, 1, 1, 0.75))
	vb.add_child(asst)
	if s.ready:
		var rd := Hud.label("READY!", int(em * 1.25))
		rd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(rd)
	else:
		vb.add_child(_button_line(["A", " ready"], int(em * 0.95)))
	return panel

# ======================= SETTINGS AND PAUSE MENUS =======================
# One small menu system for the lobby settings and the pause menu. Only the player who opened it controls it,
# so a sibling mashing buttons can't quit the race. Quitting always asks "are you sure".
func open_settings(owner: String) -> void:
	menu = {kind = "settings", owner = owner, row = 0, confirm = ""}
	sfx.play("select")
	_draw_menu()

func open_pause(owner: String) -> void:
	paused = true
	sfx.set_paused(true)
	sfx.play("pause")
	menu = {kind = "pause", owner = owner, row = 0, confirm = ""}
	_draw_menu()

func _menu_rows() -> Array:
	if menu.kind == "settings":
		return [
			{id = "music", text = "Music volume", value = _vol_text(save.music)},
			{id = "effects", text = "Sound effects", value = _vol_text(save.effects)},
			{id = "laps", text = "Laps", value = str(save.laps)},
			{id = "items", text = "Items", value = "On" if save.items_on else "Off"},
			{id = "cup", text = "Races in a cup", value = "1 (single races)" if save.cup_races == 1 else str(save.cup_races)},
			{id = "done", text = "Done"},
		]
	if menu.kind == "dropped":
		return [{id = "cpu", text = "Let the computer drive"}]
	return [
		{id = "resume", text = "Keep racing"},
		{id = "restart", text = "Restart this race"},
		{id = "quality", text = "Graphics", value = "Best" if quality >= 2 else "Faster"},
		{id = "quit", text = "Quit to the lobby"},
	]

func _vol_text(v: float) -> String:
	var n := int(round(v * 10))
	return "■".repeat(n) + "□".repeat(10 - n)

func update_menu(dt: float) -> void:
	var id: String = menu.owner
	if menu.kind == "dropped":
		_update_dropped()
		return
	if input.dropped(id) or not input.ids().has(id):
		# the menu's owner lost their controller: hand it to whoever presses A
		var any = input.any_pressed("confirm")
		if any == null: return
		menu.owner = any
		id = any
	var rows := _menu_rows()
	if menu.confirm != "":
		if input.pressed(id, "confirm"):
			var what: String = menu.confirm
			menu.confirm = ""
			_menu_do(what)
		elif input.pressed(id, "back") or input.pressed(id, "start"):
			menu.confirm = ""
			sfx.play("back")
			_draw_menu()
		return
	if input.pressed(id, "up"): menu.row = posmod(menu.row - 1, rows.size()); sfx.play("tick"); _draw_menu()
	if input.pressed(id, "down"): menu.row = posmod(menu.row + 1, rows.size()); sfx.play("tick"); _draw_menu()
	var r: Dictionary = rows[menu.row]
	var step := -1 if input.pressed(id, "left") else (1 if input.pressed(id, "right") else 0)
	if step != 0 and menu.kind == "settings":
		_change_setting(r.id, step)
	if input.pressed(id, "confirm"):
		if menu.kind == "settings":
			if r.id == "done": _close_menu()
			else: _change_setting(r.id, 1)
		else:
			match r.id:
				"resume": _close_menu()
				"quality":
					quality = 1 if quality >= 2 else 2
					save.quality = quality
					save.save()
					_apply_quality()
					sfx.play("select")
					_draw_menu()
				"restart", "quit":
					menu.confirm = r.id
					sfx.play("select")
					_draw_menu()
	elif input.pressed(id, "back") or input.pressed(id, "start"):
		_close_menu()

func _change_setting(id: String, step: int) -> void:
	match id:
		"music": save.music = clampf(snappedf(save.music + step * 0.1, 0.1), 0.0, 1.0)
		"effects": save.effects = clampf(snappedf(save.effects + step * 0.1, 0.1), 0.0, 1.0)
		"laps": save.laps = clampi(save.laps + step, 1, 5)
		"items": save.items_on = not save.items_on
		"cup":
			var i := SaveData.CUP_CHOICES.find(save.cup_races)
			save.cup_races = SaveData.CUP_CHOICES[posmod(i + step, SaveData.CUP_CHOICES.size())]
		_: return
	_apply_volumes()
	save.save()
	sfx.play("select")
	lobby_sig = ""
	_draw_menu()

func _apply_volumes() -> void:
	sfx.volume.music = save.music
	sfx.volume.sfx = save.effects

func _close_menu() -> void:
	var kind: String = menu.get("kind", "")
	menu = {}
	pause_ui.visible = false
	if kind == "pause" or kind == "dropped":
		paused = false
		sfx.set_paused(false)
		sfx.play("unpause")
	else:
		sfx.play("back")
		lobby_sig = ""

func _menu_do(what: String) -> void:
	match what:
		"restart":
			_close_menu()
			restart_race()
		"quit":
			menu = {}
			pause_ui.visible = false
			sfx.set_paused(false)
			enter_lobby()

func _draw_menu() -> void:
	var em := _em()
	var lines := []
	var title: String = {settings = "Settings", pause = "Paused", dropped = "Controller disconnected"}[menu.kind]
	var t := Hud.label(title, int(em * 2.0), Color("#ffb347"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.append(t)
	var who := _owner_name(menu.owner)
	if menu.kind == "dropped":
		var names := []
		for k in humans:
			if input.dropped(k.device_id) and not k.finished and not k.get_meta("cpu_drive", false): names.append("P%d (%s)" % [k.player_index + 1, k.character.name])
		var l := Hud.label("Turn %s's controller back on and hold the Xbox button." % " and ".join(names), int(em * 0.95), Color.WHITE, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.append(l)
		var l2 := Hud.label("The race carries on by itself once it reconnects.", int(em * 0.8), Color(1, 1, 1, 0.75), false)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.append(l2)
		lines.append(_button_line(["Or press ", "Y", " on any controller to let the computer drive for them"], int(em * 0.85)))
		_card(pause_ui, lines, em * 26)
		pause_ui.visible = true
		return
	if menu.confirm != "":
		var q := "Restart this race for everyone?" if menu.confirm == "restart" else "Quit the race for everyone?"
		var l := Hud.label(q, int(em * 1.2), Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.append(l)
		lines.append(_button_line(["A", " Yes      ", "B", " No, keep racing"], int(em * 1.0)))
		_card(pause_ui, lines, em * 22)
		pause_ui.visible = true
		return
	var rows := _menu_rows()
	for i in rows.size():
		var r: Dictionary = rows[i]
		var active: bool = i == menu.row
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", int(em))
		var name := Hud.label(("▶ " if active else "   ") + r.text, int(em * 1.05), Color.WHITE if active else Color(1, 1, 1, 0.7), active, 4)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(name)
		if r.has("value"):
			var v := Hud.label(("◀ %s ▶" % r.value) if active else str(r.value), int(em * 1.0), Color("#ffe27a") if active else Color(1, 1, 1, 0.7), false, 4)
			hb.add_child(v)
		lines.append(hb)
	if menu.kind == "settings":
		var rec := _records_line()
		if rec != "":
			var rl := Hud.label(rec.replace("   ·   ", "\n"), int(em * 0.75), Color("#ffe27a"), false, 3)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.append(rl)
	var hint := Hud.label("%s controls this menu" % who, int(em * 0.7), Color(1, 1, 1, 0.6), false, 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.append(hint)
	_card(pause_ui, lines, em * 22)
	pause_ui.visible = true

func _owner_name(id: String) -> String:
	for i in slots.size():
		if slots[i] != null and slots[i].device_id == id: return "P%d" % (i + 1)
	return input.label(id)

# A controller dropped out mid-race (battery, Bluetooth sleep): pause and say whose.
func _check_dropped() -> void:
	if not menu.is_empty() and menu.kind != "dropped": return
	var lost := false
	for k in humans:
		if not k.finished and input.dropped(k.device_id) and not k.get_meta("cpu_drive", false): lost = true
	if lost and menu.is_empty():
		paused = true
		sfx.set_paused(true)
		sfx.play("pause")
		menu = {kind = "dropped", owner = "", row = 0, confirm = ""}
		_draw_menu()

func _update_dropped() -> void:
	var lost := false
	for k in humans:
		if not k.finished and input.dropped(k.device_id) and not k.get_meta("cpu_drive", false): lost = true
	if not lost:
		_close_menu()
		return
	# Y (not A, which is the gas everyone is pressing) hands the racer to the computer
	menu.t = menu.get("t", 0.0) + get_process_delta_time()
	if menu.t > 1.5 and input.any_pressed("assist") != null:
		for k in humans:
			if input.dropped(k.device_id): k.set_meta("cpu_drive", true)
		_close_menu()

# ======================= RACE =======================
# A cup is a set of races with points. Everyone in it (players and computer racers) stays the same for the whole cup.
const POINTS := [10, 8, 6, 5, 4, 3, 2, 1]

func new_cup() -> void:
	var entrants := []
	for i in slots.size():
		var s = slots[i]
		if s == null: continue
		entrants.append({human = true, index = i, char = s.char, veh = s.veh, eng = s.eng, whl = s.whl, paint = s.paint,
			device_id = s.device_id, assist = s.assist})
	var used := {}
	for e in entrants: used[e.char] = true
	var cpu_chars := []
	for i in Roster.CHARACTERS.size():
		if not used.has(i): cpu_chars.append(i)
	cpu_chars.shuffle()
	var sk: Dictionary = AI.SKILLS[AI.SKILL_ORDER[cpu_level]]
	for i in cpu_count:
		var ci: int = cpu_chars[i % cpu_chars.size()] if not cpu_chars.is_empty() else i % Roster.CHARACTERS.size()
		entrants.append({human = false, char = ci, veh = randi() % Roster.VEHICLES.size(), eng = randi() % Roster.ENGINES.size(),
			whl = randi() % Roster.WHEELS.size(), paint = 0, skill = sk.id, base_scale = sk.base[0] + randf() * (sk.base[1] - sk.base[0])})
	# first race: everyone starts in a shuffled order (players are no longer always at the back)
	var grid := range(entrants.size())
	grid.shuffle()
	var pts := []
	pts.resize(entrants.size())
	pts.fill(0)
	save.cpu_count = cpu_count
	save.cpu_level = cpu_level
	save.save()
	cup = {races = save.cup_races, round = 1, entrants = entrants, grid = grid, points = pts, level = AI.SKILL_ORDER[cpu_level], results = []}
	_remember_paints()

func _entrant_name(e: Dictionary) -> String:
	return Roster.CHARACTERS[e.char].name

func start_race() -> void:
	for i in MAX_PLAYERS:
		if showrooms[i] != null:
			showrooms[i].queue_free()
			showrooms[i] = null
	_clear_podium()
	lobby_ui.visible = false
	results_ui.visible = false
	menu = {}
	track.def.laps = save.laps
	_apply_volumes()
	var entrants: Array = cup.entrants
	humans = []
	var cpus := []
	var by_entrant := {}
	for ei in entrants.size():
		var e: Dictionary = entrants[ei]
		var look := {engine = Roster.ENGINES[e.eng].id, wheels = Roster.WHEELS[e.whl].id, paint = Roster.PAINTS[e.paint].id}
		var k: Kart
		if e.human:
			k = Kart.new({name = "P%d" % (e.index + 1), character = Roster.CHARACTERS[e.char], vehicle = Roster.VEHICLES[e.veh],
				stats = Roster.build_stats(e.char, e.veh, e.eng, e.whl), engine = Roster.ENGINES[e.eng], wheels = Roster.WHEELS[e.whl],
				is_human = true, player_index = e.index, device_id = e.device_id, assist = e.assist})
			if test.has("botplayers"): k.skill = AI.SKILLS[test.get("botskill", "trex")]
			humans.append(k)
		else:
			var sk: Dictionary = AI.SKILLS[e.skill]
			k = Kart.new({name = Roster.CHARACTERS[e.char].name, character = Roster.CHARACTERS[e.char], vehicle = Roster.VEHICLES[e.veh],
				stats = Roster.build_stats(e.char, e.veh, e.eng, e.whl), engine = Roster.ENGINES[e.eng], wheels = Roster.WHEELS[e.whl]})
			k.skill = sk
			k.ai_lane = (randf() * 2 - 1) * (4.0 if sk.id == "pup" else 2.5)
			k.ai_phase = randf() * 10
			k.base_scale = e.base_scale
			cpus.append(k)
		k.entrant = ei
		k.set_meta("look", look)
		by_entrant[ei] = k
	humans.sort_custom(func(a, b): return a.player_index < b.player_index)
	# a rival: on Wolf and T-Rex one computer racer picks a player to chase all race
	if cpu_level >= 1 and not cpus.is_empty() and not humans.is_empty():
		var best: Kart = cpus[0]
		for c in cpus: if c.base_scale > best.base_scale: best = c
		best.rival = humans[randi() % humans.size()]
		best.base_scale += 0.01
	karts = []
	for ei in cup.grid: karts.append(by_entrant[ei])
	for i in karts.size():
		var k: Kart = karts[i]
		k.model = RacerModel.new(k.character, k.vehicle, k.player_index if k.is_human else -1, k.get_meta("look"))
		k.model.set_flame(k.engine.flame)
		var row := i / 2
		var col := i % 2
		k.place_on_grid(track, -8 - row * 7 - col * 3, 3.6 if col else -3.6)
		k.item_prev = false
		world.add_child(k.model.root)
		k.model.sync(k, 0, 0)
	race_time = -3.6
	if has_meta("rival_told"): remove_meta("rival_told")
	last_count = 4
	finish_order = []
	end_timer = 0
	final_lap_music = false
	state = "race"
	paused = false
	for b in boxes.boxes:
		b.respawn = 0.0 if save.items_on else 1e9
		b.mesh.visible = save.items_on
	fx.reset()
	items.reset()
	extras.reset()
	order = karts.duplicate()
	for i in order.size(): order[i].place = i + 1
	for i in humans.size():
		views[i].ready = false
		views[i].camera.fov = 68
	sfx.stop_music()
	sfx.set_paused(false)
	sfx.set_screens(humans)
	sfx.start_engines(humans, karts, track)
	for i in humans.size():
		var me: int = humans[i].player_index
		var mask := 0xFFFFF & ~(1 << (RacerModel.TAG_LAYER_BASE + me)) & ~(1 << 10)
		for j in MAX_PLAYERS:
			if j != me: mask &= ~(1 << (RacerModel.OWN_LAYER_BASE + j))
		views[i].camera.cull_mask = mask
	_build_huds()
	_apply_quality()
	_layout_views()

# Item boxes call this. The item isn't handed over straight away: the box spins through the items for a moment
# first (the roulette), then lands on one.
const ROULETTE := 1.1
func _roll_item(k: Kart):
	if k.roll_time > 0: return null
	k.roll_item = items.roll(k, self)
	k.roll_time = ROULETTE
	return null

func _step_roulette(dt: float) -> void:
	for k in karts:
		if k.roll_time <= 0: continue
		k.roll_time -= dt
		if k.roll_time <= 0:
			k.roll_time = 0
			if k.finished: continue
			k.item = k.roll_item
			k.item_count = 3 if k.item == "eggs" else 1
			if k.is_human: sfx.play("pickup", k)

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

# The only words that pop up mid-race: laps, and why an item or door didn't work. No narration.
const HINTS := ["Nobody to lasso!", "Too far to lasso!", "Nobody to swap with!", "No items in the crypt!", "Sealed until lap 2!"]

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
	if race_time < 0: _countdown_gas()
	elif race_time - dt < 0: _rocket_starts()
	for k in karts:
		if fx.is_carried(k): continue
		var ctl: Dictionary
		# a player whose controller drops out mid-race is driven by the computer until the finish
		var sc_ctl = null
		var helper_on_branch: bool = k.is_human and k.branch != null and (k.assist or test.has("assistbots"))
		if not k.is_human or test.has("botplayers") or k.finished or helper_on_branch:
			sc_ctl = extras.ai_control(k, race_time)
		if helper_on_branch and sc_ctl != null:
			ctl = sc_ctl
			if not test.has("assistbots") and not input.dropped(k.device_id): ctl.item = input.state(k.device_id).item
		elif k.is_human and not k.finished and test.has("assistbots"):
			var r0 := {steer = 0.0, gas = 1.0, brake = 0.0, drift = test.has("holddrift"), item = false}
			if test.has("helpershort"): r0.steer = -1.0 if track.in_range(k.track_dist, 1250.0, 1300.0) else 0.0
			var hc0 = extras.helper_control(k, r0) if test.has("helpershort") else null
			ctl = hc0 if hc0 != null else AI.assist_control(k, track, r0)
		elif k.is_human and not k.finished and not test.has("botplayers") and not input.dropped(k.device_id):
			var raw := input.state(k.device_id)
			var r := {steer = raw.steer, gas = raw.gas_amt, brake = raw.brake_amt, drift = raw.drift, item = raw.item}
			k.aim = raw.aim_y if abs(raw.aim_y) > 0.5 else 0.0
			ctl = r
			if k.assist:
				var hc = extras.helper_control(k, r)
				ctl = hc if hc != null else AI.assist_control(k, track, r)
		else:
			ctl = AI.cpu_control(k, track, race_time, dt) if sc_ctl == null else sc_ctl
			if not k.is_human:
				# catch-up help: computer racers ease off when far ahead of the players and push when far behind
				var ref: float = k.rival.progress if k.rival != null else best_human
				var ahead: float = k.progress - ref
				var sk: Dictionary = k.skill if not k.skill.is_empty() else AI.SKILLS.pup
				k.speed_scale = k.base_scale * clampf(1.0 - ahead * 0.0011, sk.catch[0], sk.catch[1])
		if k.is_human and k.branch == null and (k.assist or test.has("assistbots")): _helper_safety(k, ctl)
		if test.has("lanebot") and k == humans[0] and k.branch == null:
			# test driver for the side routes: --lanebot=stairs drives up the staircase, =secret opens the bookcase door
			var d: float = k.track_dist
			var w: float = track.wo[track.idx(d)]
			var want = null
			if test.lanebot == "stairs" and d > 320 and d < 400: want = -(w + 3.0)
			if test.lanebot == "secret":
				if d > 400 and d < 454: want = -(w + 0.5)
				elif d >= 454 and d < 506: want = -(w + 2.8)
			if ((d > 396 and d < 432) or (test.lanebot == "secret" and d > 440 and d < 520)) and test.lanebot != "" and int(race_time * 16) != int((race_time - dt) * 16): print("LANE d=%.1f lat=%.2f wo=%.1f y=%.2f gy=%.2f sp=%.1f boost=%.2f" % [d, k.track_lateral, w, k.y, k.ground_y, k.speed, k.boost_time])
			if want != null:
				ctl.steer = AI.steer_toward(k, track, want, 6.0 + k.speed * 0.25)
				ctl.gas = 1.0; ctl.brake = 0.0; ctl.drift = false
				if int(race_time * 8) != int((race_time - dt) * 8): print("LANE d=%.1f lat=%.2f wo=%.1f y=%.2f gy=%.2f sp=%.1f" % [d, k.track_lateral, w, k.y, k.ground_y, k.speed])
		elif not k.is_human and k.branch == null: _cpu_dodge(k, ctl)
		if can_drive and k.item != null and not k.finished and k.branch == null:
			var wants: bool
			if k.is_human and not test.has("botplayers") and not test.has("assistbots"):
				if Items.DROPPABLE.has(k.item):
					# hold to trail it behind you as a guard, let go to drop it
					wants = k.item_prev and not ctl.item
					k.item_held = ctl.item
				else:
					wants = ctl.item and not k.item_prev
			else:
				wants = items.cpu_wants(k, self)
			if wants and items.use(k, self) and k.item != null: k.ai_hold = 0
		elif k.item == null: k.item_held = false
		elif k.branch != null and k.is_human and ctl.item and not k.item_prev: k.events.append("msg:No items in the crypt!")
		k.item_prev = ctl.item
		k.update(dt, track, ctl, can_drive)
		pads.check(k)
	fx.step(dt, race_time, karts)
	items.step(dt, self)
	collide_karts()
	_update_glances()
	extras.step(dt, self)
	if can_drive: _slipstreams(dt)
	boxes.update(dt, race_time, karts, _roll_item, func(_k): pass)
	_step_roulette(dt)
	for k in karts:
		if k.finished: continue
		var lap: int = max(1, int(floor(k.progress / L)) + 1)
		if k.progress >= laps * L:
			k.finished = true
			k.finish_time = race_time
			k.best_lap = min(k.best_lap, race_time - k.lap_start)
			finish_order.append(k)
			if k.is_human:
				var first := finish_order.size() == 1
				sfx.play("win" if first else "finish", k)
				input.rumble(k.device_id, 0.6, 0.6, 400)
		elif lap > k.lap:
			# a lasso or swap can pull you back over the line: crossing it again isn't a new lap time or a new flash
			var fresh: bool = lap > k.max_lap
			if fresh and k.lap >= 1 and race_time > 0: k.best_lap = min(k.best_lap, race_time - k.lap_start)
			if fresh: k.lap_start = max(race_time, 0.0) # the first lap starts at GO, not at the countdown
			k.lap = lap
			k.max_lap = max(k.max_lap, lap)
			if k.is_human and lap > 1 and fresh:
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

# The driving helper looks out for the bouncing pumpkins: it steers around them and hops their shockwave,
# so little ones aren't spun out every few seconds. (Players without the helper still have to dodge.)
func _helper_safety(k: Kart, ctl: Dictionary) -> void:
	var L := track.length
	for h in fx.hazards:
		var g: Dictionary = h.group
		if g.type != "hopper": continue
		var it: Dictionary = h.item
		var ahead: float = fposmod(float(it.at) - k.track_dist, L)
		if ahead > -1.0 and ahead < 34.0 and abs(k.track_lateral - float(it.lateral)) < g.r + 3.4:
			var hw: float = track.half_width_at(k.track_index) - 1.2
			var side := 1.0 if k.track_lateral >= float(it.lateral) else -1.0
			var want: float = float(it.lateral) + side * (g.r + 3.8)
			if abs(want) > hw:
				side = -side
				want = float(it.lateral) + side * (g.r + 3.8)
			want = clampf(want, -hw, hw)
			ctl.steer = AI.steer_toward(k, track, want, AI.look_ahead(k, track, 6, 0.4))
		# if it still clips one, it bounces off gently instead of spinning out
		if abs(ahead) < 5.0 or ahead > L - 3.0: k.hazard_immune[g.name] = max(k.hazard_immune.get(g.name, 0.0), 0.4)
		var s: Dictionary = h.state
		if g.has("wave") and s.has("x"):
			var wd := Vector2(k.x - s.x, k.z - s.z).length()
			# anywhere the shockwave can reach, it rolls under the helper's kart (a ring can start and hit in one step,
			# so this can't wait until it is visible)
			if wd < float(g.wave.r) + 4.0: k.hazard_immune[g.name + "_wave"] = 0.3
			if s.get("wave_on", false) and wd > g.r and wd > s.wave_r - 0.6 and wd - s.wave_r < 3.5:
				if k.y <= 0.0001 and k.get_meta("helper_hop", -10.0) < race_time - 0.8:
					k.vy = Kart.HOP_VY
					k.hop_time = 0.0
					k.set_meta("helper_hop", race_time)

# Computer racers see the bouncing pumpkins coming too. How often they steer around one depends on their level
# (Pup still blunders into plenty), but none of them get the helper's free bounce or hop.
const CPU_DODGE := {pup = 0.45, wolf = 0.75, trex = 0.92}
func _cpu_dodge(k: Kart, ctl: Dictionary) -> void:
	var L := track.length
	var chance: float = CPU_DODGE.get(k.skill.get("id", "pup"), 0.5)
	var plans: Dictionary = k.get_meta("dodge_plans", {})
	for h in fx.hazards:
		var g: Dictionary = h.group
		if g.type != "hopper": continue
		var it: Dictionary = h.item
		# the shockwave covers most of the road, so the real dodge is hopping it as the ring arrives
		var s: Dictionary = h.state
		if g.has("wave") and s.get("wave_on", false) and s.has("x"):
			var wd := Vector2(k.x - s.x, k.z - s.z).length()
			if wd > g.r and wd > s.wave_r - 0.6 and wd - s.wave_r < 3.5 and k.y <= 0.0001:
				var wkey := "%s|%s|w%d" % [g.name, str(it.at), int(floor((race_time + float(it.get("phase", 0.0))) / float(g.period)))]
				if not plans.has(wkey):
					if plans.size() > 24: plans.clear()
					plans[wkey] = randf() < chance
					k.set_meta("dodge_plans", plans)
				if plans[wkey] and k.get_meta("helper_hop", -10.0) < race_time - 0.8:
					# a well-timed hop clears the ring, exactly like a player's
					k.vy = Kart.HOP_VY
					k.hop_time = 0.0
					k.set_meta("helper_hop", race_time)
		var ahead: float = fposmod(float(it.at) - k.track_dist, L)
		if ahead < 0.5 or ahead > 30.0 or abs(k.track_lateral - float(it.lateral)) > g.r + 3.0: continue
		# decide once per pumpkin per lap whether this racer spots it
		var key := "%s|%s|%d" % [g.name, str(it.at), k.lap]
		if not plans.has(key):
			if plans.size() > 24: plans.clear()
			plans[key] = randf() < chance
			k.set_meta("dodge_plans", plans)
		if not plans[key]: continue
		var hw: float = track.half_width_at(k.track_index) - 1.2
		var side := 1.0 if k.track_lateral >= float(it.lateral) else -1.0
		var want: float = float(it.lateral) + side * (g.r + 3.4)
		if abs(want) > hw:
			side = -side
			want = float(it.lateral) + side * (g.r + 3.4)
		ctl.steer = AI.steer_toward(k, track, clampf(want, -hw, hw), AI.look_ahead(k, track, 6, 0.4))
		if ahead < 4.0: k.hazard_immune[g.name] = max(k.hazard_immune.get(g.name, 0.0), 0.3) # squeezed past it
		return

# Rocket start: press the gas while the "1" is showing. Holding it from the very start makes the engine sputter.
func _countdown_gas() -> void:
	for k in karts:
		var down := false
		if k.is_human and not test.has("botplayers") and not test.has("assistbots"):
			down = input.state(k.device_id).gas_amt > 0.1
		elif not k.is_human or test.has("botplayers"):
			if not k.has_meta("start_plan"):
				var sk: Dictionary = k.skill if not k.skill.is_empty() else AI.SKILLS.wolf
				k.set_meta("start_plan", -0.3 - randf() * 0.6 if randf() < sk.start else (-2.5 if randf() < 0.3 else -1.3))
			down = race_time >= k.get_meta("start_plan")
		if down and k.gas_since == null: k.gas_since = race_time
		elif not down: k.gas_since = null

func _rocket_starts() -> void:
	for k in karts:
		if k.has_meta("start_plan"): k.remove_meta("start_plan")
		var helper: bool = k.is_human and k.assist
		if helper: k.gas_since = -0.5 # the helper always gets a good start
		if k.gas_since == null: continue
		var t: float = k.gas_since
		if t >= -1.0:
			k.give_boost(1.4)
			k.events.append("msg:Rocket start!")
		elif t < -1.8:
			k.stun_time = 0.7
			k.events.append("msg:Too early! Sputter…")
			k.events.append("sputter")
		k.gas_since = null

# Slipstream: tuck in right behind someone for about a second and you shoot past with a burst of speed.
func _slipstreams(dt: float) -> void:
	for a in karts:
		if a.finished or a.speed < 14 or a.y > 0.4 or fx.is_carried(a):
			a.draft_time = min(0.0, a.draft_time + dt) if a.draft_time < 0 else max(0.0, a.draft_time - dt * 2)
			continue
		var fx_ := sin(a.heading)
		var fz := cos(a.heading)
		var found := false
		for b in karts:
			if b == a or fx.is_carried(b) or b.speed < 10: continue
			var dx: float = b.x - a.x
			var dz: float = b.z - a.z
			var along := dx * fx_ + dz * fz
			if along < 2.5 or along > 15: continue
			var side: float = abs(dx * fz - dz * fx_)
			if side > 1.9 or abs(b.ground_y + b.y - a.ground_y - a.y) > 2: continue
			found = true
			break
		if found and a.draft_time >= 0:
			a.draft_time += dt
			if a.draft_time >= 1.0:
				a.give_boost(1.0)
				a.events.append("slipstream")
				a.draft_time = -2.0 # a short wait before the next one
		elif a.draft_time < 0: a.draft_time = min(0.0, a.draft_time + dt)
		else: a.draft_time = max(0.0, a.draft_time - dt * 2)

func fix_lap(k: Kart) -> void:
	var lap: int = max(1, int(floor(k.progress / track.length)) + 1)
	if lap < k.lap: k.lap = lap

func snap_cam(k: Kart) -> void:
	var i := humans.find(k)
	if i >= 0: views[i].ready = false

# drivers glance at a racer right alongside them (the model turns the driver's body toward them)
func _update_glances() -> void:
	for a in karts:
		var best := 81.0
		var want := 0.0
		var fx_: float = sin(a.heading)
		var fz_: float = cos(a.heading)
		for b in karts:
			if b == a: continue
			var dx: float = b.x - a.x
			var dz: float = b.z - a.z
			var d2 := dx * dx + dz * dz
			if d2 >= best: continue
			var ang := atan2(dx * fz_ - dz * fx_, dx * fx_ + dz * fz_)
			if abs(ang) < 0.5 or abs(ang) > 2.2: continue # ahead or behind: just keep driving
			if abs(b.ground_y - a.ground_y) > 2.5: continue # on another level of the road
			best = d2
			want = clampf(ang, -0.75, 0.75)
		a.glance = want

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
			# heavier racers shove lighter ones
			var ma: float = a.stats.mass * (3.0 if a.bolt_time > 0 else 1.0)
			var mb: float = b.stats.mass * (3.0 if b.bolt_time > 0 else 1.0)
			var wa := mb / (ma + mb)
			var wb := ma / (ma + mb)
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
					"hopland": sfx.play("land", k, 0.3); input.rumble(k.device_id, 0.15, 0.1, 60)
					"launch": sfx.play("launch", k); input.rumble(k.device_id, 0.3, 0.6, 200)
					"wisp": sfx.play("wisp", k)
					"rescue": sfx.play("rescue", k)
					"slip": sfx.play("slip", k); input.rumble(k.device_id, 0.7, 0.5, 400)
					"stomp": sfx.play("stomp", k); input.rumble(k.device_id, 1, 1, 500)
					"lassoed": sfx.play("yanked", k); input.rumble(k.device_id, 0.6, 0.6, 300)
					"lasso": sfx.play("lasso", k)
					"swap": sfx.play("swap", k)
					"swapped": sfx.play("swap", k)
					"blocked": sfx.play("blocked", k)
					"shield": sfx.play("shield", k)
					"roar": sfx.play("roar", k)
					"use:oil", "use:eggs", "use:weed", "use:bat", "use:chicken", "use:hands", "use:ghost": sfx.use_item(e.substr(4), k)
					"sputter": sfx.play("sputter", k); input.rumble(k.device_id, 0.4, 0.2, 300)
					"candy": sfx.play("candy", k)
					_:
						if e.begins_with("msg:"):
							if e.substr(4) in HINTS: flash(k, e.substr(4), 1.3)
						elif e.begins_with("spark"):
							sfx.play(e, k)
							input.rumble(k.device_id, 0.35, 0.6, 140) # a clear buzz for each new spark color
		else:
			# computer racers: players driving near them hear it
			for e in k.events: sfx.kart_event(e, k)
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

# After a race: places, times, points this race and the cup so far. New track records show here (never mid-race).
func show_results() -> void:
	state = "results"
	results_time = 0
	sfx.stop_engines()
	var res := _sorted_results()
	# points and records
	var gained := {}
	for i in res.size():
		var k: Kart = res[i]
		var p: int = POINTS[i] if i < POINTS.size() else 0
		gained[k] = p
		cup.points[k.entrant] += p
	var best_lap := INF
	var best_lap_k: Kart = null
	for k in humans:
		if k.best_lap < best_lap:
			best_lap = k.best_lap
			best_lap_k = k
	var best_race_k: Kart = null
	for k in res:
		if k.is_human and k.finished:
			best_race_k = k
			break
	var news := {}
	if best_lap_k != null:
		news = save.try_records(track.def.id, best_lap, best_race_k.finish_time if best_race_k != null else 0.0,
			"%s, P%d" % [best_lap_k.character.name, best_lap_k.player_index + 1], track.def.laps)
		if news.has("race") and best_race_k != best_lap_k:
			var r: Dictionary = save.records[track.def.id]
			r.best_race_by = "%s, P%d" % [best_race_k.character.name, best_race_k.player_index + 1]
	if not news.is_empty(): save.save()
	cup.results.append(res.map(func(k): return k.entrant))
	var last_race: bool = cup.round >= cup.races
	sfx.play_music("podium" if last_race else "menu")

	var em := _em()
	var lines := []
	var title := "Race results" if cup.races == 1 else "Race %d of %d" % [cup.round, cup.races]
	var t := Hud.label(title, int(em * 2.0), Color("#ffb347"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.append(t)
	var grid := GridContainer.new()
	grid.columns = 7 if cup.races > 1 else 5
	grid.add_theme_constant_override("h_separation", int(em * 0.8))
	grid.add_theme_constant_override("v_separation", int(em * 0.15))
	if cup.races > 1:
		for h in ["", "", "", "", "Time", "Race", "Cup"]:
			var hl := Hud.label(h, int(em * 0.7), Color(1, 1, 1, 0.6), false, 0)
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(hl)
	for i in res.size():
		var k: Kart = res[i]
		grid.add_child(Hud.label("%d%s" % [i + 1, Hud.ordinal_suffix(i + 1)], int(em * 1.05), Color("#ffe27a")))
		grid.add_child(_who_chip(k, em))
		var pic := TextureRect.new()
		pic.texture = Roster.portrait(k.character.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(em * 1.5, em * 1.5)
		grid.add_child(pic)
		grid.add_child(Hud.label(k.character.name, int(em * 1.05), Color.WHITE, false))
		var tt := "—"
		if k.finished: tt = SaveData.fmt_time(k.finish_time)
		var tl := Hud.label(tt, int(em * 0.95), Color(1, 1, 1, 0.85), false)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(tl)
		if cup.races > 1:
			var gl := Hud.label("+%d" % gained[k], int(em * 0.95), Color("#7dff9a"), false)
			gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(gl)
			var cl := Hud.label(str(cup.points[k.entrant]), int(em * 1.05), Color.WHITE)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(cl)
	lines.append(grid)
	if news.has("lap"):
		var nl := Hud.label("New track record!  Best lap %s by %s" % [SaveData.fmt_time(best_lap), news_name(best_lap_k)], int(em * 0.95), Color("#ffe27a"))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.append(nl)
	if news.has("race"):
		var nr := Hud.label("New track record!  Fastest race %s by %s" % [SaveData.fmt_time(best_race_k.finish_time), news_name(best_race_k)], int(em * 0.95), Color("#ffe27a"))
		nr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.append(nr)
	var next := "see the podium" if last_race else "next race"
	lines.append(_button_line(["A", " " + next + "      ", "B", " back to the lobby"], int(em * 0.9), Color(1, 1, 1, 0.85)))
	_card(results_ui, lines)
	results_ui.visible = true

func news_name(k: Kart) -> String:
	return "%s (P%d)" % [k.character.name, k.player_index + 1]

func _who_chip(k: Kart, em: float) -> Label:
	var who := Hud.label("P%d" % (k.player_index + 1) if k.is_human else "CPU", int(em * 0.85), Color.WHITE, true, 0)
	var sb := Hud.rounded(Roster.PLAYER_COLORS[k.player_index] if k.is_human else Color("#555555"), 8)
	sb.content_margin_left = 8; sb.content_margin_right = 8
	who.add_theme_stylebox_override("normal", sb)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return who

func update_results(dt: float) -> void:
	results_time += dt
	if results_time < 2.5: return # everyone is still pumping A (gas) as they cross the line
	if results_ui.has_meta("confirm"):
		for k in humans:
			if input.pressed(k.device_id, "confirm"):
				results_ui.remove_meta("confirm")
				enter_lobby()
				return
			if input.pressed(k.device_id, "back"):
				results_ui.remove_meta("confirm")
				results_ui.get_child(0).visible = true
				if results_ui.has_meta("ask"): (results_ui.get_meta("ask") as Node).queue_free()
				sfx.play("back")
				return
		return
	for k in humans:
		if input.pressed(k.device_id, "confirm"):
			results_ui.visible = false
			if cup.round >= cup.races:
				show_podium()
			else:
				_next_round()
			return
		if input.pressed(k.device_id, "back"):
			# leaving a cup in the middle asks first
			results_ui.set_meta("confirm", true)
			var em := _em()
			var q := Hud.label("Leave the cup and go back to the lobby?" if cup.races > 1 and cup.round < cup.races else "Go back to the lobby?", int(em * 1.2), Color.WHITE)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			results_ui.get_child(0).visible = false
			var holder := Control.new()
			holder.set_anchors_preset(Control.PRESET_FULL_RECT)
			results_ui.add_child(holder)
			results_ui.set_meta("ask", holder)
			_card(holder, [q, _button_line(["A", " Yes      ", "B", " No"], int(em))], em * 22)
			sfx.play("select")
			return

func _next_round() -> void:
	# the next grid is the cup standings in reverse: the leader starts at the back
	var idx := range(cup.entrants.size())
	idx.sort_custom(func(a, b):
		if cup.points[a] != cup.points[b]: return cup.points[a] < cup.points[b]
		return cup.results[-1].find(a) > cup.results[-1].find(b))
	cup.grid = idx
	cup.round += 1
	for k in karts: k.model.root.queue_free()
	karts = []
	start_race()

func restart_race() -> void:
	for k in karts: k.model.root.queue_free()
	karts = []
	start_race()

func _cup_standings() -> Array:
	var idx := range(cup.entrants.size())
	idx.sort_custom(func(a, b):
		if cup.points[a] != cup.points[b]: return cup.points[a] > cup.points[b]
		return cup.results[-1].find(a) < cup.results[-1].find(b))
	return idx

# ======================= PODIUM =======================
# The top three on a stage at the start line, the winner bouncing, confetti, and the standings beside them.
var podium_nodes: Array = []
var podium_models: Array = []

func _clear_podium() -> void:
	for n in podium_nodes:
		if is_instance_valid(n): n.queue_free()
	podium_nodes = []
	podium_models = []

func show_podium() -> void:
	state = "podium"
	results_time = 0
	for h in huds: h.visible = false
	if overview != null: overview.visible = false
	for k in karts: k.model.root.visible = false
	_layout_views()
	var standings := _cup_standings()
	# trophies for players who made the top three of a cup
	if cup.races > 1:
		save.cups_finished += 1
		for place in min(3, standings.size()):
			var e: Dictionary = cup.entrants[standings[place]]
			if e.human:
				save.add_trophy(Roster.CHARACTERS[e.char].id, place + 1)
				if place == 0 and cup.level == "trex": save.trex_cup_won = true
		save.save()
	# the stage: three blocks across the road, a little way past the start line
	var base := track.point_at(30, 0)
	var root := Node3D.new()
	root.position = Vector3(base.x, base.y, base.z)
	root.rotation.y = base.heading
	world.add_child(root)
	podium_nodes.append(root)
	var heights := [1.7, 1.15, 0.7]
	var xs := [0.0, -3.6, 3.6]
	var cols := [Color("#ffd23d"), Color("#d8dee9"), Color("#e08a4a")]
	for place in min(3, standings.size()):
		var blk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.3, heights[place], 3.3)
		blk.mesh = bm
		blk.material_override = TrackBuilder.lit(Color("#2c2246"), {roughness = 0.5})
		blk.position = Vector3(xs[place], heights[place] / 2, 0)
		root.add_child(blk)
		var trim := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(3.4, 0.14, 3.4)
		trim.mesh = tm
		trim.material_override = TrackBuilder.lit(cols[place], {emission = cols[place], energy = 0.8})
		trim.position = Vector3(xs[place], heights[place], 0)
		root.add_child(trim)
		var num := Label3D.new()
		num.text = str(place + 1)
		num.font = load("res://fonts/LilitaOne-Regular.ttf")
		num.font_size = 160
		num.outline_size = 24
		num.modulate = cols[place]
		num.position = Vector3(xs[place], heights[place] * 0.5, 1.68)
		num.pixel_size = 0.006
		root.add_child(num)
		var e: Dictionary = cup.entrants[standings[place]]
		var look := {engine = Roster.ENGINES[e.eng].id, wheels = Roster.WHEELS[e.whl].id, paint = Roster.PAINTS[e.paint].id}
		var m := RacerModel.new(Roster.CHARACTERS[e.char], Roster.VEHICLES[e.veh], -1, look)
		m.pose()
		m.root.position = Vector3(xs[place], heights[place] + 0.07, 0)
		m.root.rotation.y = 0.0 # facing the camera (which stands in front of the stage)
		root.add_child(m.root)
		podium_models.append({model = m, place = place, y = heights[place] + 0.07})
		var tag := Label3D.new()
		tag.text = Roster.CHARACTERS[e.char].name + ("  P%d" % (e.index + 1) if e.human else "")
		tag.font = load("res://fonts/LilitaOne-Regular.ttf")
		tag.font_size = 64
		tag.outline_size = 14
		tag.outline_modulate = Roster.PLAYER_COLORS[e.index] if e.human else Color("#333333")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = 0.008
		tag.position = Vector3(xs[place], heights[place] + 3.0, 0)
		root.add_child(tag)
	# confetti over the winner
	var conf := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.09)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.vertex_color_use_as_albedo = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = cm
	conf.mesh = q
	conf.amount = 260
	conf.lifetime = 4.0
	conf.position = Vector3(0, 7.5, 0)
	conf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	conf.emission_box_extents = Vector3(6, 0.5, 3)
	conf.direction = Vector3(0, -1, 0)
	conf.spread = 25
	conf.initial_velocity_min = 0.5
	conf.initial_velocity_max = 2.0
	conf.gravity = Vector3(0, -1.6, 0)
	conf.angular_velocity_min = -300
	conf.angular_velocity_max = 300
	conf.particle_flag_rotate_y = true
	var cg := Gradient.new()
	cg.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	cg.colors = PackedColorArray([Color("#ff4d5e"), Color("#ffd23d"), Color("#45e07a"), Color("#3da5ff"), Color("#c45cff"), Color("#ff9a3c")])
	conf.color_initial_ramp = cg
	root.add_child(conf)
	conf.emitting = true
	var light := OmniLight3D.new()
	light.light_energy = 3.0
	light.omni_range = 14
	light.light_color = Color("#fff1c8")
	light.position = Vector3(0, 6, 5)
	root.add_child(light)
	set_meta("podium_root", root)
	sfx.play_music("podium")
	# the standings card on the side
	var em := _em()
	var lines := []
	var title := "Cup results" if cup.races > 1 else "Winner!"
	var t := Hud.label(title, int(em * 1.6), Color("#ffb347"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.append(t)
	if cup.races > 1:
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", int(em * 0.6))
		for i in standings.size():
			var e: Dictionary = cup.entrants[standings[i]]
			g.add_child(Hud.label("%d%s" % [i + 1, Hud.ordinal_suffix(i + 1)], int(em * 0.85), Color("#ffe27a")))
			var chip := Hud.label("P%d" % (e.index + 1) if e.human else "CPU", int(em * 0.7), Color.WHITE, true, 0)
			var sb := Hud.rounded(Roster.PLAYER_COLORS[e.index] if e.human else Color("#555555"), 8)
			sb.content_margin_left = 6; sb.content_margin_right = 6
			chip.add_theme_stylebox_override("normal", sb)
			g.add_child(chip)
			g.add_child(Hud.label(Roster.CHARACTERS[e.char].name, int(em * 0.85), Color.WHITE, false))
			g.add_child(Hud.label("%d pts" % cup.points[standings[i]], int(em * 0.85), Color.WHITE, false))
		lines.append(g)
		var winner: Dictionary = cup.entrants[standings[0]]
		if winner.human:
			var tl := Hud.label("Gold trophy for %s!" % Roster.CHARACTERS[winner.char].name, int(em * 0.85), Color("#ffe27a"))
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.append(tl)
		var unlocked := []
		for p in Roster.PAINTS:
			if p.has("unlock") and save.paint_unlocked(p) and not p.id in cup.get("had_paint", []): unlocked.append(p.name)
		if not unlocked.is_empty():
			var ul := Hud.label("New paint unlocked: " + ", ".join(unlocked), int(em * 0.8), Color("#7dff9a"))
			ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.append(ul)
	lines.append(_button_line(["A", " race again   ", "B", " lobby"], int(em * 0.8), Color(1, 1, 1, 0.85)))
	var vb := _card(results_ui, lines)
	# move the card to the right side so the podium shows
	var center: CenterContainer = results_ui.get_child(results_ui.get_child_count() - 1)
	center.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	center.offset_left = -get_viewport().get_visible_rect().size.x * 0.3
	center.offset_right = -get_viewport().get_visible_rect().size.x * 0.02
	results_ui.color = Color(0, 0, 0, 0)
	results_ui.visible = true

func update_podium(dt: float) -> void:
	results_time += dt
	var root: Node3D = get_meta("podium_root") if has_meta("podium_root") else null
	if root != null and is_instance_valid(root):
		# camera: in front of the stage, easing in
		var cam: Camera3D = views[0].camera
		var fwd := Vector3(sin(root.rotation.y), 0, cos(root.rotation.y))
		var side := Vector3(cos(root.rotation.y), 0, -sin(root.rotation.y))
		var ease_in: float = min(1.0, results_time / 2.5)
		var dist: float = lerp(16.0, 11.0, ease_in * ease_in * (3 - 2 * ease_in))
		# aim a little to one side so the stage sits left of the standings card
		var target := root.position + Vector3(0, 1.9, 0) + side * 3.2
		cam.position = target + fwd * dist + Vector3(0, 1.6, 0)
		cam.look_at(target)
		cam.fov = 50
		for pm in podium_models:
			var m: RacerModel = pm.model
			if pm.place == 0:
				# the winner hops and spins
				m.root.position.y = pm.y + abs(sin(results_time * 3.2)) * 0.8
				m.root.rotation.y = sin(results_time * 1.6) * 0.6
			else:
				m.root.position.y = pm.y + abs(sin(results_time * 2.0 + pm.place)) * 0.2
		fx.animate(dt, time, 0, [], [])
		_apply_ambience(0, null)
	if results_time < 2.0: return
	for k in humans:
		if input.pressed(k.device_id, "confirm"):
			results_ui.visible = false
			results_ui.color = Color(0.04, 0.02, 0.08, 0.55)
			for h in huds: h.visible = true
			new_cup_again()
			return
		if input.pressed(k.device_id, "back"):
			results_ui.color = Color(0.04, 0.02, 0.08, 0.55)
			enter_lobby()
			return

func new_cup_again() -> void:
	# same players and computer racers, fresh points
	cup.round = 1
	cup.races = save.cup_races
	cup.points.fill(0)
	cup.results = []
	var grid := range(cup.entrants.size())
	grid.shuffle()
	cup.grid = grid
	_remember_paints()
	for k in karts: k.model.root.queue_free()
	karts = []
	start_race()

func _remember_paints() -> void:
	var had := []
	for p in Roster.PAINTS:
		if save.paint_unlocked(p): had.append(p.id)
	cup.had_paint = had

func update_pause() -> void:
	if not menu.is_empty():
		update_menu(0.0)
		return
	_check_dropped()
	if not menu.is_empty(): return
	for k in humans:
		if input.pressed(k.device_id, "start"):
			open_pause(k.device_id)
			return
	# the keyboard (Esc) can pause too; a spare controller nobody joined with can't
	for kb in ["kb1", "kb2"]:
		if input.pressed(kb, "start"):
			open_pause(kb)
			return

# ======================= cameras =======================
# how a kart is drawn: turned over with the upside-down gallery on the final lap (not in the secret passage)
func _set_vis(k: Kart) -> void:
	var inside: bool = k.branch == null and abs(k.track_lateral) < track.wo[track.idx(k.track_dist)] + 0.5 and not fx.is_carried(k)
	k.vis_xf = track.flip_xf(k.track_dist) if inside else Transform3D.IDENTITY

func update_cam(i: int, k: Kart, dt: float) -> void:
	if i == 0 and has_meta("free_cam"): return
	var v: Dictionary = views[i]
	var cam: Camera3D = v.camera
	if not v.ready: v.yaw = k.heading
	var d := wrapf(k.heading - v.yaw, -PI, PI)
	v.yaw += d * min(1.0, (5.2 if k.drifting else 6.0) * dt) # keep the corner exit in view
	var dist := 7.2
	var h := 3.1
	# in a drift the camera slides a little to the outside of the turn, so you see the kart side-on as it swings round
	var side_t: float = -k.drift_dir * 0.6 if k.drifting else 0.0
	v.side = v.get("side", 0.0) + (side_t - v.get("side", 0.0)) * min(1.0, 3.0 * dt)
	var tx: float = k.x - sin(v.yaw) * dist - cos(v.yaw) * v.side
	var tz: float = k.z - cos(v.yaw) * dist + sin(v.yaw) * v.side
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
	cam.rotate_object_local(Vector3.FORWARD, v.side * 0.025) # a slight tilt into the slide
	var target_fov: float = 68 + max(0.0, k.speed) * 0.18 + (8.0 if k.boost_time > 0 else 0.0)
	v.fov += (target_fov - v.fov) * min(1.0, 4 * dt)
	cam.fov = v.fov
	if k.vis_xf != Transform3D.IDENTITY: cam.global_transform = k.vis_xf * cam.global_transform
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
	if state == "podium":
		update_podium(dt)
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
		for k in karts:
			_set_vis(k)
			k.model.sync(k, dt, time)
		for i in humans.size(): update_cam(i, humans[i], dt)
		fx.animate(dt, time, race_time, humans, karts)
		items.animate(dt, time)
		extras.animate(dt, time, race_time)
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
		slots[i] = {device_id = "t%d" % i, char = (i * 3) % Roster.CHARACTERS.size(), veh = i % 3, eng = (i + int(test.get("eng", "0"))) % Roster.ENGINES.size(),
			whl = (i * 3 + int(test.get("whl", "0"))) % Roster.WHEELS.size(), paint = int(test.get("paint", "0")), row = i % 5, assist = test.has("assist"), ready = false,
			prev_bars = {}, flash = {}, flash_t = 0.0}
	cpu_count = int(test.get("cpus", "4"))
	if test.has("veh"):
		for i in np: slots[i].veh = int(test.veh)
	if test.has("char"):
		for i in np: slots[i].char = int(test.char)
	if test.has("level"): cpu_level = maxi(0, AI.SKILL_ORDER.find(test.level))
	if mode == "garage":
		await _render_garage(test.get("out", "/tmp/garage"))
		get_tree().quit()
		return
	if mode == "icons":
		await _render_icons(test.get("out", "res://icons"))
		get_tree().quit()
		return
	if mode == "lobby":
		if test.has("flash"):
			slots[0].flash = {speed = 2, accel = -2}
			slots[0].flash_t = 99.0
		await _wait(1.5)
		await _shot(shots, "lobby")
		get_tree().quit()
		return
	new_cup()
	if test.has("humanfirst"):
		# put the players at the front of the grid (for screenshots)
		cup.grid.sort_custom(func(a, b): return cup.entrants[a].human and not cup.entrants[b].human)
	start_race()
	if mode == "sim":
		# physics only, as fast as possible: a whole race with every racer driven by the computer
		var t_start := Time.get_ticks_msec()
		var rescues := 0
		var events := {}
		var per := {}
		while (state == "race" or (test.has("full") and finish_order.size() < karts.size())) and race_time < float(test.get("seconds", "400")):
			step_race(STEP)
			# set pieces (wall ghosts, pendulum, trunks, ...) hit karts from their per-frame code: run them too
			fx.animate(STEP, race_time, race_time, humans, karts)
			for k in karts:
				for e in k.events:
					events[e] = events.get(e, 0) + 1
					if e.begins_with("spark") or e == "boost" or e.begins_with("hit:"):
						if not per.has(k): per[k] = {}
						per[k][e] = per[k].get(e, 0) + 1
				k.events.clear()
		var lead: float = _sorted_results()[0].progress
		for k in _sorted_results():
			print("    %-10s behind=%.0fm candy=%d %s" % [k.character.name, lead - k.progress if not k.finished else 0.0, k.candy, str(per.get(k, {}))])
		print("SIM wall_ms=%d race_time=%.1f state=%s" % [Time.get_ticks_msec() - t_start, race_time, state])
		print("SIM events ", events)
		for k in _sorted_results():
			print("  %s %-10s %-10s %-5s place=%d lap=%d finished=%s time=%.1f" % ["P" if k.is_human else "C", k.character.name, k.vehicle.id, k.skill.get("id", "-"), k.place, k.lap, k.finished, k.finish_time])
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
		if shots != "" and test.has("driftshot"):
			# pictures of player 1 mid-drift, at most one every 1.5 s
			var dk: Kart = humans[0]
			if dk.drifting and dk.y < 0.1 and dk.drift_time > float(test.driftshot) and race_time >= next_shot:
				await _shot(shots, "drift_%03d_%s" % [int(race_time * 10), "right" if dk.drift_dir > 0 else "left"])
				next_shot = race_time + 1.5
		elif shots != "" and race_time >= next_shot:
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
					for k in karts:
						_set_vis(k)
						k.model.sync(k, STEP, time)
					for i in humans.size(): update_cam(i, humans[i], STEP if n > 0 else 1.0)
				fx.animate(0.016, time, race_time, humans, karts)
				await get_tree().process_frame
				await _shot(shots, "tour_%s" % spot)
			break
		if test.has("pauseat") and race_time > float(test.pauseat) and not has_meta("pause_done"):
			set_meta("pause_done", true)
			await _press("t1", "start")
			await _wait(0.5)
			await _shot(shots, "pause_menu")
			await _press("t0", "back") # P1 can't close P2's menu
			for n in 3: await _press("t1", "down")
			await _press("t1", "confirm")
			await _wait(0.3)
			await _shot(shots, "pause_confirm_quit")
			await _press("t1", "back")
			await _press("t1", "up"); await _press("t1", "up"); await _press("t1", "up")
			await _press("t1", "confirm")
			print("PAUSE TEST paused=%s state=%s" % [paused, state])
		if test.has("dropat") and race_time > float(test.dropat) and not has_meta("drop_done"):
			set_meta("drop_done", true)
			var keep = input.fake["t2"]
			input.fake.erase("t2")
			await _wait(0.5)
			await _shot(shots, "controller_dropped")
			print("DROP TEST paused=%s menu=%s" % [paused, menu.get("kind", "")])
			input.fake["t2"] = keep
			await _wait(0.5)
			print("RECONNECT paused=%s menu=%s" % [paused, menu.get("kind", "")])
		if test.has("boostat") and race_time > float(test.boostat) and not has_meta("boost_done"):
			# fire player 1's boost for screenshots of the rocket blast
			set_meta("boost_done", true)
			humans[0].give_boost(2.0)
		if test.has("demo") and race_time > float(test.demo) and not has_meta("demo_done"):
			# drop every new item right in front of player 1 for a screenshot
			set_meta("demo_done", true)
			var me: Kart = humans[0]
			me.aim = 1.0
			items.drop_weed(me)
			items.drop_egg(me)
			items.throw_bat(me)
			items.zombie_hands(me, self, me.progress + 26)
			for o in karts:
				if o != me and o.progress < me.progress: items.chicken_bomb(o, self); break
			me.ghost_time = 4.0; me.ghostly_time = 4.0
			me.item = "eggs"; me.item_count = 2; me.item_held = true
		if test.has("btour") and race_time > 0 and extras.sc != null:
			# screenshots along the shortcut
			var br: Track = extras.sc.track
			extras.sealed = false
			for spot in test.btour.split(","):
				for n in 90:
					var k: Kart = humans[0]
					var p := br.point_at(float(spot) - 8, 0)
					if n == 0:
						k.x = p.x; k.z = p.z; k.heading = p.heading; k.speed = 0
						k.branch = br
						k.branch_info = extras.info()
						k.b_index = br.idx(float(spot) - 8); k.b_dist = float(spot) - 8
					k.speed = 0; k.x = p.x; k.z = p.z; k.heading = p.heading
					step_race(STEP)
					for kk in karts: kk.model.sync(kk, STEP, time)
					update_cam(0, k, STEP if n > 0 else 1.0)
				extras.animate(0.5, time, race_time)
				await get_tree().process_frame
				await _shot(shots, "btour_%s" % spot)
			break
		if test.has("teleport") and race_time > 0 and not has_meta("tp"):
			set_meta("tp", true)
			for k in humans: k.move_to(track, float(test.teleport), 0)
	if test.has("flow"):
		# results -> podium (and the pause menu earlier, see pauseat): screenshots of each screen
		var guard := 0
		while state == "race" and guard < 20000:
			for n in 240: step_race(STEP)
			guard += 1
			await get_tree().process_frame
		await _wait(2.0)
		await _shot(shots, "flow_results")
		await _press("t0", "confirm")
		await _wait(3.0)
		await _shot(shots, "flow_after_results_" + state)
		if state == "podium":
			await _wait(2.5)
			await _shot(shots, "flow_podium")
	var ms := Time.get_ticks_msec() - t0
	print("AUTOTEST frames=%d ms=%d fps=%.1f race_time=%.1f state=%s" % [frames, ms, frames * 1000.0 / max(1, ms), race_time, state])
	for k in _sorted_results():
		print("  %s %s place=%d lap=%d progress=%.0f finished=%s time=%.1f" % ["P" if k.is_human else "C", k.character.name, k.place, k.lap, k.progress, k.finished, k.finish_time])
	if shots != "": await _shot(shots, "final")
	get_tree().quit()

# Pictures of every ride with every engine, set of wheels and paint (for checking the ride builder),
# plus the engine and wheel icons the lobby shows (written to res://icons/engine-*.png, wheels-*.png).
func _render_garage(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var sr := Showroom.new(Vector2i(640, 400), Color("#2a2140"))
	add_child(sr)
	sr.spin_speed = 0.0
	var ch: Dictionary = Roster.CHARACTERS[int(test.get("char", "0"))]
	var combos := []
	for v in Roster.VEHICLES.size():
		for e in Roster.ENGINES: combos.append([v, {engine = e.id, wheels = "standard", paint = "classic"}, "%s_engine_%s" % [Roster.VEHICLES[v].id, e.id]])
		for w in Roster.WHEELS: combos.append([v, {engine = "putt", wheels = w.id, paint = "classic"}, "%s_wheels_%s" % [Roster.VEHICLES[v].id, w.id]])
	for p in Roster.PAINTS: combos.append([0, {engine = "rocket", wheels = "slick", paint = p.id}, "kart_paint_%s" % p.id])
	if test.has("only"): combos = combos.filter(func(c): return str(c[2]).contains(test.only))
	for c in combos:
		sr.show_ride(ch, Roster.VEHICLES[c[0]], c[1])
		sr.turntable.rotation.y = float(test.get("yaw", "2.4"))
		sr.spin = sr.turntable.rotation.y
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		sr.get_texture().get_image().save_jpg(out.path_join(c[2] + ".jpg"), 0.88)
	sr.queue_free()
	# icons: each part alone on a transparent background
	var ic := Showroom.new(Vector2i(256, 256))
	add_child(ic)
	ic.stage.visible = false
	for kind in ["engine", "wheels"]:
		var list: Array = Roster.ENGINES if kind == "engine" else Roster.WHEELS
		for e in list:
			var n := RideParts.icon_node(kind, e.id)
			ic.add_child(n)
			var box := AABB()
			var first := true
			for m in n.find_children("*", "MeshInstance3D", true, false):
				var bb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				box = bb if first else box.merge(bb)
				first = false
			var r := box.size.length() * 0.5
			ic.cam.fov = 30
			ic.frame(box.get_center(), r / tan(deg_to_rad(15)) * 0.72, 0.35, 0.5)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := ic.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://icons/%s-%s.png" % [kind, e.id]) if test.has("writeicons") else out.path_join("%s-%s.png" % [kind, e.id]))
			n.queue_free()
			await get_tree().process_frame
	ic.queue_free()

# Render item icons for the HUD from the in-game models (same grey studio look as the Meshy icons).
func _render_icons(out: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(384, 384)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d2d2d4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 30
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO, Vector3.UP)
	vp.add_child(sun)
	var makers := {
		"tumbleweed": func(): return Items._weed_node(),
		"zombie-hands": func():
			var n := Node3D.new()
			for i in 3:
				var h := Items._hand_node()
				h.position = Vector3((i - 1) * 0.9, -0.4 * abs(i - 1), 0)
				h.rotation.z = (1 - i) * 0.25
				n.add_child(h)
			return n,
		"dino-eggs": func():
			var n := Node3D.new()
			for i in 3:
				var egg := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.45; sm.height = 1.2
				egg.mesh = sm
				egg.material_override = TrackBuilder.lit(Color("#f3ead2"))
				egg.position = Vector3((i - 1) * 0.85, 0.6 + (0.25 if i == 1 else 0.0), (0.0 if i == 1 else 0.3))
				n.add_child(egg)
				for j in 4:
					var spot := MeshInstance3D.new()
					var ss := SphereMesh.new()
					ss.radius = 0.11; ss.height = 0.22
					spot.mesh = ss
					spot.material_override = TrackBuilder.lit(Color("#5fb04a"))
					var a := j * 1.6 + i
					spot.position = egg.position + Vector3(cos(a) * 0.38, -0.2 + (j % 3) * 0.25, sin(a) * 0.38 + 0.12)
					n.add_child(spot)
			return n,
	}
	for id in makers:
		var node: Node3D = makers[id].call()
		vp.add_child(node)
		var box := AABB()
		var first := true
		for m in node.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		var c := box.get_center()
		var r := box.size.length() * 0.5
		cam.position = c + Vector3(0.5, 0.45, 1).normalized() * r / tan(deg_to_rad(15)) * 1.05
		cam.look_at(c)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_jpg(ProjectSettings.globalize_path(out.path_join(id + ".jpg")), 0.9)
		node.queue_free()
		await get_tree().process_frame
	vp.queue_free()

# a fake button press for the automated tests: down for a few frames, then up
func _press(id: String, button: String) -> void:
	input.fake[id][button] = true
	await get_tree().process_frame
	await get_tree().process_frame
	input.fake[id][button] = false
	await get_tree().process_frame
	await get_tree().process_frame

func _wait(s: float) -> void:
	var end := time + s
	while time < end: await get_tree().process_frame

func _shot(dir: String, name: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(dir.path_join(name + ".jpg"), 0.85)
