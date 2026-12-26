extends SceneTree
# Trips saved by the game of 24 December 2026, whose road was half as wide: godot/fixtures/older_trips. Everybody stands where it is free, uses what they
# were using and gets back into the car, wherever on the old road it stood.
const Game = preload("res://game.gd")
const Parked = preload("res://addons/anka_world/streets/lot_cars.gd")
const DT := 1.0 / 60.0
const USES := {"restroom": "wc", "charging": "unplug", "cafe_seat": "stand", "pier_bench": "stand", "home": "sleep"}
var g: Game
var road
var trips := "res://tests/older_trips/"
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
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	var names := Array(DirAccess.get_files_at(trips)).filter(func(name): return name.ends_with(".trip")).map(func(name): return name.get_basename())
	check(names.size() == 15, "%d older trips" % names.size())
	for name in names: _goes_on(name)
	_everywhere(names)
	_old_entrances()
	if not failed: print("OLDER TRIPS OK")
	quit(1 if failed else 0)


func _load(name: String) -> bool:
	g.save_base = trips + name
	return g.load_trip("trip")


func _stands(what: String):
	check(road.body_clear(g.car.transform, g.station), what + ": the car is in something")
	check(absf(road.project(g.car.position, g.station) - g.station) < 0.1, what + ": the car is not where it is said to be")
	for body in g.traffic: check(not body.visible or not g.Flow.overlaps(body.transform, g.car.transform), what + ": a car in the car")
	if g.driving or g.seated or g.traversal.roof: return
	check(g.clear_foot(g.feet) and not road.blocked(g.feet, 0.244, g.foot_s), what + ": the player is in something, %s" % [g.feet * road.frame(g.foot_s)])
	check(absf(g.feet.y - road.floor_y(g.feet, g.foot_s)) < 0.01, what + ": the player is not on the ground")


# F, and at the wheel. Whoever is too far off asks to be put beside the car first, with R.
func _gets_in(what: String):
	if g.seated or g.charging: g.interact()
	# Beside the car already: F is enough.
	if g.traversal.roof or g.feet.distance_to(g.car.position) > 3.9 or absf(g.feet.y - g.car.position.y) > 0.5:
		g.traversal.reset()
		g.recovery.rescue(g)
		for i in 60: g.step(DT)
	for i in 30: g.step(DT)
	g.press(KEY_F)
	for i in 900:
		if g.driving and not g.boarding: break
		g.step(DT)
	check(g.driving and not g.boarding, what + ": nobody gets into the car, %s" % g.toast)


func _goes_on(name: String):
	check(_load(name), "no trip " + name)
	_stands(name)
	check(g.interaction() == USES.get(name, ""), "%s: '%s' and not '%s'" % [name, g.interaction(), USES.get(name, "")])
	check(g.traversal.roof == (name == "on_the_roof"), name + ": on the roof, or not")
	if name == "before_the_home": check(not road.home.indoors(g.feet), "through the wall of the house")
	if name == "by_the_mast": check(absf(g.foot_s - 17694.0) < 4.0, "far from the mast, at %.0f" % g.foot_s)
	if name == "angled_by_the_sea": check(g.feet.distance_to(g.car.position) < 6.0, "the car went off without its driver")
	if name == "charging":
		check(g.charging and absf((g.car.position * road.shop).z) < 0.5 and absf((g.car.position * road.frame(g.station)).x - g.route.destinations.shop.x) < 0.1, "the car left its charger")
	# Saved here it is a trip of this road and moves no more.
	var at: Vector3 = g.feet
	var car: Transform3D = g.car.transform
	g.save_base = "user://test-older-" + str(OS.get_process_id())
	check(g.save_trip() and g.load_trip() and g.feet.distance_to(at) < 0.01 and g.car.transform.is_equal_approx(car), name + ": moved twice")
	DirAccess.remove_absolute(g.save_base + ".manual")
	if g.driving: check(g.assist and g.flow.actors.any(func(a): return a.v > 5.0), name + ": the road stands still")
	else: _gets_in(name)
	var from: float = g.station
	g.destination = "pier" if from < 16500 else "shop"
	if not g.assist: g.press(KEY_G)
	for i in 60 * 40:
		g.step(DT)
		if absf(g.station - from) > 60: break
	check(absf(g.station - from) > 60, name + ": the car never got going, " + g.toast)


