extends SceneTree
# prints world positions: args "d" or "d:lat" ; lat may be "Wn" = -(wo + n) (left of the wall line)
func _init() -> void:
	var def := Creakwood.definition()
	TrackExtras.prepare(def)
	var t := Track.new(def)
	for a in OS.get_cmdline_user_args():
		var parts: PackedStringArray = a.split(":")
		var d := float(parts[0])
		var lat := 0.0
		if parts.size() > 1:
			lat = -(t.wo[t.idx(d)] + float(parts[1].substr(1))) if parts[1].begins_with("W") else float(parts[1])
		var q := t.point_at(d, lat)
		print("D %s %.1f:%.1f:%.1f wo=%.1f" % [a, q.x, t.center_y(d), q.z, t.wo[t.idx(d)]])
	quit()
