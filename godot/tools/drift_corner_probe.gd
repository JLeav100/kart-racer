extends SceneTree
# Drifts one kart through each big corner with the stick in the middle and prints how far it drifts
# from the line it entered on. A good drift "rides the curve": the lateral change stays small.
func ride(t: Track, d0: float, dir: float, stick: float, d1: float) -> String:
	var k := Kart.new({character = Roster.CHARACTERS[0], vehicle = Roster.VEHICLES[0]})
	var q := t.point_at(d0, 0)
	k.x = q.x; k.z = q.z; k.heading = q.heading; k.speed = 26; k.track_index = t.idx(d0)
	k.update(1.0 / 60.0, t, {steer = 0.0, gas = 1.0, brake = 0.0, drift = false, item = false}, true)
	var lo := 0.0; var hi := 0.0
	for i in 400:
		var st: float = dir if i < 6 else dir * stick
		k.update(1.0 / 60.0, t, {steer = st, gas = 1.0, brake = 0.0, drift = true, item = false}, true)
		lo = min(lo, k.track_lateral); hi = max(hi, k.track_lateral)
		if k.track_dist >= d1 and k.track_dist < d1 + 50: break
	return "lat %+.1f..%+.1f end %+.1f drifting=%s" % [lo, hi, k.track_lateral, k.drifting]

func _init() -> void:
	var t := Track.new(Creakwood.definition())
	var n := t.turn.size()
	var i := 0
	var found := 0
	while i < n and found < 6:
		var c: float = t.turn_ahead(i, 0.0, 30.0)
		if abs(c) > 0.025:
			var d0: float = i * t.spacing - 8.0
			var dir := signf(c)
			var j := i
			while abs(t.turn[t.ring(j)]) > 0.008 and j < i + 400: j += 1
			var d1: float = j * t.spacing
			print("corner %dm-%dm bend %.3f %s | neutral: %s | tight: %s | wide: %s | half-in: %s" % [int(d0), int(j * t.spacing), c, "R" if dir > 0 else "L",
				ride(t, d0, dir, 0.0, d1), ride(t, d0, dir, 1.0, d1), ride(t, d0, dir, -1.0, d1), ride(t, d0, dir, 0.5, d1)])
			found += 1
			i += int(80.0 / t.spacing)
		i += 1
	quit()
