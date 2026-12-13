# The staircase high road in the Entrance Hall (the kids' idea). The left-hand staircase is drivable: turn off
# the floor at its foot, drive up the red stair carpet to the landing, race along it under the chandeliers,
# then fly off the end of the landing back down into the hall, aimed at a boost pad. Riskier than the floor
# (the swirling ghosts are down there, but so is the safe carpet), and the landing jump pays with a boost.
# Computer racers and the driving helper stay on the floor.
class_name HighRoad
extends RefCounted

const ENTRY := [336.0, 358.0]  # the foot of the stairs: open to the hall floor
const STAIRS := [356.0, 384.0] # climbing
const TOP := 6.6               # landing height
const LANDING_END := 400.0     # off the end of the landing you fly
const LANE_END := 424.0        # the lane beside the floor ends here (back into the hall)
const WIDE := 6.0

var track: Track
var root: Node3D

static func wall_gap() -> Dictionary:
	return {from = ENTRY[0], to = LANE_END, side = -1.0, secret = true}

# height of the lane above the floor at a distance (0 outside the stairs and landing)
static func raise_at(d: float) -> float:
	if d < STAIRS[0] or d > LANDING_END: return 0.0
	if d < STAIRS[1]: return TOP * (d - STAIRS[0]) / (STAIRS[1] - STAIRS[0])
	return TOP

func _init(t: Track, r: Node3D, b: TrackBuilder) -> void:
	track = t
	root = r
	for i in range(track.idx(ENTRY[0]), track.idx(LANE_END) + 1):
		track.wo_l[track.ring(i)] = track.wo[track.ring(i)] + WIDE
	var paved: Array = track.get_meta("paved", [])
	paved.append({from = ENTRY[0], to = LANE_END, lo = -999.0, hi = 0.0})
	track.set_meta("paved", paved)
	track.set_meta("lane_raise", func(d: float, lat: float) -> float:
		if lat > -track.wo[track.idx(d)]: return 0.0
		return raise_at(d))
	_build(b)

func wo(d: float) -> float:
	return track.wo[track.idx(d)]

func step(race) -> void:
	for k in race.karts:
		if k.branch != null or race.fx.is_carried(k): continue
		var pr := track.project(k.x, k.z, k.track_index) # (fresh: the kart has just moved)
		var d: float = pr.dist
		if d < ENTRY[0] - 4 or d > LANE_END + 4:
			if k.has_meta("hr_side"): k.remove_meta("hr_side")
			continue
		var w := wo(d)
		var r: float = k.stats.radius
		var lat: float = pr.lateral
		var side: float = k.get_meta("hr_side", 1.0) # 1 on the hall floor, -1 on the stairs lane
		# off the end of the landing: a little kick up and in toward the hall, so you land on the boost pad
		if side < 0 and k.y < 0.3 and abs(d - LANDING_END) < 1.2 and not k.has_meta("hr_kick"):
			k.set_meta("hr_kick", true)
			k.vy = max(k.vy, 3.5)
			k.heading -= 0.12 # turn a little to the right (toward the hall floor)
			k.events.append("launch")
		if d < LANDING_END - 3 and k.has_meta("hr_kick"): k.remove_meta("hr_kick")
		var open := (d >= ENTRY[0] and d <= ENTRY[1]) or d > LANDING_END or d < ENTRY[0]
		if open:
			k.set_meta("hr_side", 1.0 if lat > -w else -1.0)
			continue
		# the banister: keep each kart on its own side (floor or stairs)
		var lim_floor := -(w - r)
		var lim_lane := -(w + r)
		var push = null
		if side > 0 and lat < lim_floor: push = lim_floor
		elif side < 0 and lat > lim_lane: push = lim_lane
		if push != null:
			k.push_off_line(track, d, push, -1.0 if side > 0 else 1.0)

