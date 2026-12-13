# Track: a closed loop described by control points (ported from the web game's src/track.js).
# The points become a smooth 3D curve (centripetal Catmull-Rom, same math as the web version),
# sampled every meter. The samples are used for everything: the road, where a kart is, laps and AI.
#
# Points are [x, z, height, width] in meters. Distances along the track ("d") are meters from the start line.
# Zone lists on the track def all use d ranges (see creakwood.gd).
class_name Track
extends RefCounted

var def: Dictionary
var open := false # an open curve (a shortcut branch) instead of a closed loop
var time := 0.0 # race time, for moving road parts
var flip_on := false # the final lap: the room in def.flip is upside down (karts drive on its ceiling)

# Upside-down room: how karts and cameras are drawn there. A half turn about the road's center line at half the
# room's height (ramped in and out like a barrel roll). Physics stays on the floor; only the drawing turns over.
func flip_amount(dist: float) -> float:
	var f = def.get("flip")
	if f == null or not flip_on: return 0.0
	var d := wrap_dist(dist)
	if d < f.from or d > f.to: return 0.0
	return smooth(clampf(min(d - f.from, f.to - d) / f.ramp, 0.0, 1.0))

func flip_xf(dist: float) -> Transform3D:
	var a := flip_amount(dist)
	if a <= 0.0: return Transform3D.IDENTITY
	var p := point_at(dist, 0)
	var c := Vector3(p.x, center_y(dist) + def.flip.h / 2.0, p.z)
	var axis := Vector3(sin(p.heading), 0, cos(p.heading)).normalized()
	var rot := Transform3D(Basis(axis, PI * a), Vector3.ZERO)
	return Transform3D(Basis.IDENTITY, c) * rot * Transform3D(Basis.IDENTITY, -c)
var length := 0.0
var count := 0
var spacing := 1.0
var curb_width := 1.2

var px := PackedFloat32Array()
var py := PackedFloat32Array()
var pz := PackedFloat32Array()
var tx := PackedFloat32Array()
var tz := PackedFloat32Array()
var hw := PackedFloat32Array()
var wo := PackedFloat32Array()
var wo_l := PackedFloat32Array() # wall offset on the left side (wider where a shortcut branches off)
var curv := PackedFloat32Array()
var turn := PackedFloat32Array()
var bank := PackedFloat32Array()
var lift := PackedFloat32Array()
var slope := PackedFloat32Array()
var roof_h := PackedFloat32Array()
var indoor := PackedByteArray()
var gap := PackedByteArray()
var over := PackedByteArray()

var slicks: Array = [] # oil slicks on the road (filled in by the item system)

# spatial buckets of samples, for fast "how far is the road" questions
var _bucket_size := 24.0
var _buckets := {}

static func smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

# ---------- the curve (same as three.js CatmullRomCurve3, centripetal, closed) ----------
var _cp: Array[Vector3] = []

