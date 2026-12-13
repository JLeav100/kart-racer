# The lobby: each player builds their ride in their own corner of the TV, the same corner their race screen
# will use (P1 top left, P2 top right, P3 bottom left, P4 bottom right).
#
# Each corner: the racer's name and their ride on a turntable, the six stat bars under it, and on the right
# five big choice rows (Racer, Ride, Engine, Wheels, Paint) with Helper and Ready at the bottom.
#
# The screen is built once (again only when someone joins or leaves, or the window changes size) and then
# updated in place every frame. Rebuilding it on every button press is what made it flicker.
class_name LobbyScreen
extends Control

const ROW_NAMES := ["RACER", "RIDE", "ENGINE", "WHEELS", "PAINT"]
const PANEL_BG := Color(0.075, 0.047, 0.125, 0.92)
const STAGE_BG := Color("#1a1230")

var game
var struct_sig := ""
var em := 30.0
var P: Array = [null, null, null, null] # per player: the nodes refresh() updates
var footer: Dictionary = {}
var countdown: Label
var countdown_box: PanelContainer
var title_l: Label
var title_box: Control
var bands := false
var footer_key := ""
var sub_l: Label

func setup(g) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func clear() -> void:
	for ch in get_children():
		remove_child(ch) # out of the tree right away: its pictures point at showrooms that may be gone
		ch.queue_free()
	struct_sig = ""
	P = [null, null, null, null]

# called every frame while the lobby is up
func update_screen(all_ready: bool) -> void:
	var S := get_viewport().get_visible_rect().size
	var sig := str(S)
	for s in game.slots: sig += "1" if s != null else "0"
	if sig != struct_sig:
		struct_sig = sig
		_build(S)
	refresh(all_ready)

static func em_for(S: Vector2) -> float:
	return max(14.0, min(S.x * 0.016, S.y * 0.0278))

# ---------------------------------------------------------------- building
func _build(S: Vector2) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	P = [null, null, null, null]
	_blocks.clear()
	footer_key = ""
	em = em_for(S)
	# dim the night scene behind so the panels read; it still shows faintly between the corners
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := S.y * 0.014
	var top_h := S.y * 0.075
	var foot_h := S.y * 0.06
	# top strip: logo on the left, the track in the middle
	var logo := TextureRect.new()
	var at := AtlasTexture.new() # the sign itself, without the empty glow margin around it
	at.atlas = load("res://icons/logo-large.png")
	at.region = Rect2(235, 165, 760, 340)
	logo.texture = at
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(top_h * 0.95 * 2.24, top_h * 0.95)
	logo.position = Vector2(margin * 1.5, top_h * 0.03)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	var tb := HBoxContainer.new()
	tb.alignment = BoxContainer.ALIGNMENT_CENTER
	tb.add_theme_constant_override("separation", int(em * 0.6))
	tb.position = Vector2(S.x * 0.2, 0)
	tb.size = Vector2(S.x * 0.6, top_h)
	add_child(tb)
	title_l = Hud.label("", int(em * 1.3), Color("#ffb347"))
	title_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tb.add_child(title_l)
	sub_l = Hud.label("", int(em * 0.85), Color(1, 1, 1, 0.8), false, 4)
	sub_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tb.add_child(sub_l)
	# the four corners
	var gap := S.y * 0.014
	var area := Rect2(margin, top_h, S.x - margin * 2, S.y - top_h - foot_h)
	var qw := (area.size.x - gap) / 2.0
	var qh := (area.size.y - gap) / 2.0
	# one or two players race in top and bottom halves, so here they get the full width too
	bands = game.slots[2] == null and game.slots[3] == null
	for i in 4:
		var r := Rect2(area.position + Vector2((i % 2) * (qw + gap), (i / 2) * (qh + gap)), Vector2(qw, qh))
		if bands:
			if i >= 2: continue
			r = Rect2(area.position + Vector2(0, i * (qh + gap)), Vector2(area.size.x, qh))
		var panel: Control = _player_panel(i, r.size) if game.slots[i] != null else _join_panel(i)
		panel.position = r.position
		panel.size = r.size
		add_child(panel)
	for i in 4:
		if game.slots[i] == null and game.showrooms[i] != null:
			game.showrooms[i].queue_free()
			game.showrooms[i] = null
	# footer: the computer racers (the first player sets them) and the settings button
	var fb := HBoxContainer.new()
	fb.alignment = BoxContainer.ALIGNMENT_CENTER
	fb.add_theme_constant_override("separation", int(em * 0.35))
	fb.position = Vector2(0, S.y - foot_h)
	fb.size = Vector2(S.x, foot_h)
	add_child(fb)
	footer = {box = fb}
	if bands and game.slots[0] != null and game.slots[1] != null:
		# both bands are taken: a third or fourth player can still join from here
		_chip(fb, "A", 0.85)
		_text(fb, "Join", 0.85, Color.WHITE)
		_spacer(fb, em * 0.8)
	footer.who = _text(fb, "", 0.85, Color(1, 1, 1, 0.9))
	_chip(fb, "X", 0.85)
	footer.cpus = _text(fb, "", 0.85, Color.WHITE)
	_spacer(fb, em * 0.8)
	_chip(fb, "LB", 0.85)
	footer.level = _text(fb, "", 0.85, Color.WHITE)
	_spacer(fb, em * 0.8)
	_chip(fb, "Menu", 0.85)
	_text(fb, "Settings", 0.85, Color.WHITE)
	# once everyone is ready: a big 3, 2, 1 in the top strip where the track name was (with a tick each second)
	countdown_box = PanelContainer.new()
	var d := top_h * 1.0
	var sb := Hud.rounded(Color("#ffe27a"), int(d / 2), Color.WHITE, int(max(2.0, em * 0.1)))
	countdown_box.add_theme_stylebox_override("panel", sb)
	countdown_box.custom_minimum_size = Vector2(d, d)
	countdown_box.size = Vector2(d, d)
	countdown_box.position = Vector2((S.x - d) / 2, top_h * 0.03)
	countdown = Hud.label("", int(d * 0.8), Color("#2b1b00"), true, 0)
	countdown.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_box.add_child(countdown)
	countdown_box.visible = false
	add_child(countdown_box)
	title_box = tb

