extends SceneTree
# Who is on the beach and the pier: as many as the photograph shows, on dry sand, not in houses or stones, there by day and gone by night, solid, and
# nobody on whose lap one could sit.
var failed := false
var scene
var some
var road


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func everybody() -> Array:
	var out := []
	for party in some.parties: out.append_array(party.visitors.people)
	return out


func run():
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.autosave = false
	road = g.road
	g.preset(2)
	g.hour = 13.0
	g.rain = 0.0
	scene.sync_world(0.016, true)
	some = scene.beachgoers
	check(some != null, "nobody at all")
	if some == null: quit(1); return
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(some.DATA))
	var pier: Array = JSON.parse_string(FileAccess.get_file_as_string(some.PIER)).people
	var people := everybody()
	# Some of the real beach is under the game's houses and stones, but not much of it.
	check(people.size() == some.count() and people.size() > 0.85 * (plan.people.size() + pier.size()), "%d of %d people" % [some.count(), plan.people.size() + pier.size()])
	check(some.things.size() > 0.85 * plan.things.size(), "%d of %d things" % [some.things.size(), plan.things.size()])
	_places(people, pier.size())
	_solid(g, people)
	_bench(g, pier)
	_reload(g)
	# Rain and night send them home.
	for when in [[13.0, 1.0], [23.0, 0.0], [5.0, 0.0]]:
		g.hour = when[0]
		g.rain = when[1]
		scene.sync_world(0.016, true)
		check(some.count() == 0 and some.blocks.is_empty(), "%d people at %.0f h in rain of %.0f, and %d blocks" % [some.count(), when[0], when[1], some.blocks.size()])
	g.rain = 0.0
	g.hour = 10.5
	scene.sync_world(0.016, true)
	check(some.count() > 0.3 * people.size() and some.count() < 0.9 * people.size(), "%d in the morning" % some.count())
	if not failed: print("BEACHGOERS OK, %d people and %d things of theirs" % [people.size(), some.things.size()])
	quit(1 if failed else 0)


func _places(people: Array, on_pier: int):
	var soil = some.Soil.new(scene.scenery, some._area)
	var up := 0
	for one in people:
		var at: Vector3 = one.position
		if road.on_deck(at):
			up += 1
			check(absf(at.y) < 0.03, "somebody on the pier stands at %.2f" % at.y)
			continue
		check(absf(at.y - soil.height(at.x, at.z)) < 0.01 and at.y > some.SEA + 0.4, "somebody is at %v, and the sand at %.2f" % [at, soil.height(at.x, at.z)])
		check(not road.home.floor_at(at), "somebody is at home with us")
		for wall in road.walls.get(floori(at.x / 32), []):
			var q: Vector3 = at * wall[0]
			check(absf(q.x) > wall[1] or absf(q.z) > wall[2], "somebody is in a wall at %v" % at)
	check(up == on_pier, "%d on the pier" % up)


# A walker stops before somebody, may leave where they stand already, and passes beside them.
func _solid(g, people: Array):
	for one in people:
		var at: Vector3 = one.position
		check(some.blocked(at, g.WALKER) and some.blocked(at + Vector3(0.3, 0, 0), g.WALKER), "one walks through somebody at %v" % at)
		var out := range(12).any(func(i):
			var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12)
			return range(1, 25).all(func(k): return not some.blocked(at + way * k * 0.05, g.WALKER, at + way * (k - 1) * 0.05)))
		check(out, "one cannot leave from %v" % at)
	check(not some.blocked(Vector3(0, 0, 0), g.WALKER), "somebody is where nobody is")


func _bench(g, pier: Array):
	var taken := 0
	for row in pier:
		if not row.has("bench"): continue
		var v: float = row.bench[0]
		for end in [-1.0, 1.0]:
			var before: Vector3 = road.deck * Vector3(row.bench[1] * (road.BENCH_OFFSET - 0.85), 0, v + end * 0.61)
			var seat: Dictionary = road.seat_at(before)
			check(not seat.is_empty(), "no bench at %.0f" % v)
			var has: bool = everybody().any(func(one): return one.position.distance_to(seat.at) < 0.3)
			check(g.free_seat(before).is_empty() == has, "a seat at %.0f that %s" % [v, "is taken is free" if has else "is free is taken"])
			taken += int(has)
	check(taken >= pier.filter(func(row): return row.has("bench")).size(), "%d seats taken" % taken)


