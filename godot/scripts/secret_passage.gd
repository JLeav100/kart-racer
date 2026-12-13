# The secret bookcase door in the Peekaboo Gallery (the kids' idea). Along the left side of the gallery the rail
# becomes a wall of tall bookcases. One candle on them glows a little brighter than the rest: bump into it and a
# bookcase swings open for a few seconds, showing a narrow hidden passage behind the shelves with candy and a
# boost plank. The passage comes back out into the gallery through an open archway at its far end.
# Computer racers and the driving helper never look for it: it is a secret for whoever finds it.
class_name SecretPassage
extends RefCounted

const FROM := 450.0        # bookcase wall (left side) from..to, meters along the track
const TO := 512.0
const DOOR := [455.0, 467.0] # the bookcase that swings open (hinged at its far end)
const EXIT := [502.0, 511.5] # the open archway back into the gallery
const LEVER := 451.8       # the brighter candle (bump the wall here to open the door)
const WIDE := 5.6          # passage width behind the bookcases
const OPEN_FOR := 6.0
const PAD := 488.0         # boost plank inside

var track: Track
var root: Node3D
var room: Dictionary
var door_pivot: Node3D
var door_amount := 0.0
var open_until := -10.0
var lever_light: OmniLight3D
var lever_flame: MeshInstance3D

static func wall_gap() -> Dictionary:
	return {from = FROM, to = TO, side = -1.0, secret = true}

func _init(t: Track, r: Node3D, b: TrackBuilder) -> void:
	track = t
	root = r
	room = track.zone_at(track.def.interiors, (FROM + TO) / 2)
	# karts may drive into the passage: the left wall limit is its far wall (the bookcases are handled in step)
	for i in range(track.idx(FROM), track.idx(TO) + 1):
		track.wo_l[track.ring(i)] = track.wo[track.ring(i)] + WIDE
	track.set_meta("paved", [{from = FROM, to = TO, lo = -(999.0), hi = 0.0}])
	_build(b)

func wo(d: float) -> float:
	return track.wo[track.idx(d)]

func _in(d: float, r: Array) -> bool:
	return d >= r[0] and d <= r[1]

# ---------------------------------------------------------------- racing
func reset() -> void:
	open_until = -10.0

func step(race) -> void:
	var t: float = race.race_time
	for k in race.karts:
		if k.branch != null or race.fx.is_carried(k): continue
		var pr := track.project(k.x, k.z, k.track_index) # (fresh: the kart has just moved)
		var d: float = pr.dist
		if d < FROM - 4 or d > TO + 4:
			if k.has_meta("bc_side"): k.remove_meta("bc_side")
			continue
		var w := wo(d)
		var r: float = k.stats.radius
		var lat: float = pr.lateral
		# bump the glowing candle: the bookcase opens
		# (anywhere from the candle to the end of the door bookcase: bump it and it gives way)
		if not track.flip_on and d > LEVER - 2.5 and d < DOOR[1] - 1.0 and lat < -(w - r - 0.35) and t > open_until - OPEN_FOR + 1.0:
			if t > open_until: k.events.append("secret")
			open_until = t + OPEN_FOR
		var side: float = k.get_meta("bc_side", 1.0) # 1 = in the gallery, -1 = behind the bookcases
		var opening := _in(d, EXIT) or (_in(d, DOOR) and is_open(t) and not track.flip_on) or d < FROM or d > TO
		if opening:
			k.set_meta("bc_side", 1.0 if lat > -w + 0.6 else -1.0)
			continue
		# the bookcase wall sits on the gallery's edge line (-wo); keep each kart on its own side of it
		var lim_room := -(w - r)
		var lim_pass := -(w + r)
		var push = null
		if side > 0 and lat < lim_room: push = lim_room
		elif side < 0 and lat > lim_pass: push = lim_pass
		if push != null:
			k.push_off_line(track, d, push, -1.0 if side > 0 else 1.0)
		# boost plank
		if side < 0 and abs(d - PAD) < 2.5 and k.boost_time < 0.6:
			k.give_boost(1.0)

func is_open(t: float) -> bool:
	return t < open_until or OS.get_environment("SECRET_OPEN") != "" # (test hook for screenshots)

