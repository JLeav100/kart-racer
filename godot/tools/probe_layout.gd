extends SceneTree
func _init() -> void:
	var t := Track.new(Creakwood.definition())
	print("length ", t.length)
	for d in range(240, 560, 10):
		var q := t.point_at(d, 0)
		print("d=%d (%.1f, %.1f) y=%.1f hw=%.1f wo=%.1f head=%.2f indoor=%s" % [d, q.x, q.z, q.y, t.half_width_at(t.idx(d)), t.wo[t.idx(d)], q.heading, t.indoor[t.idx(d)]])
	for d in range(800, 900, 10):
		var q := t.point_at(d, 0)
		print("d=%d (%.1f, %.1f) y=%.1f hw=%.1f head=%.2f" % [d, q.x, q.z, q.y, t.half_width_at(t.idx(d)), q.heading])
	quit()
