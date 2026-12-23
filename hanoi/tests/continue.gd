extends SceneTree
# What is saved comes back: the car, the hour, the seat, where to, on foot or not. A broken file changes nothing.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	const TO := "user://test-trip.json"
	var scene: Node3D = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var part = scene.parts.driving
	var good := true
	var want := func(ok: bool, what: String) -> void:
		if not ok:
			good = false
			print("FAIL ", what)
	part.hands = {KEY_0: true}
	part.start()
	part.go(3)
	for i in 600: scene.advance(1.0 / 30)
	scene.hour = 17.5
	part.seat = "driver"
	var at: Vector3 = part.driver.pose.origin
	part.save_trip(TO)
	part.start()
	scene.hour = 9.0
	part.seat = "hood"
	part.destination = 0
	want.call(part.load_trip(TO), "it loads")
	want.call(part.driver.pose.origin.distance_to(at) < 0.5 and scene.hour == 17.5 and part.seat == "driver" and part.destination == 3, "car, hour, seat and destination are back")
	want.call(part.driver.driving_itself(), "and it goes on by itself")
	for i in 90: scene.advance(1.0 / 30)
	want.call(part.driver.pose.origin.distance_to(at) > 3.0, "it moves on: %.1f m" % part.driver.pose.origin.distance_to(at))
	part.driver.release()
	part.driver.drive.stop()
	part.press(KEY_F)
	for i in 90: scene.advance(1.0 / 30)
	want.call(not part.at_wheel, "out of the car")
	var feet: Vector3 = scene.walker.body
	part.save_trip(TO)
	part.start()
	want.call(part.load_trip(TO) and not part.at_wheel and scene.walker.body.distance_to(feet) < 0.3, "on foot again where one stood")
	for broken in ["", "{", "[1, 2]", "{\"version\": 1}", "{\"version\": 9, \"car\": [0, 0, 0], \"feet\": [0, 0, 0]}"]:
		FileAccess.open(TO, FileAccess.WRITE).store_string(broken)
		at = part.driver.pose.origin
		want.call(not part.load_trip(TO) and part.driver.pose.origin == at, "a broken one is refused: " + broken)
	DirAccess.remove_absolute(TO)
	if good: print("CONTINUE OK")
	quit(0 if good else 1)
