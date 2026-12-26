extends SceneTree
# Use a staged test project. No application save paths.
const Game = preload("../malibu/game.gd")
const DT := 1.0 / 60
var g: Game
var route: Dictionary
var failed := false
var base := "user://test-flow-" + str(OS.get_process_id())


func _initialize():
	call_deferred("test")


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func start(dir: int, speed: float, wet: float, passing := false):
	g.preset(3)
	g.station = lerpf(route.start, route.end, 0.3 if dir > 0 else 0.7)
	g.car.transform = g.road.pose(g.station, dir * (route.passingLane if passing else route.mainLane), dir)
	g.heading = g.car.rotation.y
	g.speed = speed
	g.rain = wet
	g.cruise_mph = 85.0
	g.destination = "pier" if dir > 0 else "shop"
	g.flow.density = 2
	for node in g.traffic:
		node.visible = false


func actor(slot: int, dir: int, gap: float, speed: float, passing := false) -> Dictionary:
	var a: Dictionary = g.flow.actors[slot]
	a.dir = dir
	a.s = g.station + gap * dir
	a.v = speed
	a.target = speed
	a.lane = dir * (route.passingLane if passing else route.mainLane)
	a.goal = a.lane
	g.traffic[slot].transform = g.road.pose(a.s, a.lane, dir)
	g.traffic[slot].visible = true
	return a


func compare():
	var vectors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic.json"))
	var worst := 0.0
	var minimum := INF
	var count := 0
	# The browser's lanes, which lie closer together.
	var own := [route.mainLane, route.passingLane]
	route.mainLane = vectors.lanes[0]
	route.passingLane = vectors.lanes[1]
	for run in vectors.runs:
		var dir := int(run.sign)
		start(dir, 16, run.wet)
		var origin := g.station
		var rear := actor(0, dir, -147, 31)
		var signals := []
		for f in run.frames:
			g.station = origin + f[0]
			g.car.transform = g.road.pose(g.station, dir * route.mainLane, dir)
			g.flow.update(g, vectors.dt)
			var actual := [rear.s - origin, rear.v, rear.lane * dir, rear.goal * dir, rear.blink, rear.steering, rear.cap]
			for i in actual.size():
				worst = maxf(worst, absf(actual[i] - f[i + 1]))
			if rear.blink and not signals.has(rear.blink):
				signals.append(rear.blink)
			if absf(rear.lane - dir * route.mainLane) < 2.06:
				minimum = minf(minimum, absf(rear.s - g.station))
			check(not g.Flow.overlaps(g.traffic[0].transform, g.car.transform), "manual pass contact")
			count += 1
		check(signals == [-1, 1] and rear.blink == 0, "manual pass signals")
		check(rear.lane == dir * route.mainLane and (rear.s - g.station) * dir > 80, "manual pass return")
	route.mainLane = own[0]
	route.passingLane = own[1]
	print(count, " traffic comparisons · worst error ", worst, " · minimum shared lane gap ", minimum)
	check(count == 4000 and worst < 0.0001 and minimum > 15, "production pass mismatch")


# At the pace that the road is posted for, and at one that the player asks for.
func assisted(dir: int, wet: float, mph := 85.0, slow := 16.0):
	start(dir, mph * 0.3765, wet)
	g.cruise_mph = mph
	var lead := actor(0, dir, 95, slow)
	g.pilot()
	var signals := []
	var inside := false
	var minimum := INF
	for i in 1200 if mph > 60 else 2400:
		var pos := g.car.position
		g.step(DT)
		var driver: Dictionary = g.flow.driver
		var x: float = (g.car.position * g.road.frame(g.station)).x * dir
		check(g.assist and pos.distance_to(g.car.position) < 0.75 and x > 0.9, "lost lane during pass")
		if driver.blink and not signals.has(driver.blink):
			signals.append(driver.blink)
		if i < 46:
			check(driver.lane == dir * route.mainLane, "lane movement before signal delay")
		if absf(x - route.passingLane) < 0.2:
			inside = true
		if absf(x - route.mainLane) < 2.1:
			minimum = minf(minimum, absf(lead.s - g.station))
		if inside and driver.blink == 0 and absf(x - route.mainLane) < 0.2:
			break
	check(signals == [-1, 1] and inside and minimum > 10, "assisted pass clearance")
	check(g.flow.driver.blink == 0 and (g.station - lead.s) * dir > 15, "assisted return")
	var final_x := (g.car.position * g.road.frame(g.station)).x * dir
	check(absf(final_x - route.mainLane) < 0.2, "failed to recenter after pass")
	print("Assist dir ", dir, " wet ", wet, " · minimum shared lane gap ", minimum)