# ---------------------------------------------------------------- looks
func _build(b: TrackBuilder) -> void:
	var z: Dictionary = track.zone_at(track.def.interiors, (ENTRY[0] + LANE_END) / 2)
	var H: float = z.get("roofH", 11.0)
	var accs := {}
	var i0 := track.idx(ENTRY[0])
	var i1 := track.idx(LANE_END)
	var floor_m := b.textured(load("res://textures/manor/foyer_floor.png"), 0.25)
	var wall_m := b.textured(load("res://textures/manor/foyer_wall.png"), 0.8)
	var siding := b.textured(load("res://textures/manor/siding.png"), 0.85)
	var sy := func(i, lat): return b.y_at(i, lat) + 0.02
	var near := func(i): return -track.wo[i]
	var far := func(i): return -(track.wo[i] + WIDE)
	var bottom := func(i, lat): return b.y_at(i, lat) - 0.02
	var top := func(i, lat): return b.y_at(i, lat) + H
	b.strip(accs, "floor", floor_m, i0, i1, near, far, sy, sy, 8.0)
	b.strip(accs, "wall", wall_m, i0, i1, far, far, bottom, top, 4.4, true, "side")
	var out := func(i): return -(track.wo[i] + WIDE + 0.3)
	var out_top := func(i, lat): return b.y_at(i, lat) + H + 0.4
	var out_bottom := func(i, lat): return b.y_at(i, lat) - 0.3
	b.strip(accs, "siding", siding, i0, i1, out, out, out_bottom, out_top, 6.0, true, "side")
	# the roof over the lane (the hall's roof stops at its usual wall line)
	var roof_m := b.textured(load("res://textures/manor/foyer_ceiling.png"), 0.9)
	var ry := func(i, lat): return b.y_at(i, lat) + H
	b.strip(accs, "roof", roof_m, i0, i1, func(i): return -(track.wo[i] + WIDE + 0.3), func(i): return -(track.wo[i] + 6.2 - 0.0), ry, ry, 9.0, false, "up", Color.WHITE, true)
	# the red stair carpet up the steps and along the landing (the surface you drive on)
	var carpet := TrackBuilder.lit(Color("#9a1424"), {roughness = 1.0})
	var cy := func(i, _lat): return b.y_at(i, 0.0) + raise_at(i * track.spacing) + 0.08
	b.strip(accs, "carpet", carpet, track.idx(STAIRS[0]), track.idx(LANDING_END), func(i): return -(track.wo[i] + 0.4), func(i): return -(track.wo[i] + WIDE - 0.4), cy, cy, 4.0)
	# the landing's front edge and its solid underside
	var wood := TrackBuilder.lit(Color("#3a2216"), {roughness = 0.6})
	var gold := TrackBuilder.lit(Color("#c9a24a"), {metallic = 0.6, roughness = 0.35})
	var land_low := func(i, _lat): return b.y_at(i, 0.0)
	var land_top := func(i, _lat): return b.y_at(i, 0.0) + raise_at(i * track.spacing)
	b.strip(accs, "stairside", wood, track.idx(STAIRS[0]), track.idx(LANDING_END), near, near, land_low, land_top, 4.0, true, "side")
	var mesh := ArrayMesh.new()
	for a in accs.values(): a.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# the end face of the landing (where you jump off) and the end wall of the lane
	var ep := track.point_at(LANDING_END, -(wo(LANDING_END) + WIDE / 2))
	var face := ManorDecor.box(WIDE, TOP, 0.5, wood)
	face.position = Vector3(ep.x, track.center_y(LANDING_END) + TOP / 2, ep.z)
	face.rotation.y = ep.heading
	root.add_child(face)
	var lip := ManorDecor.box(WIDE, 0.25, 0.6, gold)
	lip.position = Vector3(ep.x, track.center_y(LANDING_END) + TOP + 0.05, ep.z)
	lip.rotation.y = ep.heading
	root.add_child(lip)
	var endp := track.point_at(LANE_END, -(wo(LANE_END) + WIDE / 2))
	var endw := ManorDecor.box(WIDE + 0.4, H, 0.4, wall_m)
	endw.position = Vector3(endp.x, track.center_y(LANE_END) + H / 2, endp.z)
	endw.rotation.y = endp.heading
	root.add_child(endw)
	# the banister along the floor side of the stairs and landing
	var post_m := wood
	var dd := STAIRS[0]
	while dd <= LANDING_END - 0.5:
		var p := track.point_at(dd, -(wo(dd) - 0.1))
		var py: float = track.center_y(dd) + raise_at(dd)
		var post := Creakwood.cyl(0.08, 0.1, 1.0, 6, post_m)
		post.position = Vector3(p.x, py + 0.5, p.z)
		root.add_child(post)
		dd += 0.9
	var a := track.point_at(STAIRS[0], -(wo(STAIRS[0]) - 0.1))
	var c := track.point_at(STAIRS[1], -(wo(STAIRS[1]) - 0.1))
	var e := track.point_at(LANDING_END, -(wo(LANDING_END) - 0.1))
	var pa := Vector3(a.x, track.center_y(STAIRS[0]) + 1.1, a.z)
	var pc := Vector3(c.x, track.center_y(STAIRS[1]) + TOP + 1.1, c.z)
	var pe := Vector3(e.x, track.center_y(LANDING_END) + TOP + 1.1, e.z)
	for seg in [[pa, pc], [pc, pe]]:
		var rail := ManorDecor.box(0.25, 0.22, (seg[0] as Vector3).distance_to(seg[1]), gold)
		rail.position = (seg[0] + seg[1]) / 2
		root.add_child(rail)
		rail.look_at(seg[1], Vector3.UP)
	# a newel post with a lamp at the foot, so the way up is easy to spot
	var np := ManorDecor.box(0.6, 1.8, 0.6, wood)
	np.position = Vector3(a.x, track.center_y(STAIRS[0]) + 0.9, a.z)
	root.add_child(np)
	var lamp := Creakwood.sphere(0.4, TrackBuilder.glow(Color("#ffd27a"), 2.5), 12)
	lamp.position = np.position + Vector3(0, 1.3, 0)
	root.add_child(lamp)
