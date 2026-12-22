extends SceneTree
# Compare the regular renderer at rest with identical wiper steps.
# Leave one-shot mirrors on their gameplay schedule. No timed readbacks.
const DT := 1.0 / 60
var scene
var game
var failed := false


func _initialize():
	run.call_deferred()


func sample(site: String, label: String, wet: bool, cockpit: bool):
	var times := []
	var wraps := 0
	var first_ms := 0.0
	var last := Time.get_ticks_usec()
	for i in 285:
		var phase: float = game.wipers.phase
		game.step(DT)
		game.refresh()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i == 0: first_ms = (now - last) / 1000.0
		if i >= 45: times.append((now - last) / 1000.0)
		last = now
		if game.wipers.phase < phase: wraps += 1
		if scene.cabin.visible != cockpit or scene.car_model.visible == cockpit or (game.rain > 0) != wet:
			failed = true
		var rig = scene.windshield if cockpit else scene.get("exterior_wipers")
		# The 15ac1fa timing reference has only the cockpit rig.
		if rig and not is_equal_approx(rig.drawn, game.wipers.angle):
			failed = true
	times.sort()
	if wet and wraps == 0: failed = true
	if not wet and not is_equal_approx(game.wipers.angle, game.Wipers.PARK): failed = true
	print(site, " ", label, " cycles=", wraps, " first_ms=", first_ms, " median_ms=", times[119],
		" p95_ms=", times[227], " max_ms=", times.back())


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial") or DisplayServer.get_name() == "headless":
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	game = scene.game
	if not game.capture:
		quit(1)
		return
	game.autosave = false
	for index in [1, 4]:
		game.preset(index)
		game.driving = true
		game.view = 1
		game.hour = 11.0 if index == 1 else 22.0
		game.refresh()
		scene.sync_world(0, true)
		var site := "shop" if index == 1 else "pier-night"
		await sample(site, "dry", false, true)
		game.press(KEY_V)
		await sample(site, "wet", true, true)
		game.press(KEY_C)
		await sample(site, "exterior", true, false)
		for i in 3: game.press(KEY_C)
		await sample(site, "return", true, true)
		game.press(KEY_V)
		await sample(site, "cleared", false, true)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
