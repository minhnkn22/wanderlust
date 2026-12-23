extends SceneTree
# Compare one acceleration step after ten minutes. Hold the car, view,
# glass age and lighting fixed so the only image change is water motion.
const DT := 1.0 / 60
var scene
var game
var failed := false

func _initialize():
	run.call_deferred()

func photo() -> Image:
	for i in 3: await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func difference(a: Image, b: Image) -> int:
	var changed := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var delta := a.get_pixel(x,y) - b.get_pixel(x,y)
			if maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))) > 3.5/255.:
				changed += 1
	return changed

func roof_glass(pane) -> ShaderMaterial:
	return pane._side.filter(func(row): return row.flat)[0].mat


func show(pane, state, speed: float):
	pane.state = state
	pane.follow(speed)
	pane.show_at(true, 1.0)


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial") or DisplayServer.get_name() == "headless":
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	game = scene.game
	if not game.capture:
		quit(1)
		return
	for roof in [false, true]:
		game.preset(1)
		game.hour = 11.0
		game.pitch = 1.25 if roof else 0.0
		game.press(KEY_V)
		game.refresh()
		var state = game.wipers
		for i in 36000: state.advance(DT, game.Wipers.OFF, 1.0, 10.0)
		scene.sync_world(0, true)
		var pane = scene.windshield
		var mat: ShaderMaterial = roof_glass(pane) if roof else pane.front.material_override
		show(pane, state, 10.0)
		var previous := await photo()
		state.advance(DT, game.Wipers.OFF, 1.0, 10.12)
		show(pane, state, 10.12)
		var current := await photo()
		var phase: float = mat.get_shader_parameter("travel_phase")
		var expected: float = state.wind_seconds if roof else state.front_travel
		if absf(phase - expected) > 0.0001: failed = true
		mat.set_shader_parameter("travel_phase", state.seconds * mat.get_shader_parameter("drift"))
		var legacy := await photo()
		var now := difference(previous, current)
		var old := difference(previous, legacy)
		print("Roof=",roof," sampled pixels changed: integrated=",now," legacy=",old)
		if old < 100 or now >= old: failed = true
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))
