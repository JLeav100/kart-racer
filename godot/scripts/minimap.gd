# The mini map in the corner of each player's screen: the whole track from above, a dot for every
# racer, oil slicks and the T-rex. Your own racer is the arrow in a white ring.
class_name MiniMap
extends Control

var track: Track
var me: Kart
var game # Game, for karts and items
var box := Rect2()
var pieces: Array = [] # [{pts: PackedVector2Array (world x,z), y}], drawn lowest first

func setup(t: Track, g) -> void:
	track = t
	game = g
	var minx := INF
	var maxx := -INF
	var minz := INF
	var maxz := -INF
	for i in t.count:
		var w := t.wo[i]
		minx = min(minx, t.px[i] - w); maxx = max(maxx, t.px[i] + w)
		minz = min(minz, t.pz[i] - w); maxz = max(maxz, t.pz[i] + w)
	box = Rect2(minx, minz, maxx - minx, maxz - minz)
	var CH := 12
	for i in range(0, t.count, CH):
		var pts := PackedVector2Array()
		var y := 0.0
		for j in CH + 2:
			var k := t.ring(i + j)
			pts.append(Vector2(t.px[k], t.pz[k]))
			y += t.py[k]
		pieces.append({pts = pts, y = y / (CH + 2)})
	# the shortcut, if the track has one
	if t.has_meta("shortcut"):
		var br: Track = t.get_meta("shortcut").track
		var pts := PackedVector2Array()
		for i in range(0, br.count, 3): pts.append(Vector2(br.px[i], br.pz[i]))
		pts.append(Vector2(br.px[br.count - 1], br.pz[br.count - 1]))
		pieces.append({pts = pts, y = -1.0, thin = true})
	pieces.sort_custom(func(a, b): return a.y < b.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func aspect() -> float:
	return box.size.x / box.size.y

func _to_map(x: float, z: float) -> Vector2:
	var pad := 8.0
	var s := (size.x - 16.0) / box.size.x
	return Vector2(pad + (x - box.position.x) * s, pad + (z - box.position.y) * s)

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if track == null: return
	draw_style_box(_bg(), Rect2(Vector2.ZERO, size))
	var s := (size.x - 16.0) / box.size.x
	var road: float = max(3.0, 12.0 * s)
	# group into height levels; each level gets its dark edge, then its road (bridges draw on top)
	var levels := []
	for pc in pieces:
		if levels.is_empty() or pc.y - levels[-1].y0 >= 4: levels.append({y0 = pc.y, list = [pc]})
		else: levels[-1].list.append(pc)
	for lv in levels:
		for pc in lv.list: draw_polyline(_map_pts(pc.pts), Color(0, 0, 0, 0.85), (road * 0.55 if pc.get("thin", false) else road) + 3, true)
		for pc in lv.list: draw_polyline(_map_pts(pc.pts), Color("#b9a6d8") if pc.get("thin", false) else Color("#d9cfe8"), road * 0.55 if pc.get("thin", false) else road, true)
	var p0 := track.point_at(0, -track.half_width_at(0))
	var p1 := track.point_at(0, track.half_width_at(0))
	var a := _to_map(p0.x, p0.z)
	var b := _to_map(p1.x, p1.z)
	draw_line(a, b, Color.BLACK, 4)
	draw_dashed_line(a, b, Color.WHITE, 4, 2)
	if game == null: return
	for sl in game.items.slicks:
		var c := _to_map(sl.x, sl.z)
		draw_circle(c, 3.5, Color("#120a1e"))
		draw_arc(c, 3.5, 0, TAU, 12, Color("#b48cff"), 1.5, true)
	for mk in game.items.map_marks():
		draw_circle(_to_map(mk.x, mk.z), mk.r, mk.color)
	for k in game.karts:
		if not k.is_human: _dot(k, 3.5, k.character.color, 1.5)
	for k in game.karts:
		if k.is_human and k != me: _dot(k, 7.0 if me == null else 5.0, Roster.PLAYER_COLORS[k.player_index], 2.0)
	var r = game.items.rex
	if r != null and r.x != null:
		var c := _to_map(r.x, r.z)
		draw_circle(c, 7, Color("#4caf50"))
		draw_arc(c, 7, 0, TAU, 16, Color.BLACK, 2, true)
		draw_string(get_theme_default_font(), c + Vector2(-4, 4), "T", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color.WHITE)
	if me == null:
		# the big race map (3 players): a title instead of a "you" arrow
		Hud.fonts()
		var f: Font = Hud.font_title
		draw_string(f, Vector2(0, -10), "Race map", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(clamp(size.y * 0.07, 18, 40)), Color("#ffb347"))
		return
	var c := _to_map(me.x, me.z)
	var R := 9.0
	draw_circle(c, R, Roster.PLAYER_COLORS[me.player_index])
	draw_arc(c, R, 0, TAU, 20, Color.WHITE, 2.5, true)
	var f := Vector2(sin(me.heading), cos(me.heading))
	var rv := Vector2(-f.y, f.x)
	draw_colored_polygon(PackedVector2Array([c + f * R * 0.75, c - f * R * 0.5 + rv * R * 0.5, c - f * R * 0.5 - rv * R * 0.5]), Color.WHITE)

func _map_pts(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size(): out[i] = _to_map(pts[i].x, pts[i].y)
	return out

func _dot(k: Kart, r: float, fill: Color, w: float) -> void:
	var c := _to_map(k.x, k.z)
	draw_circle(c, r, fill)
	draw_arc(c, r, 0, TAU, 12, Color.BLACK, w, true)

var _sb: StyleBoxFlat
func _bg() -> StyleBoxFlat:
	if _sb == null:
		_sb = StyleBoxFlat.new()
		_sb.bg_color = Color(15 / 255.0, 8 / 255.0, 28 / 255.0, 0.55)
		_sb.set_corner_radius_all(10)
	return _sb
