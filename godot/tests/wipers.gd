extends SceneTree
const DT := 1.0 / 60
var g := preload("res://game.gd").new()
var glass := preload("res://windshield.gd").new()
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok and not failed:
		failed = true
		push_error(message)


func compare(ref: Dictionary):
	var state := g.Wipers.new()
	var worst := 0.0
	check(ref.wiperModes == g.Wipers.MODES, "Mode order")
	for i in ref.frames.size():
		var f: Array = ref.frames[i]
		state.advance(DT, int(f[0]), f[1], f[2])
		var actual := [state.angle, state.phase, state.rate, state.wait, state.park_age, state.last_rate]
		for k in actual.size():
			worst = maxf(worst, absf(actual[k] - f[k + 3]))
		glass.sync(state, f[1], f[2], 0.0, true)
		if f[1] > 0:
			var sweep: Vector4 = glass.water.get_shader_parameter("sweep")
			check(sweep == Vector4(f[4], f[5], f[7], f[8]), "Glass timing")
		check(glass.drawn == state.angle, "Blade angle")
	check(worst < 0.000001, "Browser motion")
	print(ref.frames.size(), " browser steps, max error ", worst)


# Two blades, each held on the pane it wipes.
func blades():
	check(glass.blades.size() == 2 and glass.panes.size() >= 6, "Blades and wet panes")
	for angle in [g.Wipers.PARK, 0.6, g.Wipers.THROW]:
		glass.sweep(angle)
		for blade in glass.blades:
			var points: PackedVector3Array = blade.mesh.get_faces() if blade.mesh else PackedVector3Array()
			for p in points: check(p.is_finite(), "Blade shape")


func travel():
	var state := g.Wipers.new()
	for speed in [0.0, 10.0, -10.0, 32.0]:
		var steady := g.Wipers.new()
		for i in 600:
			steady.advance(DT, g.Wipers.OFF, 1, speed)
		var wind := minf(1.0, absf(speed) * 0.041)
		check(absf(steady.front_travel - 10 * lerpf(-0.74, 1.36, wind)) < 0.000001, "Steady drift")
		check(absf(steady.wind_seconds - 10 * wind) < 0.000001, "Steady roof travel")
	for i in 36000: state.advance(DT, g.Wipers.OFF, 1, 0)
	for speed in [30.0, -30.0, 8.0, 0.0]:
		var before := state.front_travel
		var roof := state.wind_seconds
		state.advance(DT, g.Wipers.OFF, 1, speed)
		var wind := minf(1.0, absf(speed) * 0.041)
		check(absf(state.front_travel - before - DT * lerpf(-0.74, 1.36, wind)) < 0.000001, "Late speed change")
		check(absf(state.wind_seconds - roof - DT * wind) < 0.000001, "Late roof drift")
	print("Constant speed, reverse and ten-minute drift transitions checked")


func controls():
	g.preset(1)
	glass.sync(g.wipers, g.rain, g.speed, g.aperture, true)
	check(not glass.front.visible and glass.drawn == g.Wipers.PARK, "Dry glass")
	g.press(KEY_V)
	g.step(DT)
	glass.sync(g.wipers, g.rain, g.speed, g.aperture, true)
	check(glass.front.visible and g.wipers.phase > 0, "Wet Auto")
	var age := g.wipers.seconds
	g.press(KEY_ESCAPE)
	g.press(KEY_V)
	g.press(KEY_SLASH)
	g.step(DT)
	check(g.wipers.seconds == age and g.rain == 1 and g.wiper_mode == 0, "Pause")
	g.press(KEY_ESCAPE)
	g.press(KEY_V)
	for i in 80: g.step(DT)
	glass.sync(g.wipers, g.rain, g.speed, g.aperture, true)
	check(not glass.front.visible and g.wipers.phase == 0, "Auto parks after drying")
	check(glass.drawn == g.Wipers.PARK, "Parked")
	g.press(KEY_V)
	g.press(KEY_G)
	g.press(KEY_K)
	g.press(KEY_L, true)
	for i in 6:
		g.press(KEY_SLASH)
		g.step(DT)
		check(g.wiper_mode == (i + 1) % 6 and g.assist and g.rest == g.Rest.LEAN, "Driver inputs")
	g.press(KEY_J)
	check(not g.window_down, "Window")
	g.preset(1)
	g.press(KEY_V)
	g.press(KEY_SLASH)
	g.press(KEY_SLASH)
	for i in 100: g.step(DT)
	check(g.wipers.phase == 0 and g.wipers.wait > 3, "Intermittent dwell")
	check(g.save_trip(), "Save mode I")
	g.press(KEY_SLASH)
	check(g.save_trip("auto"), "Save mode II")
	check(g.load_trip() and g.wiper_mode == 2 and g.wipers.wait == 0, "Manual slot")
	check(g.load_trip("auto") and g.wiper_mode == 3, "Auto slot")
	for selection in [null, -1, 6, "IV"]:
		var old := g.snapshot()
		if selection == null: old.erase("wipers")
		else: old.wipers = selection
		var file := FileAccess.open(g.save_base + ".legacy", FileAccess.WRITE)
		file.store_var(old)
		file.close()
		check(g.load_trip("legacy") and g.wiper_mode == 0 and g.rain == 1, "Compatible v1")
	g.press(KEY_F)
	check(g.boarding != null, "Exit started")
	g.press(KEY_SLASH)
	for i in 480: g.step(DT)
	g.press(KEY_SLASH)
	check(not g.driving and not g.boarding and g.wiper_mode == 0 and g.wipers.phase == 0, "Exit")
	g.press(KEY_F)
	g.press(KEY_SLASH)
	for i in 480: g.step(DT)
	check(g.driving and not g.boarding and g.wiper_mode == 0 and g.wipers.rate > 0, "Reentry")


func run():
	g.autosave = false
	g.save_base = "user://wipers-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var scenery = preload("res://tests/car_rig.gd").build(root, g.car)
	g.car.add_child(glass)
	glass.setup(scenery.bodywork, scenery.bodywork.sheet.cabin.windscreen)
	blades()
	compare(JSON.parse_string(FileAccess.get_file_as_string("res://data/wipers.json")))
	travel()
	controls()
	for slot in ["manual", "auto", "legacy"]:
		DirAccess.remove_absolute(g.save_base + "." + slot)
	if not failed: print("Dry, wet, pause, assist, window, boarding and v1 wiper checks passed")
	quit(int(failed))
