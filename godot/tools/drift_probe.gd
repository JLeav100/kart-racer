extends SceneTree
# Drives one kart on a straight with scripted inputs and prints its path, to check drifting is symmetric.
func run(t: Track, d0: float, seq: Array, label: String) -> void:
	var k := Kart.new({character = Roster.CHARACTERS[0], vehicle = Roster.VEHICLES[0]})
	var q := t.point_at(d0, 0)
	k.x = q.x; k.z = q.z; k.heading = q.heading; k.speed = 24; k.track_index = t.idx(d0)
	var h0: float = k.heading
	var fx: float = sin(h0); var fz: float = cos(h0)
	var tt := 0.0
	var out := ""
	for step in seq:
		var n: int = int(step[0] * 60.0)
		for i in n:
			k.update(1.0 / 60.0, t, {steer = step[1], gas = 1.0, brake = 0.0, drift = step[2], item = false}, true)
			tt += 1.0 / 60.0
		var dx: float = k.x - q.x; var dz: float = k.z - q.z
		var fwd: float = dx * fx + dz * fz
		var right: float = -(dx * fz - dz * fx) # right = -x when heading 0
		out += " | t=%.2f fwd=%.1f right=%.2f yaw=%.1fdeg drifting=%s" % [tt, fwd, -right if false else right, rad_to_deg(h0 - k.heading), k.drifting]
	print(label, out)

func _init() -> void:
	var t := Track.new(Creakwood.definition())
	for d0 in [5.0]:
		run(t, d0, [[0.25, 0.0, false], [0.25, 1.0, true], [0.4, 0.0, true], [0.4, 0.0, true]], "RIGHT drift, then stick neutral")
		run(t, d0, [[0.25, 0.0, false], [0.25, -1.0, true], [0.4, 0.0, true], [0.4, 0.0, true]], "LEFT  drift, then stick neutral")
		run(t, d0, [[0.25, 0.0, false], [0.25, 1.0, false], [0.4, 0.0, false], [0.4, 0.0, false]], "RIGHT steer no drift")
		run(t, d0, [[0.25, 0.0, false], [0.25, 0.0, true], [0.4, 0.0, true], [0.4, 0.0, true]], "drift button, no steer")
	quit()
