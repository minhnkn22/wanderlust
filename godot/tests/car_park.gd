extends SceneTree
# The car park beside the pier: no sand comes through it, a car drives in at one dropped kerb and out at the other without touching anything,
# kerbs, parked cars, posts and the edge stop it, and a walker goes everywhere but through things.
const SINK := 0.1
# The way through as (metres along, metres out), with the arrows: off the lanes, in at the pier's end, down the aisle and out again.
const WAY := [[186, 7.3], [170, 7.7], [159, 10.2], [152, 14], [147.5, 18.5], [141, 23], [132, 24.2], [100, 24.2], [60, 24.2], [34, 24.2], [27, 22.5], [23, 18.5], [22, 14], [17.5, 10.2], [8, 7.8], [-6, 7.3]]
var failed := false
var scene
var lot
var road


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


# Station of the plan's nought, and a point of the plan in the world.
func at(along: float, out: float) -> Vector3:
	return road.frame(17505.0 + along) * Vector3(-out, 0, 0)


func run():
	_parked_models()
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.autosave = false
	scene.sync_world(0.016, true)
	lot = scene.lot
	road = g.road
	check(lot.standing.cars.size() >= 20 and lot.standing.cars.size() <= 37, "%d cars, the photographs show 20 to 37" % lot.standing.cars.size())
	check(lot.lights.size() == 4, "four lamps")
	_ground()
	_stops()
	_afoot(g)
	_others(g)
	_older(g)
	var most := _drive(g)
	_night()
	if not failed: print("CAR PARK OK, %d cars, driven through at up to %.1f km/h" % [lot.standing.cars.size(), most * 3.6])
	quit(1 if failed else 0)


# The engine can simplify older cars on the fly. A missing bake in a new build must still fail.
func _parked_models():
	var seen := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/malibu_traffic.json")).cars:
		if seen.has(row.car): continue
		seen[row.car] = true
		var folder := "res://data/cars/%s/" % row.car
		var far := FileAccess.get_size(folder + "far.glb.bin")
		var plain := FileAccess.get_size(folder + "plain.glb.bin")
		check(plain > 0 and plain < far, "%s needs both parked models, got %d and %d bytes" % [row.car, far, plain])
	check(not seen.is_empty(), "no models for the car park")


func _ground():
	var b = scene.boulders
	b._soil = b.Soil.new(scene.scenery, Rect2(lot.bounds.position.x, lot.bounds.position.z, lot.bounds.size.x, lot.bounds.size.z))
	check(not b._soil.empty(), "there is sand to look at")
	var spots := 0
	for along in range(10, 212, 2):
		for step in 28:
			var p := at(along + 0.37, 6.9 + step)
			var paved: float = lot.height(p.x, p.z)
			if is_nan(paved): continue
			spots += 1
			var sand: float = b.ground(p.x, p.z)
			# At the rim the sand rises to the bank outside.
			var rim: bool = [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)].any(func(way): return is_nan(lot.height(p.x + way.x, p.z + way.z)))
			check(sand < paved - (-0.01 if rim else SINK), "sand at %.2f under tar at %.2f, %d along and %.1f out" % [sand, paved, along, 6.9 + step])
			check(absf(road.floor_y(p, 0.0) - paved - road.SOLE) < 0.015 or road.on_deck(p), "a walker stands on it, %d along and %.1f out" % [along, 6.9 + step])
			check(absf(road.car_y(p) - paved) < 0.015, "and a car")
	check(spots > 1600, "%d spots" % spots)
	for s in range(17515, 17715): check(not road.data.samples[s - int(road.data.start)][5], "a rail across the car park at %d" % s)


