extends SceneTree
# Coordinator's fixed-view comparison. Each Off/I pair uses the same rain
# field and parked driver, with only the wiper selection changed.
const SAMPLES := [
	["dry", false, 0, 31],
	["off", true, 1, 31],
	["auto", true, 0, 31],
	["out", true, 2, 31],
	["return", true, 2, 65],
	["off-park", true, 1, 91],
	["park", true, 2, 91],
	["refill", true, 2, 180],
]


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
	if not g.capture or scene.windshield.parts.size() != 46:
		quit(1)
		return
	var report := {}
	for sample in SAMPLES:
		g.preset(1)
		if sample[1]: g.press(KEY_V)
		for i in sample[2]: g.press(KEY_SLASH)
		for i in sample[3]: g.step(1.0 / 60)
		g.hour = 11.0
		g.refresh()
		scene.pacific.clock = 4.0 - scene.pacific.get_process_delta_time()
		scene.sync_world(0, true)
		for i in 4: await RenderingServer.frame_post_draw
		var id: String = sample[0]
		if root.get_texture().get_image().save_png(args[1].path_join(id + ".png")) != OK:
			quit(1)
			return
		report[id] = {
			"camera": str(g.camera.transform), "fov": g.camera.fov,
			"seconds": g.wipers.seconds, "angle": g.wipers.angle,
			"mode": g.Wipers.MODES[g.wiper_mode], "wait": g.wipers.wait,
			"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		}
		print(id, " ", report[id])
	FileAccess.open(args[1].path_join("wipers.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