func change_destination(dir: int, wet: float, mph := 85.0):
	# The main lane is occupied. A U-turn from the inner lane hits the rail.
	start(dir, mph * 0.3765, wet, true)
	g.cruise_mph = mph
	g.destination = "shop" if dir > 0 else "pier"
	var stop: Dictionary = route.destinations[g.destination]
	actor(0, dir, 6, 20)
	g.pilot()
	var began := false
	for i in 3000 if mph > 60 else 6000:
		g.step(DT)
		if not began and g.turn_side:
			var x := (g.car.position * g.road.frame(g.station)).x * dir
			check(absf(x - route.mainLane) < 0.4 and g.speed < 4.5, "premature U-turn")
			began = true
		check(g.speed > 0 or not g.assist, "hit adjacent traffic")
		if not g.assist:
			break
	check(began and not g.assist and absf(g.station - stop.s) < 0.65, "U-turn from passing lane at %.0f mph, %.1f m off" % [mph, g.station - stop.s])


func gaps(dir: int):
	for gap in [6, -4]:
		start(dir, 32, 0, true)
		var other := actor(0, dir, gap, 27)
		g.route.destinations["test_exit"] = {"s": g.station + 150 * dir, "x": route.mainLane, "name": "Test"}
		g.destination = "test_exit"
		g.pilot()
		var cap: float = g.flow.update(g, 0.025)
		check(g.flow.driver.goal == dir * route.passingLane, "unsafe return")
		if gap < 0:
			check(other.cap < 27 and other.v >= 27 - 6.4 * 0.025, "follower must yield smoothly")
		else:
			check(cap < other.v, "driver must yield to leader")
		g.route.destinations.erase("test_exit")
	start(dir, 37, 1)
	actor(2, dir, 48, 8)
	actor(0, dir, -12, 34, true)
	g.pilot()
	g.step(DT)
	check(g.flow.driver.goal == dir * route.mainLane, "cut off approaching car")
	check(g.flow.driver.urgent and g.thrust < -1, "urgent braking")


func density_and_yields(dir: int):
	start(dir, 0, 0)
	for n in [0, 1, 2, 0, 2]:
		g.flow.density = n
		g.flow.place(g)
		var visible := 0
		for node in g.traffic:
			if node.visible:
				visible += 1
				check(not g.Flow.overlaps(node.transform, g.car.transform), "reactivated on car")
		if n == 2 and g.station == route.start:
			check(visible == 11 and g.flow.actors[0].waiting, "blocked spawn")
			g.station += 100
			g.car.transform = g.road.pose(g.station, route.mainLane)
			g.flow.update(g, DT)
			check(g.traffic[0].visible, "retry after entrance clears")
		else:
			check(visible == n * 6, "density count")
		if n == 0:
			g.car.transform = g.traffic[0].transform
			g.station = g.flow.actors[0].s
	start(dir, 0, 1)
	g.driving = false
	g.foot_s = g.station - dir * 50
	g.feet = g.road.pose(g.foot_s, dir * route.mainLane).origin
	var rear := actor(0, dir, -130, 20)
	for i in 900:
		g.flow.update(g, DT)
		check(not g.Flow.contains(g.traffic[0].transform, g.feet), "pedestrian contact")
	check(rear.v < 1 and (g.foot_s - rear.s) * dir > 5, "yield at crossing")
	start(dir, 14, 0)
	g.station = route.destinations[g.destination].s - dir * 80
	g.car.transform = g.road.pose(g.station, dir * route.mainLane, dir)
	g.pilot()
	var opposing := actor(0, -dir, -115, 25)
	g.flow.update(g, DT)
	check(opposing.v < 25, "opposing traffic must yield at cross-road pullout")


