extends SceneTree
# The highway's traffic lights: cars stop for red and go on, the assisted driver too, somebody on foot presses a button and gets over, and people cross without anybody driving at them.
const Game = preload("res://game.gd")
const Signals = preload("res://signals.gd")
const DT := 1.0 / 60.0
var g: Game
var road
var failed := false


class Bare:
	var landscape = null


func _initialize():
	run.call_deferred()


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
	_masts()
	_traffic()
	_assisted()
	_on_foot()
	_old_trip()
	await _folk()
	if not failed: print("LIGHTS OK, %d crossings, %d lamps" % [g.lights.crossings.size(), g.lights.data.lamps.size()])
	quit(1 if failed else 0)


func _masts():
	check(g.lights.crossings.size() == 6 and g.lights.clocks.size() == 5, "%d crossings" % g.lights.crossings.size())
	check(road.posts.size() == g.lights.data.masts.size() + g.lights.data.lamps.size(), "%d posts" % road.posts.size())
	for row in g.lights.data.masts + g.lights.data.lamps:
		var at: Transform3D = g.lights.foot(row)
		var here: Transform3D = road.frame(row.s)
		check(absf((at.origin * here).x) > road.kerb + 0.4, "a mast in the road at %.0f" % row.s)
		# The arm over the road, and those whom it is for on its own side of it.
		check((-at.basis.z).dot(here.basis.x) * row.side < -0.99 and at.basis.x.dot(-here.basis.z) * row.side > 0.99 and at.basis.determinant() > 0.99, "a mast looks the wrong way at %.0f" % row.s)
		var foot := at.origin
		check(road.blocked(foot, 0.245, row.s), "one walks through the post at %.0f" % row.s)
	for crossing in g.lights.crossings:
		var pressed: Array = g.lights.buttons.filter(func(row): return row[0] == crossing.id)
		check(pressed.size() == 2, "%d buttons at %s" % [pressed.size(), crossing.id])
		for side in crossing.sides:
			var wait: Vector3 = road.pose(side[0], side[1]).origin
			check(not road.blocked(wait, 0.245, side[0]), "nobody can wait at %s" % crossing.id)
			check(pressed.any(func(row): return row[1].distance_to(wait) < 5.0), "the button of %s is far off" % crossing.id)
		# Somebody can get to each.
		for row in pressed:
			var free := range(16).any(func(i):
				var spot: Vector3 = row[1] + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16) * 0.9
				return not road.blocked(spot, 0.245, crossing.s) and g.lights.button(spot) == crossing.id)
			check(free, "one cannot reach a button of " + crossing.id)
		for k in 2:
			var dir := 1 if k == 0 else -1
			check((crossing.s - crossing.stops[k]) * dir > 1.8, "the line of %s lies behind its stripes" % crossing.id)


# The player's car stands aside, and somebody presses.
func _traffic():
	g.preset(3)
	g.flow.density = 2
	var crossing: Dictionary = g.lights.crossings[3]
	g.station = crossing.s - 70.0
	g.car.transform = road.pose(g.station, road.kerb - 1.3)
	g.driving = true
	g.assist = false
	g.flow.reset(g)
	for a in g.flow.actors: check(a.target / g.route.mph > 42.0 and a.target / g.route.mph < 56.0, "somebody wants to drive %.0f" % (a.target / g.route.mph))
	var stood := {}
	var ran := 0
	var hard := 0.0
	var went := {}
	for turn in 6:
		g.lights.press(crossing.id)
		for i in 60 * 60:
			var before: Array = g.flow.actors.map(func(a): return [a.s, a.v])
			g.lights.step(DT)
			g.flow.update(g, DT)
			var lamp: String = g.lights.lamp(crossing.id)
			for k in g.flow.actors.size():
				var a: Dictionary = g.flow.actors[k]
				var line: float = crossing.stops[0 if a.dir > 0 else 1]
				var gap: float = (line - a.s) * a.dir - 2.4
				var was: float = (line - before[k][0]) * a.dir - 2.4
				if absf(gap) < 100.0: hard = maxf(hard, (before[k][1] - a.v) / DT)
				if lamp == "red" and was >= 0.0 and gap < 0.0 and g.lights.clocks[crossing.id].since > 1.0: ran += 1
				if lamp == "red" and absf(gap) < 3.0 and a.v < 0.05: stood[k] = gap
				if lamp == "green" and stood.has(k) and gap < -6.0: went[k] = true
	check(ran == 0, "%d drove on at red" % ran)
	check(stood.size() > 2 and went.size() >= stood.size() - 1, "%d stood at the line and %d went on" % [stood.size(), went.size()])
	for k in stood: check(stood[k] > 0.2 and stood[k] < 2.2, "one stands %.1f m before the line" % stood[k])
	check(hard < 6.6, "somebody brakes with %.1f m/s²" % hard)


func _assisted():
	g.preset(3)
	g.flow.density = 0
	g.flow.place(g)
	check(g.cruise_mph == 45.0, "it drives %d" % g.cruise_mph)
	var crossing: Dictionary = g.lights.crossings[1]
	g.station = crossing.s - 260.0
	g.car.transform = road.pose(g.station, g.route.mainLane)
	g.heading = g.car.rotation.y
	g.driving = true
	g.destination = "pier"
	g.assist = false
	g.speed = 0.0
	g.pilot()
	var most := 0.0
	var waited := 0.0
	var at := INF
	for i in 60 * 80:
		if absf(crossing.s - g.station) < 150.0 and waited == 0.0 and g.lights.clocks[crossing.id].now == "green": g.lights.press(crossing.id)
		g.step(DT)
		most = maxf(most, g.speed)
		if g.speed < 0.05 and i > 120:
			waited += DT
			at = crossing.stops[0] - g.station - 2.4
	check(waited > 8.0 and at > 0.2 and at < 2.2, "the assisted driver stood %.0f s, %.1f m before the line" % [waited, at])
	check(g.station > crossing.s + 60.0 and g.assist, "and did not go on")
	check(most / g.route.mph > 40.0 and most / g.route.mph < 45.5, "it drove %.0f mph" % (most / g.route.mph))


