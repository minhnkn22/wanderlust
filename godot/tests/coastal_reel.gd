extends SceneTree
# Fixed-step inspection of the same poses as the still gallery, without postproduction.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	var g = scene.game
	assert(g.capture)
	var shots := {}
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json")):
		shots[v.id] = v
	var output := 0
	for id in ["carbon", "front", "rain", "pier"]:
		var v = shots[id]
		g.preset(v.preset)
		g.hour = v.hour
		g.rain = v.get("rain", 0.)
		if v.has("car"):
			g.car.position = scene.scenery.vector(v.car)
			g.car.rotation.y = v.heading
		if id == "rain": g.press(KEY_G)
		for i in 120:
			for j in 2: g.step(1./60.)
			g.refresh()
			if v.has("eye"):
				var start: Vector3 = scene.scenery.vector(v.eye)
				var aim: Vector3 = scene.scenery.vector(v.aim)
				# Begin the pier move beyond the rail that fills the lower
				# edge of the fixed diagnostic pose.
				var advance := .04 if id == "pier" else 0.
				g.camera.global_position = start.lerp(aim, advance + float(i)/120.*.075)
				g.camera.look_at(aim)
				g.camera.fov = v.fov
			scene.pacific.clock = v.get("time",4.) + i/30. - scene.pacific.get_process_delta_time()
			scene.sync_world(1./30., i == 0)
			for draw in (6 if i == 0 else 1): await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if frame.save_jpg(args[1].path_join("%04d.jpg" % output),.96) != OK:
				quit(1)
				return
			output += 1
		print(id, " frames written through ", output)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
