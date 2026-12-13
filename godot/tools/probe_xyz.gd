extends SceneTree
func _init() -> void:
	var t := Track.new(Creakwood.definition())
	for d in OS.get_cmdline_user_args():
		var q := t.point_at(float(d), 0)
		print("D %s %.1f %.1f %.1f head=%.2f" % [d, q.x, q.y, q.z, q.heading])
	quit()
