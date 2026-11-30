extends SceneTree
func _init() -> void:
	var t := Track.new(Creakwood.definition())
	var best := Vector2.ZERO
	var bc := 0.0
	for x in range(-150, -69, 4):
		for z in range(-140, -69, 4):
			var c := t.clearance(x, z)
			if c > bc:
				bc = c; best = Vector2(x, z)
	print("pond center ", best, " clearance ", bc, " pond_r ", max(8.0, bc - 6))
	var pts = [[-40.1,-116.6], [-51.4,-120.7], [-85,-128], [-125,-120], [-152,-102], [-176.7,-82.2], [-174.3,-70.4]]
	for p in pts:
		var pr := t.project(p[0], p[1])
		print("pt ", p, " main d=%.0f lat=%.1f  dist_to_pond=%.1f" % [pr.dist, pr.lateral, Vector2(p[0], p[1]).distance_to(best)])
	for d in [1280, 1290, 1300, 1335, 1400, 1461, 1490, 1500, 1510]:
		var q := t.point_at(d, 0)
		print("main d=%d (%.1f, %.1f) hw=%.1f turn=%.4f" % [d, q.x, q.z, t.half_width_at(t.idx(d)), t.turn[t.idx(d)]])
	quit()
