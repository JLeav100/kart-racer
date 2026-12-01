# One player's race HUD, drawn over their part of the split screen.
class_name Hud
extends Control

const BTN_COLORS = {A = Color("#3fb950"), B = Color("#e5484d"), X = Color("#2f81f7"), Y = Color("#e3b341"), Menu = Color("#5b6070")}

var kart: Kart
var pc: Color
var ptag: Label
var lap_l: Label
var helper: Label
var candy_l: Label
var item_box: Panel
var item_icon: TextureRect
var item_name: Label
var place_l: Label
var place_suf: Label
var center: Label
var drift: Control
var minimap: MiniMap
var msg := ""
var _roll_last := -1
var msg_time := 0.0

static var font_title: Font
static var font_body: Font

static func fonts() -> void:
	if font_title == null:
		font_title = load("res://fonts/LilitaOne-Regular.ttf")
		var fv := FontVariation.new()
		fv.base_font = load("res://fonts/Nunito.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		font_body = fv

static func label(text: String, size: int, color := Color.WHITE, title := true, outline := 6) -> Label:
	fonts()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_title if title else font_body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rounded(bg: Color, radius := 12, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb

func setup(k: Kart, track: Track, game) -> void:
	kart = k
	pc = Roster.PLAYER_COLORS[k.player_index]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ptag = label("P%d" % (k.player_index + 1), 24, Color.WHITE, true, 0)
	var tag_sb := rounded(pc, 8)
	tag_sb.content_margin_left = 10
	tag_sb.content_margin_right = 10
	ptag.add_theme_stylebox_override("normal", tag_sb)
	add_child(ptag)
	lap_l = label("Lap 1/3", 32)
	add_child(lap_l)
	if k.assist:
		helper = label("Helper on", 16, Color("#3a2a00"), false, 0)
		var hsb := rounded(Color(1, 0.886, 0.478, 0.9), 8)
		hsb.content_margin_left = 8
		hsb.content_margin_right = 8
		helper.add_theme_stylebox_override("normal", hsb)
		add_child(helper)
	candy_l = label("", 16, Color("#ffb3e0"), false)
	add_child(candy_l)
	item_box = Panel.new()
	item_box.add_theme_stylebox_override("panel", rounded(Color(0.08, 0.05, 0.13, 0.6), 14, Color(1, 1, 1, 0.75), 3))
	item_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(item_box)
	item_icon = TextureRect.new()
	item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_box.add_child(item_icon)
	item_name = label("", 16, Color.WHITE, false)
	item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(item_name)
	place_l = label("1", 72, Color.WHITE, true, 10)
	place_l.add_theme_color_override("font_outline_color", pc.darkened(0.2))
	place_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(place_l)
	place_suf = label("st", 32, Color.WHITE, true, 8)
	place_suf.add_theme_color_override("font_outline_color", pc.darkened(0.2))
	add_child(place_suf)
	center = label("", 64)
	center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(center)
	drift = Control.new()
	drift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drift.draw.connect(_draw_drift)
	add_child(drift)
	minimap = MiniMap.new()
	minimap.setup(track, game)
	minimap.me = k
	add_child(minimap)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var em: float = max(12.0, size.y * 0.045)
	var fs := func(l: Label, mul: float): l.add_theme_font_size_override("font_size", int(em * mul))
	fs.call(ptag, 1.1); fs.call(lap_l, 1.5); fs.call(item_name, 0.7); fs.call(place_l, 3.4); fs.call(place_suf, 1.5); fs.call(center, 2.4)
	if helper: fs.call(helper, 0.7)
	ptag.position = Vector2(em * 0.6, em * 0.5)
	ptag.size = Vector2.ZERO
	lap_l.position = Vector2(em * 0.6, em * 0.5 + em * 1.5)
	lap_l.size = Vector2.ZERO
	if helper:
		helper.position = Vector2(em * 0.6, em * 0.5 + em * 3.3)
		helper.size = Vector2.ZERO
	candy_l.add_theme_font_size_override("font_size", int(em * 0.8))
	candy_l.position = Vector2(em * 0.6, em * 0.5 + em * (4.5 if helper else 3.3))
	candy_l.size = Vector2.ZERO
	var ib := em * 2.8
	item_box.size = Vector2(ib, ib)
	item_box.position = Vector2(size.x / 2 - ib / 2, em * 0.5)
	item_box.pivot_offset = Vector2(ib, ib) / 2
	item_icon.position = Vector2(ib * 0.1, ib * 0.1)
	item_icon.size = Vector2(ib * 0.8, ib * 0.8)
	item_name.size = Vector2(em * 10, em)
	item_name.position = Vector2(size.x / 2 - em * 5, em * 0.5 + ib + em * 0.15)
	place_l.size = Vector2(em * 4, em * 4)
	place_suf.size = Vector2(em * 1.6, em * 2)
	place_suf.position = Vector2(size.x - em * 2.0, size.y - em * 2.6)
	place_l.position = Vector2(size.x - em * 2.1 - em * 4, size.y - em * 4.3)
	center.position = Vector2(0, size.y * 0.22)
	center.size = Vector2(size.x, size.y * 0.25)
	drift.position = Vector2(0, size.y * 0.86)
	drift.size = Vector2(size.x, em * 1.5)
	var mh := size.y * (0.3 if size.y > 500 else 0.42)
	var mw := mh * minimap.aspect()
	if mw > size.x * 0.32:
		mw = size.x * 0.32
		mh = mw / minimap.aspect()
	minimap.size = Vector2(mw, mh)
	minimap.position = Vector2(em * 0.6, size.y - mh - em * 0.6)

static func ordinal_suffix(n: int) -> String:
	var v := n % 100
	if v >= 11 and v <= 13: return "th"
	match n % 10:
		1: return "st"
		2: return "nd"
		3: return "rd"
	return "th"

func flash(text: String, seconds := 1.6) -> void:
	msg = text
	msg_time = seconds

func refresh(dt: float, game) -> void:
	var k := kart
	var laps: int = game.track.def.laps
	lap_l.text = "Lap %d/%d" % [min(max(k.lap, 1), laps), laps]
	place_l.text = str(k.place)
	candy_l.text = "Candy %d/%d" % [k.candy, Kart.CANDY_MAX] if k.candy > 0 else ""
	place_suf.text = ordinal_suffix(k.place)
	if k.roll_time > 0:
		# the roulette: flick through the item pictures, slowing down before it lands
		var ids: Array = Items.ITEMS.keys()
		var t: float = 1.1 - k.roll_time
		var n := int(floor(t * 14.0 - t * t * 4.0))
		var pick: String = ids[posmod(n + kart.player_index * 3, ids.size())]
		item_icon.texture = Roster.portrait(Items.ITEMS[pick].icon)
		item_icon.modulate = Color.WHITE
		item_name.text = ""
		if n != _roll_last:
			_roll_last = n
			if game.sfx != null: game.sfx.play("tick", k, 0.45)
		item_box.scale = Vector2.ONE * (1.0 + 0.06 * sin(t * 40.0))
	elif k.item != null:
		item_box.scale = Vector2.ONE
		var info: Dictionary = Items.ITEMS[k.item]
		item_icon.texture = Roster.portrait(info.icon)
		item_name.text = info.name + (" ×%d" % k.item_count if k.item_count > 1 else "")
		if k.item_held: item_name.text = "Guarding%s! Let go to drop" % (" (×%d)" % k.item_count if k.item_count > 1 else "")
		var far: bool = k.item == "lasso" and game.items.lasso_target(k, game) == null
		item_icon.modulate = Color(1, 1, 1, 0.35) if far else Color.WHITE
	else:
		item_box.scale = Vector2.ONE
		item_icon.texture = null
		item_name.text = ""
	msg_time -= dt
	var r = game.items.rex
	var rex_coming: bool = r != null and r.phase == "run" and r.target == k and r.owner != k
	var txt := ""
	var col := Color.WHITE
	var big := 2.4
	if game.race_time < 0:
		var n := int(ceil(-game.race_time))
		if n <= 3:
			txt = str(n); col = Color("#ffe27a"); big = 4.5
	elif game.race_time < 1:
		txt = "GO!"; col = Color("#5dff8a"); big = 4.5
	elif k.finished:
		txt = "Finished %d%s!" % [k.place, ordinal_suffix(k.place)]; col = Color("#ffe27a"); big = 2.6
	elif k.wrong_way_time > 1:
		txt = "Turn around!"; col = Color("#ff6b6b")
	elif msg_time > 0:
		txt = msg
	elif k.ghostly_time > 0:
		txt = "Ghost mode %d" % int(ceil(k.ghostly_time)); col = Color("#cfe8ff"); big = 1.6
	elif rex_coming:
		txt = "T-rex is coming!"; col = Color("#ff6b6b")
	center.text = txt
	center.add_theme_color_override("font_color", col)
	var em: float = max(12.0, size.y * 0.045)
	center.add_theme_font_size_override("font_size", int(em * big))
	drift.queue_redraw()

func _draw_drift() -> void:
	if kart == null or not kart.drifting: return
	var tier := kart.drift_tier()
	var col: Color = Kart.DRIFT_TIERS[tier].color
	if tier == 0: col.a = 0.5
	var n: int = max(1, tier)
	var em: float = max(12.0, size.y * 0.045)
	var r := em * 0.55
	var cx := drift.size.x / 2
	for i in n:
		var x := cx + (i - (n - 1) / 2.0) * r * 2.6
		var c := Vector2(x, r)
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.35, -r * 0.35), c + Vector2(r, 0), c + Vector2(r * 0.35, r * 0.35),
			c + Vector2(0, r), c + Vector2(-r * 0.35, r * 0.35), c + Vector2(-r, 0), c + Vector2(-r * 0.35, -r * 0.35)])
		drift.draw_colored_polygon(pts, col)
