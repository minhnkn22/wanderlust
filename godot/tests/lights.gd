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
	_reds()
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
				if lamp == "red" and was >= 0.0 and gap < 0.0: ran += 1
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


# Amber and red from every distance, dry and wet, at 45 and at 85, for the others and for the car that drives itself: nobody is over the line after it.
func _reds():
	var crossing: Dictionary = g.lights.crossings[1]
	var clock = g.lights.clocks[crossing.id]
	var ran := []
	var stood := 0
	for wet in [0.0, 1.0]:
		for speed in [20.0, 24.6, 38.0]:
			for now in ["amber", "red"]:
				for from in range(20, 301, 20):
					# At red only who can still stop, as they see it from far off.
					if now == "red" and speed * speed / (2.0 * from) > 3.0: continue
					for who in ["others", "assist"]:
						if who == "others" and speed > 30.0: continue
						g.preset(3)
						g.rain = wet
						g.flow.density = 2 if who == "others" else 0
						g.flow.reset(g)
						for a in g.flow.actors: g.traffic[a.slot].visible = false
						var s: float = crossing.stops[0] - 2.4 - from
						var a: Dictionary = g.flow.actors[0]
						if who == "others":
							g.assist = false
							g.station = s - 80.0
							g.car.transform = road.pose(g.station, road.kerb - 1.3)
							a.merge({"s": s, "v": speed, "target": speed, "dir": 1, "lane": g.route.mainLane, "goal": g.route.mainLane}, true)
							g.traffic[0].visible = true
							g.traffic[0].transform = g.flow.pose(g, a)
						else:
							g.cruise_mph = speed / g.route.mph
							g.station = s
							g.car.transform = road.pose(s, g.route.mainLane)
							g.heading = g.car.rotation.y
							g.driving = true
							g.assist = false
							g.destination = "pier"
							g.pilot()
							g.rejoining = false
							g.speed = speed
						clock.restore([now if now == "amber" else "clear", 0.0, false])
						var before := -float(from)
						for i in 60 * 25:
							if who == "others":
								g.lights.step(DT)
								g.flow.update(g, DT)
							else: g.step(DT)
							var past: float = (a.s if who == "others" else g.station) + 2.4 - crossing.stops[0]
							if before < 0.0 and past >= 0.0:
								if g.lights.lamp(crossing.id) == "red": ran.append("%s %.0f m/s wet %.0f %s at %d m, %.1f s into %s" % [who, speed, wet, now, from, clock.since, clock.now])
								break
							before = past
						if before < 0.0: stood += 1
	# Asked for far more than that, it comes to a light at a pace from which it can still stop.
	for wet in [0.0, 1.0]:
		for mph in [90.0, 110.0, 155.0]:
			for from in range(60, 341, 40):
				g.preset(3)
				g.rain = wet
				g.flow.density = 0
				g.flow.place(g)
				g.cruise_mph = mph
				g.station = crossing.stops[0] - 700.0
				g.car.transform = road.pose(g.station, g.route.mainLane)
				g.heading = g.car.rotation.y
				g.driving = true
				g.assist = false
				g.destination = "pier"
				g.pilot()
				g.rejoining = false
				g.speed = 40.0
				for row in g.lights.clocks: g.lights.clocks[row].restore(["green", 20.0, false])
				for i in 60 * 60:
					g.step(DT)
					var gap: float = crossing.stops[0] - g.station - 2.4
					if gap < from and clock.now == "green": clock.call_()
					if gap < 0.0 and clock.lamp() == "red": ran.append("%d mph wet %.0f at %d m, %.1f m/s" % [mph, wet, from, g.speed])
					if gap < 0.0 or g.speed < 0.05: break
	clock.restore(["green", 20.0, false])
	var fast := {"s": crossing.stops[0] - 150.0, "v": 69.0, "dir": 1, "lane": g.route.mainLane, "player": true}
	check(g.lights.cap(fast, 0.0) < 40.0 and g.lights.cap(fast.merged({"player": false}, true), 0.0) == INF, "it comes to a light as fast as it likes")
	check(ran.is_empty() and stood > 60, "over the line at red: %s, %d stood" % [ran, stood])
	g.rain = 0.0
	g.cruise_mph = 45.0
	# From rest on the shoulder, eight metres before the line, while people walk.
	g.preset(3)
	g.flow.density = 0
	g.flow.place(g)
	g.station = crossing.stops[0] - 8.0
	g.car.transform = road.pose(g.station, road.kerb - 1.3)
	g.heading = g.car.rotation.y
	g.driving = true
	g.assist = false
	g.speed = 0.0
	g.destination = "pier"
	g.pilot()
	clock.restore(["walk", 0.0, false])
	for i in 60 * 70:
		g.step(DT)
		if g.lights.lamp(crossing.id) == "red": check(g.station + 2.4 < crossing.stops[0] + 0.3, "off the shoulder and over the line at red")
	check(g.station > crossing.s + 30.0, "and never goes on")
	clock.restore(["green", 20.0, false])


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
	var marks: Array = g.offers()
	check(marks.filter(func(row): return row.near == 1.0).size() == 1 and marks.size() < 3, "%d marks at the button" % marks.size())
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
			for i in state.actors.size(): state.actors[i].target = 18.0 + (i * 7) % 11
			file.close()
			file = FileAccess.open(path, FileAccess.WRITE)
			file.store_var(state)
			file.close()
		g.cruise_mph = 30.0
		check(g.load_trip("speed") and g.cruise_mph == row[2], "a trip with %d comes back with %d" % [row[0], g.cruise_mph])
		check(g.flow.actors.all(func(a): return a.target / g.route.mph < 56.0), "the others drive as fast as they did")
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
	for id in made.folk._places:
		for side in 2: check([0.0, 0.8, -0.8, 1.3, -1.3].filter(func(lane): return not made.folk._open(made.folk._places[id], side, lane, true).is_empty() and not made.folk._open(made.folk._places[id], 1 - side, lane, false).is_empty()).size() >= 2, "hardly anybody gets over from side %d at %s" % [side, id])
	made.folk.profile.every = 12.0
	var eye := Camera3D.new()
	root.add_child(eye)
	_in_the_way(made.folk, eye)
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
				if i % 5 == 0: check(not road.blocked(one.body.at(), 0.2, crossing.s), "%s is in a mast or a wall at %s" % [one.who, crossing.id])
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


