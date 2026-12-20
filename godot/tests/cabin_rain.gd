extends "rain_glass.gd"
# Reuse the frozen-scene comparison and timing blocks. "base" removes only
# the selected pane's water. Keep the original tint, front and weather live.
var targets := []
var flat: Shader
var originals := {}


func select_shader(key: String):
	for part in targets:
		part.visible = key != "base" and (part != pane.driver_rain or game.aperture < 1.0)
		part.material_override = originals[part]
		if key == "flat":
			part.material_override = originals[part].duplicate()
			part.material_override.shader = flat


func look(yaw: float, pitch: float):
	game.yaw = yaw
	game.pitch = pitch
	game.refresh()
	scene.pacific.clock = 4.0
	scene.sync_world(0, true)
	var wet: bool = game.driver_view and game.rain > 0.0
	check(pane.is_visible_in_tree() == wet, "Wet cabin")
	for part in pane.get_children():
		var raised: bool = part != pane.driver_rain or game.aperture < 1
		check(part.is_visible_in_tree() == (wet and raised), "Visibility " + part.name)
		check(part.layers == 2 and not part.cast_shadow, "Mirror/shadow exclusion")
	if wet:
		check(is_equal_approx(pane.driver_water.get_shader_parameter("aperture"), game.aperture), "Opening")
		check(pane.drawn == game.wipers.angle, "Wipers")


func pair(label: String, id := "", optics := false, timing := false):
	targets = pane.get_children() if id.is_empty() else [pane.get_node(id)]
	await capture(label, "base")
	if optics: await capture(label, "flat")
	await capture(label, "on")
	if timing:
		targets = pane.get_children()
		await measure(label)
		select_shader("on")


func exercise(site: String):
	pose("shop" if site == "shop" else "pier", 1, 31)
	game.hour = 21 if site == "night" else 11
	for id in ["Driver", "Passenger", "RearLeft", "RearRight", "Roof", "Hatch"]:
		var aim: Vector2 = {
			"Driver": Vector2(1.52, 0.08), "Passenger": Vector2(-1.52, 0.08),
			"RearLeft": Vector2(2.35, 0.06), "RearRight": Vector2(-2.35, 0.06),
			"Roof": Vector2(0, 1.25), "Hatch": Vector2(PI, 0.15),
		}[id]
		look(aim.x, aim.y)
		await pair(site + "-" + id, id, true, site != "pier" and id in ["Driver", "Roof"])
	look(0, 0)
	await pair(site + "-front", "Hatch")
	await pair(site + "-front-up", "Roof")
	look(0, -0.9)
	await pair(site + "-down")
	for i in 4:
		game.press(KEY_C)
		look(0, 0)
		await RenderingServer.frame_post_draw
		if i == 0: await pair(site + "-outside")
	check(game.driver_view, "Return to driver view")
	game.press(KEY_J)
	for i in 19: game.step(DT)
	look(1.52, 0.08)
	await pair(site + "-half", "Driver")
	for i in 20: game.step(DT)
	look(1.52, 0.08)
	await pair(site + "-open", "Driver")
	look(2.35, 0.06)
	await pair(site + "-rear-open", "RearLeft")
	game.press(KEY_L, true)
	for i in 72: game.step(DT)
	check(game.lean == 1 and game.aperture == 1, "Outside")
	look(1.0, 0.1)
	await pair(site + "-lean")
	look(-2.1, 0.1)
	await pair(site + "-inward")
	game.press(KEY_J)
	for i in 112: game.step(DT)
	check(game.lean == 0 and game.aperture == 0, "Back inside")
	look(1.52, 0.08)
	await pair(site + "-closed", "Driver")
	game.press(KEY_V)
	look(1.52, 0.08)
	await pair(site + "-dry", "", false, site == "shop")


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
	if not game.capture or pane.parts.size() != 46 or pane.get_child_count() != 6:
		quit(1)
		return
	check(pane.driver_rain.mesh == scene.scenery.driver_window.mesh, "Real window mesh")
	for part in pane.get_children():
		originals[part] = part.material_override
		print(part.name, " ", part.get_aabb())
	flat = variant(pane.water.shader.code, "SCREEN_UV + offset", "SCREEN_UV")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for site in ["shop", "pier", "night"]:
		await exercise(site)
	FileAccess.open(out.path_join("cabin-timings.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
