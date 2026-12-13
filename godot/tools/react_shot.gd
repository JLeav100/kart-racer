extends SceneTree
# Close-ups of a racer's reactions in one ride, to check the rigged poses:
#   --char=id --veh=kart --out=dir   -> dir/<char>_<veh>_<reaction>.jpg
const REACTIONS := ["drive", "steer", "whoa", "throw", "cheer", "slump", "podium", "ready", "lead", "jump"]
func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var cid: String = args.get("char", "cowboy")
	var vid: String = args.get("veh", "kart")
	var out: String = args.get("out", "/tmp/react")
	var yaw: float = float(args.get("yaw", "0.9"))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var ch: Dictionary = Roster.CHARACTERS[0]
	for c in Roster.CHARACTERS: if c.id == cid: ch = c
	var v: Dictionary = Roster.VEHICLES[0]
	for x in Roster.VEHICLES: if x.id == vid: v = x
	for r in REACTIONS:
		var sr := Showroom.new(Vector2i(640, 520), Color("#3a3550"))
		root.add_child(sr)
		sr.spin_speed = 0.0
		sr.show_ride(ch, v, {})
		sr.turntable.rotation.y = yaw
		sr.spin = yaw
		sr.frame(Vector3(0, 1.1, 0), 4.4, 0.3)
		var k := Kart.new({character = ch, vehicle = v})
		k.speed = 20.0
		k.place = 4
		var m: RacerModel = sr.model
		m._last_place = 4
		var t := 1.0
		RacerModel.race_clock = -2.0 if r == "ready" else 100.0
		match r:
			"steer": k.steer_vis = 0.8
			"whoa": m.react("hit:oil")
			"throw": m.react("use:oil")
			"cheer": k.place = 3
			"slump": k.place = 5
			"podium": k.finished = true; k.place = 1
			"lead": m._last_place = 2; k.place = 1
			"jump": k.air_time = 0.8
		var steps := {"throw": 12, "cheer": 50, "lead": 50, "slump": 62, "podium": 120, "ready": 30}.get(r, 6)
		for i in steps:
			t += 1.0 / 60.0
			m._animate_driver(k, 1.0 / 60.0, t)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		sr.get_texture().get_image().save_jpg(out.path_join("%s_%s_%s.jpg" % [cid, vid, r]), 0.85)
		sr.queue_free()
	quit()
