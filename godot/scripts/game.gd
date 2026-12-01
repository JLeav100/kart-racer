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
					slots[free] = {device_id = id, char = ch, veh = 0, eng = 0, whl = 0, row = 0, assist = false, ready = false}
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
		if input.pressed(id, "drift") and not input.pressed(id, "confirm"):
			cpu_level = (cpu_level + 1) % AI.SKILL_ORDER.size()
			sfx.play("select")
		if input.pressed(id, "start"):
			for o in slots: if o != null: o.ready = true
			start_timer = 0
		if not s.ready:
			# up/down picks a row (racer, ride, engine, wheels), left/right changes it
			if input.pressed(id, "up"):
				s.row = posmod(s.row - 1, 4); sfx.play("tick")
			if input.pressed(id, "down"):
				s.row = posmod(s.row + 1, 4); sfx.play("tick")
			var step := -1 if input.pressed(id, "left") else (1 if input.pressed(id, "right") else 0)
			if step != 0:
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
				sfx.play("select")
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
	var sig := str(slots) + str(cpu_count) + str(cpu_level) + str(all_ready) + str(int(ceil(start_timer))) + str(get_viewport().get_visible_rect().size)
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
	var lvl: Dictionary = AI.SKILLS[AI.SKILL_ORDER[cpu_level]]
	var lvl_desc = {pup = "easy, no drifting", wolf = "drifts and races hard", trex = "drifts every corner, sneaky with items"}
	bottom.add_child(_button_line(["Computer racers: %d (" % cpu_count, "X", ")   ·   Level: %s, %s (bumper)" % [lvl.name, lvl_desc[lvl.id]]], int(em)))
	bottom.add_child(_button_line(["Stick up/down: pick a row  ·  left/right: change it  ·  ", "A", " ready  ·  ", "B", " back"], int(em * 0.8), Color(1, 1, 1, 0.85)))
	bottom.add_child(_button_line(["Driving: ", "A", "/RT gas  ·  ", "B", "/LT brake  ·  bumper = hop & drift  ·  ", "X", " use item  ·  Menu = pause  ·  F = full screen"], int(em * 0.7), Color(1, 1, 1, 0.8)))
	lobby_ui.add_child(bottom)
	bottom.size = Vector2(S.x * 0.94, 0)
	await get_tree().process_frame
	if is_instance_valid(bottom):
		bottom.position = Vector2(S.x * 0.03, S.y - bottom.size.y - S.y * 0.03)

