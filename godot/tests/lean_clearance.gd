extends "rain_glass.gd"

# Render a continuous turn with the existing frozen wet-scene setup.
func draw(label := ""):
	game.refresh()
	scene.pacific.clock = 4.0
	scene.sync_world(0, true)
	check(scene.cabin.visible and pane.is_visible_in_tree(), "Wet cabin")
	check(not pane.driver_rain.is_visible_in_tree(), "Raised glass")
	check(scene.people.player.root.is_visible_in_tree(), "Missing driver")
	await RenderingServer.frame_post_draw
	if label.is_empty(): return
	for i in 3: await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.get_size() == Vector2i(1280, 720), "Resolution")
	check(frame.save_jpg(out.path_join(label + ".jpg"), 0.94) == OK, label)
	print(label, " ", game.car.to_local(game.camera.position), " calls=",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func exercise(site: String, avatar: String):
	game.character = avatar
	pose(site, 1, 31)
	var id := site + "-" + avatar
	game.press(KEY_L, true)
	for i in 115: game.step(DT)
	check(game.lean == 1 and game.aperture == 1, "Outside")
	game.look(-1.0, -0.1)
	await draw(id + "-out")
	var peak := 0.0
	var prior: Vector3 = game.camera.position
	for i in range(1, 91):
		var t := i / 90.0
		game.look(3.1 / 90, game.pitch - (0.1 - 0.75 * sin(PI * t)))
		await draw(id + "-turn" if i == 60 else "")
		peak = maxf(peak, prior.distance_to(game.camera.position))
		prior = game.camera.position
	check(peak < 0.05 and is_equal_approx(game.yaw, -2.1), "Discontinuous turn")
	print(id, " peak turn step=", peak)
	await draw(id + "-in")
	game.look(0.0, 0.75)
	await draw(id + "-down")
	for i in 4:
		game.press(KEY_C)
		game.refresh()
		scene.sync_world(0, true)
		check(scene.people.player.head[0].visible == (i != 3), "Head visibility")
		await RenderingServer.frame_post_draw
	check(game.driver_view and game.lean == 1, "Seat return")
	game.look(2.1, -0.1)
	game.refresh()
	game.press(KEY_F)
	for i in 70:
		check(game.boarding and game.reach > 0 and not game.boarding.opening, "Exit order")
		await draw(id + "-withdraw" if i == 32 else "")
		game.step(DT)
	check(not game.driving and game.reach == 0, "Arm returned")


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	out = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	game = scene.game
	pane = scene.windshield
	assert(game.capture)
	for site in ["shop", "pier"]:
		for avatar in ["pf", "pm"]:
			await exercise(site, avatar)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
