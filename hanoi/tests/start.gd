extends SceneTree
# The place opens, its light follows the clock, the car stands on a real lane along it, and somebody can get out, walk and get in.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var good := true
	var want := func(ok: bool, what: String) -> void:
		if not ok:
			good = false
			print("FAIL ", what)
	scene.hour = 12.0
	scene.light()
	var noon: float = scene.rig.sun_direction.y
	scene.hour = 0.0
	scene.light()
	want.call(noon > 0.2 and scene.rig.sun_direction.y < -0.2, "the sun follows the clock")
	var part = scene.parts.driving
	part.start()
	var driver = part.driver
	var on: Dictionary = scene.traffic.net.nearest(driver.pose.origin, -driver.pose.basis.z)
	want.call(absf(on.off) < 0.1 and scene.traffic.net.way(on.lane, on.s).dot(-driver.pose.basis.z) > 0.99, "the car starts in a lane, facing along it")
	want.call(scene.town.footing.body_clear(driver.pose, driver._half), "with room around it")
	part.hands = {KEY_W: true}
	for i in 90: scene.advance(1.0 / 60)
	want.call(driver.speed() > 4.0 and driver.speed() < 9.0, "a second and a half of full pedal: %.1f m/s" % driver.speed())
	part.hands = {KEY_S: true}
	var n := 0
	while driver.speed() > 0.1 and n < 300:
		scene.advance(1.0 / 60)
		n += 1
	part.hands = {KEY_0: true}
	for i in 30: scene.advance(1.0 / 60)
	part.press(KEY_F)
	for i in 120: scene.advance(1.0 / 60)
	want.call(not part.at_wheel and scene.ride == null, "somebody gets out")
	var feet: Vector3 = scene.walker.body
	want.call(feet.distance_to(driver.pose.origin) < 3.5, "and stands beside the car")
	for i in 60: scene.walker.step(1.0 / 60, Vector2(0, 1), scene.yaw + PI / 2, 1.35)
	want.call(scene.walker.body.distance_to(feet) > 0.5 and scene.walker.body.distance_to(feet) < 1.6, "and walks: %.2f m" % scene.walker.body.distance_to(feet))
	part.press(KEY_R)
	part.press(KEY_F)
	for i in 120: scene.advance(1.0 / 60)
	want.call(part.at_wheel and scene.ride == part, "and gets in again")
	if good: print("START OK")
	quit(0 if good else 1)
