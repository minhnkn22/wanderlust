extends SceneTree
# Somebody who holds random keys in the middle of the traffic, twelve times half a minute in different streets, and then asks to be driven off.
# The car may bump and scrape. It may not end where it cannot get out, nor inside a house or a pond.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var part = scene.parts.driving
	var life = scene.parts.life
	var driver = part.driver
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var net = scene.traffic.net
	var lanes := range(net.lanes.size()).filter(func(id): return not net.is_turn(id) and net.length(id) > 25.0 and scene.traffic.fits(id, driver.kind) and net.point(id, 0.0).length() < 1400.0)
	var good := true
	var seen := {"rescues": 0, "bumps": 0}
	driver.stuck.connect(func(): seen.rescues += 1)
	driver.bumped.connect(func(_c, _n): seen.bumps += 1)
	const DT := 1.0 / 30
	var metres := 0.0
	var fast := 0.0
	for go in 12:
		var lane: int = lanes[random.randi() % lanes.size()]
		part.put(net.point(lane, 12.0), net.way(lane, 12.0))
		life.fill(driver.pose.origin)
		for part_of in 20:
			part.hands = {KEY_0: true, KEY_W: random.randf() < 0.7, KEY_S: random.randf() < 0.2, KEY_A: random.randf() < 0.35, KEY_D: random.randf() < 0.35, KEY_SPACE: random.randf() < 0.1}
			for i in 45:
				var was: Vector3 = driver.pose.origin
				tick(scene, DT)
				metres += was.distance_to(driver.pose.origin)
				fast = maxf(fast, absf(driver.speed()))
			if not driver.ground.body_clear(driver.pose, driver._half * 0.98):
				good = false
				print("FAIL in something solid at ", driver.pose.origin)
				break
		# Now out of there, by itself.
		part.hands = {KEY_0: true}
		var from: Vector3 = driver.pose.origin
		var where: int = random.randi() % part.data.destinations.size()
		part.go(where)
		var t := 0.0
		while t < 90.0 and from.distance_to(driver.pose.origin) < 60.0 and (driver.driving_itself() or part._rescue > 0.0):
			tick(scene, DT)
			t += DT
		var ok: bool = from.distance_to(driver.pose.origin) >= 60.0 or part.left_to_go() < 15.0
		if not ok: good = false
		print("%s %s %s: away after %.0f s" % ["ok" if ok else "FAIL", net.lanes[lane].name, from.round(), t])
	print("%.0f m driven, up to %.0f km/h, %d bumps, %d rescues" % [metres, fast * 3.6, seen.bumps, seen.rescues])
	if metres < 800.0: good = false
	if good: print("CARELESS OK")
	quit(0 if good else 1)


func tick(scene, dt: float) -> void:
	scene.parts.driving.step(dt, scene.camera.position)
	scene.parts.life.think(dt, scene.camera.position)
	scene.traffic.step(dt, scene.on_the_road())
