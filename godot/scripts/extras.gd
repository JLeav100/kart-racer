# Track extras that make a race change and branch: the Mausoleum Run shortcut (with its coffin-lid door),
# candy pickups on the risky lines, and lap-by-lap changes (the door opens on lap 2, the manor wakes up on
# the final lap). Kept apart from creakwood.gd so the track's look and its racing extras can change separately.
class_name TrackExtras
extends RefCounted

const DATA = {
	"creakwood-manor": {
		# Mausoleum Run: splits off the inside (left) of Wisp Bog at d 1290 and rejoins at d 1500.
		# 164 m against 210 m on the main road: about 1.5 s faster if the door is open and you stay on the planks.
		shortcut = {
			name = "Mausoleum Run", from = 1290.0, to = 1500.0, side = -1.0,
			points = [[-40.1, -116.6], [-51.4, -120.7], [-85.0, -128.0], [-125.0, -120.0], [-152.0, -102.0], [-176.7, -82.2], [-174.3, -70.4]],
			width = 7.0, shoulder = 3.0,
			door_at = 42.0, tunnel = [44.0, 84.0], bridge = [84.0, 140.0],
			open_until = 55.0, open_last = 45.0, # Y-junctions: the side facing the main road is open
			door_cycle = 4.0, door_open = 2.6, door_closing = 0.4, # then closed for the rest of the cycle
		},
		wallGaps = [{from = 1294.0, to = 1336.0, side = -1.0}, {from = 1460.0, to = 1498.0, side = -1.0}],
		# candy lines: {at, lateral, n, gap} on the main road, or {branch = true, at = branch meters}
		candy = [
			{at = 182.0, lateral = 0.0, n = 5, gap = 3.5},
			{at = 362.0, lateral = -4.0, n = 5, gap = 3.5},
			{at = 452.0, lateral = 3.0, n = 4, gap = 3.5},
			{at = 604.0, lateral = -5.0, n = 5, gap = 3.5},
			{at = 938.0, lateral = 4.0, n = 4, gap = 3.5},
			{at = 1236.0, lateral = -4.5, n = 6, gap = 3.6},
			{at = 1560.0, lateral = 5.0, n = 4, gap = 3.5},
			{branch = true, at = 96.0, lateral = 0.0, n = 7, gap = 4.5},
		],
	},
}

var track: Track
var root: Node3D
var data: Dictionary
var sc = null           # the shortcut: {def, track (branch Track), builder}
var door: Node3D = null
var door_lamp: OmniLight3D = null
var door_lamp_mesh: MeshInstance3D = null
var door_amount := 0.0  # 0 closed, 1 open (for drawing)
var sealed := true      # lap 1: the door is chained shut
var candies: Array = [] # {x, y, z, respawn}
var candy_mm: Array = [] # MultiMeshInstance3D parts
var told := {}

# Add the extras' zones to the track definition before the track is built.
static func prepare(def: Dictionary) -> void:
	var d = DATA.get(def.id)
	if d == null: return
	var gaps: Array = def.get("wallGaps", []).duplicate()
	gaps.append_array(d.get("wallGaps", []))
	def.wallGaps = gaps

func _init(t: Track, r: Node3D, main_builder: TrackBuilder) -> void:
	track = t
	root = r
	data = DATA.get(t.def.id, {})
	if data.has("shortcut"): _build_shortcut(main_builder)
	_build_candy()

