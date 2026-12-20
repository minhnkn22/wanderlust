extends SceneTree
# Normal materials and traffic on a deterministic assisted trip. Readbacks
# are separate from the real-time timing run and the tagged visibility test.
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
	scene.pacific.set_muted(true)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	g.preset(1)
	g.hour = 14.0
	g.press(KEY_G)
	var targets := [15800, 16100, 16600, 16800]
	for frame in 400:
		for step in 30:
			if not g.assist: break
			g.step(1.0 / 60)
		g.refresh()
		scene.sync_world(0.5, true)
		await RenderingServer.frame_post_draw
		if not targets.is_empty() and g.station >= targets[0]:
			var site = targets.pop_front()
			var path := args[1].path_join(str(site))
			print(site, " station=", g.station, " yaw=", g.car.rotation.y)
			if root.get_texture().get_image().save_png(path + ".png") != OK:
				quit(1)
				return
			for i in scene.mirrors.views.size():
				var view = scene.mirrors.views[i]
				if view.viewport.get_texture().get_image().save_png(path + "-%d.png" % i) != OK:
					quit(1)
					return
		if not g.assist: break
	var passed: bool = targets.is_empty() and absf(g.station - g.road.pier_s) < 1.0 and g.speed == 0 and not g.assist
	scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if passed else 1)
