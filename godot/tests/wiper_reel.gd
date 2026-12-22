extends SceneTree
# Same approach as boarding_reel.gd, without loading a player's save.
const DT = 1.0 / 60

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	var g = scene.game
	assert(g.capture)
	g.preset(1)
	g.press(KEY_G)
	var exterior := OS.get_environment("MALIBU_EXTERIOR_REEL") == "1"
	for i in 300:
		match i:
			30:
				g.press(KEY_V)
				g.press(KEY_SLASH) # Off
			78: g.press(KEY_SLASH) # I
			162:
				g.press(KEY_SLASH)
				g.press(KEY_SLASH) # III
			218: g.press(KEY_SLASH) # IV
			253:
				g.press(KEY_SLASH) # Auto
				g.press(KEY_V)
		for k in 2: g.step(DT)
		# Optional moving hood view, at the same clock as the interior.
		if exterior:
			if i == 90: g.press(KEY_C)
			if i == 192:
				for k in 3: g.press(KEY_C)
		g.refresh()
		if exterior and not g.driver_view:
			g.camera.position = g.car.to_global(Vector3(-0.56, 2.46, -3.32))
			g.camera.look_at(g.car.to_global(Vector3(0, 1.25, -0.95)))
			g.camera.fov = 31
		scene.sync_world(2*DT, i == 0 or (exterior and i in [90, 192]))
		var rig = scene.windshield if g.driver_view else scene.exterior_wipers
		if not rig.parts.size() or rig.drawn != g.wipers.angle:
			push_error("Stale wiper pose at frame " + str(i))
			quit(1)
			return
		await RenderingServer.frame_post_draw
		var path = args[1].path_join("%04d.jpg" % i)
		if root.get_texture().get_image().save_jpg(path,.96)!=OK:
			quit(1)
			return
	print("End speed ",g.speed," angle ",g.wipers.angle)
	var passed: bool = g.speed > 0 and g.wipers.angle == g.Wipers.PARK
	scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if passed else 1)
