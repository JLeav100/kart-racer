extends SceneTree
# Close-up pictures of one racer in each ride (to check a rigged driver's pose): --char=id --out=dir
func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var cid: String = args.get("char", "cowboy")
	var out: String = args.get("out", "/tmp/rigshot")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var ch: Dictionary = Roster.CHARACTERS[0]
	for c in Roster.CHARACTERS: if c.id == cid: ch = c
	for v in Roster.VEHICLES:
		for view in [["side", 1.2, 0.25], ["front", 0.5, 0.3], ["back", 3.0, 0.45]]:
			var sr := Showroom.new(Vector2i(900, 700), Color("#3a3550"))
			root.add_child(sr)
			sr.spin_speed = 0.0
			sr.show_ride(ch, v, {})
			sr.turntable.rotation.y = view[1]
			sr.spin = view[1]
			sr.frame(Vector3(0, 1.0, 0), 4.6, view[2])
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			sr.get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [v.id, view[0]]), 0.85)
			sr.queue_free()
	quit()
