extends "rain_glass.gd"
# Metal only. Freeze the full world while selecting the original door mesh,
# no driver glass, tint alone, then both fitted layers.
var door: Mesh
var fitted: Mesh


func select_shader(key: String):
	for part in [pane.driver_window, pane.driver_rain]:
		part.mesh = door if key == "door" else fitted
		part.visible = game.aperture < 1 and key != "bare" and (part != pane.driver_rain or key != "tint")


func compare(label: String, ticks: int, expected: float, hour: int):
	for i in ticks: game.step(DT)
	game.hour = hour
	game.yaw = 1.52
	game.pitch = 0.08
	game.refresh()
	scene.pacific.clock = 4.0
	scene.sync_world(0, true)
	check(game.driver_view and is_equal_approx(game.aperture, expected), label + " travel")
	for part in [pane.driver_window, pane.driver_rain]:
		check(part.is_visible_in_tree() == (expected < 1), label + " visible")
		check(part.mesh == fitted and part.layers == 2, label + " cabin only")
		check(is_equal_approx(part.material_override.get_shader_parameter("aperture"), expected), label + " edge")
	for key in ["door", "bare", "tint", "on"]:
		await capture(label, key)
	print(label, " aperture ", game.aperture, " camera ", game.camera.transform)


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]) or DisplayServer.get_name() == "headless":
		quit(1)
		return
	out = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	game = scene.game
	pane = scene.windshield
	door = scene.scenery.panes[0].mesh
	fitted = pane.driver_window.mesh
	check(game.capture and fitted != door and pane.driver_rain.mesh == fitted, "Isolated cabin geometry")
	for stop in ["shop", "pier"]:
		for hour in [11, 21]:
			pose(stop, 1, 31)
			var id := "clearance-%s-%d-" % [stop, hour]
			await compare(id + "closed", 0, 0, hour)
			game.press(KEY_J)
			await compare(id + "half", 19, 19.0 / 38.4, hour)
			await compare(id + "open", 20, 1, hour)
			game.press(KEY_J)
			await compare(id + "raising", 19, 1 - 19.0 / 38.4, hour)
			await compare(id + "return", 20, 0, hour)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
