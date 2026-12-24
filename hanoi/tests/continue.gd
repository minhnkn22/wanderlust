extends SceneTree
# What is saved comes back: the car, the hour, the seat, where to, on foot or not, also from the saves of the first days. A broken file changes nothing.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	const TO := "user://test-trip"
	for file in ["hand", "hand.old", "auto", "auto.old", "hand.damaged"]: DirAccess.remove_absolute(TO + "." + file)
	var scene: Node3D = load("res://main.tscn").instantiate()
	scene.saves = TO
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var part = scene.parts.driving
	var driver = scene.ride.driver
	scene.clock.held = true
	# Held by reference: a plain value set in `want` would stay in there.
	var wrong := []
	var want := func(ok: bool, what: String) -> void:
		if not ok:
			wrong.append(what)
			print("FAIL ", what)
	scene.hands = {"move": Vector2.ZERO}
	part.start()
	part.go(3)
	for i in 600: scene.advance(1.0 / 30)
	scene.hour = 17.5
	part.sit("seat")
	var at: Vector3 = driver.pose.origin
	scene.act("save")
	part.start()
	scene.hour = 9.0
	part.sit("bonnet")
	part.destination = 0
	scene.act("load")
	want.call(driver.pose.origin.distance_to(at) < 0.5 and scene.hour == 17.5 and part.seat() == "seat" and part.destination == 3, "car, hour, seat and destination are back")
	want.call(driver.driving_itself(), "and it goes on by itself")
	for i in 90: scene.advance(1.0 / 30)
	want.call(driver.pose.origin.distance_to(at) > 3.0, "it moves on: %.1f m" % driver.pose.origin.distance_to(at))
	driver.release()
	driver.drive.stop()
	scene.act("leave")
	for i in 90: scene.advance(1.0 / 30)
	want.call(scene.state() == "foot", "out of the car")
	var feet: Vector3 = scene.walker.body
	scene.act("save")
	part.start()
	scene.act("load")
	want.call(scene.state() == "foot" and scene.walker.body.distance_to(feet) < 0.3, "on foot again where one stood")
	for broken in ["", "{", "ATUMKEEPxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"]:
		for file in [TO + ".hand", TO + ".hand.old"]: FileAccess.open(file, FileAccess.WRITE).store_string(broken)
		at = driver.pose.origin
		scene.act("load")
		want.call(driver.pose.origin == at, "a broken one is refused: " + broken)
	# The first days kept JSON.
	var kept := FileAccess.get_file_as_string(scene.OLD_SAVE) if FileAccess.file_exists(scene.OLD_SAVE) else ""
	FileAccess.open(scene.OLD_SAVE, FileAccess.WRITE).store_string(JSON.stringify({"version": 1, "car": [-162.0, 90.0, 0.5], "at_wheel": true, "feet": [0, 0, 0], "yaw": 0.2, "hour": 7.5, "seat": "hood", "to": "vinuni", "itself": false, "lamps": 1}))
	scene.restore(scene.older())
	want.call(scene.hour == 7.5 and part.seat() == "bonnet" and part.data.destinations[part.destination].id == "vinuni" and part.lamps == 1 and scene.state() == "car", "an old save too")
	FileAccess.open(scene.OLD_SAVE, FileAccess.WRITE).store_string("[1, 2]")
	want.call(scene.older().is_empty(), "or nothing")
	if kept: FileAccess.open(scene.OLD_SAVE, FileAccess.WRITE).store_string(kept)
	else: DirAccess.remove_absolute(scene.OLD_SAVE)
	if wrong.is_empty(): print("CONTINUE OK")
	quit(0 if wrong.is_empty() else 1)
