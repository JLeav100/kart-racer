extends SceneTree
func _init() -> void:
	var t := Track.new(Creakwood.definition())
	for d in range(530, 815, 15):
		var q := t.point_at(d, 0)
		print("d=%d (%.1f, %.1f) y=%.1f r=%.1f wo=%.1f" % [d, q.x, q.z, q.y, Vector2(q.x + 50, q.z - 212).length(), t.wo[t.idx(d)]])
	quit()
