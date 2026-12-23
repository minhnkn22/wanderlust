extends SceneTree
# The cars that main.gd puts on the road, as flow.gd moves them: every slot has one, on its wheels, facing its way, with its own lamps.
const Game = preload("res://game.gd")
const Fleet = preload("res://addons/anka_world/streets/fleet.gd")
# flow.gd keeps this much room round the middle of every car.
const HALF := preload("res://flow.gd").HALF


var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


# The whole game reads a trip that it saved a moment ago. The cars go back less far than they could have driven, and drive on.
func rewind():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	scene.road_cars.reach = 1e6
	g.capture = false
	g.autosave = false
	g.save_base = "user://road-cars-%d" % OS.get_process_id()
	g.preset(3)
	g.flow.density = 2
	g.flow.place(g)
	var step := func():
		g.step(0.05)
		scene.road_cars.show_rows(scene.on_the_road(), 0.05, 0.05, g.camera, {"daylight": 1.0})
	for i in 40: step.call()
	check(g.save_trip(), "saved")
	step.call()
	check(g.load_trip(), "read again")
	step.call()
	var near := 0
	for i in g.traffic.size():
		var car = scene.road_cars.cars.get(i)
		if car == null or not car.visible: continue
		near += 1
		var v: float = g.flow.actors[i].v
		check(absf(car.speed - v) < 1.0 and absf(car.springs.pitch) < 0.006, "car %d takes the save for %.1f m/s instead of %.1f, pitch %.4f" % [i, car.speed, v, car.springs.pitch])
	check(near == g.traffic.size(), "only %d cars to look at" % near)
	# Everybody at a wheel is somebody whom nobody meets on the pier or in the café.
	var cast := []
	for one in JSON.parse_string(FileAccess.get_file_as_string("res://data/people-cast.json")).actors.values(): cast.append(one.materials.body.normalMap.left(3))
	var last := {}
	for i in g.traffic.size():
		var car = scene.road_cars.cars[i]
		check(car.driver != null and car.driver.position.x < 0.0, "nobody drives car %d, or on the wrong side" % i)
		if car.driver == null: continue
		check(not last.has(car.driver.mesh) or i - last[car.driver.mesh] > 3, "car %d has the driver of one close by" % i)
		last[car.driver.mesh] = i
	check(cast.size() > 5, "nobody to compare with")
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/malibu_traffic.json")).cars: check(row.driver not in cast, row.driver + " also walks about here")
	DirAccess.remove_absolute(g.save_base + ".manual")
	scene.queue_free()
	await process_frame


func run():
	var g := Game.new()
	g.autosave = false
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	g.set_process(false)
	var kinds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/malibu_traffic.json")).cars
	check(kinds.size() == g.traffic.size(), "a car for every slot")
	check(range(1, kinds.size()).all(func(i): return kinds[i].car != kinds[i - 1].car), "never two alike in a row")
	var cars := Fleet.new()
	root.add_child(cars)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.position = g.car.position + Vector3(0, 2, 0)
	cars.reach = 1e6
	g.flow.density = 2
	var rows := func() -> Array: return range(g.traffic.size()).map(func(i): return {"id": i, "model": i, "at": g.traffic[i].transform, "v": 10.0, "turn": g.flow.actors[i].blink})
	# One set for all, as main.gd has it.
	var plates := Fleet.plates("res://data")
	cars.dress(kinds.map(func(row): return {"folder": "res://data/cars/" + row.car, "paints": [row.pigment]}.merged(plates)), rows.call())
	g.flow.actors[3].blink = 2
	for i in 4: cars.show_rows(rows.call(), 0.0, 0.05, eye, {"daylight": 0.0})
	var numbers := {}
	var worst := 0.0
	for i in kinds.size():
		var car = cars.cars[i]
		var a: Dictionary = g.flow.actors[i]
		check(car.body.finishes.paint.get_shader_parameter("pigment").is_equal_approx(Color(kinds[i].pigment)), "in its colour")
		check(["fl", "fr", "rl", "rr"].all(func(end): return car.sheet.parts["wheel-" + end].role == "wheel"), "on four wheels")
		for lamp in ["beam", "tail"]:
			if car.body.finishes.has(lamp): check(car.body.finishes[lamp].get_shader_parameter("power") > 0.0, "%s is lit at night on %s" % [lamp, kinds[i].car])
		var plate = car.find_child("plate*", true, false)
		check(plate != null, "%s has a number" % kinds[i].car)
		numbers[hash(plate.get_child(0).material_override.albedo_texture.get_image().get_data())] = true
		# Towards where flow.gd takes it, standing on the lane.
		var ahead: Vector3 = g.road.pose(a.s + a.dir * 5.0, a.lane, a.dir).origin - car.position
		check(-car.basis.z.dot(ahead.normalized()) > 0.95, "it faces its way")
		check(absf(g.road.pose(a.s, a.lane, a.dir).origin.y - car.position.y) < 0.02, "it stands on its lane")
		# What is drawn, seen from the point round which flow.gd keeps room.
		var into: Transform3D = g.traffic[i].transform.affine_inverse()
		for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			if not String(part.name).begins_with("body"): continue
			var box: AABB = into * part.global_transform * part.get_aabb()
			worst = maxf(worst, maxf(box.end.z, -box.position.z) - HALF.y)
		worst = maxf(worst, car.sheet.size[1] * 0.5 - HALF.x)
	check(cars.cars[3].body.finishes["turn-fl"].get_shader_parameter("power") > 1.0, "a car that was hit blinks")
	# The Volvo is 10 cm longer at each end than the room that flow.gd keeps.
	check(worst > 0.05 and worst < 0.13, "a car reaches %.2f m out of its room" % worst)
	check(numbers.size() == kinds.size(), "no two cars have the same number")
	check(cars.credits().count("CC BY") >= 5, "their makers are named")
	cars.free()
	g.free()
	await rewind()
	if not failed: print("ROAD CARS OK, %d of %d kinds, at most %.2f m out of their room" % [kinds.size(), kinds.map(func(row): return row.car).reduce(func(out, x): return out if x in out else out + [x], []).size(), worst])
	quit(1 if failed else 0)
