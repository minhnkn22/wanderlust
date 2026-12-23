extends SceneTree
const DT := 1.0 / 60
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	var g := preload("res://game.gd").new()
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/parking.json"))
	check(g.capture and not g.snapshot().has("gear"), "Capture and v1 save fields")
	check(g.route.vehicle.get("parking") == ref.optics, "Regenerate route.json with godot/route.mjs")
	for row in ref.vectors:
		g.gear = row[0]
		g.speed = row[1]
		g.assist = row[3]
		g.charging = row[4]
		g.update_gear(row[2])
		check(g.gear == row[5], str(row))
	print(ref.vectors.size(), " browser selector comparisons")
	for index in [1, 3]:
		g.preset(index)
		check(g.gear == "P", "Preset")
		g.press(KEY_G)
		g.press(KEY_X)
		check(g.gear == "R" and not g.assist and g.driver_view, "Manual entry")
		g.step(DT)
		check(g.gear == "R" and g.speed == 0, "Latch at rest")
		g.press(KEY_X)
		check(g.gear == "D", "Manual exit")
		for i in 6: g.step(DT, -1)
		check(g.gear == "R" and g.speed < -0.05, "Back up")
		g.press(KEY_X)
		check(g.gear == "R" and g.speed < -0.05, "Moving shift lock")
		g.step(DT, 1)
		check(g.gear == "R" and g.speed < -0.05, "Braking while reversing")
		for i in 8: g.step(DT, 1)
		check(g.gear == "D" and g.speed > 0, "Accelerate forward")
		g.step(DT, -1)
		check(g.gear == "D" and g.speed > 0.05, "Braking while driving")
		for i in 12: g.step(DT, -1)
		for i in 12: g.step(DT, 0, 0, false, true)
		check(g.gear == "R" and g.speed == 0, "Handbrake latch")
		g.press(KEY_G)
		g.step(DT)
		check(g.gear == "D" and g.assist, "Assist")
	g.preset(1)
	g.press(KEY_X)
	g.press(KEY_ESCAPE)
	g.press(KEY_X)
	g.hud.display(g)
	check(g.gear == "R" and "/ Wipers" in g.hud.sheet.text, "Pause controls")
	g.press(KEY_ESCAPE)
	g.press(KEY_F)
	g.press(KEY_X)
	check(g.gear == "P" and g.pedestrian, "Get out")
	g.preset(2)
	g.press(KEY_X)
	check(g.gear == "P" and not g.driving, "Walking")
	g.preset(1)
	g.charging = true
	g.press(KEY_X)
	check(g.gear == "P", "Plugged in")
	g.charging = false
	g.press(KEY_X)
	g.press(KEY_R)
	# The reset happens behind a short fade.
	for i in 60: g.step(DT)
	check(g.gear == "P", "Road reset")
	if not failed: print("Manual, pedal, assist, pause, exit, charging and reset passed")
	quit(1 if failed else 0)
