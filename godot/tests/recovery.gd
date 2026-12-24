extends SceneTree
# The player's car shoves traffic aside, comes off every wall, and always has
# a way back: by itself, by assist or by a short fade.
const Game = preload("../malibu/game.gd")
const Flow = preload("../malibu/flow.gd")
const DT := 1.0 / 60
var g: Game
var route: Dictionary
var failed := false


func _initialize():
	call_deferred("test")


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func whole(label: String):
	check(g.car.position.is_finite() and is_finite(g.speed), label + ": not finite")
	check(not Flow.taken(g, g.car.transform), label + ": inside another car")
	for i in g.traffic.size():
		for j in i:
			if g.traffic[i].visible and g.traffic[j].visible:
				check(not Flow.overlaps(g.traffic[i].transform, g.traffic[j].transform), label + ": traffic overlaps")


func road(s: float, x: float, yaw: float):
	g.preset(3)
	g.station = s
	g.car.transform = g.road.pose(s, x, 1)
	g.car.rotation.y += yaw
	g.heading = g.car.rotation.y


func alone(count := 0):
	g.flow.density = 2
	for i in g.traffic.size():
		g.traffic[i].visible = i < count
		if i >= count:
			g.flow.actors[i].waiting = true
			g.flow.actors[i].s = route.end if g.station < (route.start + route.end) / 2 else route.start


func stand(slot: int, s: float, x: float, dir: int, v := 0.0):
	var a: Dictionary = g.flow.actors[slot]
	a.erase("shove")
	a.merge({"s": s, "lane": x, "goal": x, "dir": dir, "v": v, "twist": 0.0, "steering": 0.0, "waiting": false}, true)
	g.traffic[slot].visible = true
	g.traffic[slot].transform = Flow.pose(g, a)


# Traffic in the way, hit square, off centre, from behind and head on.
func bully():
	var kept := INF
	var alone_least := {}
	for pace: float in [6.0, 16.0, 34.0]:
		road(route.start + 2500, route.mainLane, 0.0)
		alone()
		g.speed = pace
		var least := pace
		for i in 180:
			g.step(DT, 1.0)
			least = minf(least, g.speed)
		alone_least[pace] = least
	for pace: float in [6.0, 16.0, 34.0]:
		for shift in [-1.2, 0.0, 0.9]:
			for dir in [1, -1]:
				road(route.start + 2500, route.mainLane, 0.0)
				alone(1)
				stand(0, g.station + 14, route.mainLane + shift, dir, 0.0 if dir > 0 else 9.0)
				g.flow.density = 0
				g.speed = pace
				var from: float = g.station
				var least := INF
				for i in 180:
					g.step(DT, 1.0)
					least = minf(least, g.speed)
					whole("ram at %d" % pace)
				kept = minf(kept, least / alone_least[pace])
				check(least > alone_least[pace] * 0.7, "%.1f instead of %.1f m/s, shift %.1f, way %d" % [least, alone_least[pace], shift, dir])
				check(g.station - from > pace * 2.0, "held up by a car")
	# Three nose to tail beside the rail.
	road(route.start + 2500, route.mainLane, 0.0)
	alone(3)
	for i in 3: stand(i, g.station + 12 + 5.0 * i, route.mainLane, 1)
	g.flow.density = 2
	g.speed = 20.0
	var from: float = g.station
	for i in 240:
		g.step(DT, 1.0)
		whole("a queue")
	check(g.station - from > 45, "stopped by a queue after %.0f m" % (g.station - from))
	# The cars that were hit collect themselves and drive on in their lane.
	for i in 1500: g.step(DT)
	for i in 3:
		var a: Dictionary = g.flow.actors[i]
		check(not a.has("shove") and a.v > 5 and a.lane * a.dir > 1.0 and absf(a.twist) < 0.05,
			"a car that was hit did not drive on: %s" % a)
	return kept


# Pedal down into walls, rails, posts and corners.
func walls(r: RandomNumberGenerator) -> int:
	var rescued := 0
	var n := -1
	while n < 149:
		var s := r.randf_range(route.start + 60, route.end - 60)
		if (n + 1) % 3 == 0: s = route.destinations.values()[(n + 1) % route.destinations.size()].s + r.randf_range(-20, 20)
		road(s, r.randf_range(-7.0, 7.0), r.randf_range(-PI, PI))
		if not g.road.body_clear(g.car.transform, s): continue
		n += 1
		alone()
		g.speed = r.randf_range(0, 25)
		var pedal := 1.0 if n % 4 else -1.0
		var turn := r.randf_range(-1, 1) if n % 2 else 0.0
		var far := 0.0
		var from := g.car.position
		var faded := false
		for i in 600:
			g.step(DT, pedal, turn if i < 200 else 0.0)
			check(g.road.body_clear(g.car.transform, g.station, g.car.transform), "wall run %d left the road" % n)
			faded = faded or g.recovery.closing
			far = maxf(far, from.distance_to(g.car.position))
		if faded: rescued += 1
		check(far > 12, "wall run %d stuck after %.1f m at %s" % [n, far, g.car.position])
	return rescued


