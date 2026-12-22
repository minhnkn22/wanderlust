extends SceneTree
# Stage the original shader as res://rain_glass_base.gdshader in a disposable project.
const DT := 1.0 / 60
var scene
var game
var pane
var out: String
var failed := false
var report := {}
var variants := {}


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func variant(source: String, old: String, replacement: String) -> Shader:
	check(source.contains(old), "Missing probe site " + old)
	var shader := Shader.new()
	shader.code = source.replace(old, replacement)
	return shader


func select_shader(key: String):
	var material: ShaderMaterial = pane.water
	if key != "on":
		material = ShaderMaterial.new()
		material.shader = variants[key]
		for param in ["left_pivot", "right_pivot", "arc", "sweep", "seconds", "rain", "drift", "travel_phase"]:
			material.set_shader_parameter(param, pane.water.get_shader_parameter(param))
	pane.material_override = material


func pose(stop: String, mode: int, steps: int, wet := true):
	game.preset(1)
	if stop == "pier":
		var target: Dictionary = game.route.destinations.pier
		game.station = target.s
		game.car.transform = game.road.pose(target.s, target.x)
		game.heading = game.car.rotation.y
		game.flow.reset(game)
	if wet: game.press(KEY_V)
	for i in mode: game.press(KEY_SLASH)
	for i in steps: game.step(DT)
	game.hour = 11.0 if stop == "shop" else 21.0
	game.refresh()
	scene.pacific.clock = 4.0 - scene.pacific.get_process_delta_time()
	scene.sync_world(0, true)
	check(pane.is_visible_in_tree() == wet and pane.drawn == game.wipers.angle, stop + " glass state")


func capture(id: String, key: String):
	select_shader(key)
	for i in 5: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == Vector2i(1280, 720), "Capture resolution")
	check(image.save_png(out.path_join(id + "-" + key + ".png")) == OK, id)


func measure(id: String):
	var rid := root.get_viewport_rid()
	var samples := {}
	for key in ["base", "on", "on", "base"]:
		select_shader(key)
		for i in 20: await RenderingServer.frame_post_draw
		if not samples.has(key):
			samples[key] = {"gpu": [], "wall": [],
				"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
		var last := Time.get_ticks_usec()
		for i in 60:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			samples[key].wall.append((now - last) / 1000.0)
			samples[key].gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			last = now
	for key in samples:
		for metric in ["gpu", "wall"]:
			var values: Array = samples[key][metric]
			values.sort()
			samples[key][metric] = {"p50": values[59], "p95": values[113], "max": values.back()}
	print(id, " ", samples)
	report[id] = {"samples": samples, "station": game.station, "hour": game.hour,
		"camera": str(game.camera.transform), "fov": game.camera.fov, "angle": pane.drawn}


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	out = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	game = scene.game
	pane = scene.windshield
	if not game.capture or pane.parts.size() != 46:
		quit(1)
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var code: String = pane.water.shader.code
	variants.base = load("res://rain_glass_base.gdshader")
	variants.flat = variant(code, "SCREEN_UV + offset", "SCREEN_UV")
	variants.unguarded = variant(code, "beyond_glass(uv, limit) ?", "true ?")
	for stop in ["shop", "pier"]:
		pose(stop, 1, 31)
		for key in ["base", "flat", "unguarded", "on"]:
			await capture(stop, key)
		await measure(stop)
		pose(stop, 2, 31)
		for key in ["flat", "on"]:
			await capture(stop + "-out", key)
		game.press(KEY_ESCAPE)
		game.step(DT)
		check(game.paused and game.wipers.angle == pane.drawn, "Pause")
		await capture(stop + "-paused", "on")
		pose(stop, 0, 31, false)
		for key in ["base", "on"]:
			await capture(stop + "-dry", key)
		if stop == "shop": await measure(stop + "-dry")
	FileAccess.open(out.path_join("timings.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
