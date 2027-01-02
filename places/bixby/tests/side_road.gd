extends SceneTree
## R beside a road that only ends. Asked back on the road there, the car comes onto one from which the trip goes on, and whoever steered goes on steering.
## The side roads are those of the real town: lanes from which no way leads to where the trip goes.
##   GODOT --headless --path GAME --script tests/side_road.gd
var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	ok = false
	print("FAIL ", what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	create_timer(140.0).timeout.connect(func(): print("FAIL it took too long"); quit(1))
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = OS.get_cache_dir().path_join("side-road-%d/game" % OS.get_process_id())
	root.add_child(scene)
	while not scene.ride or not scene.ride.car: await process_frame
	scene.set_process(false)
	var ride = scene.ride
	ride.enter()
	var to: Vector3 = scene.wayside.goal()
	check(to.is_finite(), "The trip goes nowhere")
	var net = ride.traffic.net
	var driver = ride.driver
	var ends: Array = driver._ends(to)
	check(not ends.is_empty(), "No lane at the goal")
	var leads: Dictionary = net.leading(ends[0].lane, driver.kind.width, driver.kind.as)
	var lost := []
	for id in net.lanes.size():
		if leads.has(id) or net.is_turn(id) or not ride.traffic.fits(id, driver.kind) or net.length(id) < 20.0: continue
		lost.append(id)
	print("%d of %d lanes lead nowhere" % [lost.size(), net.lanes.size()])
	check(not lost.is_empty(), "No lane that leads nowhere, so this proves nothing")
	var tried := 0
	for i in mini(12, lost.size()):
		var id: int = lost[i * lost.size() / mini(12, lost.size())]
		var at: Vector3 = net.point(id, net.length(id) * 0.5)
		driver.place(at, atan2(-net.way(id, 1.0).x, -net.way(id, 1.0).z))
		if ride.go(to): continue
		tried += 1
		scene._back_on_the_road()
		check(not driver.driving_itself(), "It drives off by itself after R")
		check(ride.go(to), "From %s R leads to %s, and no way goes on" % [at, ride.car.position])
		scene._back_on_the_road()
		check(driver.driving_itself(), "R takes the wheel from the car that drove")
		driver.release()
	check(tried > 0, "Nobody was lost")
	# Without a goal it is the nearest lane, as ever.
	print("SIDE ROAD OK, %d checks, %d lost cars" % [checks, tried] if ok else "SIDE ROAD FAILED")
	quit(0 if ok else 1)