func _join_panel(i: int) -> Control:
	var pc: Color = Roster.PLAYER_COLORS[i]
	var panel := PanelContainer.new()
	var sb := Hud.rounded(Color(PANEL_BG, 0.72), int(em * 0.8), Color(pc, 0.45), int(max(2.0, em * 0.1)))
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", int(em * 0.3))
	panel.add_child(vb)
	var p := Hud.label("P%d" % (i + 1), int(em * 2.2), Color(pc, 0.7))
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(p)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", int(em * 0.4))
	_text(hb, "Press", 1.2, Color(1, 1, 1, 0.85))
	_chip(hb, "A", 1.2)
	_text(hb, "to join", 1.2, Color(1, 1, 1, 0.85))
	vb.add_child(hb)
	return panel

func _player_panel(i: int, size_px: Vector2) -> Control:
	var pc: Color = Roster.PLAYER_COLORS[i]
	var d := {}
	var panel := PanelContainer.new()
	var sb := Hud.rounded(PANEL_BG, int(em * 0.8), pc, int(max(3.0, em * 0.14)))
	sb.content_margin_left = em * 0.55; sb.content_margin_right = em * 0.55
	sb.content_margin_top = em * 0.45; sb.content_margin_bottom = em * 0.5
	panel.add_theme_stylebox_override("panel", sb)
	d.panel_sb = sb
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", int(em * 0.6))
	panel.add_child(hb)

	# ---- left: name, the ride on its turntable, the stat bars
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", int(em * 0.3))
	hb.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", int(em * 0.4))
	left.add_child(head)
	var tag := Hud.label("P%d" % (i + 1), int(em * 1.05), Color.WHITE, true, 0)
	var tsb := Hud.rounded(pc.darkened(0.15), int(em * 0.35))
	tsb.content_margin_left = em * 0.35; tsb.content_margin_right = em * 0.35
	tag.add_theme_stylebox_override("normal", tsb)
	tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(tag)
	d.name_l = Hud.label("", int(em * 1.35), Color.WHITE, true, 5)
	d.name_l.clip_text = true
	d.name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(d.name_l)
	# the stage: a picture of the player's own little 3D showroom
	var stage := PanelContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stsb := Hud.rounded(STAGE_BG, int(em * 0.5))
	stage.add_theme_stylebox_override("panel", stsb)
	stage.clip_contents = true
	left.add_child(stage)
	# a soft spotlight behind the turntable
	var g := Gradient.new()
	g.set_color(0, Color("#3b2b63"))
	g.set_color(1, Color("#120b20"))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.05, 1.0)
	var spot := TextureRect.new()
	spot.texture = gt
	spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot.stretch_mode = TextureRect.STRETCH_SCALE
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(spot)
	var tex := TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(tex)
	d.tex = tex
	var s: Dictionary = game.slots[i]
	if game.showrooms[i] == null:
		var sr := Showroom.new(Vector2i(int(size_px.x * 0.45), int(size_px.y * 0.5)))
		sr.set_accent(pc)
		game.add_child(sr)
		game.showrooms[i] = sr
		sr.show_ride(Roster.CHARACTERS[s.char], Roster.VEHICLES[s.veh], game._slot_look(s))
	var srv: Showroom = game.showrooms[i]
	tex.texture = srv.get_texture()
	# the showroom renders at exactly the size it is shown, so it stays sharp on a 4K TV
	tex.resized.connect(func():
		if is_instance_valid(srv) and tex.size.x > 8 and tex.size.y > 8:
			srv.size = Vector2i(int(tex.size.x), int(tex.size.y))
			srv.fit(tex.size.x / tex.size.y))
	# "READY!" stamp in the stage's top corner (the ride hops when A is pressed)
	var rbox := CenterContainer.new()
	rbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rbox.size_flags_horizontal = Control.SIZE_SHRINK_END
	rbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(rbox)
	var ready_l := Hud.label("READY!", int(em * 1.05), Color.WHITE, true, 0)
	var rsb := Hud.rounded(pc.darkened(0.1), int(em * 0.5))
	rsb.content_margin_left = em * 0.8; rsb.content_margin_right = em * 0.8
	rsb.content_margin_top = em * 0.05; rsb.content_margin_bottom = em * 0.1
	ready_l.add_theme_stylebox_override("normal", rsb)
	ready_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	rbox.add_child(ready_l)
	var rpad := MarginContainer.new()
	rpad.add_theme_constant_override("margin_top", int(em * 0.3))
	rpad.add_theme_constant_override("margin_right", int(em * 0.3))
	rpad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rbox.remove_child(ready_l)
	rpad.add_child(ready_l)
	rbox.add_child(rpad)
	d.ready_badge = rbox
	# six stat bars
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", int(em * 0.06))
	left.add_child(stats)
	d.bars = []
	for key in Roster.STAT_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(em * 0.35))
		var l := Hud.label(Roster.STAT_NAMES[key], int(em * 0.68), Color(1, 1, 1, 0.9), false, 3)
		l.custom_minimum_size.x = em * 4.4
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0, em * 0.62)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.draw.connect(_draw_bar.bind(bar, i, key))
		row.add_child(bar)
		d.bars.append(bar)
		stats.add_child(row)

	# ---- right: the five choice rows, then Helper and Ready
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	right.add_theme_constant_override("separation", int(em * 0.22))
	hb.add_child(right)
	d.rows = []
	for r in 5:
		d.rows.append(_choice_row(right, r, pc))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(em * 0.3))
	right.add_child(foot)
	d.helper_chip = _chip(foot, "Y", 0.8)
	d.helper_l = _text(foot, "", 0.8, Color.WHITE)
	d.helper_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.act_chip = _chip(foot, "A", 1.0)
	d.act_l = _text(foot, "", 1.0, Color.WHITE)
	d.key = ""
	P[i] = d
	return panel