# one choice row in a player's panel: "◀ Rocket Engine ▶", highlighted when it is the row being changed
func _choice_line(text: String, active: bool, size: int, pc: Color, title := false) -> Control:
	var l := Hud.label(("◀ " + text + " ▶") if active else text, size, Color.WHITE if active else Color(1, 1, 1, 0.8), title, 6 if active else 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if active:
		var sb := Hud.rounded(Color(pc, 0.45), 8)
		sb.content_margin_left = 6; sb.content_margin_right = 6
		l.add_theme_stylebox_override("normal", sb)
	return l

# the six stat bars (Speed, Acceleration, Handling, Drift, Weight, Off-road) in two columns
func _stat_bars(b: Dictionary, em: float, pc: Color) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(em * 0.35))
	grid.add_theme_constant_override("v_separation", int(em * 0.1))
	for key in Roster.STAT_KEYS:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", int(em * 0.25))
		var l := Hud.label(Roster.STAT_NAMES[key], int(em * 0.5), Color(1, 1, 1, 0.85), false, 0)
		l.custom_minimum_size.x = em * 2.9
		hb.add_child(l)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(em * 2.3, em * 0.42)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var val: int = b[key]
		var col := pc.lightened(0.15)
		bar.draw.connect(func():
			var w := bar.size.x
			var h := bar.size.y
			bar.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.45))
			for n in val:
				bar.draw_rect(Rect2(n * w / 10.0 + 1, 1, w / 10.0 - 2, h - 2), col))
		hb.add_child(bar)
		grid.add_child(hb)
	return grid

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
	var e: Dictionary = Roster.ENGINES[s.get("eng", 0)]
	var w: Dictionary = Roster.WHEELS[s.get("whl", 0)]
	var row: int = s.get("row", 0)
	var pic_row := HBoxContainer.new()
	pic_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pic_row.add_theme_constant_override("separation", int(em * 0.4))
	var pic := TextureRect.new()
	pic.texture = Roster.portrait(c.id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(em * 2.8, em * 2.8)
	var clip := PanelContainer.new()
	var csb := Hud.rounded(Color(0.2, 0.15, 0.3, 1), int(em * 0.5))
	clip.add_theme_stylebox_override("panel", csb)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip.add_child(pic)
	pic_row.add_child(clip)
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 0)
	name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	name_box.add_child(_choice_line(c.name, row == 0 and not s.ready, int(em * 1.15), pc, true))
	var cls := Hud.label(Roster.class_of(c.id).name + " racer", int(em * 0.65), Color(1, 1, 1, 0.7), false, 0)
	cls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_box.add_child(cls)
	pic_row.add_child(name_box)
	vb.add_child(pic_row)
	var vr := HBoxContainer.new()
	vr.alignment = BoxContainer.ALIGNMENT_CENTER
	var vic := TextureRect.new()
	vic.texture = Roster.portrait(v.id)
	vic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vic.custom_minimum_size = Vector2(em * 1.3, em * 1.3)
	vr.add_child(vic)
	vr.add_child(_choice_line(v.name, row == 1 and not s.ready, int(em * 0.85), pc))
	vb.add_child(vr)
	vb.add_child(_choice_line(e.name, row == 2 and not s.ready, int(em * 0.85), pc))
	vb.add_child(_choice_line(w.name, row == 3 and not s.ready, int(em * 0.85), pc))
	var tip_text: String = "Light, medium or heavy changes your stats" if row == 0 else ("Kart, motorcycle or alien ship" if row == 1 else (e if row == 2 else w).desc)
	var tip := Hud.label(tip_text if not s.ready else " ", int(em * 0.6), Color(1, 1, 1, 0.65), false, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)
	vb.add_child(_stat_bars(Roster.bars(s.char, s.veh, s.get("eng", 0), s.get("whl", 0)), em, pc))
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
		var sk: Dictionary = AI.SKILLS[AI.SKILL_ORDER[cpu_level]]
		var vi := randi() % Roster.VEHICLES.size()
		var ei := randi() % Roster.ENGINES.size()
		var wi := randi() % Roster.WHEELS.size()
		var k := Kart.new({name = Roster.CHARACTERS[ci].name, character = Roster.CHARACTERS[ci], vehicle = Roster.VEHICLES[vi],
			stats = Roster.build_stats(ci, vi, ei, wi), engine = Roster.ENGINES[ei], wheels = Roster.WHEELS[wi]})
		k.skill = sk
		k.ai_lane = (randf() * 2 - 1) * (4.0 if sk.id == "pup" else 2.5)
		k.ai_phase = randf() * 10
		k.base_scale = sk.base[0] + randf() * (sk.base[1] - sk.base[0])
		cpus.append(k)
	humans = []
	for h in hs:
		var k := Kart.new({name = "P%d" % (h.index + 1), character = Roster.CHARACTERS[h.char], vehicle = Roster.VEHICLES[h.veh],
			stats = Roster.build_stats(h.char, h.veh, h.get("eng", 0), h.get("whl", 0)),
			engine = Roster.ENGINES[h.get("eng", 0)], wheels = Roster.WHEELS[h.get("whl", 0)],
			is_human = true, player_index = h.index, device_id = h.device_id, assist = h.assist})
		if test.has("botplayers"): k.skill = AI.SKILLS[test.get("botskill", "trex")]
		humans.append(k)
	# a rival: on Wolf and T-Rex one computer racer picks a player to chase all race
	if cpu_level >= 1 and not cpus.is_empty() and not humans.is_empty():
		var best: Kart = cpus[0]
		for c in cpus: if c.base_scale > best.base_scale: best = c
		best.rival = humans[randi() % humans.size()]
		best.base_scale += 0.01
	karts = cpus + humans
	for i in karts.size():
		var k: Kart = karts[i]
		k.model = RacerModel.new(k.character, k.vehicle, k.player_index if k.is_human else -1)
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
		b.respawn = 0
		b.mesh.visible = true
	fx.reset()
	items.reset()
	extras.reset()
	order = karts.duplicate()
	order.sort_custom(func(a, b): return a.progress > b.progress)
	for i in order.size(): order[i].place = i + 1
	for i in humans.size():
		views[i].ready = false
		views[i].camera.fov = 68
	sfx.stop_music()
	sfx.set_paused(false)
	sfx.set_screens(humans)
	sfx.start_engines(humans, karts, track)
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
			ctl = AI.assist_control(k, track, {steer = 0.0, gas = 1.0, brake = 0.0, drift = test.has("holddrift"), item = false})
		elif k.is_human and not k.finished and not test.has("botplayers") and not input.dropped(k.device_id):
			var raw := input.state(k.device_id)
			var r := {steer = raw.steer, gas = raw.gas_amt, brake = raw.brake_amt, drift = raw.drift, item = raw.item}
			k.aim = raw.aim_y if abs(raw.aim_y) > 0.5 else 0.0
			ctl = AI.assist_control(k, track, r) if k.assist else r
		else:
			ctl = AI.cpu_control(k, track, race_time, dt) if sc_ctl == null else sc_ctl
			if not k.is_human:
				# catch-up help: computer racers ease off when far ahead of the players and push when far behind
				var ref: float = k.rival.progress if k.rival != null else best_human
				var ahead: float = k.progress - ref
				var sk: Dictionary = k.skill if not k.skill.is_empty() else AI.SKILLS.pup
				k.speed_scale = k.base_scale * clampf(1.0 - ahead * 0.0011, sk.catch[0], sk.catch[1])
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
	extras.step(dt, self)
	if can_drive: _slipstreams(dt)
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
							input.rumble(k.device_id, 0.1, 0.4, 60)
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
			whl = (i * 3 + int(test.get("whl", "0"))) % Roster.WHEELS.size(), row = i % 4, assist = test.has("assist"), ready = false}
	cpu_count = int(test.get("cpus", "4"))
	if test.has("veh"):
		for i in np: slots[i].veh = int(test.veh)
	if test.has("char"):
		for i in np: slots[i].char = int(test.char)
	if test.has("level"): cpu_level = maxi(0, AI.SKILL_ORDER.find(test.level))
	if mode == "icons":
		await _render_icons(test.get("out", "res://icons"))
		get_tree().quit()
		return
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
		var per := {}
		while (state == "race" or (test.has("full") and finish_order.size() < karts.size())) and race_time < float(test.get("seconds", "400")):
			step_race(STEP)
			for k in karts:
				for e in k.events:
					events[e] = events.get(e, 0) + 1
					if e.begins_with("spark") or e == "boost":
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
					for k in karts: k.model.sync(k, STEP, time)
					for i in humans.size(): update_cam(i, humans[i], STEP if n > 0 else 1.0)
				fx.animate(0.016, time, race_time, humans, karts)
				await get_tree().process_frame
				await _shot(shots, "tour_%s" % spot)
			break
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
	var ms := Time.get_ticks_msec() - t0
	print("AUTOTEST frames=%d ms=%d fps=%.1f race_time=%.1f state=%s" % [frames, ms, frames * 1000.0 / max(1, ms), race_time, state])
	for k in _sorted_results():
		print("  %s %s place=%d lap=%d progress=%.0f finished=%s time=%.1f" % ["P" if k.is_human else "C", k.character.name, k.place, k.lap, k.progress, k.finished, k.finish_time])
	if shots != "": await _shot(shots, "final")
	get_tree().quit()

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

func _wait(s: float) -> void:
	var end := time + s
	while time < end: await get_tree().process_frame

func _shot(dir: String, name: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(dir.path_join(name + ".jpg"), 0.85)