# A trip that was saved before they came goes on among them: on foot one can walk away, on a bench one sits alone, and one can get up beside a neighbour.
func _reload(g):
	g.save_base = "user://beachgoers-" + str(OS.get_process_id())
	g.capture = false
	g.driving = false
	# These two places lie among parasols and chairs, and so does everybody's own.
	var spots := [Vector3(-1383.18, -3.204, 186.09), Vector3(-1369.19, -3.004, 169.65)]
	for one in everybody():
		# Some sit on sand that is only looked at, below houses without a way down.
		if not road.on_deck(one.position) and absf(road.floor_y(one.position, road.project(one.position, 16500.0)) - one.position.y) < 0.3: spots.append(one.position)
	check(spots.size() > 40, "one can go to only %d of them" % spots.size())
	var moved := 0
	for at in spots:
		_night(g, at)
		check(g.save_trip(), "no trip saved")
		_noon(g, Vector3(0, 0, 0))
		check(_hours(g, 13.0) and g.load_trip(), "no trip loaded")
		moved += int(Vector2(g.feet.x - at.x, g.feet.z - at.z).length() > 0.01)
		check(not some.blocked(g.feet, g.WALKER) and Vector2(g.feet.x - at.x, g.feet.z - at.z).length() < 3.1, "a trip goes on at %v, for one saved at %v" % [g.feet, at])
		check(absf(g.feet.y - road.floor_y(g.feet, g.foot_s)) < 0.01, "a trip goes on %.2f m over the sand" % (g.feet.y - road.floor_y(g.feet, g.foot_s)))
		check(_walks(g), "one is caught at %v" % at)
	check(moved > spots.size() * 0.8, "only %d of %d had to step aside" % [moved, spots.size()])
	# Every seat on the pier that somebody has at noon.
	for one in everybody().filter(func(one): return road.on_deck(one.position)):
		var seat: Dictionary = road.seat_at(one.position)
		if seat.is_empty() or seat.at.distance_to(one.position) > 0.3: continue
		var here: Vector3 = seat.at
		var local: Vector3 = here * road.deck
		var from: Vector3 = road.deck * Vector3(signf(local.x) * (road.BENCH_OFFSET - 0.85), 0, local.z)
		_night(g, from)
		check(not g.free_seat(g.feet).is_empty(), "no seat at night at %v" % local)
		g.sit(g.free_seat(g.feet))
		check(g.save_trip(), "no trip saved on a bench")
		var all: int = _count(g)
		check(_hours(g, 13.0) and g.load_trip(), "no trip loaded on a bench")
		check(g.seated and some.count() == all - 1 and not some.taken(g.feet), "somebody sits on the player's lap at %v: %d of %d" % [local, some.count(), all])
		g.interact()
		check(not g.seated and not some.blocked(g.feet, g.WALKER) and _walks(g), "one cannot get up at %v" % local)
		# Later, and far from there, everything is as it was.
		_noon(g, Vector3(-1400, 0, 200))
		check(some.count() == all and one.visible, "somebody has lost their seat at %v for good" % local)
		# And beside whoever sits there, on the other half of the bench.
		var row := roundf((local.z - 6.0) / 20.0) * 20.0 + 6.0
		var beside: Vector3 = road.deck * Vector3(signf(local.x) * (road.BENCH_OFFSET - 0.85), 0, 2.0 * row - local.z)
		var other: Dictionary = g.free_seat(beside)
		if other.is_empty(): continue
		g.place_feet(beside)
		g.sit(other)
		scene.sync_world(0.016, true)
		check(some.count() == all, "a neighbour goes at %v" % local)
		g.interact()
		check(not g.seated and _walks(g), "one cannot get up beside somebody at %v" % local)
	DirAccess.remove_absolute(g.save_base + ".manual")
	_noon(g, Vector3(0, 0, 0))


func _night(g, at: Vector3):
	g.hour = 23.0
	g.place_feet(at)
	scene.sync_world(0.016, true)


func _noon(g, at: Vector3):
	g.hour = 13.0
	g.place_feet(at)
	scene.sync_world(0.016, true)


# How many there are at noon, without anybody making room.
func _count(g) -> int:
	return some.parties.reduce(func(n, party): return n + (party.visitors.people.size() if some.full(13.0) > party.from else 0), 0)


# The saved trip as one that was saved at another hour.
func _hours(g, hour: float) -> bool:
	var path: String = g.save_base + ".manual"
	var file := FileAccess.open(path, FileAccess.READ)
	var state: Dictionary = file.get_var(false)
	file.close()
	state.hour = hour
	file = FileAccess.open(path, FileAccess.WRITE)
	return file.store_var(state)


# Whether some way leads a metre and a half off.
func _walks(g) -> bool:
	var from: Vector3 = g.feet
	for i in 12:
		g.place_feet(from)
		g.yaw = i * TAU / 12
		for frame in 90:
			g.walk(1.0 / 30.0, 1.0, 0.0, false)
			if Vector2(g.feet.x - from.x, g.feet.z - from.z).length() > 1.5:
				g.place_feet(from)
				return true
	g.place_feet(from)
	return false
