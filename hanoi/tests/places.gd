extends SceneTree
# By itself from Sapphire to every destination, with traffic, and it arrives. `--drive N/M` takes a part of them.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var share: PackedStringArray = args[args.find("--drive") + 1].split("/") if args.has("--drive") else PackedStringArray(["1", "1"])
	var scene: Node3D = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var part = scene.parts.driving
	var driver = part.driver
	var good := true
	var seen := {"stuck": 0, "bumps": 0}
	driver.stuck.connect(func(): seen.stuck += 1)
	driver.bumped.connect(func(_c, _n): seen.bumps += 1)
	part.hands = {KEY_0: true}
	for id in part.data.destinations.size():
		if id % int(share[1]) != int(share[0]) - 1: continue
		var to: Dictionary = part.data.destinations[id]
		part.start()
		scene.fill(driver.pose.origin)
		var from: float = part.left_to_go() if id == part.destination else 0.0
		seen.stuck = 0
		part.go(id)
		var t := 0.0
		var metres := 0.0
		var still := 0.0
		while driver.driving_itself() and t < 700.0:
			var was: Vector3 = driver.pose.origin
			drive(scene, 1.0 / 30)
			t += 1.0 / 30
			metres += was.distance_to(driver.pose.origin)
			if driver.speed() < 0.1: still += 1.0 / 30
		var left := Vector2(to.at[0] - driver.pose.origin.x, to.at[1] - driver.pose.origin.z).length()
		var ok: bool = left < 14.0 and seen.stuck == 0
		if not ok: good = false
		print("%s %s: %.0f m in %.0f s, %.0f s of it standing, %.0f m from the point, %d times stuck, %d touched" % ["there" if ok else "FAIL", to.name, metres, t, still, left, seen.stuck, seen.bumps])
	if good: print("PLACES OK")
	quit(0 if good else 1)


# Without the picture: no town to fetch, no meshes to place.
static func drive(scene, dt: float) -> void:
	scene.parts.driving.step(dt, scene.camera.position)
	if scene.parts.has("life"): scene.parts.life.think(dt, scene.camera.position)
	scene.traffic.step(dt, scene.on_the_road())