# one choice row: the picture, a small caption (what the row is, or what the choice does when it's the row
# being changed) over the choice's name, and big arrows on the row being changed
func _choice_row(parent: Control, r: int, pc: Color) -> Dictionary:
	var row := {}
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := Hud.rounded(Color(1, 1, 1, 0.05), int(em * 0.45), Color(pc, 0.0), int(max(2.0, em * 0.1)))
	sb.content_margin_left = em * 0.3; sb.content_margin_right = em * 0.3
	sb.content_margin_top = em * 0.12; sb.content_margin_bottom = em * 0.12
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	row.sb = sb
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", int(em * 0.35))
	panel.add_child(hb)
	var box := em * 1.75
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(box, box)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tsb := Hud.rounded(Color(1, 1, 1, 0.9), int(em * 0.35))
	tile.add_theme_stylebox_override("panel", tsb)
	hb.add_child(tile)
	row.tile_sb = tsb
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tile.add_child(icon)
	row.icon = icon
	var swatch := Panel.new()
	var swsb := Hud.rounded(Color.WHITE, int(box * 0.5), Color(1, 1, 1, 0.9), int(max(2.0, em * 0.08)))
	swatch.add_theme_stylebox_override("panel", swsb)
	tile.add_child(swatch)
	row.swatch = swatch
	row.swatch_sb = swsb
	row.la = Hud.label("◀", int(em * 1.0), Color.WHITE, true, 4)
	row.la.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(row.la)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", int(-em * 0.12))
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	row.cap = Hud.label(ROW_NAMES[r], int(em * 0.62), Color(1, 1, 1, 0.92), false, 3)
	row.cap.clip_text = true
	row.cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(row.cap)
	row.name = Hud.label("", int(em * 1.0), Color.WHITE, true, 4)
	row.name.clip_text = true
	row.name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(row.name)
	row.ra = Hud.label("▶", int(em * 1.0), Color.WHITE, true, 4)
	row.ra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(row.ra)
	row.panel = panel
	return row

