extends SceneTree
# Drifts one kart through each big corner with the stick held in, centred, pushed out and half in, and prints
# where across the road it ends up (+ = right). Classic kart drift: the middle arc drifts out a little on the tight
# corners, full-in cuts toward the inside without slamming the wall straight away, and nothing bonks the wall.
func ride(t: Track, d0: float, dir: float, stick: float, d1: float, human := false) -> String:
	var k := Kart.new({character = Roster.CHARACTERS[0], vehicle = Roster.VEHICLES[0], is_human = human})
	var q := t.point_at(d0, 0)
	k.x = q.x; k.z = q.z; k.heading = q.heading; k.speed = 26; k.track_index = t.idx(d0)
	k.update(1.0 / 60.0, t, {steer = 0.0, gas = 1.0, brake = 0.0, drift = false, item = false}, true)
	var lo := 0.0; var hi := 0.0; var bonks := 0; var t_in := -1.0
	for i in 400:
		var st: float = dir if i < 6 else dir * stick
		k.update(1.0 / 60.0, t, {steer = st, gas = 1.0, brake = 0.0, drift = true, item = false}, true)
		lo = min(lo, k.track_lateral); hi = max(hi, k.track_lateral)
		for e in k.events: if e == "bonk": bonks += 1
		k.events.clear()
		# when the kart first reaches the inside edge of the road (the curb on the turn's side)
		if t_in < 0 and k.track_lateral * dir > t.half_width_at(k.track_index) - 1.5: t_in = i / 60.0
		if k.track_dist >= d1 and k.track_dist < d1 + 50: break
	return "lat %+.1f..%+.1f end %+.1f%s%s" % [lo, hi, k.track_lateral, "" if t_in < 0 else " inside@%.1fs" % t_in, "" if bonks == 0 else " BONK x%d" % bonks]

# A player who steers the drift to hold the lane they entered on: how far the stick has to go (needed range
# -1..+1, so anything under 1 means the corner is comfortably inside what the drift can do) and how well it holds.
func player(t: Track, d0: float, dir: float, d1: float) -> String:
	var k := Kart.new({character = Roster.CHARACTERS[0], vehicle = Roster.VEHICLES[0]})
	var q := t.point_at(d0, 0)
	k.x = q.x; k.z = q.z; k.heading = q.heading; k.speed = 26; k.track_index = t.idx(d0)
	k.update(1.0 / 60.0, t, {steer = 0.0, gas = 1.0, brake = 0.0, drift = false, item = false}, true)
	var smax := -9.0; var smin := 9.0; var err := 0.0; var bonks := 0
	for i in 400:
		var st: float = dir
		if i >= 6:
			var road_h: float = atan2(t.tx[k.track_index], t.tz[k.track_index])
			var herr: float = wrapf(k.heading - road_h, -PI, PI)
			# stick relative to the drift: + = tighter
			var rel: float = clampf(herr * dir * 3.0 - k.track_lateral * dir * 0.25, -1.0, 1.0)
			if i > 40: smax = max(smax, rel); smin = min(smin, rel); err = max(err, abs(k.track_lateral))
			st = rel * dir
		k.update(1.0 / 60.0, t, {steer = st, gas = 1.0, brake = 0.0, drift = true, item = false}, true)
		for e in k.events: if e == "bonk": bonks += 1
		k.events.clear()
		if k.track_dist >= d1 and k.track_dist < d1 + 50: break
	return "stick %+.2f..%+.2f lane err %.1fm tier %d%s" % [smin, smax, err, k.drift_tier(), "" if bonks == 0 else " BONK x%d" % bonks]

func _init() -> void:
	var t := Track.new(Creakwood.definition())
	var n := t.turn.size()
	var i := 0
	var found := 0
	while i < n and found < 10:
		var c: float = t.turn_ahead(i, 0.0, 30.0)
		if abs(c) > 0.025:
			var d0: float = i * t.spacing - 8.0
			var dir := signf(c)
			var j := i
			while abs(t.turn[t.ring(j)]) > 0.008 and j < i + 400: j += 1
			var d1: float = j * t.spacing
			print("corner %dm-%dm bend %.3f %s | neutral: %s | tight: %s | wide: %s | half-in: %s" % [int(d0), int(j * t.spacing), c, "R" if dir > 0 else "L",
				ride(t, d0, dir, 0.0, d1), ride(t, d0, dir, 1.0, d1), ride(t, d0, dir, -1.0, d1), ride(t, d0, dir, 0.5, d1)])
			print("    player keeps the stick pinned from the hop: ", ride(t, d0, dir, 1.0, d1, true))
			print("    player holding the centre line: ", player(t, d0, dir, d1))
			found += 1
			i += int(80.0 / t.spacing)
		i += 1
	quit()