func _stops():
	var g = scene.game
	var clear := func(p: Vector3, yaw: float) -> bool: return road.body_clear(Transform3D(Basis(Vector3.UP, yaw), p), road.project(p), null)
	var way := func(along: float) -> float: return road.frame(17505.0 + along).basis.get_euler().y
	check(clear.call(at(60, 24.2), way.call(60)), "the aisle is clear")
	for along in [40, 80, 120]: check(not clear.call(at(along, 13.5), way.call(along) + PI * 0.5), "the kerb holds a car at %d" % along)
	check(not clear.call(at(60, 34.4), way.call(60)), "so does the edge to the beach")
	for i in lot.standing.cars.size():
		var p: Vector3 = lot.standing.cars[i].body.origin
		check(not clear.call(p, 0.0) and road.blocked(p, 0.25), "parked car %d is solid" % i)
	for solid in lot.solids: check(road.blocked(solid.at.origin, 0.25), "a thing at %v is solid" % solid.at.origin)
	# On foot from the pavement, over the kerb, between the rows and along the aisle.
	for along in range(12, 168):
		for out in [7.0, 11.5, 12.9, 14.0, 24.2]:
			var p := at(along, out)
			if lot.walks(p.x, p.z): check(not road.blocked(p, 0.25), "a walker passes %d along and %.1f out" % [along, out])
	check(road.in_lot(at(60, 24.2)) and not road.in_lot(at(60, 7.3)) and not road.in_lot(at(60, -7.3)), "it is known who is in it")
	g.car.position = at(60, 24.2)
	g.station = road.project(g.car.position)
	g.pilot()
	check(not g.assist, "the pilot leaves the way out to the driver")


# In every direction from many places, for ten metres or until something stops them: nobody ends up in a car and nobody rises or drops by more than a step.
func _afoot(g):
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	g.car.position = at(60, 24.2)
	var steepest := 0.0
	var worst := ""
	var furthest := 0.0
	var walked := 0
	for spot in [[20, 24.2], [35, 24.2], [59, 27], [84, 24.2], [110, 22], [140, 32], [120, 33.5], [150, 24.2], [30, 14.4], [100, 14.4], [160, 28], [66, 33.4], [4, 13.6], [12, 13.6], [12, 14.4], [208, 13], [208, 14.2], [216, 13.6]]:
		var from: Vector3 = at(spot[0], spot[1])
		if road.blocked(from, 0.245): continue
		for turn in 12:
			g.feet = from
			g.foot_s = road.project(from)
			g.feet.y = road.floor_y(from, g.foot_s)
			g.foot.reset()
			g.traversal.reset()
			g.yaw = turn * TAU / 12.0
			for i in 150:
				var y: float = g.feet.y
				g.walk(1.0 / 15.0, 1.0, 0.0, false)
				if g.traversal.active: break
				# The other side of the road has steps of its own.
				if (g.feet * road.frame(g.foot_s)).x > 0.0: break
				if absf(g.feet.y - y) > steepest: worst = "from %s, turn %d, at %v" % [spot, turn, g.feet]
				steepest = maxf(steepest, absf(g.feet.y - y))
				for car in lot.standing.cars: check(not lot.Parked.hits(car.body, car.half, g.feet, 0.24), "a walker from %s is in a car at %v" % [spot, g.feet])
			walked += 1
			furthest = maxf(furthest, from.distance_to(g.feet))
	check(walked > 90 and furthest > 9.0, "%d walks, the longest of %.1f m" % [walked, furthest])
	check(steepest < 0.25, "a walker goes up or down by %.2f m at once %s" % [steepest, worst])
	print("afoot: ", walked, " walks, largest step ", snappedf(steepest, 0.001))


# Traffic that is knocked off the road stands on the same ground.
func _others(g):
	g.preset(3)
	g.flow.density = 2
	g.flow.place(g)
	var a: Dictionary = g.flow.actors[0]
	a.merge({"s": 17527.0, "lane": -18.0, "goal": -18.0, "dir": -1, "v": 0.0}, true)
	g.traffic[0].transform = g.flow.pose(g, a)
	check(absf(g.traffic[0].position.y - road.car_y(g.traffic[0].position)) < 0.001 and g.traffic[0].position.y > 0.1, "another car stands on the ground")
	g.traffic[0].position.y = 1.0
	g.flow.settle(g, a)
	check(g.traffic[0].position.y > 0.1 and g.traffic[0].position.y < 0.3, "and stays on it when it is pushed")


