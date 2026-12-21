extends SceneTree
# Park the simulation at the same camera poses. Keep the real render loop
# and staggered mirrors, without screenshot readbacks in the timed interval.
func _initialize():
	run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	var views = JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json"))
	for v in views:
		if v.id not in ["15444-14-normal-driver", "15444-21-normal-driver", "carbon", "pier"]:
			continue
		g.preset(v.preset)
		g.hour = v.hour
		g.rain = v.get("rain", 0.0)
		if v.has("car"):
			g.car.position = scene.scenery.vector(v.car)
			g.car.rotation.y = v.heading
		g.camera.global_position = scene.scenery.vector(v.eye)
		if v.has("aim"): g.camera.look_at(scene.scenery.vector(v.aim))
		else: g.camera.rotation = scene.scenery.vector(v.angle)
		g.camera.fov = v.fov
		scene.sync_world(0.016, true)
		for i in 45: await RenderingServer.frame_post_draw
		var times := []
		var refreshes := 0
		var stamp: float = scene.pacific.sky_stamp.w
		var last := Time.get_ticks_usec()
		for i in 240:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			if stamp != scene.pacific.sky_stamp.w:
				refreshes += 1
				stamp = scene.pacific.sky_stamp.w
		times.sort()
		print(v.id, " median_ms=", times[119], " p95_ms=", times[227], " max_ms=", times.back(), " sky_updates=",refreshes)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