# ---------------------------------------------------------------- updating in place
func refresh(all_ready: bool) -> void:
	title_l.text = game.track.def.name
	sub_l.text = _settings_line()
	for i in 4:
		var d = P[i]
		var s = game.slots[i]
		if d == null or s == null: continue
		var c: Dictionary = Roster.CHARACTERS[s.char]
		var v: Dictionary = Roster.VEHICLES[s.veh]
		if game.showrooms[i] != null:
			game.showrooms[i].show_ride(c, v, game._slot_look(s))
		var leaving: bool = s.get("leave_t", 0.0) > 0.0
		var key := "%d|%d|%d|%d|%d|%d|%s|%s|%s" % [s.char, s.veh, s.eng, s.whl, s.paint, s.row, s.ready, s.assist, leaving]
		if key != d.key:
			d.key = key
			_refresh_panel(i, d, s)
		# the bars only change with a choice, and blink while a change is showing
		if s.flash_t > 0 or d.get("flashing", false):
			for b in d.bars: b.queue_redraw()
		d.flashing = s.flash_t > 0
	# footer
	var host: int = game._host_slot()
	var locked: bool = host >= 0 and game.slots[host].ready
	var fk := "%d|%d|%d|%s" % [host, game.cpu_count, game.cpu_level, locked]
	if fk != footer_key:
		footer_key = fk
		var lvl: Dictionary = AI.SKILLS[AI.SKILL_ORDER[game.cpu_level]]
		footer.who.text = ("P%d:" % (host + 1)) if host >= 0 else ""
		footer.cpus.text = "%d computer racer%s" % [game.cpu_count, "" if game.cpu_count == 1 else "s"]
		footer.level.text = "%s level" % lvl.name
		footer.box.modulate.a = 0.55 if locked else 1.0
	countdown_box.visible = all_ready
	title_box.visible = not all_ready
	if all_ready: countdown.text = str(maxi(1, int(ceil(game.start_timer))))

# everything in one player's corner that depends on their choices
func _refresh_panel(i: int, d: Dictionary, s: Dictionary) -> void:
	var pc: Color = Roster.PLAYER_COLORS[i]
	var c: Dictionary = Roster.CHARACTERS[s.char]
	var v: Dictionary = Roster.VEHICLES[s.veh]
	var e: Dictionary = Roster.ENGINES[s.eng]
	var w: Dictionary = Roster.WHEELS[s.whl]
	var pt: Dictionary = Roster.PAINTS[s.paint]
	d.name_l.text = c.name
	# ready: a bright, thicker border and a light tint, not a heavy block of colour
	_bg(d.panel_sb, PANEL_BG.lerp(pc.darkened(0.5), 0.22) if s.ready else PANEL_BG)
	d.panel_sb.border_color = pc.lightened(0.35) if s.ready else pc
	d.panel_sb.set_border_width_all(int(max(4.0, em * 0.24)) if s.ready else int(max(3.0, em * 0.14)))
	d.ready_badge.visible = s.ready
	var names := [c.name, v.name, e.name, w.name, pt.name]
	var icons := [Roster.portrait(c.id), Roster.portrait(v.id), Roster.part_icon("engine", e.id), Roster.part_icon("wheels", w.id), null]
	var descs := [_racer_desc(c), {kart = "Steady and grippy", bike = "Nimble, leans into turns", saucer = "Floats over grass"}[v.id],
		e.desc, w.desc, _paint_desc(pt)]
	for r in 5:
		var row: Dictionary = d.rows[r]
		var active: bool = s.row == r and not s.ready
		row.name.text = names[r]
		# only the row being changed has a caption: what the choice does
		row.cap.text = descs[r]
		row.cap.visible = active
		row.name.add_theme_color_override("font_color", Color.WHITE if active else Color(1, 1, 1, 0.85))
		row.la.modulate.a = 1.0 if active else 0.0
		row.ra.modulate.a = 1.0 if active else 0.0
		_bg(row.sb, Color(pc.darkened(0.25), 0.75) if active else Color(1, 1, 1, 0.05))
		row.sb.border_color = Color(pc.lightened(0.3), 1.0 if active else 0.0)
		var is_paint := r == 4
		row.swatch.visible = is_paint
		row.icon.visible = not is_paint
		_bg(row.tile_sb, Color(0, 0, 0, 0) if is_paint else Color(1, 1, 1, 0.92))
		if is_paint: _bg(row.swatch_sb, pt.get("tint", Color.WHITE.lerp(c.color, 0.6)))
		else: row.icon.texture = icons[r]
		row.panel.modulate.a = 0.75 if s.ready else 1.0
	d.helper_l.text = "Helper " + ("ON" if s.assist else "OFF")
	d.helper_l.add_theme_color_override("font_color", Color("#ffe27a") if s.assist else Color(1, 1, 1, 0.85))
	var leaving: bool = s.get("leave_t", 0.0) > 0.0
	_set_chip(d.act_chip, "B" if (s.ready or leaving) else "A")
	d.act_l.text = "Leaving…" if leaving else ("Change" if s.ready else "Ready")
	for b in d.bars: b.queue_redraw()

