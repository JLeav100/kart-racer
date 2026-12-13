# Track extras that make a race change and branch: the Mausoleum Run shortcut (with its coffin-lid door),
# candy pickups on the risky lines, and lap-by-lap changes (the door opens on lap 2, the manor wakes up on
# the final lap). Kept apart from creakwood.gd so the track's look and its racing extras can change separately.
class_name TrackExtras
extends RefCounted

const DATA = {
	"creakwood-manor": {
		# Mausoleum Run: splits off the inside (left) of Wisp Bog at d 1290 and rejoins at d 1619.
		# 164 m against 329 m on the main road's wide bog loop: about 3 to 4 s faster if the door is open and you
		# stay on the narrow planks.
		shortcut = {
			name = "Mausoleum Run", from = 1290.0, to = 1619.0, side = -1.0,
			points = [[-40.1, -116.6], [-51.4, -120.7], [-85.0, -128.0], [-125.0, -120.0], [-152.0, -102.0], [-176.7, -82.2], [-174.3, -70.4]],
			width = 7.0, shoulder = 1.6,
			door_at = 42.0, tunnel = [44.0, 84.0], bridge = [86.0, 148.0],
			# the plank trail over the bog: narrow, no rails; slip off and you splash into the water and Batsy carries
			# you back to the start of the graveyard turn-off (about 5 s lost). Two boost planks make it worth the risk.
			plank_half = 2.6, splash_back = 1286.0, pads = [106.0, 128.0],
			open_until = 55.0, open_last = 45.0, # Y-junctions: the side facing the main road is open
			door_cycle = 4.0, door_open = 2.6, door_closing = 0.4, # then closed for the rest of the cycle
		},
		high_road = true, # the drivable staircase in the Entrance Hall (high_road.gd)
		secret = true, # the secret bookcase door in the Peekaboo Gallery (secret_passage.gd)
		wallGaps = [{from = 1294.0, to = 1336.0, side = -1.0}, {from = 1577.0, to = 1617.0, side = -1.0}],
		# candy lines: {at, lateral, n, gap} on the main road, or {branch = true, at = branch meters}
		candy = [
			{at = 182.0, lateral = 0.0, n = 5, gap = 3.5},
			{at = 362.0, lateral = -4.0, n = 5, gap = 3.5},
			{at = 416.0, lateral = 3.0, n = 4, gap = 3.5},
			{at = 604.0, lateral = -5.0, n = 5, gap = 3.5},
			{at = 938.0, lateral = 4.0, n = 4, gap = 3.5},
			{at = 1236.0, lateral = -4.5, n = 6, gap = 3.6},
			{at = 1677.0, lateral = 5.0, n = 4, gap = 3.5},
			{branch = true, at = 96.0, lateral = 0.0, n = 7, gap = 4.5},
			{at = 472.0, lateral = -10.0, n = 6, gap = 2.6, secret = true},
			{at = 362.0, lateral = 0.0, n = 8, gap = 4.0, stairs = true}, # up the staircase and along the landing # inside the secret passage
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
var crypt_flames: Array = []
var secret: SecretPassage = null
var high_road: HighRoad = null

# Add the extras' zones to the track definition before the track is built.
static func prepare(def: Dictionary) -> void:
	var d = DATA.get(def.id)
	if d == null: return
	var gaps: Array = def.get("wallGaps", []).duplicate()
	gaps.append_array(d.get("wallGaps", []))
	if d.get("secret", false): gaps.append(SecretPassage.wall_gap())
	if d.get("high_road", false): gaps.append(HighRoad.wall_gap())
	def.wallGaps = gaps

func _init(t: Track, r: Node3D, main_builder: TrackBuilder) -> void:
	track = t
	root = r
	data = DATA.get(t.def.id, {})
	if data.has("shortcut"): _build_shortcut(main_builder)
	if data.get("secret", false): secret = SecretPassage.new(t, r, main_builder)
	if data.get("high_road", false): high_road = HighRoad.new(t, r, main_builder)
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
		interiors = [{from = s.tunnel[0], to = s.tunnel[1], roofH = 8.0, wallH = 8.0, shoulder = 1.2, style = "crypt"}],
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
	# the plank trail: narrow, and no shoulder (off the planks is water)
	var ph: float = s.get("plank_half", 0.0)
	if ph > 0.0:
		for i in br.count:
			var d := i * br.spacing
			var e := Track.smooth(clampf(min(d - s.bridge[0] + 6.0, s.bridge[1] + 6.0 - d) / 6.0, 0.0, 1.0))
			if e <= 0.0: continue
			br.hw[i] = lerpf(br.hw[i], ph, e)
			br.wo[i] = lerpf(br.wo[i], ph, e)
			br.wo_l[i] = br.wo[i]
			br.py[i] += 0.45 * e # a raised boardwalk
	for i in br.count:
		br.slope[i] = (br.py[br.ring(i + 1)] - br.py[br.ring(i - 1)]) / (2.0 * br.spacing)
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
	var crypt_m := b.textured(load("res://textures/manor/crypt_stone.png"), 0.9)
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
	# (none of this on the plank trail: it is open water on both sides)
	var pb0 := b0 - 2 if s.has("plank_half") else b1
	var pb1 := b1 + 2 if s.has("plank_half") else b1
	for seg in [[first, pb0], [pb1, last]]:
		if seg[1] <= seg[0]: continue
		b.strip(accs, "curb", curb_m, seg[0], seg[1], func(i): return -br.hw[i] - br.curb_width, func(i): return -br.hw[i], cy, cy, 3.0)
		b.strip(accs, "flat", flat, seg[0], seg[1], func(i): return -br.wo[i], func(i): return -br.hw[i] - br.curb_width, sy, sy, 10.0, false, "up", Color("#3a2c1c"))
		var r0: int = max(ou, seg[0])
		var r1: int = min(ol, seg[1])
		if r1 > r0:
			b.strip(accs, "curb", curb_m, r0, r1, func(i): return br.hw[i], func(i): return br.hw[i] + br.curb_width, cy, cy, 3.0)
			b.strip(accs, "flat", flat, r0, r1, func(i): return br.hw[i] + br.curb_width, func(i): return br.wo[i], sy, sy, 10.0, false, "up", Color("#3a2c1c"))
	# fences (crypt walls inside the tunnel)
	var t0 := int(s.tunnel[0] / br.spacing)
	var t1 := int(s.tunnel[1] / br.spacing)
	var bottom := func(i, lat): return b.y_at(i, lat) - 0.3
	var low := func(i, lat): return b.y_at(i, lat) + 1.0
	var high := func(i, lat): return b.y_at(i, lat) + 8.0
	var left := func(i): return -br.wo[i]
	var right := func(i): return br.wo[i]
	b.strip(accs, "stone", stone_m, first, t0, left, left, bottom, low, 4.0, true, "side")
	b.strip(accs, "crypt", crypt_m, t0, t1, left, left, bottom, high, 4.0, true, "side")
	for seg in [[t1, pb0], [pb1, last]]:
		if seg[1] > seg[0]: b.strip(accs, "stone", stone_m, seg[0], seg[1], left, left, bottom, low, 4.0, true, "side")
	if ol > ou:
		b.strip(accs, "stone", stone_m, ou, t0, right, right, bottom, low, 4.0, true, "side")
		b.strip(accs, "crypt", crypt_m, t0, t1, right, right, bottom, high, 4.0, true, "side")
		for seg in [[t1, pb0], [pb1, ol]]:
			if seg[1] > seg[0]: b.strip(accs, "stone", stone_m, seg[0], seg[1], right, right, bottom, low, 4.0, true, "side")
	if s.has("plank_half"):
		# the planks' thick edges, so the trail reads as a raised boardwalk over the water
		var plank_side := b.textured(Tex.wall({wallA = "#4a3018", wallB = "#5a3a20"}), 0.9)
		var deck_low := func(_i, _lat): return 0.0
		b.strip(accs, "pside", plank_side, b0 - 2, b1 + 2, func(i): return -br.hw[i], func(i): return -br.hw[i], deck_low, ry, 4.0, true, "side")
		b.strip(accs, "pside", plank_side, b0 - 2, b1 + 2, func(i): return br.hw[i], func(i): return br.hw[i], deck_low, ry, 4.0, true, "side")
	var roof_y := func(i, lat): return b.y_at(i, lat) + 8.0
	b.strip(accs, "flat", flat, t0, t1, func(i): return -br.wo[i] - 0.3, func(i): return br.wo[i] + 0.3, roof_y, roof_y, 10.0, false, "up", Color("#1c1a24"), true)
	var mesh := ArrayMesh.new()
	for a in accs.values(): a.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if OS.get_environment("NO_CRYPT_DECOR") == "": _decorate_crypt(br, s)
	if s.has("plank_half"): _build_bog(b, br, s)
	_build_facade(br, s)

# The crypt and the way in: a flagstone tunnel with torches, coffins in wall niches and cobwebs; outside, lantern
# posts along the branch and a crooked signpost at the fork so you can tell there is a way through.
func _decorate_crypt(br: Track, s: Dictionary) -> void:
	var stone := TrackBuilder.lit(Color("#3a3644"), {roughness = 0.95})
	var dark := TrackBuilder.lit(Color("#1c1820"), {roughness = 0.9})
	var coffin_m := TrackBuilder.lit(Color("#3a2418"), {roughness = 0.7})
	var brass := TrackBuilder.lit(Color("#c8963c"), {metallic = 0.8, roughness = 0.35})
	var flames := []
	var d: float = s.tunnel[0] + 4.0
	var k := 0
	while d < s.tunnel[1] - 2.0:
		var i := br.idx(d)
		for side in [-1.0, 1.0]:
			var p := br.point_at(d, side * (br.wo[i] - 0.15))
			var n := Node3D.new()
			n.position = Vector3(p.x, p.y, p.z)
			n.rotation.y = p.heading + (PI / 2 if side < 0 else -PI / 2) # local +z faces the road
			root.add_child(n)
			if (k + int(side > 0)) % 2 == 0:
				# a torch on an iron bracket
				var br_m := Creakwood.box(0.12, 0.12, 0.6, dark)
				br_m.position = Vector3(0, 4.2, 0.3)
				n.add_child(br_m)
				var stick := Creakwood.cyl(0.07, 0.05, 0.8, 8, TrackBuilder.lit(Color("#4a3020")))
				stick.position = Vector3(0, 4.5, 0.6)
				stick.rotation.x = -0.35
				n.add_child(stick)
				var fl := Node3D.new()
				fl.position = Vector3(0, 5.05, 0.75)
				var fo := Creakwood.sphere(0.16, TrackBuilder.glow(Color("#ff8a30"), 4.0), 8)
				fo.scale = Vector3(1, 2.0, 1)
				fl.add_child(fo)
				var fc := Creakwood.sphere(0.08, TrackBuilder.glow(Color("#fff0b0"), 6.0), 6)
				fc.scale = Vector3(1, 1.6, 1)
				fl.add_child(fc)
				var halo := ManorDecor.quad(1.4, 1.4, ManorDecor.halo_material())
				fl.add_child(halo)
				n.add_child(fl)
				flames.append({n = fl, ph = d + side})
				var l := Creakwood.omni(Color("#ff9a48"), 2.4, 11.0, Vector3(0, 5.0, 1.2), 90.0)
				l.shadow_enabled = false
				n.add_child(l)
			else:
				# a coffin standing in a niche
				var niche := Creakwood.box(2.0, 3.6, 0.3, dark)
				niche.position = Vector3(0, 1.8, -0.05)
				n.add_child(niche)
				var cof := Creakwood.box(1.1, 2.6, 0.5, coffin_m)
				cof.position = Vector3(0, 1.45, 0.25)
				n.add_child(cof)
				var lidc := Creakwood.box(0.9, 2.3, 0.08, coffin_m)
				lidc.position = Vector3(0, 1.5, 0.52)
				n.add_child(lidc)
				var crs := Creakwood.box(0.12, 0.8, 0.04, brass)
				crs.position = Vector3(0, 1.9, 0.57)
				n.add_child(crs)
				var crs2 := Creakwood.box(0.45, 0.12, 0.04, brass)
				crs2.position = Vector3(0, 2.05, 0.57)
				n.add_child(crs2)
		# a stone rib across the ceiling every few meters
		var pc := br.point_at(d + 2.5, 0)
		var rib := Creakwood.box(br.wo[i] * 2 + 0.6, 0.6, 0.8, stone)
		rib.position = Vector3(pc.x, pc.y + 7.7, pc.z)
		rib.rotation.y = pc.heading
		root.add_child(rib)
		d += 7.0
		k += 1
	# from outside, the crypt is a long stone annex with a steep slate roof
	var slate := TrackBuilder.lit(Color("#2a2836"), {roughness = 0.85})
	var dr: float = s.tunnel[0] + 1.0
	while dr < s.tunnel[1]:
		var i := br.idx(dr)
		var pr := br.point_at(dr + 2.0, 0)
		var roof := MeshInstance3D.new()
		var pm2 := PrismMesh.new()
		pm2.size = Vector3(br.wo[i] * 2 + 2.4, 3.6, 4.4)
		roof.mesh = pm2
		roof.material_override = slate
		roof.position = Vector3(pr.x, pr.y + 8.0 + 1.8, pr.z)
		roof.rotation.y = pr.heading
		root.add_child(roof)
		dr += 4.0
	var dim := Creakwood.omni(Color("#9a6aff"), 1.6, 18.0, Vector3.ZERO, 90.0)
	var pm := br.point_at((s.tunnel[0] + s.tunnel[1]) / 2, 0)
	dim.position = Vector3(pm.x, pm.y + 6.5, pm.z)
	root.add_child(dim)
	# lantern posts lighting the way from the fork to the arch
	var post_m := TrackBuilder.lit(Color("#1a1a22"), {metallic = 0.5, roughness = 0.5})
	var lamp_m := TrackBuilder.glow(Color("#c8a0ff"), 2.4)
	var dd: float = 10.0
	while dd < s.door_at - 4.0:
		var i := br.idx(dd)
		for side in [-1.0, 1.0]:
			if side > 0 and dd < s.open_until: continue
			var p := br.point_at(dd, side * (br.wo[i] + 0.5))
			var post := Creakwood.box(0.18, 3.2, 0.18, post_m)
			post.position = Vector3(p.x, p.y + 1.6, p.z)
			root.add_child(post)
			var lamp := Creakwood.box(0.45, 0.6, 0.45, lamp_m)
			lamp.position = Vector3(p.x, p.y + 3.4, p.z)
			root.add_child(lamp)
			var l := Creakwood.omni(Color("#b890ff"), 1.8, 8.0, Vector3(p.x, p.y + 3.2, p.z), 120.0)
			l.shadow_enabled = false
			root.add_child(l)
		dd += 7.0
	# a crooked signpost at the fork: a pointing board with a skull, lit by its own lantern
	var sp := br.point_at(6.0, -(br.wo[br.idx(6.0)] + 1.4))
	var sign := Node3D.new()
	sign.position = Vector3(sp.x, sp.y, sp.z)
	sign.rotation.y = sp.heading + PI
	root.add_child(sign)
	var wood := TrackBuilder.lit(Color("#5a3a22"), {roughness = 0.8})
	var pole := Creakwood.box(0.3, 4.4, 0.3, wood)
	pole.position.y = 2.2
	pole.rotation.z = 0.06
	sign.add_child(pole)
	var board := Creakwood.box(0.2, 0.9, 3.2, wood)
	board.position = Vector3(0, 3.6, -1.2)
	board.rotation.x = 0.08
	sign.add_child(board)
	var tipb := Creakwood.cyl(0.0, 0.64, 0.2, 3, wood)
	tipb.rotation = Vector3(PI / 2, 0, PI / 2)
	tipb.position = Vector3(0, 3.6, -2.95)
	sign.add_child(tipb)
	var skull := Creakwood.sphere(0.32, TrackBuilder.glow(Color("#e8e0ff"), 1.2), 10)
	skull.position = Vector3(0.18, 3.6, -0.9)
	sign.add_child(skull)
	sign.add_child(Creakwood.omni(Color("#c8a0ff"), 2.2, 9.0, Vector3(0.8, 4.6, -1.0), 120.0))
	crypt_flames = flames

# The crypt's front is the approved Meshy mausoleum: you drive in through its arch. An iron portcullis in the arch
# grinds up and down (green lantern = open, red = about to slam), sealed on lap 1.
const MAUS_SCALE := 33.0
# the mausoleum model's arch: center x, bottom y and front z, in the model's own units (from its front view)
const MAUS_ARCH := Vector3(0.127, -0.69, 0.26)

func _build_facade(br: Track, s: Dictionary) -> void:
	var p := br.point_at(s.door_at, 0)
	var holder := Node3D.new()
	holder.position = Vector3(p.x, p.y, p.z)
	holder.rotation.y = p.heading + PI # local +z faces the karts coming in
	root.add_child(holder)
	var w: float = br.wo[br.idx(s.door_at)] + 0.3
	if Models.has("mausoleum"):
		var mz := Models.model_node("mausoleum", {scale = MAUS_SCALE, floor = false})
		mz.position = Vector3(-MAUS_ARCH.x * MAUS_SCALE, -MAUS_ARCH.y * MAUS_SCALE - 0.4, -MAUS_ARCH.z * MAUS_SCALE)
		# the model's mist heap, gravestones and trees that sat on the road (and poked into the crypt) are cut away
		# wide in front of the arch (the whole mist heap goes), road-width through the arch and the crypt
		var boxes := ManorDecor.corridor_boxes(br, max(0.0, s.door_at - 24.0), s.door_at - 1.2, 5.0, 5.0, -2.5, 9.0)
		boxes.append_array(ManorDecor.corridor_boxes(br, s.door_at - 1.2, min(br.length, s.door_at + 36.0), 5.0, 0.4, -2.5, 8.2))
		var mmat := ManorDecor.clipped_material("mausoleum", boxes)
		mmat.set_shader_parameter("white_cut_y", p.y + 7.0)
		(mz.get_meta("mesh") as MeshInstance3D).material_override = mmat
		if OS.get_environment("NO_MAUS") == "": holder.add_child(mz)
		# fill the top of the arch above the crypt's ceiling with old stone, so the doorway reads as a tunnel mouth
		var arch_w := 0.36 * MAUS_SCALE
		var arch_h := 0.58 * MAUS_SCALE
		var infill := Creakwood.box(arch_w + 1.0, arch_h - 8.0, 0.6, TrackBuilder.lit(Color("#24202c"), {roughness = 0.95}))
		infill.position = Vector3(0, 8.0 + (arch_h - 8.0) / 2, -0.8)
		holder.add_child(infill)
		holder.add_child(Creakwood.omni(Color("#b07aff"), 4.0, 26.0, Vector3(0, 6, 4), 220.0))
	else:
		var stone := TrackBuilder.lit(Color("#6a6f7c"), {roughness = 0.95})
		for side in [-1.0, 1.0]:
			var col := Creakwood.box(1.4, 7.0, 1.4, stone)
			col.position = Vector3(side * w, 3.5, 0)
			holder.add_child(col)
	# the portcullis: iron bars that slide up into the arch
	door = Node3D.new()
	var iron := TrackBuilder.lit(Color("#1c1a22"), {metallic = 0.6, roughness = 0.4})
	var gate_h := 8.0
	var n := int((w * 2) / 0.7)
	for k in n + 1:
		var x := -w + k * (w * 2) / n
		var bar := Creakwood.box(0.2, gate_h, 0.2, iron)
		bar.position = Vector3(x, gate_h / 2, 0.3)
		door.add_child(bar)
		var tip := Creakwood.cyl(0.0, 0.22, 0.6, 4, iron)
		tip.rotation.x = PI
		tip.position = Vector3(x, -0.3, 0.3)
		door.add_child(tip)
	for yy in [1.2, 3.6, 6.0]:
		var rail := Creakwood.box(w * 2 + 0.4, 0.22, 0.26, iron)
		rail.position = Vector3(0, yy, 0.3)
		door.add_child(rail)
	var cross_v := Creakwood.box(0.4, 2.6, 0.1, TrackBuilder.glow(Color("#9a7aff"), 1.6))
	cross_v.position = Vector3(0, 3.6, 0.5)
	door.add_child(cross_v)
	var cross_h := Creakwood.box(1.6, 0.4, 0.1, TrackBuilder.glow(Color("#9a7aff"), 1.6))
	cross_h.position = Vector3(0, 4.1, 0.5)
	door.add_child(cross_h)
	holder.add_child(door)
	# cold mist spilling out under the portcullis and across the road
	var mist := Scenery.door_mist(w * 2.0)
	mist.position = Vector3(0, 0.6, 0.8)
	holder.add_child(mist)
	var mist_in := Scenery.door_mist(w * 2.0)
	mist_in.position = Vector3(0, 0.6, -6.0)
	holder.add_child(mist_in)
	door_lamp_mesh = Creakwood.sphere(0.6, TrackBuilder.glow(Color("#ff4040"), 3.0), 12)
	door_lamp_mesh.position = Vector3(0, 10.5, 1.6)
	holder.add_child(door_lamp_mesh)
	door_lamp = OmniLight3D.new()
	door_lamp.light_energy = 3.0
	door_lamp.omni_range = 18.0
	door_lamp.position = Vector3(0, 9.5, 3.0)
	holder.add_child(door_lamp)

func info() -> Dictionary:
	var s: Dictionary = sc.def
	return {from = s.from, to = s.to, open_until = s.open_until, open_last = s.open_last, map = sc.map, bridge = s.bridge}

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
	if secret != null: secret.reset()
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
	track.flip_on = (lead_lap >= laps and laps > 1) or OS.get_environment("FLIP_ON") != "" # (test hook)
	if lead_lap >= laps and not told.has("midnight"):
		told.midnight = true
		race.fx.hazard_speed = 1.35
	_step_candy(dt, race)
	if secret != null: secret.step(race)
	if high_road != null: high_road.step(race)
	if sc == null: return
	var br: Track = sc.track
	var s: Dictionary = sc.def
	var open := door_open_at(race.race_time)
	if OS.get_cmdline_user_args().has("--leaplog"):
		for k in race.karts:
			var pd: float = k.get_meta("logd", -1.0)
			if pd >= 0 and pd < 1270.0 and k.track_dist >= 1270.0 and k.track_dist < 1300.0: k.set_meta("t1270", race.race_time); k.set_meta("took", false)
			if k.branch != null: k.set_meta("took", true)
			if pd >= 0 and pd < 1640.0 and k.track_dist >= 1640.0 and k.track_dist < 1680.0 and k.has_meta("t1270"):
				print("SEG %s %s %.2f" % [k.name, "SHORT" if k.get_meta("took") else "main", race.race_time - k.get_meta("t1270")])
			k.set_meta("logd", k.track_dist)
	for k in race.karts:
		if race.fx.is_carried(k): continue
		if k.branch == null:
			# leave the main road onto the branch: past the main road's edge and on the branch's road
			if not track.in_range(k.track_dist, s.from - 5, s.from + 70) and not track.in_range(k.track_dist, s.to - 60, s.to + 2): continue
			if k.track_lateral * s.side < track.def.width / 2.0 + track.curb_width * 0.5: continue
			# helper riders never wander into the shortcut while the door is chained shut (lap 1): they'd be stuck
			if sealed and k.is_human and (k.assist or OS.get_cmdline_user_args().has("--assistbots")) and track.in_range(k.track_dist, s.from - 5, s.from + 70):
				k.track_lateral = s.side * (track.def.width / 2.0 + track.curb_width * 0.5 - 0.05)
				var pk := track.point_at(k.track_dist, k.track_lateral)
				k.x = pk.x; k.z = pk.z
				continue
			var bp := br.project(k.x, k.z)
			if abs(bp.lateral) > br.half_width_at(bp.index) + 0.5 or bp.dist > br.length - 3: continue
			k.branch = br
			k.branch_info = info()
			k.b_index = bp.index; k.b_dist = bp.dist; k.b_lat = bp.lateral
			k.events.append("shortcut")
			if OS.get_cmdline_user_args().has("--leaplog"): print("ENTER %s human=%s lap=%d" % [k.name, k.is_human, k.lap])
		else:
			# the plank trail: off the edge is the bog
			if s.has("plank_half") and k.y < 0.4 and k.b_dist > s.bridge[0] and k.b_dist < s.bridge[1] \
					and abs(k.b_lat) > br.half_width_at(k.b_index) + 0.35:
				k.events.append("splash")
				if OS.get_cmdline_user_args().has("--leaplog"): print("SPLASH %s bd=%.1f lat=%.2f hw=%.2f sp=%.1f human=%s" % [k.name, k.b_dist, k.b_lat, br.half_width_at(k.b_index), k.speed, k.is_human])
				_splash(k.world_pos())
				race.fx.start_carry(k, s.splash_back)
				continue
			for pd in s.get("pads", []):
				if abs(k.b_dist - pd) < 2.5 and abs(k.b_lat) < 2.2 and k.boost_time < 0.6: k.give_boost(1.0)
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
		# aim a little past the middle on the far side of any drift, so the planks' center line holds
		var tgt := br.point_at(k.b_dist + look, clampf(-k.b_lat * 0.8, -2.0, 2.0))
		var desired := atan2(tgt.x - k.x, tgt.z - k.z)
		var steer := clampf(-wrapf(desired - k.heading, -PI, PI) * 6.0, -1, 1)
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

# Helper (driving assist) riders: the helper keeps them on the main road, so it takes the shortcut only when
# the player asks for it by pushing the stick toward the fork as it comes up. Then it steers them in, and once on
# the branch ai_control drives the plank trail for them. Returns null when the helper should drive as usual.
func helper_control(k: Kart, raw: Dictionary):
	if sc == null or k.branch != null or sealed: return null
	var br: Track = sc.track
	var s: Dictionary = sc.def
	if not track.in_range(k.track_dist, s.from - 45, s.from + 45): return null
	var key := "helper_sc%d" % k.lap
	if raw.steer * s.side > 0.45 and track.in_range(k.track_dist, s.from - 45, s.from + 30): k.set_meta(key, true)
	if not k.get_meta(key, false): return null
	if raw.steer * s.side < -0.45: k.set_meta(key, false); return null # changed their mind
	if not track.in_range(k.track_dist, s.from - 8, s.from + 45): return null
	var bp := br.project(k.x, k.z)
	var look: float = 8 + max(0.0, k.speed) * 0.35
	var tgt := br.point_at(clampf(bp.dist + look, 6, 60), 0)
	var desired := atan2(tgt.x - k.x, tgt.z - k.z)
	var steer := clampf(-wrapf(desired - k.heading, -PI, PI) * 2.4, -1, 1)
	var gas := 1.0 if raw.brake < 0.1 else 0.0
	return {steer = steer, gas = gas, brake = raw.brake, drift = false, item = raw.item}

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
			elif line.get("stairs", false):
				p = track.point_at(d, -(track.wo[track.idx(d)] + HighRoad.WIDE / 2))
				p.y = track.center_y(d) + HighRoad.raise_at(d)
			elif line.get("secret", false):
				p = track.point_at(d, -(track.wo[track.idx(d)] + SecretPassage.WIDE / 2))
			else:
				p = track.point_at(d, line.lateral)
			candies.append({x = p.x, y = p.y, z = p.z, respawn = 0.0, ph = randf() * TAU})
	if candies.is_empty(): return
	# three kinds of candy, taking turns along each line; one MultiMesh per part of each kind
	for i in candies.size(): candies[i].kind = i % CandyArt.KINDS
	for kind in CandyArt.KINDS:
		var idx: Array = []
		for i in candies.size():
			if candies[i].kind == kind: idx.append(i)
		if idx.is_empty(): continue
		for part in CandyArt.parts(kind):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = idx.size()
			mm.mesh = part[0]
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = part[1]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.set_meta("base", part[2])
			mmi.set_meta("idx", idx)
			root.add_child(mmi)
			candy_mm.append(mmi)
	_update_candy_meshes()

var _candy_time := 0.0
func _update_candy_meshes() -> void:
	for mmi in candy_mm:
		var base: Transform3D = mmi.get_meta("base")
		var idx: Array = mmi.get_meta("idx")
		for j in idx.size():
			var c: Dictionary = candies[idx[j]]
			if c.respawn > 0:
				mmi.multimesh.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(c.x, c.y, c.z)))
				continue
			# spins slowly and bobs, tipped a little so you see its face
			var spin := Basis(Vector3.UP, _candy_time * 1.6 + c.ph) * Basis(Vector3.RIGHT, 0.12)
			var t := Transform3D(spin, Vector3(c.x, c.y + 1.15 + sin(_candy_time * 3 + c.ph) * 0.15, c.z))
			mmi.multimesh.set_instance_transform(j, t * base)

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
	if secret != null: secret.animate(dt, time, race_time)
	_candy_time = time
	if not candy_mm.is_empty(): _update_candy_meshes()
	ManorDecor.flicker(crypt_flames, time)
	if door == null: return
	var target := door_open_at(race_time)
	door_amount += (target - door_amount) * min(1.0, 12 * dt)
	door.position.y = door_amount * 7.8
	var col := Color("#5dff8a") if target > 0.5 else Color("#ff4040")
	door_lamp.light_color = col
	(door_lamp_mesh.material_override as StandardMaterial3D).emission = col
	(door_lamp_mesh.material_override as StandardMaterial3D).albedo_color = col

# A splash of bog water where a kart slipped off the plank trail.
var _splash_fx: CPUParticles3D = null
func _splash(at: Vector3) -> void:
	if _splash_fx == null:
		_splash_fx = CPUParticles3D.new()
		_splash_fx.one_shot = true
		_splash_fx.emitting = false
		_splash_fx.amount = 60
		_splash_fx.lifetime = 0.9
		_splash_fx.explosiveness = 0.95
		_splash_fx.direction = Vector3.UP
		_splash_fx.spread = 35.0
		_splash_fx.initial_velocity_min = 5.0
		_splash_fx.initial_velocity_max = 10.0
		_splash_fx.gravity = Vector3(0, -18, 0)
		_splash_fx.scale_amount_min = 0.25
		_splash_fx.scale_amount_max = 0.6
		var q := SphereMesh.new()
		q.radius = 0.5; q.height = 1.0; q.radial_segments = 6; q.rings = 3
		_splash_fx.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.85, 0.8, 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(0.2, 0.5, 0.45)
		_splash_fx.material_override = m
		root.add_child(_splash_fx)
	_splash_fx.position = at
	_splash_fx.restart()

# Bog water around the plank trail (sunk below the planks), mooring posts with green lanterns, and the boost planks.
func _build_bog(b: TrackBuilder, br: Track, s: Dictionary) -> void:
	var water_m := StandardMaterial3D.new()
	water_m.albedo_color = Color("#1a4a46")
	water_m.metallic = 0.3
	water_m.roughness = 0.05
	water_m.emission_enabled = true
	water_m.emission = Color("#0a2a28")
	# one flat ribbon of water, wider than the trail, following it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var d0: float = s.bridge[0] - 4.0
	var d1: float = s.bridge[1] + 4.0
	var prev_l = null
	var prev_r = null
	var dd := d0
	while dd <= d1 + 0.01:
		var l := br.point_at(dd, -14.0)
		var r := br.point_at(dd, 14.0)
		var wy := 0.07
		var vl := Vector3(l.x, wy, l.z)
		var vr := Vector3(r.x, wy, r.z)
		if prev_l != null:
			for v in [prev_l, prev_r, vl, prev_r, vr, vl]: st.add_vertex(v)
		prev_l = vl; prev_r = vr
		dd += 2.0
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = water_m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# posts along both edges, a few with lanterns
	var post_m := TrackBuilder.lit(Color("#3a2614"), {roughness = 0.9})
	var lamp_m := TrackBuilder.glow(Color("#9aff7a"), 2.5)
	var n := 0
	var pd: float = s.bridge[0] + 2.0
	while pd < s.bridge[1]:
		for side in [-1.0, 1.0]:
			var p := br.point_at(pd, side * (br.half_width_at(br.idx(pd)) + 0.25))
			var post := Creakwood.cyl(0.16, 0.2, 1.8, 6, post_m)
			post.position = Vector3(p.x, br.center_y(pd) + 0.1, p.z)
			root.add_child(post)
			if n % 3 == 0:
				var lamp := Creakwood.sphere(0.22, lamp_m, 8)
				lamp.position = post.position + Vector3(0, 0.95, 0)
				root.add_child(lamp)
		n += 1
		pd += 6.0
	# boost planks: glowing arrows on the boards
	var pad_m := TrackBuilder.glow(Color("#7affd0"), 2.2)
	for at in s.get("pads", []):
		root.add_child(b.flat_piece(at, 0.0, 3.6, 4.5, pad_m, 0.08))