# ======================================================================
# The shortcut
# ======================================================================
func _build_shortcut(main_builder: TrackBuilder) -> void:
	var s: Dictionary = data.shortcut
	var pts := []
	for p in s.points: pts.append([p[0], p[1], 0.0, s.width])
	var bdef := {
		id = "shortcut", open = true, width = s.width, shoulder = s.shoulder, points = pts,
		theme = track.def.theme, styles = {},
		interiors = [{from = s.tunnel[0], to = s.tunnel[1], roofH = 5.5, wallH = 5.5, shoulder = 1.2, style = "crypt"}],
	}
	var br := Track.new(bdef)
	# blend the branch's height into the main road's banked edge at both Y-junctions
	var cs := PackedFloat32Array()
	cs.resize(br.count)
	for i in br.count:
		var mp := track.project(br.px[i], br.pz[i])
		cs[i] = mp.lateral
		var g := track.ground_at(mp.dist, mp.lateral)
		g = max(0.0, g) if is_finite(g) else 0.0
		var d := i * br.spacing
		var edge: float = min(d, br.length - d)
		var f := Track.smooth(clampf(1.0 - (edge - 25.0) / 25.0, 0, 1))
		br.py[i] = g * f
	for i in br.count:
		var a := br.ring(i - 1)
		var b := br.ring(i + 1)
		br.slope[i] = (br.py[b] - br.py[a]) / (2.0 * br.spacing)
	# where the main road's left wall is missing, its limit reaches out to the far fence of the branch
	for i in track.count:
		var d := i * track.spacing
		var inside := false
		for wg in data.wallGaps:
			if track.in_range(d, wg.from, wg.to): inside = true
		if not inside: continue
		var bp := br.project(track.px[i], track.pz[i])
		var q := br.point_at(bp.dist, -br.wo[br.idx(bp.dist)] * 1.0)
		var q2 := br.point_at(bp.dist, br.wo[br.idx(bp.dist)] * 1.0)
		var l1: float = abs(track.project(q.x, q.z, i).lateral)
		var l2: float = abs(track.project(q2.x, q2.z, i).lateral)
		track.wo_l[i] = clampf(max(l1, l2), track.wo[i], track.wo[i] + 30.0)
	# where each branch sample sits along the main road, so progress stays fair on the shortcut
	var mapd := PackedFloat32Array()
	mapd.resize(br.count)
	var prev := -1e9
	for i in br.count:
		var mp := track.project(br.px[i], br.pz[i])
		var d: float = mp.dist
		if d < s.from - 100: d += track.length
		d = max(d, prev)
		mapd[i] = d
		prev = d
	# junction sides: open where the branch still touches the main road
	var main_wo: float = track.def.width / 2.0 + track.def.shoulder
	var ou := 0.0
	for i in br.count:
		if abs(cs[i]) - br.wo[i] > main_wo: break
		ou = i * br.spacing
	var ol := 0.0
	for i in range(br.count - 1, -1, -1):
		if abs(cs[i]) - br.wo[i] > main_wo: break
		ol = br.length - i * br.spacing
	s = s.duplicate()
	s.open_until = ou + 2.0
	s.open_last = ol + 2.0
	sc = {def = s, track = br, center_lat = cs, map = mapd}
	track.set_meta("shortcut", sc)
	var b := TrackBuilder.new(br, root)
	sc.builder = b
	_draw_branch(b, br, cs, s)