func _settings_line() -> String:
	var t := "%d lap%s" % [game.save.laps, "" if game.save.laps == 1 else "s"]
	t += "  ·  " + ("single races" if game.save.cup_races == 1 else "%d-race cup" % game.save.cup_races)
	if not game.save.items_on: t += "  ·  no items"
	return t

func _racer_desc(c: Dictionary) -> String:
	var cls: String = Roster.CHARACTER_CLASS.get(c.id, "medium")
	return Roster.CLASSES[cls].name + ": " + {light = "quick off the line", medium = "good at everything", heavy = "pushes others around"}[cls]

func _paint_desc(pt: Dictionary) -> String:
	var locked := 0
	for p in Roster.PAINTS: if not game.save.paint_unlocked(p): locked += 1
	return pt.desc if locked == 0 else "%s · %d to unlock" % [pt.desc, locked]

# the stat bar: ten rounded blocks; the last change blinks green (better) or red (worse) for a moment
func _draw_bar(bar: Control, i: int, key: String) -> void:
	var ss = game.slots[i]
	if ss == null: return
	var b := Roster.bars(ss.char, ss.veh, ss.eng, ss.whl)
	var val: int = b[key]
	var d: int = ss.flash.get(key, 0)
	var col: Color = Roster.PLAYER_COLORS[i].lightened(0.15)
	var w := bar.size.x
	var h := bar.size.y
	var seg := w / 10.0
	var gap: float = max(2.0, seg * 0.12)
	var blink: float = snappedf(0.8 + 0.2 * sin(game.time * 14.0), 0.05) if ss.flash_t > 0 else 1.0
	for n in 10:
		var r := Rect2(n * seg + gap * 0.5, 0, seg - gap, h)
		var c := Color(1, 1, 1, 0.1)
		if n < val: c = col
		if d > 0 and n >= val - d and n < val: c = Color(0.35, 1.0, 0.5, blink)
		if d < 0 and n >= val and n < val - d: c = Color(1.0, 0.3, 0.3, 0.75 * blink)
		bar.draw_style_box(_block(c, h), r)

var _blocks := {}
func _block(c: Color, h: float) -> StyleBoxFlat:
	var k := str(c) + str(int(h))
	if not _blocks.has(k):
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(h * 0.3))
		sb.anti_aliasing = true
		_blocks[k] = sb
	return _blocks[k]

# ---------------------------------------------------------------- small helpers
func _bg(sb: StyleBoxFlat, c: Color) -> void:
	if sb.bg_color != c: sb.bg_color = c

func _text(parent: Control, t: String, mul: float, color: Color) -> Label:
	var l := Hud.label(t, int(em * mul), color, false, 4)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _spacer(parent: Control, w: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.x = w
	parent.add_child(c)

const CHIP_COLORS := {LB = Color("#5b6070")}

# a controller button drawn as a coloured pill
func _chip(parent: Control, b: String, mul: float) -> Label:
	var size := int(em * mul)
	var chip := Hud.label(b, int(size * 0.85), Color.WHITE, true, 0)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(100)
	sb.anti_aliasing = true
	sb.content_margin_left = size * 0.35; sb.content_margin_right = size * 0.35
	chip.add_theme_stylebox_override("normal", sb)
	chip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.set_meta("sb", sb)
	parent.add_child(chip)
	_set_chip(chip, b)
	return chip

func _set_chip(chip: Label, b: String) -> void:
	if chip.text == b and chip.has_meta("set"): return
	chip.set_meta("set", true)
	chip.text = b
	var sb: StyleBoxFlat = chip.get_meta("sb")
	sb.bg_color = Hud.BTN_COLORS.get(b, CHIP_COLORS.get(b, Color("#5b6070")))
	chip.add_theme_color_override("font_color", Color("#2b1b00") if b == "Y" else Color.WHITE)