func _on_foot():
	var crossing: Dictionary = g.lights.crossings[5]
	g.assist = false
	g.speed = 0.0
	g.driving = false
	var press: Array = g.lights.buttons.filter(func(row): return row[0] == crossing.id)[0]
	for i in 16:
		var spot: Vector3 = press[1] + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16) * 0.9
		if not road.blocked(spot, 0.245, crossing.s):
			g.place_feet(spot)
			break
	check(g.interaction() == "cross" and g.hud.prompt(g, "cross") != "", "nothing to press: " + g.interaction())
	check(g.offers().any(func(row): return row.near == 1.0), "no mark at the button")
	for i in 60 * 40: g.lights.step(DT)
	check(g.lights.shows(crossing.id)[0] == "wait", "it lets people over unasked")
	g.interact()
	var seen := []
	for i in 60 * 70:
		g.lights.step(DT)
		if not g.lights.shows(crossing.id)[0] in seen: seen.append(g.lights.shows(crossing.id)[0])
	check(seen == ["wait", "walk", "hurry"], "it showed %s" % [seen])
	# Where nothing but a warning hangs, drivers stop as well.
	g.lights.press("16605")
	check(g.lights.lamp("16605") == "red" and g.lights.blinking("16605"), "nothing blinks")
	for i in 60 * 30: g.lights.step(DT)
	check(g.lights.lamp("16605") == "green" and not g.lights.blinking("16605"), "it blinks for ever")


# Trips from before drove 85 by themselves. Whoever chose another speed keeps it.
func _old_trip():
	for row in [[85.0, false, 45.0], [60.0, false, 60.0], [85.0, true, 85.0]]:
		g.cruise_mph = row[0]
		check(g.save_trip("speed"), "no trip kept")
		if not row[1]:
			var path := g.save_base + ".speed"
			var file := FileAccess.open(path, FileAccess.READ)
			var state: Dictionary = file.get_var()
			state.erase("lights")
			file.close()
			file = FileAccess.open(path, FileAccess.WRITE)
			file.store_var(state)
			file.close()
		g.cruise_mph = 30.0
		check(g.load_trip("speed") and g.cruise_mph == row[2], "a trip with %d comes back with %d" % [row[0], g.cruise_mph])
	DirAccess.remove_absolute(g.save_base + ".speed")
	g.cruise_mph = 45.0


# Some minutes at the pier with traffic: people come, press, cross and go, and no car touches one.
func _folk():
	var made := Signals.new()
	root.add_child(made)
	made.setup(Bare.new(), road, g.lights, true)
	check(made.folk != null and made.folk._places.size() == 6, "people at %d crossings" % (made.folk._places.size() if made.folk else 0))
	if made.folk == null: return
	for id in made.folk._places:
		for side in made.folk._places[id].sides:
			for way in side.ways: for i in way.size() - 1:
				var long: float = way[i].distance_to(way[i + 1])
				for k in int(long / 0.4): check(not road.blocked(way[i].lerp(way[i + 1], k * 0.4 / long), 0.3, 0.0), "a way at %s goes through something" % id)
	made.folk.profile.every = 12.0
	var eye := Camera3D.new()
	root.add_child(eye)
	g.flow.density = 2
	g.hour = 12.0
	for id in [5, 2]:
		var crossing: Dictionary = g.lights.crossings[id]
		g.station = crossing.s - 60.0
		g.car.transform = road.pose(g.station, road.kerb - 1.3)
		g.driving = true
		g.flow.reset(g)
		var here: Transform3D = road.frame(crossing.s)
		eye.look_at_from_position(here * Vector3(-13, 2, 30), here * Vector3(-13, 2, 90))
		made.folk.clear()
		made.folk.cars = func(one): return g.lights.cars(g, one)
		var crossed := {}
		var hits := 0
		var trips := 0
		var most := 0
		for i in 30 * 300:
			g.lights.step(1 / 30.0)
			g.flow.update(g, 1 / 30.0)
			made.folk.step(1 / 30.0, eye, 1.0)
			most = maxi(most, made.folk.people.size())
			for one in made.folk.people:
				if one.doing == "cross" and not crossed.has(one.who): trips += 1
				if one.doing == "cross": crossed[one.who] = true
				else: crossed.erase(one.who)
			for k in g.traffic.size():
				if g.traffic[k].visible and made.folk.under(g.traffic[k].transform, Vector2(0.95, 2.4)): hits += 1
		check(trips >= 4 and hits == 0 and most <= 3, "at %s %d crossed, %d frames under a car, %d at once" % [crossing.id, trips, hits, most])
		print("  %s: %d crossed in five minutes" % [crossing.id, trips])
	# The player's car stops at somebody and does not go through them.
	var one: Dictionary = made.folk.people[0]
	var at: Vector3 = one.body.at()
	check(made.folk.under(Transform3D(Basis(), at), Vector2(1, 2.4)) and made.folk.blocked(at + Vector3(0.3, 0, 0), 0.245) and not made.folk.blocked(at + Vector3(0.3, 0, 0), 0.245, at + Vector3(0.1, 0, 0)), "one walks through people, or gets stuck in them")
	made.free()
	eye.free()
	await process_frame
