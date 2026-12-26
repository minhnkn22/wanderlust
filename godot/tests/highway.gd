extends SceneTree
# The road at its true width: every lane is free from end to end although cars are parked along it, one gets across it on foot, and a trip saved
# when it was half as wide goes on, even if somebody has parked where it stood.
const Game = preload("res://game.gd")
const Foley = preload("res://foley.gd")
const Lot = preload("res://addons/anka_world/streets/lot_cars.gd")
const DT := 1.0 / 60.0
var g: Game
var road
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	g = Game.new()
	g.autosave = false
	g.save_base = "user://test-highway-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	_lanes()
	_parked()
	_across()
	_crossings()
	_waits()
	_older()
	if not failed: print("HIGHWAY OK, %d cars at its kerbs" % road.kerbside.cars.size())
	quit(1 if failed else 0)


func _lanes():
	check(road.data.samples.all(func(row): return not row[5]), "there is no guard rail in Malibu")
	var lanes: Array = [g.route.passingLane, g.route.mainLane]
	for s in range(int(g.route.start) + 5, int(g.route.end) - 5):
		for lane in lanes:
			for dir in [1, -1]:
				if not road.body_clear(road.pose(s, lane * dir, dir), s): check(false, "the lane at %.1f is blocked at %d" % [lane * dir, s])
	for id in g.route.destinations:
		var stop: Dictionary = g.route.destinations[id]
		for dir in [1, -1]:
			for ahead in range(-6, 7): check(road.body_clear(road.pose(stop.s + ahead * 0.8, road.bay(stop, dir), dir), stop.s), "somebody has parked where one stops for " + id)


func _parked():
	var cars: Array = road.kerbside.cars
	# The photograph of 2010 shows 360. Red kerbs, drives, garages and crossings of today have taken sixty.
	check(cars.size() > 280 and cars.size() < 320, "%d cars at the kerb" % cars.size())
	var sides := {1: 0, -1: 0}
	var before := {1: -INF, -1: -INF}
	var rows := cars.map(func(car): return [road.project(car.body.origin), car])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for row in rows:
		var car: Dictionary = row[1]
		var x: float = (car.body.origin * road.frame(row[0])).x
		var side := 1 if x > 0 else -1
		sides[side] += 1
		check(absf(x) + car.half.x < road.kerb + 0.05 and absf(x) - car.half.x > 9.3, "a car stands %.2f m from the middle at %.0f" % [x, row[0]])
		check(row[0] - car.half.y > before[side], "two cars in one place at %.0f" % row[0])
		before[side] = row[0] + car.half.y
		check(road.blocked(car.body.origin, 0.25) and not road.body_clear(car.body, row[0]), "one gets through the car at %.0f" % row[0])
		# As solid as it is big, for whoever walks into it from anywhere. By the pier the car park's ground reaches under some of them.
		for i in 16:
			var rim := Vector2.from_angle(i * TAU / 16.0)
			rim /= maxf(absf(rim.x) / (car.half.x + 0.1), absf(rim.y) / (car.half.y + 0.1))
			var p: Vector3 = car.body * Vector3(rim.x, 0, rim.y)
			check(road.blocked(p, 0.245, row[0]), "one walks into the car at %.0f" % row[0])
			check(Foley.ground(road, p, row[0]) == "step_stone", "sand on the road at %.0f" % row[0])
		# As people park who drive on the right.
		check((-car.body.basis.z).dot(-road.frame(row[0]).basis.z) * side > 0.98, "the car at %.0f looks the wrong way" % row[0])
	for i in cars.size():
		for j in i:
			if cars[i].body.origin.distance_to(cars[j].body.origin) > 7.0: continue
			for k in 24:
				var side: Vector3 = Vector3(cars[i].half.x * (1 if k % 2 else -1), 0, lerpf(-1.0, 1.0, (k / 2) / 11.0) * cars[i].half.y)
				check(not Lot.hits(cars[j].body, cars[j].half, cars[i].body * side, 0.0), "two cars in one place, %d and %d" % [i, j])
	check(sides[1] > 120 and sides[-1] > 120, "%s cars on each side" % sides)


