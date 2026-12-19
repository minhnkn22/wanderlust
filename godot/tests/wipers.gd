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
	var gap := 0.0
	var parked: Array = ref.parked
	check(ref.wiperModes == g.Wipers.MODES, "Mode order")
	for i in 2:
		var p = ref.wiperPivots[i]
		check(Vector4(p[0], p[1], p[2], p[3]) == glass.PIVOTS[i], "Pivot and radii")
	for i in ref.frames.size():
		var f: Array = ref.frames[i]
		state.advance(DT, int(f[0]), f[1], f[2])
		var actual := [state.angle, state.phase, state.rate, state.wait, state.park_age, state.last_rate]
		for k in actual.size():
			worst = maxf(worst, absf(actual[k] - f[k + 3]))
		if ref.poses.has(str(i)):
			glass.sync(state, f[1], f[2])
			var sweep: Vector4 = glass.water.get_shader_parameter("sweep")
			check(sweep == Vector4(f[4], f[5], f[7], f[8]), "Glass timing")
			for j in glass.parts.size():
				var node: MeshInstance3D = glass.parts[j].node
				for k in 2:
					var at := node.get_aabb().get_center() if k == 0 else g.Road.vector(parked[j][k])
					var target := g.Road.vector(ref.poses[str(i)][j][k])
					gap = maxf(gap, (node.transform * at).distance_to(target))
	check(worst < 0.000001, "Browser motion")
	check(gap < 0.0001, "Imported blade poses")
	print(ref.frames.size(), " browser steps, max error ", worst, ", ", ref.poses.size(),
		" poses × ", glass.parts.size(), " parts, max gap in metres ", gap)


func controls():
	g.preset(1)
	glass.sync(g.wipers, g.rain, g.speed)
	check(not glass.visible and glass.drawn == g.Wipers.PARK, "Dry glass")
	g.press(KEY_V)
	g.step(DT)
	glass.sync(g.wipers, g.rain, g.speed)
	check(glass.visible and g.wipers.phase > 0, "Wet Auto")
	var age := g.wipers.seconds
	g.press(KEY_ESCAPE)
	g.press(KEY_V)
	g.press(KEY_SLASH)
	g.step(DT)
	check(g.wipers.seconds == age and g.rain == 1 and g.wiper_mode == 0, "Pause")
	g.press(KEY_ESCAPE)
	g.press(KEY_V)
	for i in 80: g.step(DT)
	glass.sync(g.wipers, g.rain, g.speed)
	check(not glass.visible and g.wipers.phase == 0, "Auto parks after drying")
	for part in glass.parts:
		check(part.node.transform == Transform3D.IDENTITY, "Original parked geometry")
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
	for i in 180: g.step(DT)
	g.press(KEY_SLASH)
	check(not g.driving and not g.boarding and g.wiper_mode == 0 and g.wipers.phase == 0, "Exit")
	g.press(KEY_F)
	g.press(KEY_SLASH)
	for i in 180: g.step(DT)
	check(g.driving and not g.boarding and g.wiper_mode == 0 and g.wipers.rate > 0, "Reentry")


func run():
	g.autosave = false
	g.save_base = "user://wipers-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var scenery := preload("res://scenery.gd").new()
	root.add_child(scenery)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	for spec in scenery.world.specs.values(): spec.map = null
	var cabin := scenery.model("cockpit")
	g.car.add_child(cabin)
	cabin.add_child(glass)
	glass.setup(cabin)
	check(glass.parts.size() == 46, "Bind both cached blades")
	check(glass.mesh.surface_get_array_len(0) == 615, "Curved pane")
	compare(JSON.parse_string(FileAccess.get_file_as_string("res://data/wipers.json")))
	controls()
	for slot in ["manual", "auto", "legacy"]:
		DirAccess.remove_absolute(g.save_base + "." + slot)
	if not failed: print("Dry, wet, pause, assist, window, boarding and v1 wiper checks passed")
	quit(int(failed))
