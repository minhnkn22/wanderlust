extends SceneTree
# Highway 1 from north of Bixby Creek Bridge to the fields south of it, in the car's own hands. The railing holds, and the ground goes on below the deck.

# Between the cars of the photograph is no room, so it begins where the game does.
const NORTH := Vector3(-66, 87, -166)
const SOUTH := Vector3(83, 76, 160)

var ok := true


func check(good: bool, what: String) -> void:
	if good: return
	ok = false
	push_error(what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	scene.saves = OS.get_cache_dir().path_join("bixby-crossing-%d/game" % OS.get_process_id())
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var ground = scene.road.here.town.footing
	var deck: float = ground.base(72.0, -36.0)
	check(absf(deck - 82.9) < 0.3, "The deck lies at %.2f m, the survey has it at 82.9" % deck)
	var creek: float = ground.floor_height_at(Vector3(72, 10, -36))
	check(creek < 15.0, "Below the bridge the ground is at %.1f m" % creek)
	check(absf(ground.floor_height_at(Vector3(72, deck, -36)) - deck) < 0.01, "And on it one stands on it")
	# Nobody walks through the railing.
	var walker = scene.walker
	walker.place(Vector3(72, deck, -36))
	for side in [-1.0, 1.0]:
		for i in 900: walker.step(1.0 / 60, Vector2(side, 0), -0.36 + PI, 2.0)
		check(absf(walker.body.y - ground.base(walker.body.x, walker.body.z)) < 0.3 and walker.body.y > 75.0, "Somebody fell off the bridge to %s" % walker.body)
	var ride = scene.ride
	check(ride != null, "There is a car")
	if ride:
		ride.traffic.fill(0, [])
		check(ride.park(NORTH), "It stands north of the bridge")
		ride.enter()
		check(ride.go(SOUTH), "There is a way across")
		var worst := 0.0
		var steep := 0.0
		var last: Vector3 = ride.car.position
		var time := 0.0
		while time < 60.0 and ride.car.position.distance_to(SOUTH) > 25.0:
			ride.step(1.0 / 60)
			var at: Vector3 = ride.car.position
			# Each of the four wheels, where it stands.
			for part: Dictionary in ride.car.sheet.parts.values():
				if part.role != "wheel": continue
				var wheel: Vector3 = ride.car.transform * Vector3(part.pivot[0], 0, part.pivot[2])
				worst = maxf(worst, absf(wheel.y - ground.base(wheel.x, wheel.z)))
			var way := Vector2(at.x - last.x, at.z - last.z).length()
			if way > 0.05: steep = maxf(steep, absf(at.y - last.y) / way)
			last = at
			time += 1.0 / 60
		print("across in %.0f s, wheels off the road by %.2f m at most, steepest %.1f %%, ends at %s" % [time, worst, steep * 100, last.round()])
		check(last.distance_to(SOUTH) < 26.0, "It got as far as %s" % last)
		check(worst < 0.15 and steep < 0.12, "The road jolts")
		# Out on the bridge, in again, and nobody gets in from the creek.
		ride.driver.release()
		ride.set_down(Transform3D(Basis(Vector3.UP, PI - 0.36), Vector3(72, deck, -36)))
		ride.step(1.0 / 60)
		var out: Vector3 = ride.leave()
		check(out.is_finite() and absf(out.y - deck) < 0.5 and ride.near(out), "Getting out on the bridge ends at %s" % out)
		check(not ride.near(Vector3(out.x, creek, out.z)), "The car is entered from the creek")
		ride.enter()
		# On foot below it, past the railing and the car above.
		ride.step(1.0 / 60)
		check(ground.opens(Vector3(80, 5.2, -24.94), Vector3(80.7, 5.2, -24.94), 0.184, 0.4), "The railing stops whoever walks under the bridge")
		# Against the railing with the wheel hard over.
		ride.driver.release()
		ride.set_down(Transform3D(Basis(Vector3.UP, PI - 0.36), Vector3(66, 83.2, -52)))
		for i in 600: ride.step(1.0 / 60, Vector2(1, 1))
		last = ride.car.position
		check(last.y > 78.0 and absf(last.y - ground.base(last.x, last.z)) < 0.5, "The car went through the railing to %s" % last)
		print("against the railing it stays at ", last)
	scene.free()
	await create_timer(0.2).timeout
	if ok: print("CROSSING OK")
	quit(0 if ok else 1)
