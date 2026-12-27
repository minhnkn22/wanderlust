extends SceneTree
# The highway flows: no light, no crossing and nobody who stops, only lamps, which are solid. By hand the car goes as fast as it can, whoever is hungry, and nobody holds it. The crossings that were
# measured, and a test of them, are in Git: godot/regions/malibu_highway/lights.json, `open`, and this file before 27 December 2026.
const Game = preload("res://game.gd")
const DT := 1.0 / 60.0
var g: Game
var road
var failed := false


func _initialize(): run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	g = Game.new()
	g.autosave = false
	g.save_base = "user://test-lights-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	check(g.lights.crossings.is_empty() and g.lights.data.masts.is_empty() and g.lights.buttons.is_empty(), "there are lights")
	_lamps()
	_through()
	_by_hand()
	_old_trip()
	if not failed: print("LIGHTS OK, none, and %d lamps" % g.lights.data.lamps.size())
	quit(1 if failed else 0)


func _lamps():
	check(road.posts.size() == g.lights.data.lamps.size() and road.posts.size() > 80, "%d posts" % road.posts.size())
	for row in g.lights.data.lamps:
		var at: Transform3D = g.lights.foot(row)
		var here: Transform3D = road.frame(row.s)
		check(absf((at.origin * here).x) > road.kerb + 0.4, "a lamp in the road at %.0f" % row.s)
		check((-at.basis.z).dot(here.basis.x) * row.side < -0.99, "a lamp looks the wrong way at %.0f" % row.s)
		check(road.blocked(at.origin, 0.245, row.s), "one walks through the post at %.0f" % row.s)


func _start(s: float):
	g.preset(3)
	g.station = s
	g.car.transform = road.pose(s, g.route.mainLane)
	g.heading = g.car.rotation.y
	g.driving = true
	g.assist = false
	g.speed = 0.0
	g.rain = 0.0


# With traffic round it, past all the places where one had to stop.
func _through():
	g.flow.density = 2
	_start(15150.0)
	g.flow.reset(g)
	for a in g.flow.actors: check(a.target / g.route.mph > 50.0 and a.target / g.route.mph < 66.0, "somebody wants to drive %.0f" % (a.target / g.route.mph))
	g.destination = "pier"
	g.pilot()
	var least := INF
	var seconds := 0.0
	while seconds < 160.0 and g.station < 17300.0:
		g.step(DT)
		seconds += DT
		if g.station > 15500.0: least = minf(least, g.speed)
	check(g.station >= 17300.0, "it got no further than %.0f" % g.station)
	check(least / g.route.mph > 35.0, "it slowed down to %.0f mph" % (least / g.route.mph))
	print("2,150 m in %.0f s, never below %.0f mph" % [seconds, least / g.route.mph])


func _by_hand():
	g.flow.density = 0
	g.flow.place(g)
	var most := []
	for need in [80.0, 0.0]:
		_start(15600.0)
		g.food = need
		g.water = need
		g.comfort = need
		g.assist = false
		for i in 60 * 14:
			# Kept in the lane, for this is about how fast it goes and not about bends.
			g.step(DT, 1.0)
			g.car.transform = road.pose(g.station, g.route.mainLane)
			g.heading = g.car.rotation.y
		most.append(g.speed / g.route.mph)
	check(most[0] > 100.0 and absf(most[0] - most[1]) < 1.0, "after 14 seconds it does %.0f mph, and hungry %.0f" % most)
	print("by hand %.0f mph after 14 s, hungry %.0f, at most %.0f" % [most[0], most[1], g.route.vehicle.top / g.route.mph])


# While the highway had lights the car drove 45 by itself. Whoever chose another speed keeps it.
func _old_trip():
	for row in [[45.0, false, 70.0], [60.0, false, 60.0], [45.0, true, 45.0]]:
		g.cruise_mph = row[0]
		check(g.save_trip("speed"), "no trip kept")
		if not row[1]:
			var state: Dictionary = g.keeper().read("speed")
			state.erase("open")
			for i in state.actors.size(): state.actors[i].target = 19.2 + (i * 7) % 11 * 0.54
			var file := FileAccess.open(g.save_base + ".speed", FileAccess.WRITE)
			file.store_var(state)
			file.close()
		g.cruise_mph = 30.0
		check(g.load_trip("speed") and g.cruise_mph == row[2], "a trip with %d comes back with %d" % [row[0], g.cruise_mph])
		check(g.flow.actors.all(func(a): return a.target / g.route.mph > 50.0), "the others crawl as they did")
	DirAccess.remove_absolute(g.save_base + ".speed")