# ---------------------------------------------------------------- looks
func _build(b: TrackBuilder) -> void:
	var accs := {}
	var i0 := track.idx(FROM)
	var i1 := track.idx(TO)
	var floor_m := b.textured(load("res://textures/manor/gallery_floor.png"), 0.5)
	var wall_m := b.textured(load("res://textures/manor/gallery_wall.png"), 0.8)
	var roof_m := b.textured(load("res://textures/manor/gallery_ceiling.png"), 0.9)
	var siding := b.textured(load("res://textures/manor/siding.png"), 0.85)
	var H: float = room.get("roofH", 7.0)
	var sy := func(i, lat): return b.y_at(i, lat) + 0.02
	var near := func(i): return -track.wo[i]
	var far := func(i): return -(track.wo[i] + WIDE)
	var bottom := func(i, lat): return b.y_at(i, lat) - 0.02
	var top := func(i, lat): return b.y_at(i, lat) + H
	b.strip(accs, "floor", floor_m, i0, i1, near, far, sy, sy, 5.0)
	b.strip(accs, "wall", wall_m, i0, i1, far, far, bottom, top, 3.2, true, "side")
	var roof_y := func(i, lat): return b.y_at(i, lat) + H
	b.strip(accs, "roof", roof_m, i0, i1, func(i): return -(track.wo[i] + WIDE + 0.2), near, roof_y, roof_y, 7.0, false, "up", Color.WHITE, true)
	var out := func(i): return -(track.wo[i] + WIDE + 0.3)
	var out_top := func(i, lat): return b.y_at(i, lat) + H + 0.4
	var out_bottom := func(i, lat): return b.y_at(i, lat) - 0.3
	b.strip(accs, "siding", siding, i0, i1, out, out, out_bottom, out_top, 6.0, true, "side")
	# end walls of the passage
	var mesh := ArrayMesh.new()
	for a in accs.values(): a.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	for d in [FROM, TO]:
		var p := track.point_at(d, -(wo(d) + WIDE / 2))
		var endw := ManorDecor.box(WIDE + 0.4, H, 0.3, wall_m)
		endw.position = Vector3(p.x, track.center_y(d) + H / 2, p.z)
		endw.rotation.y = p.heading
		root.add_child(endw)
	# the bookcases (everything except the door and the archway)
	var d := FROM
	while d < TO - 0.5:
		var seg_end: float = min(d + 2.0, TO)
		var mid := (d + seg_end) / 2
		if not _in(mid, DOOR) and not _in(mid, EXIT):
			root.add_child(_bookcase_at(mid, seg_end - d, H))
		d = seg_end
	# the door: two bookcase sections on a hinge at the far end of the doorway, swinging into the passage
	var hinge := track.point_at(DOOR[1], -wo(DOOR[1]))
	door_pivot = Node3D.new()
	door_pivot.position = Vector3(hinge.x, track.center_y(DOOR[1]), hinge.z)
	door_pivot.rotation.y = hinge.heading
	root.add_child(door_pivot)
	var door_len: float = DOOR[1] - DOOR[0]
	var leaf := _bookcase(door_len, H - 0.2, 1)
	leaf.position = Vector3(0, 0, -door_len / 2)
	door_pivot.add_child(leaf)
	# the archway at the exit: a carved frame
	var frame_m := TrackBuilder.lit(Color("#3a2414"), {roughness = 0.6})
	for e in EXIT:
		var p2 := track.point_at(e, -wo(e))
		var post := ManorDecor.box(0.5, H, 0.7, frame_m)
		post.position = Vector3(p2.x, track.center_y(e) + H / 2, p2.z)
		post.rotation.y = p2.heading
		root.add_child(post)
	var pm := track.point_at((EXIT[0] + EXIT[1]) / 2, -wo(EXIT[0]))
	var lintel := ManorDecor.box(0.7, 1.4, EXIT[1] - EXIT[0] + 0.6, frame_m)
	lintel.position = Vector3(pm.x, track.center_y(EXIT[0]) + H - 0.7, pm.z)
	lintel.rotation.y = pm.heading
	root.add_child(lintel)
	# the brighter candle on the bookcase (the secret switch)
	var lp := track.point_at(LEVER, -(wo(LEVER) - 0.45))
	var holder := Node3D.new()
	holder.position = Vector3(lp.x, track.center_y(LEVER) + 2.2, lp.z)
	root.add_child(holder)
	var brass := TrackBuilder.lit(Color("#c8963c"), {metallic = 0.85, roughness = 0.3})
	var arm := ManorDecor.box(0.12, 0.12, 0.6, brass)
	holder.add_child(arm)
	var wax := Creakwood.cyl(0.12, 0.12, 0.5, 8, TrackBuilder.lit(Color("#f4ecd8"), {roughness = 0.8}))
	wax.position.y = 0.3
	holder.add_child(wax)
	lever_flame = Creakwood.sphere(0.12, TrackBuilder.glow(Color("#9fd8ff"), 5.0), 8)
	lever_flame.position.y = 0.65
	lever_flame.scale = Vector3(1, 1.8, 1)
	holder.add_child(lever_flame)
	lever_light = Creakwood.omni(Color("#9fd8ff"), 2.5, 6.0, Vector3(0, 0.8, 0), 60.0)
	lever_light.shadow_enabled = false
	holder.add_child(lever_light)
	# inside: candles, a treasure chest and the boost plank
	var flames := []
	var dd := FROM + 6.0
	while dd < TO - 4.0:
		var cp := track.point_at(dd, -(wo(dd) + WIDE - 0.6))
		var stand := Node3D.new()
		stand.position = Vector3(cp.x, track.center_y(dd), cp.z)
		stand.rotation.y = cp.heading
		root.add_child(stand)
		flames.append_array(ManorDecor.candelabra(stand, Vector3(0, 1.4, 0), 1.2))
		var l := Creakwood.omni(Color("#ffb05a"), 1.8, 8.0, Vector3(0, 2.2, 0), 50.0)
		l.shadow_enabled = false
		stand.add_child(l)
		dd += 11.0
	var pad := b.flat_piece(PAD, -(wo(PAD) + WIDE / 2), 3.4, 4.5, TrackBuilder.glow(Color("#7affd0"), 2.2), 0.06)
	root.add_child(pad)
	_flames = flames