# The branch road: it grows out of the main road's curb, planks over the bog, a stone crypt tunnel, fences.
func _draw_branch(b: TrackBuilder, br: Track, cs: PackedFloat32Array, s: Dictionary) -> void:
	var main_edge: float = track.def.width / 2.0 + track.curb_width
	var n := br.count
	var accs := {}
	var road_st := b.style_of(null)
	road_st.road = "#4f4a5a"
	var plank_st := road_st.duplicate()
	plank_st.road = "#6a4a2c"; plank_st.planks = true; plank_st.roadLine = null
	var road_m := b.textured(Tex.road(road_st), 0.8)
	var plank_m := b.textured(Tex.road(plank_st), 0.85)
	var curb_m := b.textured(Tex.curb({curbA = "#9adf7a", curbB = "#2a3a2a"}), 0.7)
	var flat := b.flat_mat()
	var stone_m := b.textured(Tex.wall({wallA = "#3a3f4a", wallB = "#4a5060"}), 0.9)
	var crypt_m := b.textured(Tex.interior_wall({wall = "#2c2a3a", stripeDark = 0.3, trim = "#141018"}), 0.9)
	# how far the branch's right edge may reach before it would overlap the main road
	var right_clip := func(i: int) -> float:
		var c: float = abs(cs[i])
		return clampf(c - main_edge, -br.hw[i], br.hw[i])
	var first := 0
	while first < n - 1 and right_clip.call(first) <= -br.hw[first] + 0.5: first += 1
	var last := n - 1
	while last > 0 and right_clip.call(last) <= -br.hw[last] + 0.5: last -= 1
	var ry := func(i, lat): return b.y_at(i, lat) + 0.05
	var cy := func(i, lat): return b.y_at(i, lat) + 0.06
	var sy := func(i, lat): return b.y_at(i, lat) + 0.04
	var b0 := int(s.bridge[0] / br.spacing)
	var b1 := int(s.bridge[1] / br.spacing)
	var ranges := [[first, b0, road_m, "road"], [b0, b1, plank_m, "plank"], [b1, last, road_m, "road"]]
	for r in ranges:
		var i0: int = max(first, r[0])
		var i1: int = min(last, r[1])
		if i1 <= i0: continue
		b.strip(accs, r[3], r[2], i0, i1, func(i): return -br.hw[i], right_clip, ry, ry, 10.0)
	# curbs and mud on the left all the way; on the right only away from the junctions
	var ou := int(s.open_until / br.spacing)
	var ol := n - 1 - int(s.open_last / br.spacing)
	b.strip(accs, "curb", curb_m, first, last, func(i): return -br.hw[i] - br.curb_width, func(i): return -br.hw[i], cy, cy, 3.0)
	b.strip(accs, "flat", flat, first, last, func(i): return -br.wo[i], func(i): return -br.hw[i] - br.curb_width, sy, sy, 10.0, false, "up", Color("#3a2c1c"))
	if ol > ou:
		b.strip(accs, "curb", curb_m, ou, ol, func(i): return br.hw[i], func(i): return br.hw[i] + br.curb_width, cy, cy, 3.0)
		b.strip(accs, "flat", flat, ou, ol, func(i): return br.hw[i] + br.curb_width, func(i): return br.wo[i], sy, sy, 10.0, false, "up", Color("#3a2c1c"))
	# fences (crypt walls inside the tunnel)
	var t0 := int(s.tunnel[0] / br.spacing)
	var t1 := int(s.tunnel[1] / br.spacing)
	var bottom := func(i, lat): return b.y_at(i, lat) - 0.3
	var low := func(i, lat): return b.y_at(i, lat) + 1.0
	var high := func(i, lat): return b.y_at(i, lat) + 5.5
	var left := func(i): return -br.wo[i]
	var right := func(i): return br.wo[i]
	b.strip(accs, "stone", stone_m, first, t0, left, left, bottom, low, 4.0, true, "side")
	b.strip(accs, "crypt", crypt_m, t0, t1, left, left, bottom, high, 4.0, true, "side")
	b.strip(accs, "stone", stone_m, t1, last, left, left, bottom, low, 4.0, true, "side")
	if ol > ou:
		b.strip(accs, "stone", stone_m, ou, t0, right, right, bottom, low, 4.0, true, "side")
		b.strip(accs, "crypt", crypt_m, t0, t1, right, right, bottom, high, 4.0, true, "side")
		b.strip(accs, "stone", stone_m, t1, ol, right, right, bottom, low, 4.0, true, "side")
	var roof_y := func(i, lat): return b.y_at(i, lat) + 5.5
	b.strip(accs, "flat", flat, t0, t1, func(i): return -br.wo[i] - 0.3, func(i): return br.wo[i] + 0.3, roof_y, roof_y, 10.0, false, "up", Color("#1c1a24"), true)
	var mesh := ArrayMesh.new()
	for a in accs.values(): a.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# candles in the crypt
	for f in [0.3, 0.7]:
		var d: float = s.tunnel[0] + (s.tunnel[1] - s.tunnel[0]) * f
		var p := br.point_at(d, 0)
		var l := OmniLight3D.new()
		l.light_color = Color("#b07aff"); l.light_energy = 2.2; l.omni_range = 14.0
		l.position = Vector3(p.x, p.y + 4.2, p.z)
		root.add_child(l)
	_build_facade(br, s)