# One of them on the way over at that crossing, after so many seconds of "walk".
func _walker(folk, eye: Camera3D, id: String, lane: float, after: float) -> Dictionary:
	var place: Dictionary = folk._places[id]
	eye.look_at_from_position(place.middle + Vector3.UP * 3.0, place.middle + Vector3(0, 3, 30))
	folk.clear()
	place.awake = true
	place.next = 1e9
	folk.others = PackedVector3Array()
	var fits := func(who): return who.side == 0 and who.lane == lane
	for i in 200:
		if folk.people.any(fits): break
		if folk.people.size() > 2: folk.clear()
		folk._come(place, eye, true)
	for other in folk.people: if not fits.call(other): folk._away(other)
	folk.people.assign(folk.people.filter(fits))
	place.awake = true
	var one: Dictionary = folk.people[0]
	for i in 60 * 60: if one.doing == "come": folk._live(one, DT, eye)
	g.lights.clocks[id].restore(["walk", 0.0, false])
	one.delay = 0.3
	for i in roundi(after / DT): _both(folk, eye)
	return one


func _both(folk, eye: Camera3D):
	g.lights.step(DT)
	g.flow.update(g, DT)
	folk.step(DT, eye, 1.0)


# A car that stood beyond its line, one that parks across the stripes, and a player on foot in the middle of the road.
func _in_the_way(folk, eye: Camera3D):
	var id := "16983"
	var crossing: Dictionary = g.lights.crossings[3]
	folk.cars = func(one): return g.lights.cars(g, one)
	g.assist = false
	g.driving = true
	g.speed = 0.0
	var away := func():
		g.station = crossing.s + 90.0
		g.car.transform = road.pose(g.station, road.kerb - 1.3)
		g.flow.density = 2
		g.flow.reset(g)
		for a in g.flow.actors: g.traffic[a.slot].visible = false
	# It stands with its nose a metre before the stripes and sets off when they are nearly there.
	for after in [2.0, 3.5, 5.0]:
		away.call()
		var one := _walker(folk, eye, id, 0.0, after)
		check(one.doing == "cross", "nobody crosses after %.1f s" % after)
		var a: Dictionary = g.flow.actors[0]
		a.merge({"s": crossing.s - 3.4, "v": 0.0, "dir": 1, "lane": g.route.mainLane, "goal": g.route.mainLane}, true)
		g.traffic[0].visible = true
		g.traffic[0].transform = g.flow.pose(g, a)
		var hits := 0
		for i in 60 * 40:
			_both(folk, eye)
			hits += int(folk.under(g.traffic[0].transform, Vector2(0.95, 2.35)))
		check(hits == 0 and a.s > crossing.s + 40.0 and folk.on(id).is_empty(), "off from beyond the line after %.1f s: %d frames in somebody, car %.0f m on" % [after, hits, a.s - crossing.s])
	# The player parks across the way while somebody is on it. They go back, and the light changes for everybody else.
	away.call()
	_walker(folk, eye, id, 0.0, 4.0)
	g.station = crossing.s
	g.car.transform = road.pose(crossing.s, -g.route.mainLane, -1)
	var green := 0.0
	for i in 60 * 95:
		_both(folk, eye)
		if g.lights.lamp(id) == "green": green += DT
		check(g.lights.lamp(id) == "red" or folk.on(id).is_empty(), "green while somebody is on the road")
	check(green > 25.0 and folk.on(id).is_empty(), "a parked car holds the road for ever, green for %.0f s" % green)
	# By hand and with the foot down: the car stops at them, and backs off again.
	away.call()
	var hit := _walker(folk, eye, id, 0.0, 6.0)
	hit.body.halt()
	var spot: Vector3 = hit.body.at() * road.frame(crossing.s)
	g.flow.density = 0
	g.station = crossing.s - 14.0
	g.car.transform = road.pose(g.station, spot.x)
	g.heading = g.car.rotation.y
	g.gear = "D"
	for i in 60 * 4:
		g.drive(DT, 1.0, 0.0, false, 100.0)
		check(not folk.under(g.car.transform, Vector2(1.0, 2.38)), "the player drives into somebody")
	check(g.station > crossing.s - 6.0 and g.speed < 1.0, "%.1f m before the way over at %.1f m/s" % [crossing.s - g.station, g.speed])
	g.speed = 0.0
	g.drive(DT, -1.0, 0.0, false, 100.0)
	var stood: float = g.station
	for i in 60 * 2: g.drive(DT, -1.0, 0.0, false, 100.0)
	check(g.station < stood - 0.5, "it cannot back off")
	g.speed = 0.0
	# Nobody walks through the player, and they get over all the same.
	away.call()
	var one := _walker(folk, eye, id, 0.0, 1.0)
	var at: Vector3 = folk._places[id].middle
	folk.others = PackedVector3Array([at])
	var near := INF
	for i in 60 * 45:
		_both(folk, eye)
		near = minf(near, Vector2(one.body.at().x - at.x, one.body.at().z - at.z).length())
	check(near > 0.45 and folk.on(id).is_empty() and one.side == 0, "%.2f m from the player, %s" % [near, one.doing])
	# The same just before the kerb over there. They do not turn to and fro in the road and keep everybody at red.
	for seed in 4:
		away.call()
		folk._dice.seed = seed
		one = _walker(folk, eye, id, 0.0, 1.0)
		folk.others = PackedVector3Array([folk._places[id].sides[1].wait - folk._over(folk._places[id], 0) * 0.3])
		for i in 60 * 45: _both(folk, eye)
		check(folk.on(id).is_empty(), "still on the road, and the player stands at the kerb")
	folk.others = PackedVector3Array()
	# The crossing at 16164 lies aslant. Whoever goes there walks into no car that stands on it, wherever.
	var aslant: Dictionary = g.lights.crossings[1]
	for lane in [0.0, -0.8]:
		for off in [-6.0, -4.16, -2.0, 0.0, 2.5, 5.0]:
			for u in [11.15, 3.8, -7.3]:
				away.call()
				one = _walker(folk, eye, aslant.id, lane, 0.0)
				g.station = aslant.s + off
				g.car.transform = road.pose(g.station, u)
				for i in 60 * 24:
					_both(folk, eye)
					check(not folk.under(g.car.transform, Vector2(0.85, 2.2)), "in the player's car at %.1f, %.1f" % [off, u])
	# A car that stands before somebody and is run into from behind is not pushed through them.
	away.call()
	one = _walker(folk, eye, id, 0.0, 6.0)
	one.body.halt()
	var by: Vector3 = one.body.at() * road.frame(crossing.s)
	var stands: Dictionary = g.flow.actors[0]
	stands.merge({"s": crossing.s - by.z - 2.7, "v": 0.0, "dir": 1, "lane": by.x, "goal": by.x}, true)
	g.traffic[0].visible = true
	g.traffic[0].transform = g.flow.pose(g, stands)
	var rear: Transform3D = g.traffic[0].transform.translated_local(Vector3(0, 0, 4.6))
	g.flow.shove(g, 0, rear, -rear.basis.z, 14.0)
	for i in 60 * 5:
		check(not folk.under(g.traffic[0].transform, Vector2(0.95, 2.35)), "pushed into somebody")
		g.flow.update(g, DT)
	folk.clear()
