extends SceneTree
# Bog loop: main road length and where the shortcut's ends sit, for the current and a pushed-out layout.
func _init() -> void:
	var def := Creakwood.definition()
	var t := Track.new(def)
	print("length %.1f" % t.length)
	var sc: Dictionary = TrackExtras.DATA["creakwood-manor"].shortcut
	for p in [sc.points[0], sc.points[1], sc.points[sc.points.size() - 2], sc.points[sc.points.size() - 1]]:
		var pr := t.project(p[0], p[1])
		print("sc pt (%.1f, %.1f) main d=%.1f lat=%.1f" % [p[0], p[1], pr.dist, pr.lateral])
	for pt in [[-5, -108], [-45, -122], [-90, -196], [-146, -206], [-212, -132], [-176, -65], [-140, -18], [-90, -2], [-40, 0]]:
		var pr := t.project(pt[0], pt[1])
		print("cp (%d,%d) d=%.1f" % [pt[0], pt[1], pr.dist])
	print("clear mausoleum ", t.clearance(-98, -124))
	quit()