# A stone front for the crypt with the coffin-lid door and its lantern (green = open, red = shut).
func _build_facade(br: Track, s: Dictionary) -> void:
	var p := br.point_at(s.door_at, 0)
	var holder := Node3D.new()
	holder.position = Vector3(p.x, p.y, p.z)
	holder.rotation.y = p.heading
	root.add_child(holder)
	var w: float = br.wo[br.idx(s.door_at)] + 0.6
	var stone := TrackBuilder.lit(Color("#6a6f7c"), {roughness = 0.95})
	var dark := TrackBuilder.lit(Color("#3a3d48"), {roughness = 0.95})
	for side in [-1.0, 1.0]:
		var col := Creakwood.box(1.4, 7.0, 1.4, stone)
		col.position = Vector3(side * w, 3.5, 0)
		holder.add_child(col)
	var lintel := Creakwood.box(w * 2 + 2.4, 1.2, 1.8, dark)
	lintel.position = Vector3(0, 7.4, 0)
	holder.add_child(lintel)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(w * 2 + 3.0, 2.6, 2.0)
	roof.mesh = pm
	roof.material_override = stone
	roof.position = Vector3(0, 9.3, 0)
	holder.add_child(roof)
	# the door: a carved slab that slides up into the lintel
	door = Node3D.new()
	var slab := Creakwood.box(w * 2 - 0.2, 5.4, 0.35, TrackBuilder.lit(Color("#4a3a5a"), {roughness = 0.6}))
	slab.position.y = 2.7
	door.add_child(slab)
	var cross_v := Creakwood.box(0.5, 3.2, 0.1, TrackBuilder.glow(Color("#9a7aff"), 1.4))
	cross_v.position = Vector3(0, 3.0, -0.25)
	door.add_child(cross_v)
	var cross_h := Creakwood.box(2.0, 0.5, 0.1, TrackBuilder.glow(Color("#9a7aff"), 1.4))
	cross_h.position = Vector3(0, 3.6, -0.25)
	door.add_child(cross_h)
	holder.add_child(door)
	door_lamp_mesh = Creakwood.sphere(0.45, TrackBuilder.glow(Color("#ff4040"), 3.0), 12)
	door_lamp_mesh.position = Vector3(0, 8.6, -1.0)
	holder.add_child(door_lamp_mesh)
	door_lamp = OmniLight3D.new()
	door_lamp.light_energy = 2.5
	door_lamp.omni_range = 16.0
	door_lamp.position = Vector3(0, 8.0, -1.6)
	holder.add_child(door_lamp)

func info() -> Dictionary:
	var s: Dictionary = sc.def
	return {from = s.from, to = s.to, open_until = s.open_until, open_last = s.open_last, map = sc.map}

# Door state from race time: open 2.6 s, closing 0.4 s, shut 1 s. Returns 1 (open) .. 0 (shut).
func door_open_at(t: float) -> float:
	if sealed or sc == null: return 0.0
	var s: Dictionary = sc.def
	var u := fposmod(t, s.door_cycle)
	if u < s.door_open: return 1.0
	if u < s.door_open + s.door_closing: return 1.0 - (u - s.door_open) / s.door_closing
	var shut: float = s.door_cycle - s.door_open - s.door_closing
	var into: float = u - s.door_open - s.door_closing
	return clampf((into - (shut - 0.3)) / 0.3, 0, 1) # opens over the last 0.3 s

func reset() -> void:
	sealed = true
	told = {}
	for c in candies: c.respawn = 0.0
	_update_candy_meshes()