func resume():
	g.preset(3)
	g.pilot()
	for i in 1200:
		g.step(DT)
		if g.flow.driver.steering > 0.02:
			break
	check(g.flow.driver.steering > 0.02, "no pass in live stream")
	check(g.save_trip("moving"), "save during pass")
	for i in 120:
		g.step(DT)
	var expected := g.snapshot()
	g.preset(1)
	check(g.load_trip("moving"), "load during pass")
	for i in 120:
		g.step(DT)
	check(g.snapshot() == expected, "changed trajectory after resume")
	g.step(DT, 1, -1)
	check(not g.assist and g.speed > 0 and g.steer > 0, "manual takeover")
	g.step(DT)
	check(g.flow.driver.manual and g.flow.driver.blink == 0, "stale reservation on takeover")
	g.preset(3)
	g.pilot()
	var legacy := g.snapshot()
	legacy.erase("driver")
	for a in legacy.actors:
		for key in a.keys():
			if key not in ["s", "lane", "dir", "target", "v"]:
				a.erase(key)
	var file := FileAccess.open(base + ".legacy", FileAccess.WRITE)
	file.store_var(legacy)
	file.close()
	check(g.load_trip("legacy"), "v1 save")
	g.step(DT)
	check(g.assist and g.speed > 0 and g.flow.actors[0].goal == route.mainLane, "v1 defaults")
	for suffix in [".moving", ".legacy"]:
		DirAccess.remove_absolute(base + suffix)


func approaches():
	var count := 0
	for density in [0, 2]:
		for dest in route.destinations:
			for dir in [1, -1]:
				for speed in [0, 10, 20, 30, 38]:
					g.flow.density = density
					g.preset(3)
					g.car.transform = g.road.pose(g.station, dir * route.mainLane, dir)
					g.heading = g.car.rotation.y
					g.speed = speed
					g.destination = dest
					g.pilot()
					for i in 7200:
						g.step(DT)
						if not g.assist:
							break
					var stop: Dictionary = route.destinations[dest]
					var local := g.car.position * g.road.frame(stop.s)
					var arrived := not g.assist and g.speed == 0 and absf(stop.s - g.station) < 0.65
					var bay: float = g.road.bay(stop, g.direction)
					if absf(bay) > route.mainLane:
						arrived = arrived and absf(local.x - bay) < 0.45
					if arrived:
						count += 1
					else:
						print("Miss ", [dest, dir, speed, density, g.station, local, g.toast])
						check(false, "approach failed")
	print(count, " arrivals including changes of direction")


# Leave a bay, or turn round from a lane, while one car comes from each way too
# near to stop for it. The two used to end up abreast, both stopped for good.
func departures():
	var longest := 0
	for from in ["pier", "shop", "road"]:
		for gap in range(20, 75, 5):
			g.preset(3)
			g.rain = 0
			var x: float = route.mainLane
			if from != "road":
				g.station = route.destinations[from].s
				x = route.destinations[from].x
				g.car.transform = g.road.pose(g.station, x)
			g.heading = g.car.rotation.y
			g.destination = "pier" if from == "shop" else "shop"
			g.flow.density = 2
			for node in g.traffic: node.visible = false
			actor(0, -1, -gap, 23, true)
			actor(1, 1, -gap - 9, 23, true)
			actor(2, -1, -gap - 14, 23)
			g.pilot()
			var start := g.station
			var still := 0
			for i in 2400:
				g.step(DT)
				still = still + 1 if g.speed < 0.05 else 0
				longest = maxi(longest, still)
				if absf(g.station - start) > 60 or not g.assist: break
			check(absf(g.station - start) > 60, "%s never got away, %d m" % [from, gap])
	print("Departures · longest wait ", snappedf(longest * DT, 0.1), " s")
	check(longest * DT < 8, "waited too long for a gap")


func test():
	route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	g = Game.new()
	g.autosave = false
	g.save_base = base
	root.add_child(g)
	g.setup(route)
	compare()
	for dir in [1, -1]:
		for wet in [0, 1]:
			assisted(dir, wet)
			assisted(dir, wet, 45.0, 11.0)
			change_destination(dir, wet)
			change_destination(dir, wet, 45.0)
		gaps(dir)
		density_and_yields(dir)
	departures()
	resume()
	if OS.get_cmdline_user_args().has("--matrix"):
		approaches()
	if not failed:
		print("Traffic passed")
	quit(1 if failed else 0)