# Steering itself out of the same places.
func assisted(r: RandomNumberGenerator) -> Array:
	var rescued := 0
	var slowest := 0
	var n := 0
	while n < 60:
		var s := r.randf_range(route.start + 300, route.end - 300)
		road(s, r.randf_range(-7.0, 7.0), r.randf_range(-PI, PI))
		if not g.road.body_clear(g.car.transform, s): continue
		alone(2 if n % 2 else 0)
		if n % 2:
			stand(0, s + 9, route.mainLane, 1)
			stand(1, s - 11, -route.mainLane, -1)
			if Flow.taken(g, g.car.transform): continue
			for i in 2: g.flow.actors[i].target = 0.0 if n % 4 == 1 else 18.0
		g.destination = ["pier", "shop"][n % 2]
		var goal: float = route.destinations[g.destination].s
		if absf(goal - s) < 150: continue
		var before := absf(goal - s)
		g.press(KEY_G)
		var faded := false
		var frames := 0
		for i in 3600:
			g.step(DT)
			frames = i
			faded = faded or g.recovery.closing
			check(g.assist, "assist gave up in run %d: %s" % [n, g.toast])
			if before - absf(goal - g.station) > 60: break
		slowest = maxi(slowest, frames)
		check(before - absf(goal - g.station) > 60, "assist run %d from %.1f never got going, x %.1f" % [n, s, (g.car.position * g.road.frame(g.station)).x])
		if faded: rescued += 1
		n += 1
	return [rescued, slowest]


# Taking the wheel, or asking for another gear or stop, ends the car's own plan.
func cancelled():
	for key in [KEY_G, KEY_X, KEY_T, KEY_F]:
		road(16800, 4.8, -PI / 2)
		alone()
		g.destination = "pier"
		g.press(KEY_G)
		for i in 400:
			g.step(DT)
			if g.recovery.active and g.recovery.back.ready and absf(g.speed) < 0.05: break
		check(g.recovery.active, "the car should be shuffling back")
		var from := g.car.position
		g.press(key)
		for i in 180: g.step(DT)
		check(not g.recovery.active and from.distance_to(g.car.position) < 0.3,
			"key %d left the car driving %.1f m by itself" % [key, from.distance_to(g.car.position)])
	# Another stop at once makes another plan.
	road(16800, 4.8, -PI / 2)
	alone()
	g.destination = "point"
	g.press(KEY_G)
	for i in 400:
		g.step(DT)
		if g.recovery.active and g.recovery.back.ready: break
	g.press(KEY_T)
	g.press(KEY_G)
	check(g.assist and not g.recovery.active, "the old plan outlived its destination")


# Nothing begun behind the closing veil may outlive the move.
func between():
	for key in [KEY_F, KEY_E, KEY_SPACE]:
		for spot in [4, 1]:
			g.preset(spot)
			if g.driving:
				g.press(KEY_F)
				for i in 480: g.step(DT)
			else:
				g.press(KEY_R)
				for i in 60: g.step(DT)
			check(not g.driving and not g.boarding, "on foot by the car")
			g.order = "paid"
			var from := g.car.position
			g.press(KEY_R)
			g.press(key)
			for i in 60: g.step(DT)
			check(not g.boarding and g.pickup_time == 0 and not g.driving, "key %d worked behind the veil" % key)
			check(from.distance_to(g.car.position) < 0.01 and g.clear_foot(g.feet), "a reset on foot moved the car")


# A car knocked toward the pier's signpost must not drive on through it.
func posted():
	road(17682, 4.1, 0.0)
	alone(1)
	stand(0, 17688, route.mainLane, 1)
	g.speed = 12.0
	var deepest := 0.0
	for i in 1500:
		g.step(DT, 1.0 if i < 90 else 0.0, 0.0, i > 120)
		for post in g.road.posts: deepest = minf(deepest, g.road.post_gap(g.traffic[0].transform, post))
	check(deepest > -0.02, "a shoved car stood %.2f m deep in a post" % -deepest)
	freed("a car by the post")


# Hit cars have to be back on their way while the player looks on.
func freed(label: String):
	for i in 3600:
		g.step(DT, 0.0, 0.0, true)
		whole(label)
		var a: Dictionary = g.flow.actors[0]
		if not a.has("shove") and not a.get("loose", false) and a.v > 3: return
	check(false, label + " never drove on: %s" % g.flow.actors[0])


# Knocked into the pier's own bay, with more traffic coming.
func in_the_bay():
	for assist in [false, true]:
		road(17708, -4.1, PI)
		alone(1)
		stand(0, 17702, -route.mainLane, -1)
		g.destination = "pier"
		g.speed = 12.0
		for i in 180: g.step(DT, 1.0 if i < 90 else 0.0, 0.0, i > 120)
		if not assist:
			freed("a car in the bay")
			continue
		g.press(KEY_G)
		var fades := 0
		var dark := false
		for i in 7200:
			g.step(DT)
			whole("the bay")
			if g.recovery.closing and not dark: fades += 1
			dark = g.recovery.closing
			if not g.assist: break
		var x := (g.car.position * g.road.frame(g.station)).x
		check(not g.assist and absf(x - route.destinations.pier.x) < 1.5 and fades < 3,
			"the taken bay: x %.1f, %d fades, assist %s" % [x, fades, g.assist])


