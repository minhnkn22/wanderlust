extends SceneTree
# Full generated project only. --verify exercises the same scene without draws.
const DT := 1.0 / 60
const SAMPLES := [
	["off", 1, 45], ["out", 2, 24], ["peak", 2, 45], ["return", 2, 62],
	["park", 2, 91], ["continuous", 4, 32], ["switch", 4, 40],
]
var scene
var g
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func sync():
	g.refresh()
	scene.sync_world(DT, false)
	var cabin: bool = scene.cabin.visible
	var current = scene.windshield if cabin else scene.exterior_wipers
	check(current.drawn == g.wipers.angle, "Stale visible blade angle")
	for part in scene.exterior_wipers.parts:
		check(part.node.is_visible_in_tree() != cabin, "Blade visibility")


func controls():
	g.preset(1)
	g.press(KEY_V)
	for i in 24: g.step(DT)
	sync()
	check(scene.cabin.visible and scene.exterior_wipers.drawn == g.Wipers.PARK, "Hidden rig moved")
	g.press(KEY_C)
	sync()
	var frozen: float = scene.exterior_wipers.drawn
	check(not scene.cabin.visible and frozen > 0.5, "First chase frame")
	g.press(KEY_ESCAPE)
	g.press(KEY_SLASH)
	g.step(DT)
	sync()
	check(g.paused and scene.exterior_wipers.drawn == frozen and g.wiper_mode == 0, "Pause")
	g.press(KEY_ESCAPE)
	for i in 3: g.press(KEY_C)
	g.press(KEY_K)
	for i in 80: g.step(DT)
	sync()
	check(scene.cabin.visible and scene.exterior_wipers.drawn == frozen and g.reach == 1, "Sill")
	g.press(KEY_F)
	for i in 480:
		g.step(DT)
		sync()
		if i == 0: check(scene.cabin.visible, "Arm withdrawal")
	check(not g.driving and not g.boarding and g.aperture == 1, "Exit")
	for part in scene.exterior_wipers.parts:
		check(part.node.transform == Transform3D.IDENTITY, "Exit park")
	var landing: Vector3 = g.feet
	g.feet = g.Road.local_point(g.road.shop, g.route.shop.pump)
	g.press(KEY_E)
	g.press(KEY_F)
	g.step(DT)
	sync()
	check(g.charging and scene.lead.visible and not g.driving, "Charging lock")
	g.press(KEY_E)
	g.feet = landing
	g.press(KEY_F)
	for i in 480: g.step(DT)
	sync()
	check(g.driving and not g.boarding and not scene.lead.visible and g.wipers.rate > 0, "Reentry")
	if not failed: print("Visible and hidden rigs, first chase frame, pause, sill, exit park, charging and reentry passed")


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial":
		quit(1)
		return
	var verify := args[1] == "--verify"
	if not verify and not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	g = scene.game
	if not g.capture or scene.exterior_wipers.parts.size() != 24:
		quit(1)
		return
	controls()
	var report := {}
	for stop in ["shop", "pier"]:
		var fixed: Transform3D
		for sample in SAMPLES:
			g.preset(1 if stop == "shop" else 4)
			g.driving = true
			g.view = 0
			g.press(KEY_V)
			for i in sample[1]: g.press(KEY_SLASH)
			for i in sample[2]:
				if sample[0] == "switch" and i == 32: g.press(KEY_SLASH)
				g.step(DT)
			g.hour = 11.0
			g.refresh()
			var side := -1 if stop == "shop" else 1
			g.camera.position = g.car.to_global(Vector3(0.56 * side, 2.46, -3.32))
			g.camera.look_at(g.car.to_global(Vector3(0, 1.25, -0.95)))
			g.camera.fov = 31
			scene.pacific.clock = 4.0 - scene.pacific.get_process_delta_time()
			scene.sync_world(0, true)
			check(scene.car_model.visible and scene.exterior_wipers.drawn == g.wipers.angle, "Exterior pose")
			if sample[0] == "off": fixed = g.camera.transform
			check(g.camera.transform.is_equal_approx(fixed), "Camera drift")
			for part in scene.exterior_wipers.parts:
				var center: Vector3 = part.node.get_aabb().get_center()
				check(g.camera.is_position_in_frustum(part.node.to_global(center)), "Blade out of frame")
			if verify: continue
			for i in 5: await RenderingServer.frame_post_draw
			var id: String = stop + "-" + sample[0]
			var image := root.get_texture().get_image()
			if image.save_png(args[1].path_join(id + ".png")) != OK:
				quit(1)
				return
			report[id] = {
				"camera": str(g.camera.transform), "fov": g.camera.fov, "angle": g.wipers.angle,
				"mode": g.Wipers.MODES[g.wiper_mode], "step": sample[2],
				"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			}
	if not verify:
		var file := FileAccess.open(args[1].path_join("exterior_wipers.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "  "))
	if not failed: print("Shop and pier exterior camera poses passed")
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