# A car at the old kerb and on the old strip by the sea, every dozen metres and either way round, with the player beside it.
func _everywhere(names: Array):
	_load(names[0])
	var file := FileAccess.open(trips + "on_the_pavement.trip", FileAccess.READ)
	var state: Dictionary = file.get_var(false)
	file.close()
	g.save_base = "user://test-older-" + str(OS.get_process_id())
	var moved := 0
	var count := 0
	for s in range(15112, 17990, 12):
		for row in [[4.6, 1], [-4.6, -1], [-9.1, 1]]:
			var u: float = row[0]
			state.car = road.pose(s, u, row[1])
			state.station = float(s)
			state.feet = road.pose(s, u + 1.9 * signf(u)).origin
			state.foot_s = float(s)
			file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
			file.store_var(state)
			file.close()
			var what := "%.1f m out at %d" % [u, s]
			check(g.load_trip(), what + ": not read")
			_stands(what)
			check(g.recovery.door_open(g, g.car.transform), what + ": nobody gets in any more")
			var there := absf(g.station - s)
			check(there < 60.0, what + ": the car is %.0f m further on" % there)
			moved += int(there > 1.0)
			count += 1
	# Walkers in the old road where a car is parked now, and R brings each of them to their own.
	for i in road.kerbside.cars.size():
		var at: float = road.project(road.kerbside.cars[i].body.origin)
		var side := signf((road.kerbside.cars[i].body.origin * road.frame(at)).x)
		state.car = road.pose(at, -4.6 * side, int(-side)).rotated_local(Vector3.UP, sin(i) * 0.5)
		state.station = at
		state.feet = road.pose(at, 5.82 * side).origin
		state.foot_s = at
		file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(state)
		file.close()
		var what := "in front of car %d at %.0f" % [i, at]
		check(g.load_trip(), what + ": not read")
		_stands(what)
		check(g.feet.distance_to(road.pose(at, 5.82 * side).origin) < 9.5, what + ": sent far away")
		g.recovery.stand(g)
		check(g.recovery.boards(g), what + ": R does not help")
	DirAccess.remove_absolute(g.save_base + ".manual")
	print("%d of %d cars on the old road found their place taken" % [moved, count])


# Where cars went into two of the yards until the end of December 2026, and where a wall and a tree are now. The trip knows the road of today.
func _old_entrances():
	check(_load("driven"), "no trip to begin with")
	g.save_base = "user://test-entrance-" + str(OS.get_process_id())
	for s in [16145.0, 16950.0]:
		for driving in [true, false]:
			var body: Transform3D = road.pose(s, 14.5, 1).rotated_local(Vector3.UP, -PI / 2)
			var what := "in the old entrance at %.0f, %s" % [s, "driving" if driving else "on foot"]
			check(not road.body_clear(body, s), what + ": nothing is there, and this tests nothing")
			check(g.save_trip("manual"), what + ": not saved")
			var file := FileAccess.open(g.save_base + ".manual", FileAccess.READ)
			var state: Dictionary = file.get_var(false)
			file.close()
			check(not g.Older.is_other(state, road), what + ": taken for a trip from the old road")
			state.car = body
			state.station = s
			state.driving = driving
			state.assist = false
			state.speed = 0.0
			state.feet = road.pose(s, 10.0).origin
			state.foot_s = s
			file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
			file.store_var(state)
			file.close()
			check(g.load_trip(), what + ": not read")
			_stands(what)
			check(absf(g.station - s) < 60.0, what + ": sent far away")
			if not driving: continue
			var from: Vector3 = g.car.position
			for i in 240: g.drive(DT, 1.0, 0.0, false, 20.0)
			check(g.car.position.distance_to(from) > 5.0, what + ": the car does not get away, %.1f m" % g.car.position.distance_to(from))
	DirAccess.remove_absolute(g.save_base + ".manual")
