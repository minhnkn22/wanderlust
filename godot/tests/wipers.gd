extends SceneTree
const DT := 1.0 / 60
var g := preload("res://game.gd").new()
var glass := preload("res://addons/anka_world/vehicles/glass_rain.gd").new()
var plan: Dictionary
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok and not failed:
		failed = true
		push_error(message)


# As main.gd hands the glass what the game has stepped.
func show(state, rain: float, speed: float):
	glass.state = state
	glass.follow(speed)
	glass.show_at(true, rain)


func compare(ref: Dictionary):
	var state := g.Wipers.new()
	var worst := 0.0
	check(ref.wiperModes == g.Wipers.MODES, "Mode order")
	for i in ref.frames.size():
		var f: Array = ref.frames[i]
		state.advance(DT, int(f[0]), f[1], f[2])
		# The engine counts the pause to the end, whatever the frame rate, so there a stroke starts up to a step from the browser's.
		if int(f[0]) in [2, 3]:
			check(absf(state.wait - f[6]) < 2.0 * DT, "Pause")
			for k in 5: state.set(["phase", "rate", "wait", "park_age", "last_rate"][k], f[k + 4])
		var actual := [state.angle, state.phase, state.rate, state.wait, state.park_age, state.last_rate]
		for k in actual.size():
			worst = maxf(worst, absf(actual[k] - f[k + 3]))
		show(state, f[1], f[2])
		if f[1] > 0:
			var sweep: Vector4 = glass.front.material_override.get_shader_parameter("sweep")
			check(sweep == Vector4(f[4], f[5], f[7], f[8]), "Glass timing")
		check(glass._drawn == state.angle, "Blade angle")
	check(worst < 0.000001, "Browser motion")
	print(ref.frames.size(), " browser steps, max error ", worst)


# Two blades through their whole travel, as wiper.gdshader lays them on the
# glass: the rubber on the car's own windscreen, inside the pane, over the arc
# the water shader clears.
func blades(pane: TriangleMesh):
	var blades := glass.get_children().filter(func(n): return n != glass.front)
	check(blades.size() == 2 and glass.panes.size() >= 6, "Blades and wet panes")
	var chart = glass.glass
	var worst := 0.0
	var swept := 0.0
	var water: ShaderMaterial = glass.front.material_override
	check(water.get_shader_parameter("arc").is_equal_approx(Vector2(0.054, 0.729)), "Cleared arc")
	for i in 2:
		var set: Array = plan.rain.wipers[i]
		var row := Vector4(set[0], set[1], set[2], set[3])
		var mat: ShaderMaterial = blades[i].material_override
		check(mat.get_shader_parameter("spindle") == Vector2(row.x, row.y), "Spindle")
		check(water.get_shader_parameter(["left_pivot", "right_pivot"][i]) == row, "Cleared where the rubber runs")
		var rubber := PackedVector3Array()
		var reach := Vector2(INF, 0)
		for p: Vector3 in blades[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.z > 0.001: continue
			rubber.append(p)
			reach = Vector2(minf(reach.x, p.x), maxf(reach.y, p.x))
		check(reach.is_equal_approx(Vector2(row.z, row.w)), "Rubber from %.3f to %.3f" % [reach.x, reach.y])
		for step in 13:
			swept = g.wipers.park + 2.0 * g.wipers.throw * step / 12.0
			chart.sweep(swept)
			check(is_equal_approx(mat.get_shader_parameter("angle"), swept), "Both blades turn")
			var way := Vector2(cos(swept), sin(swept))
			for p in rubber:
				var at := Vector2(row.x, row.y) + way * p.x + Vector2(-way.y, way.x) * p.y
				var v: float = at.y / chart.size.z
				check(v > -0.03 and v < 1.0 and absf(at.x) < lerpf(chart.size.x, chart.size.y, clampf(v, 0, 1)), "Off the glass at %s" % at)
				var spot: Vector3 = chart.point(at.x, at.y)
				var out: Vector3 = (chart.point(at.x, at.y + 0.03) - spot).cross(chart.point(at.x + 0.03, at.y) - spot).normalized()
				var hit := pane.intersect_segment(spot + out * 0.04, spot - out * 0.04)
				# Below the edge of the pane the last centimetres lie on its frit.
				if hit: worst = maxf(worst, hit.position.distance_to(spot))
				else: check(v < 0.06, "No glass under the blade at %s" % at)
	check(worst < 0.012, "Rubber %.1f mm off the windscreen" % (worst * 1000))
	# From lying along the bottom to standing up beside the pillar.
	check(swept > 1.4 and swept < 1.6, "Full travel")
	print("Rubber within %.1f mm of the windscreen" % (worst * 1000))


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
	show(g.wipers, g.rain, g.speed)
	check(not glass.front.visible and glass._drawn == g.wipers.park, "Dry glass")
	g.press(KEY_V)
	g.step(DT)
	show(g.wipers, g.rain, g.speed)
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
	show(g.wipers, g.rain, g.speed)
	check(not glass.front.visible and g.wipers.phase == 0, "Auto parks after drying")
	check(glass._drawn == g.wipers.park, "Parked")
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
	plan = scenery.bodywork.sheet.cabin
	glass.setup(scenery.bodywork, plan.windscreen, plan.rain)
	blades(preload("res://tests/car_rig.gd").solid(scenery, "body", ["windscreen"]))
	compare(JSON.parse_string(FileAccess.get_file_as_string("res://data/wipers.json")))
	travel()
	controls()
	for slot in ["manual", "auto", "legacy"]:
		DirAccess.remove_absolute(g.save_base + "." + slot)
	if not failed: print("Dry, wet, pause, assist, window, boarding and v1 wiper checks passed")
	quit(int(failed))