# A trip from before there was a car park: car and driver where it is now, at the height of the road.
func _older(g):
	g.preset(3)
	g.driving = false
	g.car.transform = road.pose(17527.0, -18.0, 1)
	g.station = 17527.0
	g.feet = road.pose(17527.0, -14.6, 1).origin
	g.foot_s = 17527.0
	g.save_base = "user://car_park_test"
	var filming: bool = g.capture
	g.capture = false
	check(g.save_trip(), "it is saved")
	check(g.load_trip(), "and read")
	g.capture = filming
	DirAccess.remove_absolute(g.save_base + ".manual")
	check(g.car.position.y > 0.1 and absf(g.car.position.y - road.car_y(g.car.position)) < 0.001, "its car is at %.3f" % g.car.position.y)
	check(absf(g.feet.y - road.floor_y(g.feet, g.foot_s)) < 0.001, "its driver at %.3f" % g.feet.y)


# With the pedals and the wheel, as a player would.
func _drive(g) -> float:
	var path: Array = WAY.map(func(row): return at(row[0], row[1]))
	g.preset(3)
	g.flow.density = 0
	g.flow.place(g)
	g.car.transform = Transform3D(Basis(Vector3.UP, 0), path[0])
	var toward: Vector3 = path[1] - path[0]
	g.car.rotation.y = atan2(-toward.x, -toward.z)
	g.heading = g.car.rotation.y
	g.station = road.project(g.car.position)
	g.speed = 0.0
	var leg := 0
	var most := 0.0
	var highest := 0.0
	var steepest := 0.0
	var before := 0.0
	var stuck := 0.0
	for tick in 60 * 90:
		var p: Vector3 = g.car.position
		while leg < path.size() - 2 and _along(path, leg, p) >= 1.0: leg += 1
		if leg == path.size() - 2 and _along(path, leg, p) >= 0.9: break
		var a: Vector3 = path[leg]
		var b: Vector3 = path[leg + 1]
		var reach := 5.0
		var aim := a.lerp(b, clampf(_along(path, leg, p), 0, 1))
		var left := aim.distance_to(b)
		aim = aim.move_toward(b, reach)
		if left < reach and leg + 2 < path.size(): aim = b.move_toward(path[leg + 2], reach - left)
		var off: float = wrapf(atan2(-(aim.x - p.x), -(aim.z - p.z)) - g.car.rotation.y, -PI, PI)
		g.step(1.0 / 60.0, 0.6 if g.speed < 5.0 else -0.1, clampf(-off * 3.0, -1.0, 1.0))
		if g.speed < 0.2 and tick > 60: stuck += 1.0 / 60.0
		most = maxf(most, g.speed)
		highest = maxf(highest, g.car.position.y)
		steepest = maxf(steepest, absf(g.car.position.y - before))
		before = g.car.position.y
	check(leg == path.size() - 2, "the car came through, it is on leg %d at %v" % [leg, g.car.position])
	check(stuck < 0.5, "nothing held it, %.1f s" % stuck)
	check(highest > 0.12 and highest < 0.3, "it went up into the car park, to %.2f" % highest)
	check(steepest < 0.05, "no step is higher than %.3f m in a frame" % steepest)
	check(absf(g.car.position.y) < 0.02, "and is back on the road at %.2f" % g.car.position.y)
	print("height ", snappedf(highest, 0.01), ", largest step ", snappedf(steepest, 0.001))
	return most


func _along(path: Array, leg: int, p: Vector3) -> float:
	var way: Vector3 = path[leg + 1] - path[leg]
	return (p - path[leg]).dot(way) / way.length_squared()


func _night():
	var eye := at(60, 24.2)
	lot.sync(eye, 0.0, 1.0)
	check(lot.lights.all(func(light): return light.visible), "the lamps burn at night")
	lot.sync(eye, 0.0, 0.0)
	check(lot.lights.all(func(light): return not light.visible), "and not by day")
	for light in lot.lights:
		check(light.global_basis.z.y > 0.99 and light.global_position.y > 9.0, "they shine down")
	# Whole cars come one at a time and never too many.
	for i in 30: lot.sync(lot.standing.cars[5].body.origin + Vector3(0, 1.6, 0), 0.0, 0.0)
	check(lot.standing.shown.size() >= 4 and lot.standing.shown.size() <= lot.standing.whole, "%d whole cars" % lot.standing.shown.size())