var _flames: Array = []

func _bookcase_at(d: float, length: float, h: float) -> Node3D:
	var p := track.point_at(d, -wo(d))
	var n := _bookcase(length, h - 0.2, int(d * 7.0))
	n.position = Vector3(p.x, track.center_y(d), p.z)
	n.rotation.y = p.heading
	return n

# A bookcase section along local z (length), 0.7 deep, shelves of books on both faces.
func _bookcase(length: float, h: float, seed_n: int) -> Node3D:
	var n := Node3D.new()
	var wood := TrackBuilder.lit(Color("#4a2c18"), {roughness = 0.6})
	var back := ManorDecor.box(0.25, h, length, wood)
	back.position.y = h / 2
	n.add_child(back)
	for sx in [-1.0, 1.0]:
		for z in [-length / 2 + 0.06, length / 2 - 0.06]:
			var side := ManorDecor.box(0.7, h, 0.12, wood)
			side.position = Vector3(0, h / 2, z)
			n.add_child(side)
	var shelves := 5
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var colors := [Color("#7a2a2a"), Color("#2a4a6a"), Color("#3a5a2a"), Color("#6a4a1a"), Color("#4a2a5a"), Color("#8a6a3a")]
	var mats := []
	for c in colors: mats.append(TrackBuilder.lit(c, {roughness = 0.7}))
	for s in shelves + 1:
		var sh := ManorDecor.box(0.7, 0.08, length - 0.1, wood)
		sh.position.y = 0.3 + s * (h - 0.6) / shelves
		n.add_child(sh)
	# books: one box per run of same-colored books, both faces
	for s in shelves:
		var y0 := 0.34 + s * (h - 0.6) / shelves
		for face in [-1.0, 1.0]:
			var z := -length / 2 + 0.2
			while z < length / 2 - 0.3:
				var run: float = rng.randf_range(0.25, 0.7)
				run = min(run, length / 2 - 0.2 - z)
				var bh: float = rng.randf_range(0.55, 0.85) * (h - 0.6) / shelves
				var bk := ManorDecor.box(0.24, bh, run - 0.03, mats[rng.randi() % mats.size()])
				bk.position = Vector3(face * 0.22, y0 + bh / 2, z + run / 2)
				n.add_child(bk)
				z += run
	return n

func animate(dt: float, time: float, race_time: float) -> void:
	var want := 1.0 if is_open(race_time) and not track.flip_on else 0.0
	door_amount = move_toward(door_amount, want, dt * (4.0 if want > 0 else 1.2))
	# swing into the passage (to the left of the road = local +x)
	if door_pivot != null: door_pivot.rotation.y = track.point_at(DOOR[1]).heading - door_amount * 1.35
	if lever_light != null:
		lever_light.light_energy = 2.2 + sin(time * 5.0) * 0.6
		lever_flame.scale = Vector3(1, 1.8 + sin(time * 13.0) * 0.25, 1)
	ManorDecor.flicker(_flames, time)