# Two in a row, the first still rolling, and someone standing beyond them.
func bystander():
	road(route.start + 2500, 0.0, 0.0)
	alone(2)
	var s: float = g.station + 30.0
	stand(0, s, route.mainLane, 1)
	stand(1, s + 5.6, route.mainLane, 1)
	g.driving = false
	g.feet = g.road.pose(s + 5.6 + 2.8, route.mainLane, 1).origin
	g.place_feet(g.feet)
	g.flow.actors[0].shove = {"velocity": -g.traffic[0].transform.basis.z * 9.0, "spin": 0.0, "rest": 0.0}
	for i in 240:
		g.step(DT)
		for j in 2: check(not Flow.contains(g.traffic[j].transform, g.contact), "a shoved car stands on the player")


# Reset beside the stop, with a car in the lane: a real arrival or none.
func beside_the_stop():
	for start: float in [17687.0, 17692.0]:
		road(start, route.mainLane, 0.0)
		alone(1)
		stand(0, start + 6.5, route.mainLane, 1)
		g.flow.actors[0].target = 0.0
		g.destination = "pier"
		g.press(KEY_G)
		g.press(KEY_R)
		for i in 50: g.step(DT)
		check(g.assist and route.destinations.pier.s - g.station > 50, "put down too near the stop to reach it")
		for i in 3600:
			g.step(DT)
			if not g.assist: break
		var x := (g.car.position * g.road.frame(g.station)).x
		check(not g.assist and absf(x - route.destinations.pier.x) < 1.0, "arrived %.1f m across the road" % x)
	# Every stop from both sides, from the wrong place just before it.
	for id in route.destinations:
		var stop: Dictionary = route.destinations[id]
		for way in [1, -1]:
			for x: float in [0.0, route.mainLane * way]:
				road(stop.s - 4.0 * way, x, 0.0 if way > 0 else PI)
				alone()
				g.destination = id
				g.press(KEY_G)
				var fades := 0
				var dark := false
				for i in 7200:
					g.step(DT)
					if g.recovery.closing and not dark: fades += 1
					dark = g.recovery.closing
					if not g.assist: break
				var at := (g.car.position * g.road.frame(g.station)).x
				var place: float = stop.x if absf(stop.x) > route.mainLane else signf(at) * route.mainLane
				check(not g.assist and absf(at - place) < 1.0 and fades < 3 and absf(g.station - stop.s) < 6,
					"%s from %d at %.1f: stopped at %.1f, %.1f m along, %d fades" % [id, way, x, at, g.station - stop.s, fades])


func reset():
	for n in 40:
		road(route.start + 200 + n * 60, 0.0, n)
		if n % 2:
			# The whole lane is taken.
			for i in g.traffic.size(): stand(i, g.station - 30 + 5 * i, route.mainLane, 1)
		if n % 5 == 0: g.battery = 0.0
		if n % 3 == 0: g.car.transform = g.road.pose(g.station, 7.6, 1)
		g.press(KEY_R)
		for i in 50: g.step(DT)
		whole("reset %d" % n)
		check(g.recovery.veil < 0.2 and g.battery > 0, "reset %d did not finish" % n)
		var x := absf((g.car.position * g.road.frame(g.station)).x)
		check(absf(x - route.mainLane) < 0.05 and g.road.body_clear(g.car.transform, g.station), "reset %d is not in a lane" % n)
	# On foot, inside a wall, on the pier or in a chair.
	for spot in [1, 2, 4, 5, 6]:
		g.preset(spot)
		if g.driving: continue
		g.seated = spot == 4
		g.press(KEY_R)
		for i in 50: g.step(DT)
		check(not g.seated and g.clear_foot(g.feet) and g.feet.distance_to(g.car.position) < 6, "no way back to the car from %d" % spot)
	# Losing a moment of the fade to a loaded trip must not leave it dark.
	g.preset(3)
	g.press(KEY_R)
	g.step(DT)
	g.preset(1)
	check(g.recovery.veil == 0, "a new trip starts in the dark")


func test():
	g = Game.new()
	g.autosave = false
	root.add_child(g)
	route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	g.setup(route)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var only := OS.get_environment("ONLY")
	var t := Time.get_ticks_msec()
	if only in ["", "bully"]: print("Ramming keeps at least ", snappedf(bully(), 0.01), " of the speed")
	if only in ["", "reset"]: reset()
	if only in ["", "stops"]:
		cancelled()
		between()
		posted()
		in_the_bay()
		bystander()
		beside_the_stop()
	if only in ["", "walls"]: print("Off the walls with ", walls(r), " fades")
	if only in ["", "assisted"]:
		var out := assisted(r)
		print("Assist found its way, ", out[0], " fades, longest ", snappedf(out[1] * DT, 0.1), " s")
	if not failed: print("Shoving, scraping, way back and reset passed in ", (Time.get_ticks_msec() - t) / 1000, " s")
	quit(1 if failed else 0)
