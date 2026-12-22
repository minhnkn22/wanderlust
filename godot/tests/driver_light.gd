extends SceneTree
# Run on the staged project with --audio-driver Dummy -- --capture-trial <directory>.
const DT := 1.0 / 60
var scene
var game
var lamp: OmniLight3D
var out: String
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func shot(label: String, lit: bool, frames := 0):
	for i in frames:
		game.step(DT)
	game.refresh()
	scene.sync_world(DT, true)
	var id: String = game.character + "-" + label
	check(lamp.visible == lit, id + " visibility")
	if lit:
		check(is_equal_approx(lamp.light_energy, 0.285 * (1 - scene.pacific.daylight) / PI), id + " power")
	for i in 4: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_jpg(out.path_join(id + ".jpg"), .94) == OK, id + " capture")
	print(id, " lit=", lamp.visible, " aperture=", game.aperture, " reach=", game.reach)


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
	if not game.capture:
		quit(1)
		return
	lamp = scene.vehicle_lights.driver_bounce
	check(not lamp.shadow_enabled and lamp.position == scene.vehicle_lights.bounce.position, "instrument source")
	for key in scene.people.catalog.players:
		game.character = key
		game.preset(1)
		game.hour = 14
		await shot("day", false)
		var receivers := []
		for mesh in scene.find_children("*", "MeshInstance3D", true, false):
			if (mesh.layers & lamp.light_cull_mask) == 0: continue
			check((mesh.layers & 1) != 0 and mesh.skin != null, "world-visible skin only")
			check(mesh.get_active_material(0).resource_name.ends_with("_body"), "body only")
			receivers.append(mesh)
		for actor in scene.people.actors.values():
			check(receivers.any(actor.root.is_ancestor_of), "missing driver")
		check(receivers.size() == scene.people.actors.size(), "extra receiver")
		game.hour = 18.25
		await shot("dusk", true)
		check(scene.pacific.daylight > 0 and scene.pacific.daylight < 1, "twilight")
		game.hour = 21
		game.press(KEY_V)
		await shot("wet", true)
		game.press(KEY_J)
		await shot("open", true, 42)
		check(game.aperture == 1, "window down")
		game.press(KEY_K)
		game.yaw = 1.22
		game.pitch = -0.23
		await shot("sill", true, 38)
		check(game.reach == 1, "arm on sill")
		game.press(KEY_L, true)
		await shot("lean", true, 38)
		check(game.lean == 1, "lean")
		game.press(KEY_F)
		await shot("withdraw", true, 24)
		check(game.boarding != null and game.reach > 0, "withdrawal")
		await shot("door", false, 98)
		check(game.boarding != null and game.reach == 0, "door transfer")
		await shot("foot", false, 240)
		check(not game.driving and not game.boarding, "on foot")
		game.press(KEY_F)
		await shot("outside", false, 310)
		check(game.driving and not game.boarding and not game.driver_view, "external view")
		for i in 3: game.press(KEY_C) # Chase, high, bonnet, driver.
		await shot("return", true)
		game.hour = 14
		await shot("wet-day", false)
		game.press(KEY_J)
		await shot("closed", false, 42)
		check(game.aperture == 0, "window closed")
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
