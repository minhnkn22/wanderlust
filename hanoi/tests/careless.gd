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
	var driver = scene.ride.driver
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var net = scene.traffic.net
	var lanes := range(net.lanes.size()).filter(func(id): return not net.is_turn(id) and net.length(id) > 25.0 and scene.traffic.fits(id, driver.kind) and net.point(id, 0.0).length() < 1400.0)
	var good := true
	var seen := {"rescues": 0, "bumps": 0}
	driver.stuck.connect(func(): seen.rescues += 1)
	driver.bumped.connect(func(_c, _n): seen.bumps += 1)
	const DT := 1.0 / 30
	# First that the question can be answered with no: a car set across the first wall of the town.
	var wall = driver.ground.wall(0)
	var across := Transform3D(Basis(), Vector3((wall[0].x + wall[1].x) * 0.5, 0, (wall[0].y + wall[1].y) * 0.5))
	if clear(driver.ground, across, scene.ride._half):
		good = false
		print("FAIL a car across a wall counts as free")
	var metres := 0.0
	var fast := 0.0
	for go in 12:
		var lane: int = lanes[random.randi() % lanes.size()]
		part.put(net.point(lane, 12.0), net.way(lane, 12.0))
		life.fill(driver.pose.origin)
		for part_of in 20:
			scene.hands = {"move": Vector2(int(random.randf() < 0.35) - int(random.randf() < 0.35), int(random.randf() < 0.7) - int(random.randf() < 0.2)), "brake": random.randf() < 0.1}
			for i in 45:
				var was: Vector3 = driver.pose.origin
				while scene.hud.curtain.busy: await process_frame
				tick(scene, DT)
				metres += was.distance_to(driver.pose.origin)
				fast = maxf(fast, absf(driver.speed()))
			if not clear(driver.ground, driver.pose, scene.ride._half):
				good = false
				print("FAIL in something solid at ", driver.pose.origin)
				break
		# Now out of there, by itself.
		scene.hands = {"move": Vector2.ZERO}
		var from: Vector3 = driver.pose.origin
		var where: int = random.randi() % part.data.destinations.size()
		part.go(where)
		var t := 0.0
		while t < 90.0 and from.distance_to(driver.pose.origin) < 60.0 and (driver.driving_itself() or scene.hud.curtain.busy):
			while scene.hud.curtain.busy: await process_frame
			tick(scene, DT)
			t += DT
		var ok: bool = from.distance_to(driver.pose.origin) >= 60.0 or part.left_to_go() < 15.0
		if not ok: good = false
		print("%s %s %s: away after %.0f s" % ["ok" if ok else "FAIL", net.lanes[lane].name, from.round(), t])
	print("%.0f m driven, up to %.0f km/h, %d bumps, %d rescues" % [metres, fast * 3.6, seen.bumps, seen.rescues])
	if metres < 800.0: good = false
	if good: print("CARELESS OK")
	quit(0 if good else 1)


## Whether the car stands free. Walls are held against their own lines, for a body two hundredths smaller. The ground's squares of ten
## centimetres count as house up to sixteen centimetres before a wall (measured at (-676, -699)), so they are asked with that much less.
func clear(ground, pose: Transform3D, half: Vector2) -> bool:
	if not ground.body_clear(pose, half - Vector2.ONE * 0.16): return false
	var back := pose.affine_inverse()
	var reach := half.length() + 0.5
	for i in range(floori((pose.origin.x - reach) / ground.BLOCK), floori((pose.origin.x + reach) / ground.BLOCK) + 1):
		for j in range(floori((pose.origin.z - reach) / ground.BLOCK), floori((pose.origin.z + reach) / ground.BLOCK) + 1):
			for n in ground._near.get(Vector2i(i, j), PackedInt32Array()):
				var w = ground.wall(n)
				var a := back * Vector3(w[0].x, pose.origin.y, w[0].y)
				var b := back * Vector3(w[1].x, pose.origin.y, w[1].y)
				if ground._crosses(Vector2(a.x, a.z), Vector2(b.x, b.z), half * 0.98): return false
	return true


func tick(scene, dt: float) -> void:
	scene.think(dt)
