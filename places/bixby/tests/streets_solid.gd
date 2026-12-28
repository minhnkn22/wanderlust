extends SceneTree
## What stands beside the streets from Dewey Street to Berkeley Street and on to the Pacific Coast Highway is solid and in nobody's way:
##   timeout 400 GODOT --headless --path GAME --script tests/streets_solid.gd [-- way | sea | things]     # a script error does not end it
## The car drives itself there and back among parked cars, trunks and posts, and touches none. Then it is driven into a trunk, a parked car, a hedge and a signal, is stopped by each, and gets away.
const Town := preload("res://addons/anka_world/streets/town.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Car := preload("res://addons/anka_world/vehicles/car.gd")
const DEWEY := Vector3(438, 0, 1208)
const BERKELEY := Vector3(-195, 0, -1246)
## The two stops of the story by the sea, as journey.json has them, and the end of what is built.
const INCLINE := Vector3(-3975.1, 0, 229.9)
const HIGHWAY := Vector3(-4451.7, 0, -168.3)
var failed := 0


func check(good: bool, what: String) -> void:
	if good: return
	failed += 1
	print("FAIL ", what)


# The walls that cross it: houses, trunks, posts, cars. Round the guest room the town has no ground, so what lies below the wheels is not asked.
func _in(town, driver) -> Array:
	var out := []
	var at: Vector3 = driver.pose.origin
	var back: Transform3D = driver.pose.affine_inverse()
	var high: float = town.footing.base(at.x, at.z)
	for x in range(floori((at.x - 3) / 8), floori((at.x + 3) / 8) + 1):
		for z in range(floori((at.z - 3) / 8), floori((at.z + 3) / 8) + 1):
			for n in town.footing._near.get(Vector2i(x, z), []):
				if town.footing._feet[n] > high + 2.0: continue
				var w: Array = town.footing.wall(n)
				var a := back * Vector3(w[0].x, 0, w[0].y)
				var b := back * Vector3(w[1].x, 0, w[1].y)
				if town.footing._crosses(Vector2(a.x, a.z), Vector2(b.x, b.z), driver._half): out.append("%s to %s" % [w[0].snappedf(.1), w[1].snappedf(.1)])
	return out


func _initialize() -> void: run.call_deferred(OS.get_cmdline_user_args())


func run(only: PackedStringArray) -> void:
	var town := Town.new()
	root.add_child(town)
	town.open("res://data/story/sm")
	var began := Time.get_ticks_msec()
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate()
	root.add_child(streets)
	streets.dress(town)
	var whole: Object = streets.parts[0]
	for part in streets.parts:
		while not part.whole(): part.grow()
	print("dressed in %d ms" % (Time.get_ticks_msec() - began))
	var walls: int = town.footing._walls.size() / 5
	check(walls > 5000 and town.footing.blocks.is_empty(), "%d walls, %d blocks" % [walls, town.footing.blocks.size()])
	# A parcel of houses alone has no cars, signals or things. Its walls are the town's, there before the parcel is: tests/homes_once.py counts them.
	var kerbs: Array = streets.parts.filter(func(part): return "sm_street" in part.brings)
	var homes: Array = streets.parts.filter(func(part): return "sm_homes" in part.brings)
	check(kerbs.size() >= 3 and not homes.is_empty() and homes.all(func(part): return part.homes != null and part.homes.get_child_count() > 10 and part.homes.told.walls.size() < 40), "%d stretches of kerb, %d of houses" % [kerbs.size(), homes.size()])
	check(whole.parked.cars.size() > 150, "only %d cars stand at the kerb" % whole.parked.cars.size())
	for part in kerbs:
		var told: int = JSON.parse_string(FileAccess.get_file_as_string(part.folder("sm_street") + "/block.json")).cars.size()
		check(part.parked.cars.size() == told, "%d cars of %d at the kerb of sm_street%s" % [part.parked.cars.size(), told, part.word])
	var sheet := Car.sheet_of("res://assets/cars/model_y")
	var traffic := Traffic.new()
	traffic.setup(town.network(), 1)
	var bodies := []
	for part in kerbs: bodies.append_array(part.parked.bodies())
	traffic.stand(bodies)
	var driver := Driver.new()
	driver.setup(town.footing, traffic, {}, {"length": sheet.size[0], "width": sheet.size[1], "axles": Car.axles(sheet)})
	var state := {"there": 0, "stuck": 0, "blows": []}
	driver.arrived.connect(func(): state.there += 1)
	driver.stuck.connect(func(): state.stuck += 1)
	driver.bumped.connect(func(speed, _n): state.blows.append(speed))
	var trips := []
	if only.is_empty() or "way" in only: trips.append_array([[DEWEY, BERKELEY], [BERKELEY, DEWEY]])
	if only.is_empty() or "sea" in only: trips.append_array([[BERKELEY, INCLINE], [INCLINE, HIGHWAY]])
	for trip in trips:
		var net := town.network()
		var from: Dictionary = net.nearest(trip[0], Vector3.ZERO, 60.0)
		var at := net.point(from.lane, from.s)
		var way := net.way(from.lane, from.s)
		driver.place(at, atan2(-way.x, -way.z))
		check(driver.go(trip[1]), "no way to %s" % trip[1])
		var inside := 0
		var near := {}
		var seconds := 0.0
		var slow := []
		while driver.driving_itself() and seconds < 900.0:
			for i in 6:
				driver.step(1 / 30.0)
				traffic.step(1 / 30.0, driver.seen())
			seconds += 0.2
			if seconds > 8.0 and driver.speed() < 0.3 and (slow.is_empty() or slow[-1].distance_to(driver.pose.origin) > 5.0): slow.append(driver.pose.origin.round())
			for w in _in(town, driver):
				inside += 1
				near[w] = driver.pose.origin.round()
		check(state.there == 1 and state.stuck == 0, "to %s: arrived %d times, stuck %d times, at %s after %.0f s" % [trip[1], state.there, state.stuck, driver.pose.origin, seconds])
		if "sea" in only: print("lowest speed and where: ", slow)
		check(inside == 0, "to %s it drives through something at %s" % [trip[1], near])
		print("to %s in %.0f s, %d times too near" % [trip[1], seconds, inside])
		state.there = 0
	if not only.is_empty() and not "things" in only:
		if failed == 0: print("STREETS SOLID OK, %d walls" % walls)
		quit(mini(failed, 1))
		return
	# And into things, on purpose.
	var block: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sm_street/block.json"))
	# Some of each kind along Ocean Park Boulevard and 23rd Street, for not all have room before them for a run.
	var near_way := func(x: float, z: float) -> bool: return Vector2(x - 170, z - 970).length() < 120.0 or Vector2(x - 180, z - 420).length() < 120.0
	var targets := {"parked car": whole.parked.cars.filter(func(car): return near_way.call(car.body.origin.x, car.body.origin.z)).map(func(car): return car.body.origin), "signal": block.signals.map(func(one): return Vector3(one.at[0], 0, one.at[1])), "trunk": [], "hedge": []}
	var sheet_of_trees: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sm_plants/trees.json"))
	var trees := FileAccess.get_file_as_bytes("res://data/story/sm_plants/" + sheet_of_trees.file).decompress(int(sheet_of_trees.bytes), FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	for i in range(0, trees.size(), 6):
		if near_way.call(trees[i], trees[i + 1]) and trees[i + 2] > 6.0: targets.trunk.append(Vector3(trees[i], 0, trees[i + 1]))
	for one in JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sm_plants/hedges.json")):
		var middle: Array = one.line[one.line.size() / 2]
		targets.hedge.append(Vector3(middle[0], 0, middle[1]))
	for what: String in targets:
		var hits := 0
		for place: Vector3 in targets[what]:
			if hits == 5: break
			hits += int(_meet(town, driver, state, what, place * Vector3(1, 0, 1)))
		check(hits == 5, "only %d of %d of %s could be driven into" % [hits, targets[what].size(), what])
		print("%s: driven into %d" % [what, hits])
	if failed == 0: print("STREETS SOLID OK, %d walls" % walls)
	quit(mini(failed, 1))


# Driven at from the first side that has room for a run. Whether it was met.
func _meet(town, driver, state: Dictionary, what: String, to: Vector3) -> bool:
	for turn in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0)
		driver.place(to - way * 13.0, atan2(-way.x, -way.z))
		var free := true
		for i in 8: free = free and town.footing.body_clear(driver.pose.translated(way * i), driver._half)
		if not free: continue
		driver.drive.speed = 14.0
		state.blows.clear()
		var least := INF
		for i in 70:
			driver.step(1 / 60.0, 1.0)
			if state.blows: least = minf(least, absf(driver.drive.speed))
		if state.blows.is_empty(): continue
		# Along the side of a car it only scrapes.
		var hardest: float = state.blows.max()
		check(least < maxf(7.0, 14.5 - hardest), "a %s at %s takes little: %.1f m/s left after %.1f" % [what, to, least, hardest])
		var from: Vector3 = driver.pose.origin
		var far := 0.0
		for pedal in [-1.0, 1.0]:
			for i in 180:
				driver.step(1 / 60.0, pedal)
				far = maxf(far, driver.pose.origin.distance_to(from))
		check(far > 2.5, "the car hangs on a %s at %s" % [what, to])
		return true
	return false