# once per fixed step, after the karts moved
func step(dt: float, race) -> void:
	var laps: int = track.def.laps
	var lead_lap := 0
	for k in race.karts: lead_lap = max(lead_lap, k.lap)
	# lap changes
	if sc != null and sealed and lead_lap >= 2:
		sealed = false
		for h in race.humans: h.events.append("msg:The mausoleum door creaks open!")
	if lead_lap >= laps and not told.has("midnight"):
		told.midnight = true
		race.fx.hazard_speed = 1.35
		for h in race.humans:
			if not h.finished: h.events.append("msg:Midnight! The manor wakes up!")
	_step_candy(dt, race)
	if sc == null: return
	var br: Track = sc.track
	var s: Dictionary = sc.def
	var open := door_open_at(race.race_time)
	for k in race.karts:
		if race.fx.is_carried(k): continue
		if k.branch == null:
			# leave the main road onto the branch: past the main road's edge and on the branch's road
			if not track.in_range(k.track_dist, s.from - 5, s.from + 70) and not track.in_range(k.track_dist, s.to - 60, s.to + 2): continue
			if k.track_lateral * s.side < track.def.width / 2.0 + track.curb_width * 0.5: continue
			var bp := br.project(k.x, k.z)
			if abs(bp.lateral) > br.half_width_at(bp.index) + 0.5 or bp.dist > br.length - 3: continue
			k.branch = br
			k.branch_info = info()
			k.b_index = bp.index; k.b_dist = bp.dist; k.b_lat = bp.lateral
			k.events.append("shortcut")
		else:
			# back onto the main road: in a junction and inside the main road, or off the end of the branch
			var junction: bool = k.b_dist < s.open_until or k.b_dist > br.length - s.open_last
			var mp := track.project(k.x, k.z, track.idx(k.track_dist))
			if k.b_dist > br.length - 2.0 or (junction and abs(mp.lateral) < track.def.width / 2.0):
				k.branch = null
				var dd0: float = mp.dist - k.track_dist
				if dd0 > track.length / 2: dd0 -= track.length
				if dd0 < -track.length / 2: dd0 += track.length
				k.progress += dd0
				k.track_index = mp.index; k.track_dist = mp.dist; k.track_lateral = mp.lateral
				continue
			# the coffin-lid door: shut means bonk
			var dd: float = k.b_dist - s.door_at
			if open < 0.5 and k.ghost_time <= 0 and dd > -1.0 - k.stats.radius and dd < 0.8 and k.speed > 0 and k.facing_dot > 0:
				var back: float = s.door_at - 2.6 - k.stats.radius
				var p := br.point_at(back, k.b_lat)
				k.x = p.x; k.z = p.z
				k.b_dist = back
				k.speed = -max(3.0, abs(k.speed) * 0.4)
				k.drifting = false
				if k.hazard_immune.get("door", 0.0) <= 0:
					k.hazard_immune["door"] = 1.0
					k.events.append("bonk")
					k.events.append("msg:The door slammed shut!" if not sealed else "msg:Sealed until lap 2!")

# Computer racers: decide whether to take the shortcut, and steer on it. Returns null when not involved.
func ai_control(k: Kart, race_time: float):
	if sc == null: return null
	var br: Track = sc.track
	var s: Dictionary = sc.def
	if k.branch != null:
		var look: float = 5 + max(0.0, k.speed) * 0.3
		var tgt := br.point_at(k.b_dist + look, 0)
		var desired := atan2(tgt.x - k.x, tgt.z - k.z)
		var steer := clampf(-wrapf(desired - k.heading, -PI, PI) * 2.4, -1, 1)
		var c := br.curvature_ahead(k.b_index, 10 + max(0.0, k.speed) * 0.8)
		var safe: float = AI.normal_corner_speed(k.stats, c) if c > 1e-4 else 1e9
		# wait for the door if it will be shut when we get there
		var to_door: float = s.door_at - k.b_dist
		var waiting := false
		if to_door > -0.5 and to_door < 30:
			var eta: float = to_door / max(6.0, k.speed)
			for extra in [0.0, 0.3, 0.6]:
				if door_open_at(race_time + eta + extra) < 0.95: waiting = true
			if waiting: safe = min(safe, clampf((to_door - 4.0) * 0.9, 0.0, 10.0))
		var gas := 1.0 if k.speed < safe - 0.3 else 0.0
		if waiting and to_door < 4.5: gas = 0.0
		var brake := 1.0 if (k.speed > safe + (0.5 if waiting else 3.0)) else 0.0
		return {steer = steer, gas = gas, brake = brake, drift = false, item = false}
	if not track.in_range(k.track_dist, s.from - 70, s.from + 45): return null
	# choose once per lap, as the shortcut comes up
	var sk: Dictionary = k.skill if not k.skill.is_empty() else {}
	var lap_key := "route%d" % k.lap
	if not k.has_meta(lap_key):
		var chance: float = {"trex": 0.75, "wolf": 0.35}.get(sk.get("id", ""), 0.0)
		k.set_meta(lap_key, (not sealed) and randf() < chance)
	if not k.get_meta(lap_key): return null
	if not track.in_range(k.track_dist, s.from - 8, s.from + 45): return null
	var bp := br.project(k.x, k.z)
	var look: float = 8 + max(0.0, k.speed) * 0.35
	var tgt := br.point_at(clampf(bp.dist + look, 6, 60), 0)
	var desired := atan2(tgt.x - k.x, tgt.z - k.z)
	var steer := clampf(-wrapf(desired - k.heading, -PI, PI) * 2.4, -1, 1)
	return {steer = steer, gas = 1.0, brake = 0.0, drift = false, item = false}

