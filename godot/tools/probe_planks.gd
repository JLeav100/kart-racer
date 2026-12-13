extends SceneTree
func _init() -> void:
	var s: Dictionary = TrackExtras.DATA["creakwood-manor"].shortcut
	var pts := []
	for p in s.points: pts.append([p[0], p[1], 0.0, s.width])
	var br := Track.new({id = "b", open = true, width = s.width, shoulder = s.shoulder, points = pts, theme = {}, styles = {}})
	print("branch length %.1f" % br.length)
	for d in range(80, 160, 4):
		print("d=%d turn=%.4f  (%.1f, %.1f)" % [d, br.turn[br.idx(d)], br.px[br.idx(d)], br.pz[br.idx(d)]])
	quit()
