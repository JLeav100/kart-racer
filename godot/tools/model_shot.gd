extends SceneTree
# godot --path godot --script tools/model_shot.gd -- <id> <out.png> [yaw]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0]
	var out := args[1]
	var yaw := float(args[2]) if args.size() > 2 else 0.0
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 900)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var info = Models.info(id)
	var aabb: AABB = info.aabb
	print(id, " aabb pos=", aabb.position, " size=", aabb.size)
	var mi := MeshInstance3D.new()
	mi.mesh = info.mesh
	var m := StandardMaterial3D.new()
	m.albedo_texture = info.texture
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.rotation.y = yaw
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var c := aabb.get_center()
	cam.size = max(aabb.size.y, max(aabb.size.x, aabb.size.z)) * 1.05
	cam.position = Vector3(c.x, c.y, c.z + 100)
	cam.far = 1000
	vp.add_child(cam)
	cam.look_at(c)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.85, 0.85, 0.85)
	vp.add_child(env)
	for i in 6: await process_frame
	var img := vp.get_texture().get_image()
	# grid lines every 10% for measuring
	for k in range(1, 10):
		var p := int(900 * k / 10.0)
		for t in 900:
			img.set_pixel(p, t, Color(1, 0, 0, 1)); img.set_pixel(t, p, Color(1, 0, 0, 1))
	img.save_png(out)
	quit()