# ======================================================================
# Candy
# ======================================================================
func _build_candy() -> void:
	for line in data.get("candy", []):
		for j in line.n:
			var d: float = line.at + j * line.gap
			var p: Dictionary
			if line.get("branch", false):
				if sc == null: continue
				p = sc.track.point_at(d, line.lateral)
			else:
				p = track.point_at(d, line.lateral)
			candies.append({x = p.x, y = p.y, z = p.z, respawn = 0.0, ph = randf() * TAU})
	if candies.is_empty(): return
	# a wrapped sweet: a round middle and two twisted ends, drawn with one MultiMesh per part
	var mid := SphereMesh.new()
	mid.radius = 0.42; mid.height = 0.84; mid.radial_segments = 12; mid.rings = 6
	var end := CylinderMesh.new()
	end.top_radius = 0.0; end.bottom_radius = 0.32; end.height = 0.45; end.radial_segments = 8
	var parts := [
		[mid, TrackBuilder.glow(Color("#ff5fb8"), 1.2), Transform3D.IDENTITY],
		[end, TrackBuilder.glow(Color("#ffe14a"), 1.0), Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(0.55, 0, 0))],
		[end, TrackBuilder.glow(Color("#ffe14a"), 1.0), Transform3D(Basis(Vector3(0, 0, 1), -PI / 2), Vector3(-0.55, 0, 0))],
	]
	for part in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = candies.size()
		mm.mesh = part[0]
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = part[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("base", part[2])
		root.add_child(mmi)
		candy_mm.append(mmi)
	_update_candy_meshes()

var _candy_time := 0.0
func _update_candy_meshes() -> void:
	for mmi in candy_mm:
		var base: Transform3D = mmi.get_meta("base")
		for i in candies.size():
			var c: Dictionary = candies[i]
			if c.respawn > 0:
				mmi.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(c.x, c.y, c.z)))
				continue
			var t := Transform3D(Basis(Vector3.UP, _candy_time * 2.0 + c.ph), Vector3(c.x, c.y + 1.0 + sin(_candy_time * 3 + c.ph) * 0.15, c.z))
			mmi.multimesh.set_instance_transform(i, t * base)

func _step_candy(dt: float, race) -> void:
	for c in candies:
		if c.respawn > 0:
			c.respawn -= dt
			continue
		for k in race.karts:
			if k.finished or race.fx.is_carried(k): continue
			if (k.x - c.x) ** 2 + (k.z - c.z) ** 2 < 1.9 * 1.9 and abs(k.ground_y + k.y - c.y) < 2.5:
				if k.candy >= Kart.CANDY_MAX: continue
				c.respawn = 12.0
				k.candy += 1
				k.events.append("candy")
				break

func animate(dt: float, time: float, race_time: float) -> void:
	_candy_time = time
	if not candy_mm.is_empty(): _update_candy_meshes()
	if door == null: return
	var target := door_open_at(race_time)
	door_amount += (target - door_amount) * min(1.0, 12 * dt)
	door.position.y = door_amount * 5.2
	var col := Color("#5dff8a") if target > 0.5 else Color("#ff4040")
	door_lamp.light_color = col
	(door_lamp_mesh.material_override as StandardMaterial3D).emission = col
	(door_lamp_mesh.material_override as StandardMaterial3D).albedo_color = col
