extends SceneTree
# Pictures of each Meshy ride part from the front (+z), the side (+x) and above, to check how it's turned.
func _init() -> void:
	var out := "/tmp/claude-0/parts"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	for id in ["engine-putt", "engine-rocket", "engine-zippy", "engine-drift", "wheels-monster", "wheels-slick", "wheels-bouncy"]:
		for view in [["front", Vector3(0, 0.5, 4)], ["side", Vector3(4, 0.5, 0)], ["top", Vector3(0.01, 4, 0)]]:
			var sr := Showroom.new(Vector2i(400, 400), Color("#3a3550"))
			root.add_child(sr)
			sr.spin_speed = 0.0
			var n := Models.model_node(id, {height = 1.0})
			sr.turntable.add_child(n)
			var info: Dictionary = Models.info(id)
			sr.cam.look_at_from_position(view[1], Vector3(0, 0.5, 0), Vector3.UP if view[0] != "top" else Vector3.FORWARD)
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			sr.get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [id, view[0]]), 0.85)
			if view[0] == "front": print(id, " aabb ", info.aabb)
			sr.queue_free()
	quit()
