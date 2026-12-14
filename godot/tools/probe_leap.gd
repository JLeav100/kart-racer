extends SceneTree
const GLIDE_G := 9.0
# Big Leap: how far a kart flies from the ramp lip at each launch speed (gravity 22, ramp vy from the track).
func _init() -> void:
	var def := Creakwood.definition()
	var t := Track.new(def)
	var r: Dictionary = def.ramps[0]
	var g: Dictionary = def.gaps[0]
	for d in range(955, 1000, 3):
		print("d=%d y=%.2f gap=%d" % [d, t.center_y(d), t.gap[t.idx(d)]])
	for sp in [22.0, 25.0, 28.0, 29.5, 30.7, 32.0, 33.5, 35.0, 37.0]:
		var y0 := t.center_y(r.at)
		var vy: float = r.vy
		var d: float = r.at
		var y := y0
		var tt := 0.0
		while tt < 5.0:
			tt += 0.005
			d += sp * 0.005
			vy -= (22.0 if vy > 0 else GLIDE_G) * 0.005
			y += vy * 0.005
			var gy := t.center_y(d)
			if y <= gy and not t.gap[t.idx(d)]: break
			if y <= gy and d > 1040: break
			if y < gy - 3: break
		print("speed %.1f -> lands at d=%.1f (gap ends %.0f) %s" % [sp, d, g.to, "MAKES IT" if d >= g.to else "falls"])
	quit()