# From one pavement to the other, wherever nobody has parked and nothing else stands.
func _across():
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	var walked := 0
	for s in range(15620, 17600, 60):
		var from: Vector3 = road.pose(s, road.kerb + 1.2).origin
		var way: Array = range(-26, 27).map(func(k): return road.blocked(road.pose(s, k * 0.5).origin, 0.4))
		if way.any(func(shut): return shut) or not g.clear_foot(from): continue
		g.feet = from
		g.foot_s = s
		g.feet.y = road.floor_y(from, s)
		g.foot.reset()
		g.traversal.reset()
		g.yaw = road.frame(s).basis.get_euler().y + PI * 0.5
		for i in 60 * 12:
			g.step(DT, 1.0, 0.0, true)
			if (g.feet * road.frame(g.foot_s)).x < -road.kerb - 0.7: break
		check((g.feet * road.frame(g.foot_s)).x < -road.kerb - 0.7, "nobody gets across at %d: %.1f" % [s, (g.feet * road.frame(g.foot_s)).x])
		walked += 1
	check(walked > 8, "%d ways across" % walked)


# Nobody has parked on a crossing, and nothing else is in the way between its kerbs.
func _crossings():
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/highway.json")).crossings
	check(all.size() == 6, "%d crossings" % all.size())
	for line in all:
		for k in 49:
			var at := Vector2(line[0][0], line[0][1]).lerp(Vector2(line[1][0], line[1][1]), k / 48.0)
			for off in [-1.5, 0.0, 1.5]:
				if absf(at.y) < 12.0: check(not road.blocked(road.pose(at.x + off, at.y).origin, 0.3, at.x), "the crossing at %.0f is blocked %.1f m from the middle" % [at.x, at.y])


# Someone stands in the road, a long way from where they left the car. The next car stops, and stays as long as it takes.
func _waits():
	g.preset(4)
	g.flow.density = 2
	g.flow.place(g)
	g.station = 16700.0
	g.car.transform = road.pose(16700.0, g.route.destinations.point.x)
	g.feet = road.pose(16300.0, g.route.passingLane).origin
	g.foot_s = 16300.0
	g.feet.y = road.floor_y(g.feet, 16300.0)
	g.foot.reset()
	g.traversal.reset()
	var waiting := func(): return g.flow.actors.filter(func(a): return a.dir == 1 and a.v < 0.1 and a.s < 16300.0 and a.s > 16280.0 and g.traffic[a.slot].visible)
	var first = null
	for i in 60 * 120:
		g.step(DT)
		if waiting.call():
			first = waiting.call()[0]
			break
	check(first != null, "nobody comes along, or nobody stops")
	if first == null: return
	var at: float = first.s
	for i in 60 * 40: g.step(DT)
	check(absf(first.s - at) < 12.0 and g.traffic[first.slot].visible, "the car that waited is gone, from %.0f to %.0f" % [at, first.s])


func _saved(s: float, x: float, dir: int):
	g.preset(3)
	g.flow.density = 0
	g.flow.place(g)
	g.station = s
	g.car.transform = road.pose(s, x, dir)
	g.heading = g.car.rotation.y


func _older():
	# Where one drove and stopped: 4.4 and 1.6 m from the middle, 8 at the café, 5.3 at the kerb. And in the middle of a car that is parked there now.
	var car: Dictionary = road.kerbside.cars[40]
	var inside: float = road.project(car.body.origin)
	var there: float = (car.body.origin * road.frame(inside)).x
	for row in [[16300.0, 4.37, 1], [16300.0, -1.56, -1], [15444.0, 8.0, 1], [17698.0, -4.6, 1], [15339.0, -5.25, 1], [inside, there, 1], [inside + 2.0, there - signf(there), -1]]:
		_saved(row[0], row[1], row[2])
		check(g.save_trip() and g.load_trip(), "a trip from %.0f" % row[0])
		var from: float = g.station
		g.destination = "pier" if from < 16500 else "shop"
		g.press(KEY_G)
		for i in 60 * 40:
			g.step(DT)
			if absf(g.station - from) > 80 or not g.assist: break
		check(absf(g.station - from) > 80, "the car from %.0f, %.1f m out, never got going: %s" % [row[0], row[1], g.toast])
	# On foot in the middle of a parked car: out, in whatever way one walks.
	for turn in 8:
		_saved(16300.0, 4.37, 1)
		g.driving = false
		g.feet = car.body.origin
		g.foot_s = inside
		check(g.save_trip() and g.load_trip(), "a walker's trip")
		g.yaw = car.body.basis.get_euler().y + turn * TAU / 8.0
		for i in 240: g.step(DT, 1.0)
		# Between two cars one has to turn round once.
		if road.blocked(g.feet, 0.24): g.yaw = road.frame(inside).basis.get_euler().y + PI * 0.5 * signf(there)
		for i in 240: g.step(DT, 1.0)
		check(not road.blocked(g.feet, 0.24), "a walker is caught in a parked car, turn %d" % turn)
	DirAccess.remove_absolute(g.save_base + ".manual")
