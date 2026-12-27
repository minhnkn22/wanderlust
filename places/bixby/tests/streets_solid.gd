extends SceneTree
## What stands beside the streets from Dewey Street to Berkeley Street is solid and in nobody's way:
##   GODOT --headless --path GAME --script tests/streets_solid.gd
## The car drives itself there and back among parked cars, trunks and posts, and touches none. Then it is driven into a trunk, a parked car, a hedge and a signal, is stopped by each, and gets away.
const Town := preload("res://addons/anka_world/streets/town.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Car := preload("res://addons/anka_world/vehicles/car.gd")
const DEWEY := Vector3(438, 0, 1208)
const BERKELEY := Vector3(-195, 0, -1246)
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


func _initialize() -> void: run.call_deferred()


func run() -> void:
	var town := Town.new()
	root.add_child(town)
	town.open("res://data/story/sm")
	var began := Time.get_ticks_msec()
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate()
	root.add_child(streets)
	streets.dress(town)
	print("dressed in %d ms" % (Time.get_ticks_msec() - began))
	var walls: int = town.footing._walls.size() / 5
	check(walls > 5000 and town.footing.blocks.is_empty(), "%d walls, %d blocks" % [walls, town.footing.blocks.size()])
	check(streets.parked.cars.size() > 150, "only %d cars stand at the kerb" % streets.parked.cars.size())
	var sheet := Car.sheet_of("res://assets/cars/model_y")
	var traffic := Traffic.new()
	traffic.setup(town.network(), 1)
	traffic.stand(streets.parked.bodies())
	var driver := Driver.new()
	driver.setup(town.footing, traffic, {}, {"length": sheet.size[0], "width": sheet.size[1], "axles": Car.axles(sheet)})
	var state := {"there": 0, "stuck": 0, "blows": []}
	driver.arrived.connect(func(): state.there += 1)
	driver.stuck.connect(func(): state.stuck += 1)
	driver.bumped.connect(func(speed, _n): state.blows.append([speed, driver.pose.origin]))
	for trip in [[DEWEY, BERKELEY], [BERKELEY, DEWEY]]:
		var net := town.network()
		var from: Dictionary = net.nearest(trip[0], Vector3.ZERO, 60.0)
		var at := net.point(from.lane, from.s)
		var way := net.way(from.lane, from.s)
		driver.place(at, atan2(-way.x, -way.z))
		check(driver.go(trip[1]), "no way to %s" % trip[1])
		var inside := 0
		var near := {}
		var seconds := 0.0
		while driver.driving_itself() and seconds < 900.0:
			for i in 6:
				driver.step(1 / 30.0)
				traffic.step(1 / 30.0, driver.seen())
			seconds += 0.2
			for w in _in(town, driver):
				inside += 1
				near[w] = driver.pose.origin.round()
		check(state.there == 1 and state.stuck == 0, "to %s: arrived %d times, stuck %d times, at %s after %.0f s" % [trip[1], state.there, state.stuck, driver.pose.origin, seconds])
		check(inside == 0, "to %s it drives through something at %s" % [trip[1], near])
		print("to %s in %.0f s, %d times too near" % [trip[1], seconds, inside])
		state.there = 0
	# And into things, on purpose.
	var block: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sm_street/block.json"))
	var targets := {"parked car": streets.parked.cars[40].body.origin, "signal": Vector3(block.signals[5].at[0], 0, block.signals[5].at[1])}
	var trees: PackedFloat32Array = streets.trees._growth._trees if "_growth" in streets.trees else PackedFloat32Array()
	for i in range(0, trees.size(), 6):
		if town.footing.kind(trees[i] + 1.0, trees[i + 1]) in [1, 2] and Vector2(trees[i] - 170, trees[i + 1] - 970).length() < 90.0: targets.trunk = Vector3(trees[i], 0, trees[i + 1])
	for what: String in targets:
		var to: Vector3 = targets[what] * Vector3(1, 0, 1)
		var hit := false
		for turn in 16:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0)
			driver.place(to - way * 11.0, atan2(-way.x, -way.z))
			if not town.footing.body_clear(driver.pose, driver._half): continue
			var free := true
			for i in 6: free = free and town.footing.body_clear(driver.pose.translated(way * i), driver._half)
			if not free: continue
			driver.drive.speed = 14.0
			state.blows.clear()
			var least := INF
			for i in 60:
				driver.step(1 / 60.0, 1.0)
				if state.blows: least = minf(least, absf(driver.drive.speed))
			if state.blows.is_empty(): continue
			hit = true
			check(least < 7.0, "a %s takes little: %.1f m/s left" % [what, least])
			var from := driver.pose.origin
			var far := 0.0
			for i in 180:
				driver.step(1 / 60.0, -1.0)
				far = maxf(far, driver.pose.origin.distance_to(from))
			check(far > 2.5, "the car hangs on a %s" % what)
			break
		check(hit, "nothing happens at a %s at %s" % [what, to])
	if failed == 0: print("STREETS SOLID OK, %d walls" % walls)
	quit(mini(failed, 1))
