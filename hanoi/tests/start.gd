extends SceneTree
# The place opens, its light follows the clock, the car stands on a real lane along it, and somebody can get out, walk and get in.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	scene.saves = "user://test-start"
	root.add_child(scene)
	await process_frame
	# A function written inside another gets its own copy of a plain value. Only what is held by reference can come back out of it.
	var wrong := []
	var want := func(ok: bool, what: String) -> void:
		if not ok:
			wrong.append(what)
			print("FAIL ", what)
	scene.hour = 12.0
	scene.light()
	var noon: float = scene.rig.sun_direction.y
	scene.hour = 0.0
	scene.light()
	want.call(noon > 0.2 and scene.rig.sun_direction.y < -0.2, "the sun follows the clock")
	# One air: a low sky as on the two drone pictures of clear days in research/cameras.json, where blue is 1.1 to 2.5 times red up to four degrees
	# above the horizon, and a distance as thick as that haze.
	var rig = scene.rig
	var sun: Vector3 = scene.Rig.Atmosphere.sun_direction(scene.place.latitude.value, 9.5, scene.place.declination.value)
	var low: Vector3 = rig.model.radiance(Vector3(-sun.x, 0.04, -sun.z).normalized(), sun)
	want.call(low.z > low.x * 1.05 and low.z < low.x * 2.5, "the low sky is neither blue nor brown, %s" % low)
	var sight: float = 3912.0 * scene.place.air.height.value / scene.place.air.depth.value
	want.call(rig.environment.fog_enabled and absf(3.912 / rig.environment.fog_density / sight - 1.0) < 0.12, "one sees %.0f m, where the haze of place.json allows %.0f" % [3.912 / rig.environment.fog_density, sight])
	# Each square of the town is one mesh and what throws its shadows, and one more where it has sand, which has a relief of its own.
	var most := 0
	for node in scene.town.shown.values(): most = maxi(most, node.get_child_count())
	want.call(scene.town.shown.size() > 20 and most <= 3, "%d squares of up to %d meshes" % [scene.town.shown.size(), most])
	var part = scene.parts.driving
	var ride = scene.ride
	scene.clock.held = true
	part.start()
	var driver = ride.driver
	var on: Dictionary = scene.traffic.net.nearest(driver.pose.origin, -driver.pose.basis.z)
	want.call(absf(on.off) < 0.1 and scene.traffic.net.way(on.lane, on.s).dot(-driver.pose.basis.z) > 0.99, "the car starts in a lane, facing along it")
	want.call(scene.town.footing.body_clear(driver.pose, ride._half), "with room around it")
	scene.hands = {"move": Vector2(0, 1)}
	for i in 90: scene.advance(1.0 / 60)
	want.call(driver.speed() > 4.0 and driver.speed() < 9.0, "a second and a half of full pedal: %.1f m/s" % driver.speed())
	scene.hands = {"move": Vector2(0, -1)}
	var n := 0
	while driver.speed() > 0.1 and n < 300:
		scene.advance(1.0 / 60)
		n += 1
	scene.hands = {"move": Vector2.ZERO}
	for i in 30: scene.advance(1.0 / 60)
	# From every seat something is to be seen, and none is in a house.
	var places := {}
	for i in 3:
		scene.hud.press("view")
		for k in 5: scene.advance(1.0 / 60)
		places[part.seat()] = ride.car.global_transform.affine_inverse() * scene.camera.position
		want.call(scene.town.footing.kind(scene.camera.position.x, scene.camera.position.z) != 3, "the eye is in no house: " + part.seat())
	want.call(places.size() == 3 and places.behind.z > 2.0 and absf(places.seat.x) > 0.2 and places.bonnet.z < -0.5, "three seats, %s" % [places])
	# Every key says something true, and none does nothing by mistake.
	for id in ["left", "hazard", "lamps", "where", "dial", "dial", "guide", "guide", "traffic", "later", "mute", "mute", "reverse", "reverse"]: scene.hud.press(id)
	want.call(ride.blink() == 2 and part.lamps == 1 and part.destination == 1 and not scene.hud.dial.visible and scene.hud.credit.text.contains("OpenStreetMap"), "keys do what they say")
	scene.hud.press("hazard")
	for i in 40: scene.advance(1.0 / 60)
	want.call(scene.hud.hint.text.contains("Get out") and scene.hud.trip.text.contains(part.data.destinations[1].name), "the hints: " + scene.hud.hint.text)
	scene.hud.press("leave")
	for i in 120: scene.advance(1.0 / 60)
	want.call(scene.state() == "foot", "somebody gets out")
	var feet: Vector3 = scene.walker.body
	want.call(feet.distance_to(driver.pose.origin) < 3.5 and scene.camera.position.distance_to(scene.walker.eye(scene.yaw)) < 0.05, "and stands beside the car")
	for i in 60: scene.walker.step(1.0 / 60, Vector2(0, 1), scene.yaw + PI / 2, 1.35)
	want.call(scene.walker.body.distance_to(feet) > 0.5 and scene.walker.body.distance_to(feet) < 1.6, "and walks: %.2f m" % scene.walker.body.distance_to(feet))
	# A lamp post stops feet and wheels.
	var solids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/furniture_solids.json"))
	var posts: Array = solids.rounds.filter(func(r): return r[2] == 0.12 and Vector2(r[0], r[1]).length() < 900.0 and scene.town.footing.kind(r[0], r[1]) == 2)
	var stopped := 0
	for row in posts.slice(0, 30):
		var post := Vector3(row[0], 0, row[1])
		if not scene.town.footing.room(post) and not scene.town.footing.body_clear(Transform3D(Basis(), post), Vector2(0.9, 2.2)): stopped += 1
	want.call(posts.size() > 200 and stopped == 30, "%d lamp posts, %d of 30 stand in the way" % [posts.size(), stopped])
	scene.hud.press("back_to_car")
	scene.advance(1.0 / 60)
	want.call(ride.near(scene.walker.body), "back beside the car")
	scene.hud.press("enter")
	for i in 120: scene.advance(1.0 / 60)
	want.call(scene.state() == "car", "and gets in again")
	if wrong.is_empty(): print("START OK")
	quit(0 if wrong.is_empty() else 1)
