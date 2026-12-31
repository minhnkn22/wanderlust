extends SceneTree
## Withhold a real neighbouring map until a moving car meets its edge.
## Driving assist may resume only if the player has kept it engaged.
var game
var failed := 0


func check(ok: bool, why: String) -> void:
	if ok: return
	failed += 1
	push_error("Stream gap: " + why)


func _initialize() -> void:
	run.call_deferred()


func trial(leg: String, cancel: bool) -> void:
	var spec: Dictionary = game.journey.scene_spec(leg)
	game.journey.active_scene = leg
	game._enter_scene(leg, spec.start_stretch, game._vec3(spec.start_at))
	var road = game.road
	var ride = game.ride
	if not ride.seated: ride.enter(game.camera)
	road.fetch = 0.
	road.set_process(false)
	road.cancel_bring()
	road.trim_to_current([])
	var next: String = road.list[1].id
	var end: float = road.list[0].to_m
	ride.set_down(road.pose_at(end - 23.))
	game.walker.body = ride.car.position
	game._road_on = ride.go(game._road_target())
	check(game._road_on, "Cannot drive to the test seam")
	game._debug_waited_ground = false
	for i in 260:
		game._process(.05)
		if game._debug_waited_ground: break
	check(game._debug_waited_ground and not road.ready_stretch(next), "Did not reach the withheld map")
	var at: Vector3 = ride.car.position
	var y: float = road.here.scene.road_height(at.x,at.z,at.y)
	check(is_finite(y) and absf(y-at.y) < .15, "An axle sank over the seam, car %.2f m vs %.2f" % [at.y,y])
	for i in 10: game._process(.05)
	check(at.distance_to(ride.car.position) < .12 and ride.driver.speed() < .2, "Drifting while waiting")
	if cancel: game.act("auto")
	road.bring(next)
	road.set_process(true)
	for i in 1200:
		if road.ready_stretch(next) or road.failed_stretch(next): break
		await process_frame
	check(road.ready_stretch(next), "Neighbour never became available")
	for i in 120:
		game._process(.05)
		if road.here.id == next: break
	if cancel:
		check(not ride.driver.driving_itself() and at.distance_to(ride.car.position) < .12, "Manual takeover lost on arrival")
	else:
		check(road.here.id == next and ride.driver.driving_itself(), "Assist did not resume on " + leg)
	ride.driver.release()


func run() -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("gap-%d" % OS.get_process_id())
	root.add_child(game)
	game.journey.skip_opening()
	game.set_process(false)
	await process_frame
	await trial("north",false)
	await trial("south",true)
	game.free()
	await process_frame
	await process_frame
	if not failed: print("STREAM GAP OK")
	quit(1 if failed else 0)
