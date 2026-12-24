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
	_solid(people)
	_bench(g, pier)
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
func _solid(people: Array):
	for one in people:
		var at: Vector3 = one.position
		check(some.blocked(at, 0.25) and some.blocked(at + Vector3(0.3, 0, 0), 0.25), "one walks through somebody at %v" % at)
		var out := range(12).any(func(i):
			var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12)
			return range(1, 25).all(func(k): return not some.blocked(at + way * k * 0.05, 0.25, at + way * (k - 1) * 0.05)))
		check(out, "one cannot leave from %v" % at)
	check(not some.blocked(Vector3(0, 0, 0), 0.25), "somebody is where nobody is")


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