func _cubic(x0: float, x1: float, x2: float, x3: float, dt0: float, dt1: float, dt2: float, w: float) -> float:
	var t1 := (x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1
	var t2 := (x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2
	t1 *= dt1
	t2 *= dt1
	var c0 := x1
	var c1 := t1
	var c2 := -3.0 * x1 + 3.0 * x2 - 2.0 * t1 - t2
	var c3 := 2.0 * x1 - 2.0 * x2 + t1 + t2
	return c0 + c1 * w + c2 * w * w + c3 * w * w * w

func _curve_point(t: float) -> Vector3:
	if open: return _curve_point_open(t)
	var l := _cp.size()
	var p := l * t
	var ip := int(floor(p))
	var w := p - ip
	if ip <= 0:
		ip += (int(floor(abs(ip) / float(l))) + 1) * l
	var p0 := _cp[(ip - 1) % l]
	var p1 := _cp[ip % l]
	var p2 := _cp[(ip + 1) % l]
	var p3 := _cp[(ip + 2) % l]
	var dt0 := pow(p0.distance_squared_to(p1), 0.25)
	var dt1 := pow(p1.distance_squared_to(p2), 0.25)
	var dt2 := pow(p2.distance_squared_to(p3), 0.25)
	if dt1 < 1e-4: dt1 = 1.0
	if dt0 < 1e-4: dt0 = dt1
	if dt2 < 1e-4: dt2 = dt1
	return Vector3(
		_cubic(p0.x, p1.x, p2.x, p3.x, dt0, dt1, dt2, w),
		_cubic(p0.y, p1.y, p2.y, p3.y, dt0, dt1, dt2, w),
		_cubic(p0.z, p1.z, p2.z, p3.z, dt0, dt1, dt2, w))

func _curve_point_open(t: float) -> Vector3:
	var l := _cp.size()
	var p := (l - 1) * t
	var ip := clampi(int(floor(p)), 0, l - 2)
	var w := p - ip
	var p1 := _cp[ip]
	var p2 := _cp[ip + 1]
	var p0 := _cp[ip - 1] if ip > 0 else p1 * 2.0 - p2
	var p3 := _cp[ip + 2] if ip + 2 < l else p2 * 2.0 - p1
	var dt0 := pow(p0.distance_squared_to(p1), 0.25)
	var dt1 := pow(p1.distance_squared_to(p2), 0.25)
	var dt2 := pow(p2.distance_squared_to(p3), 0.25)
	if dt1 < 1e-4: dt1 = 1.0
	if dt0 < 1e-4: dt0 = dt1
	if dt2 < 1e-4: dt2 = dt1
	return Vector3(
		_cubic(p0.x, p1.x, p2.x, p3.x, dt0, dt1, dt2, w),
		_cubic(p0.y, p1.y, p2.y, p3.y, dt0, dt1, dt2, w),
		_cubic(p0.z, p1.z, p2.z, p3.z, dt0, dt1, dt2, w))

func _init(d: Dictionary) -> void:
	def = d
	open = def.get("open", false)
	var P: Array = def.points
	var N := P.size()
	var W := []
	for p in P:
		_cp.append(Vector3(p[0], p[2] if p.size() > 2 else 0.0, p[1]))
		W.append(p[3] if p.size() > 3 else def.width)
	# arc lengths
	var divisions := 3000
	var lengths := PackedFloat64Array()
	lengths.resize(divisions + 1)
	var last := _curve_point(0.0)
	var sum := 0.0
	lengths[0] = 0.0
	for k in range(1, divisions + 1):
		var cur := _curve_point(float(k) / divisions)
		sum += cur.distance_to(last)
		lengths[k] = sum
		last = cur
	length = sum
	var n := int(round(length))
	count = n
	spacing = length / n
	px.resize(n); py.resize(n); pz.resize(n); tx.resize(n); tz.resize(n)
	hw.resize(n); wo.resize(n); curv.resize(n); turn.resize(n); bank.resize(n); lift.resize(n); slope.resize(n)
	roof_h.resize(n); indoor.resize(n); gap.resize(n); over.resize(n)
	for i in n:
		var target := (float(i) / n) * length
		# binary search like three.js getUtoTmapping
		var low := 0
		var high := divisions
		while low <= high:
			var mid := low + (high - low) / 2
			var c := lengths[mid] - target
			if c < 0: low = mid + 1
			elif c > 0: high = mid - 1
			else:
				high = mid
				break
		var ii := high
		var t: float
		if lengths[ii] == target:
			t = float(ii) / divisions
		else:
			var seg := lengths[ii + 1] - lengths[ii]
			t = (ii + (target - lengths[ii]) / seg) / divisions
		var v := _curve_point(t)
		px[i] = v.x; py[i] = max(0.0, v.y); pz[i] = v.z
		var f := t * (N - 1 if open else N)
		var a := int(floor(f)) % N
		var b := (a + 1) % N
		if open:
			a = clampi(int(floor(f)), 0, N - 1)
			b = mini(a + 1, N - 1)
		var s := smooth(f - floor(f))
		hw[i] = (W[a] * (1.0 - s) + W[b] * s) / 2.0
	for i in n:
		var a := ring(i - 1)
		var b := ring(i + 1)
		var dx := px[b] - px[a]
		var dz := pz[b] - pz[a]
		var l := sqrt(dx * dx + dz * dz)
		if l == 0: l = 1
		tx[i] = dx / l; tz[i] = dz / l
		slope[i] = (py[b] - py[a]) / (2.0 * spacing)
	var kk := 4
	for i in n:
		var a := ring(i - kk)
		var b := ring(i + kk)
		var cross := tx[a] * tz[b] - tz[a] * tx[b]
		var dot := tx[a] * tx[b] + tz[a] * tz[b]
		var c := atan2(cross, dot) / (2.0 * kk * spacing)
		curv[i] = abs(c)
		turn[i] = c

	# zones
	var shoulder := PackedFloat32Array()
	shoulder.resize(n)
	shoulder.fill(def.shoulder)
	for z in def.get("interiors", []):
		for dd in range(int(floor(z.from - 8)), int(z.to + 8) + 1):
			var i := idx(dd)
			var inside := in_range(dd, z.from, z.to)
			var e := 1.0 if inside else smooth(clampf(1.0 - min(abs(dd - z.from), abs(dd - z.to)) / 8.0, 0, 1))
			shoulder[i] = min(shoulder[i], def.shoulder + (z.get("shoulder", 2.0) - def.shoulder) * e)
			if inside:
				indoor[i] = 1
				roof_h[i] = z.roofH
	wo_l.resize(n)
	for i in n:
		wo[i] = hw[i] + shoulder[i]
		wo_l[i] = wo[i]
	for g in def.get("gaps", []):
		for dd in range(int(floor(g.from)), int(g.to) + 1):
			gap[idx(dd)] = 1
	for bk in def.get("bank", []):
		var tn := tan(deg_to_rad(bk.deg))
		for dd in range(int(floor(bk.from)), int(bk.to) + 1):
			var i := idx(dd)
			var ramp := smooth(clampf(min(dd - bk.from, bk.to - dd) / 15.0, 0, 1))
			var c := 0.0
			for o in range(-6, 7):
				c += turn[ring(i + o)]
			bank[i] = tn * ramp * clampf(c / 13.0 * 45.0, -1, 1)
	for i in n:
		lift[i] = abs(bank[i]) * wo[i] * clampf(1.0 - py[i] / 2.0, 0, 1)

	# "over": this part of the road passes above another part (a bridge / stacked deck)
	for i in (0 if open else n):
		for j in range(0, n, 2):
			var along := absi(i - j)
			if min(along, n - along) < 60: continue
			if py[j] > py[i] - 4: continue
			var dx := px[i] - px[j]
			var dz := pz[i] - pz[j]
			var lim := wo[i] + wo[j]
			if dx * dx + dz * dz < lim * lim:
				over[i] = 1
				break

	# buckets
	for i in n:
		var key := Vector2i(int(floor(px[i] / _bucket_size)), int(floor(pz[i] / _bucket_size)))
		if not _buckets.has(key): _buckets[key] = PackedInt32Array()
		_buckets[key].append(i)

func ring(i: int) -> int:
	return clampi(i, 0, count - 1) if open else posmod(i, count)

func wrap_dist(d: float) -> float:
	return clampf(d, 0.0, length) if open else fposmod(d, length)

# where the wall is on one side (lateral < 0 = left)
func wall_limit(i: int, lateral: float) -> float:
	return wo_l[ring(i)] if lateral < 0 else wo[ring(i)]

func idx(dist: float) -> int:
	return ring(int(round(dist / spacing)))

func in_range(d: float, from: float, to: float) -> bool:
	d = wrap_dist(d)
	return d >= from and d <= to

func zone_at(list, dist: float):
	if list == null: return null
	var d := wrap_dist(dist)
	for z in list:
		if d >= z.from and d <= z.to: return z
	return null

func half_width_at(i: int) -> float:
	return hw[ring(i)]

func wall_offset_at(i: int) -> float:
	return wo[ring(i)]

func rock_angle(dist: float) -> float:
	var r = def.get("rocking")
	if r == null: return 0.0
	var d := wrap_dist(dist)
	if d < r.from or d > r.to: return 0.0
	var e := smooth(clampf(min(d - r.from, r.to - d) / 4.0, 0, 1))
	return deg_to_rad(r.deg) * sin(TAU * time / r.period) * e

# Height of the road at a distance along the track and sideways offset. -INF over a gap.
func ground_at(dist: float, lateral: float) -> float:
	var f := wrap_dist(dist) / spacing
	var i0 := int(floor(f))
	var t := f - i0
	var a := ring(i0)
	var b := ring(i0 + 1)
	if gap[a] and gap[b]: return -INF
	var y := py[a] * (1.0 - t) + py[b] * t
	var bk := bank[a] * (1.0 - t) + bank[b] * t
	var lf := lift[a] * (1.0 - t) + lift[b] * t
	y += lf - bk * lateral
	if def.has("rocking"):
		var rock := rock_angle(dist)
		if rock != 0.0: y += tan(rock) * lateral
	return y

func center_y(dist: float) -> float:
	var f := wrap_dist(dist) / spacing
	var i0 := int(floor(f))
	var t := f - i0
	return py[ring(i0)] * (1.0 - t) + py[ring(i0 + 1)] * t

# Point at a distance along the track, shifted sideways (+ = right).
# Returns {x, y, z, tx, tz, heading, index}
func point_at(dist: float, lateral := 0.0) -> Dictionary:
	var f := wrap_dist(dist) / spacing
	var i0 := int(floor(f))
	var t := f - i0
	var a := ring(i0)
	var b := ring(i0 + 1)
	var ttx := tx[a] * (1.0 - t) + tx[b] * t
	var ttz := tz[a] * (1.0 - t) + tz[b] * t
	var l := sqrt(ttx * ttx + ttz * ttz)
	if l == 0: l = 1
	ttx /= l; ttz /= l
	var g := ground_at(dist, lateral)
	return {
		x = px[a] * (1.0 - t) + px[b] * t - ttz * lateral,
		z = pz[a] * (1.0 - t) + pz[b] * t + ttx * lateral,
		y = g if is_finite(g) else center_y(dist),
		tx = ttx, tz = ttz, heading = atan2(ttx, ttz), index = a,
	}

func pos3(dist: float, lateral := 0.0, yoff := 0.0) -> Vector3:
	var p := point_at(dist, lateral)
	return Vector3(p.x, p.y + yoff, p.z)

# Where is (x, z) relative to the track? hint = last known sample index (-1 = search everywhere).
func project(x: float, z: float, hint := -1, y = null) -> Dictionary:
	var n := count
	var best := 0
	var bd := INF
	if hint < 0:
		for i in n:
			var dx := x - px[i]
			var dz := z - pz[i]
			var d := dx * dx + dz * dz
			if y != null:
				var dy: float = y - py[i]
				d += dy * dy * 4
			if d < bd:
				bd = d; best = i
	else:
		for o in range(-40, 41):
			var i := ring(hint + o)
			var dx := x - px[i]
			var dz := z - pz[i]
			var d := dx * dx + dz * dz
			if d < bd:
				bd = d; best = i
	var nx := ring(best + 1)
	var pv := ring(best - 1)
	var sf := _seg(best, nx, x, z)
	var sb := _seg(pv, best, x, z)
	var base := best
	var t := 0.0
	if sf.y <= sb.y:
		base = best; t = sf.x
	else:
		base = pv; t = sb.x
	var b2 := ring(base + 1)
	var ttx := tx[base] * (1.0 - t) + tx[b2] * t
	var ttz := tz[base] * (1.0 - t) + tz[b2] * t
	var l := sqrt(ttx * ttx + ttz * ttz)
	if l == 0: l = 1
	ttx /= l; ttz /= l
	var cx := px[base] + (px[b2] - px[base]) * t
	var cz := pz[base] + (pz[b2] - pz[base]) * t
	var dist := (base + t) * spacing
	if dist >= length: dist -= length
	return {index = best, dist = dist, lateral = (x - cx) * -ttz + (z - cz) * ttx, tx = ttx, tz = ttz}

func _seg(a: int, b: int, x: float, z: float) -> Vector2:
	var ax := px[a]
	var az := pz[a]
	var dx := px[b] - ax
	var dz := pz[b] - az
	var l2 := dx * dx + dz * dz
	if l2 == 0: l2 = 1
	var t := clampf(((x - ax) * dx + (z - az) * dz) / l2, 0, 1)
	var cx := ax + dx * t
	var cz := az + dz * t
	return Vector2(t, (x - cx) * (x - cx) + (z - cz) * (z - cz))

# average signed bend of the road over the next stretch (rad per meter, + = bending right)
func turn_ahead(index: int, from_m: float, meters: float) -> float:
	var a := int(round(from_m / spacing))
	var steps: int = max(1, int(round(meters / spacing)))
	var sum := 0.0
	for i in steps: sum += turn[ring(index + a + i)]
	return sum / steps

func curvature_ahead(index: int, meters: float) -> float:
	var steps := int(round(meters / spacing))
	var m := 0.0
	for i in range(0, steps, 2):
		m = max(m, curv[ring(index + i)])
	return m

# Lane limits for CPU racers and the driving helper: {lo, hi, c} or null.
func safe_lane(dist: float):
	var b = zone_at(def.get("safeBands"), dist)
	if b == null: return null
	var c := 0.0
	if b.c is float or b.c is int:
		c = b.c
	elif b.c is Array:
		var d := wrap_dist(dist)
		var pts: Array = b.c
		if d <= pts[0][0]: c = pts[0][1]
		elif d >= pts[-1][0]: c = pts[-1][1]
		else:
			for i in pts.size() - 1:
				if d >= pts[i][0] and d <= pts[i + 1][0]:
					var t: float = (d - pts[i][0]) / (pts[i + 1][0] - pts[i][0])
					c = pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t
					break
	return {lo = c - b.half, hi = c + b.half, c = c}

func no_brake(dist: float) -> bool:
	return zone_at(def.get("noBrake"), dist) != null

# How far (x, z) is from the edge of the road (wall line). Positive = outside.
func clearance(x: float, z: float) -> float:
	var bx := int(floor(x / _bucket_size))
	var bz := int(floor(z / _bucket_size))
	var best := INF
	var r := 0
	while r < 40:
		for ix in range(bx - r, bx + r + 1):
			for iz in range(bz - r, bz + r + 1):
				if max(absi(ix - bx), absi(iz - bz)) != r: continue
				var key := Vector2i(ix, iz)
				if not _buckets.has(key): continue
				for i in _buckets[key]:
					var dx := x - px[i]
					var dz := z - pz[i]
					var d := sqrt(dx * dx + dz * dz) - wo[i]
					if d < best: best = d
		# anything in a further ring is at least r * size away (minus the widest road)
		if best < INF and (r * _bucket_size - 15.0) > best: break
		r += 1
	return best

func distance_to_center(x: float, z: float) -> float:
	var bd := INF
	for i in range(0, count, 2):
		var d := (x - px[i]) ** 2 + (z - pz[i]) ** 2
		if d < bd: bd = d
	return sqrt(bd)
