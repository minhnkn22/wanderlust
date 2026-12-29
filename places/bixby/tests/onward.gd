extends SceneTree
# Over the end of a stretch into the next and back, in the car's own hands, on foot and out of a saved game. Nothing is seen of it: the car and all traffic drive on, the road has no step,
# and the world's zero has moved.

const DT := 1.0 / 60

var ok := true
var scene: Node3D
# Stretches that came, in order, and how many of them before the first picture.
var built := []
var waited := 0
var saves := OS.get_cache_dir().path_join("bixby-onward-%d/game" % OS.get_process_id())


func check(good: bool, what: String) -> void:
	if good: return
	ok = false
	push_error(what)


func _initialize() -> void:
	run.call_deferred()


func open() -> void:
	scene = load("res://main.tscn").instantiate()
	scene.saves = saves
	built = []
	scene.road.came.connect(func(one): built.append(one.id))
	root.add_child(scene)
	waited = built.size()
	await process_frame
	scene.set_process(false)


# Where something in the world lies on the road's map.
func on_map(at: Vector3) -> Vector3: return at + Vector3(scene.road.origin.x, 0, scene.road.origin.y)


func run() -> void:
	await open()
	var road = scene.road
	var ride = scene.ride
	check(road.here.id == "bixby" and ride != null, "It begins at the bridge, with a car")
	var there := []
	for one in road.list: there.append(one.id)
	check(there.size() > 1, "There is a second stretch")
	# A place whose store was not asked has fewer, and would pass by driving less far.
	if OS.get_cmdline_user_args().has("far") or OS.get_cmdline_user_args().has("saved"):
		var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/road.json")).map(func(one): return one.id)
		check(there == all, "Not all of the road is here, only %s. The README says how the store gives the rest" % [there])
	if OS.get_cmdline_user_args().has("saved"):
		waterfall()
		hills(road.list)
		await goes_on(there[-1])
		return
	# Southwards over every line there is, and back over the first. With `far` those from the third stretch on, or all of it takes minutes.
	# `far 0/6` to `far 5/6` share them, every sixth one each, so that a longer road needs more parts and not more patience.
	var far := OS.get_cmdline_user_args().has("far")
	var ways := [] if far else [[0, 1], [1, -1]]
	var part := PackedStringArray(["0", "1"])
	for word in OS.get_cmdline_user_args(): if "/" in word: part = word.split("/")
	for k in range(2 if far else 1, there.size() - 1 if far else mini(there.size() - 1, 2)):
		if k % int(part[1]) == int(part[0]):
			ways.append([k, 1])
			# A new join needs the return trip too, with the same car and traffic.
			if far and OS.get_cmdline_user_args().has("both"): ways.append([k + 1, -1])
	if far: check(not ways.is_empty(), "This part has no line")
	if far: print("lines from ", ways.map(func(w): return there[w[0]]))
	for way in ways:
		var go := ["south" if way[1] > 0 else "north", there[way[0] + way[1]], way[1]]
		if road.here.id != there[way[0]]:
			ride.driver.release()
			ride.driver.drive.stop()
			check(scene.open_at(there[way[0]], Vector3.ZERO), "The stretch called %s is there" % there[way[0]])
		var lane := meet(go[1]) if go[2] > 0 else {}
		scene._way = go[2]
		var from = road.here
		if go[2] > 0: check(ride.park(from.net.point(lane.lane, lane.s - 200.0)), "It stands before the line")
		ride.enter(scene.camera)
		scene.road.fill(ride.car.position)
		check(scene.go_on(), "There is a way on to the " + go[0])
		# An ordinary driver needs the next legal turn. On a long stretch
		# it can be kilometres past the gate. Set a bounded deadline from
		# the actual selected lanes, without moving or turning the car.
		var limit := 90.0
		if go[2] < 0 and far:
			var route: Dictionary = ride.driver.route_to(ride.driver.goal)
			var seconds := 0.0
			for id in route.get("path", []):
				seconds += from.net.length(id) / maxf(1.0,from.net.lanes[id].speed)
			limit = clampf(seconds * 1.6 + 40.0,90.0,540.0)
			print("Return by %d lanes, allowance %.0f s" % [route.get("path", []).size(),limit])
		var last := on_map(ride.car.position)
		var step := 0.0
		var rise := 0.0
		var longest := 0
		var others := {}
		var jumped := 0.0
		var after := 0.0
		var time := 0.0
		var seated := true
		var ticks := 0
		while time < limit and after < 12.0:
			var before := Time.get_ticks_usec()
			var id: String = road.here.id
			scene._process(DT)
			var took := Time.get_ticks_usec() - before
			if road.here.id != id:
				print("over the line to %s at %s after %.0f s, in %.1f ms, at %.1f m/s with %d cars" % [road.here.id, ride.car.position.round(), time, took * 0.001, ride.driver.speed(), ride.traffic.vehicles.size()])
				check(road.here.away(ride.car.position) == 0.0, "It is not in the stretch it came into")
			longest = maxi(longest, took)
			var at := on_map(ride.car.position)
			step = maxf(step, Vector2(at.x - last.x, at.z - last.z).length())
			rise = maxf(rise, absf(at.y - last.y))
			last = at
			for v in ride.traffic.vehicles:
				if v.away:
					# Nobody vanishes at the line in front of somebody's eyes.
					if road.here.id != id and others.has(v.id) and not ride.traffic.unseen.call(others[v.id] - Vector3(road.origin.x, 0, road.origin.y)): jumped = INF
					others.erase(v.id)
					continue
				var p := on_map(ride.traffic.pose(v).origin)
				# Whoever nobody sees may be put somewhere else at any time.
				if others.has(v.id) and road.here.id != id and not ride.traffic.unseen.call(ride.traffic.pose(v).origin): jumped = maxf(jumped, p.distance_to(others[v.id]))
				others[v.id] = p
			seated = seated and ride.driver.driving_itself()
			# Far enough to be driven back from, too.
			if road.here.id == go[1]: after += DT
			time += DT
			# _process is manual here. Let Godot drain deferred work and
			# queued road sections on long returns, outside the frame timer.
			ticks += 1
			if ticks % 60 == 0: await process_frame
		print("%s: at most %.2f m and %.3f m up in a frame, other cars %.2f m at the line, longest frame %.0f ms" % [go[0], step, rise, jumped, longest * 0.001])
		check(road.here.id == go[1], "It did not get into " + go[1])
		check(step < 0.6 and rise < 0.08, "The car jumps: %.2f m, %.2f m up" % [step, rise])
		check(jumped < 1.5, "Another car jumps %.1f m" % jumped)
		check(seated, "It lost its way")
		check(scene.camera.position.distance_to(ride.car.position) < 5.0, "The eye stays with the car")
	if far:
		await end()
		return
	# Where the road ends for now, asking once more turns it round.
	if road.here.id != there[0]:
		ride.driver.release()
		ride.driver.drive.stop()
		scene.open_at(there[0], Vector3.ZERO)
		check(ride.park(vector_start()), "It stands at the bridge")
	scene._way = -1
	ride.driver.release()
	ride.driver.drive.stop()
	var first: Vector3 = road.onward(-1)
	check(not first.is_finite(), "There is nothing before the first stretch")
	check(scene.go_on() and scene._way == 1, "At the end of the road it does not turn back")
	# On foot over the line. The car stays where it is.
	ride.driver.release()
	ride.driver.drive.stop()
	road.fill(gate())
	scene.walker.place(road.here.town.footing.standing(gate() + Vector3(3, 0, -4)))
	ride.seated = false
	var south := on_map(scene.walker.body)
	for i in 3000:
		scene.walker.step(DT, Vector2(0, 1), PI, 3.2)
		var before := on_map(scene.walker.body)
		if road.cross(scene.walker.body):
			check(before.distance_to(on_map(scene.walker.body)) < 0.01, "On foot one jumps")
			break
	check(road.here.id == "little_sur", "On foot nobody gets over, from %s to %s" % [south, on_map(scene.walker.body)])
	# And out of a saved game in the second stretch.
	var kept: Dictionary = scene.snapshot()
	check(kept.stretch == "little_sur" and scene.keep.write("auto", kept), "It is saved")
	var stood := on_map(scene.walker.body)
	var parked_ := on_map(ride.car.position)
	scene.free()
	await open()
	check(on_map(scene.ride.car.position).distance_to(parked_) < 1.0, "The car was parked at %s and is at %s" % [parked_, on_map(scene.ride.car.position)])
	check(scene.road.here.id == "little_sur" and on_map(scene.walker.body).distance_to(stood) < 1.5, "A saved game goes on in %s at %s, not %s" % [scene.road.here.id, on_map(scene.walker.body), stood])
	check(Vector2(scene.ride.car.position.x, scene.ride.car.position.z).distance_to(Vector2(kept.ride.pose.origin.x, kept.ride.pose.origin.z)) < 1.0, "And so does the car")
	await end()


# McWay Falls lands on its beach, is heard there and not from the road above.
func waterfall() -> void:
	check(scene.open_at("mcway", Vector3.ZERO), "The stretch with the waterfall is there")
	var falls: Array = scene.road.falls()
	check(falls.size() == 1 and falls[0].drop > 20.0 and scene.road.here.falls.size() == 1, "There are %d falls and not one" % falls.size())
	var foot := Vector3(falls[0].path[-1][0], falls[0].path[-1][1], falls[0].path[-1][2])
	check(absf(scene.road.height_at(foot.x, foot.z) - foot.y) < 0.5, "It ends %.1f m over the sand" % (foot.y - scene.road.height_at(foot.x, foot.z)))
	var loud := []
	for ear in [foot + Vector3(-15, 1.6, -6), foot + Vector3(400, 120, 0)]:
		scene.camera.global_position = ear
		for i in 60: scene.ears.hear(DT)
		loud.append(scene.ears.falls.levels[0])
	print("the fall is heard at %.0f dB(A) on the beach and at %.0f from far above" % loud)
	check(loud[0] > 55.0 and loud[0] < 85.0 and loud[1] < 35.0, "The fall sounds as loud as %s" % [loud])


# Wherever one is, there are hills for some kilometres on, on every side. The first sheet of them ended at McWay Falls, and one looked through a hole in the mountain at Paul's Slide.
func hills(rows: Array) -> void:
	var sheets := [{"file": "res://data/far", "at": [0, 0]}]
	for row in rows:
		if FileAccess.file_exists("res://data/stretches/%s/far.json" % row.id): sheets.append({"file": "res://data/stretches/%s/far" % row.id, "at": row.at})
	var least := INF
	for row in rows:
		var middle := Vector2(row.at[0], row.at[1])
		sheets.sort_custom(func(a, b): return middle.distance_to(Vector2(a.at[0], a.at[1])) < middle.distance_to(Vector2(b.at[0], b.at[1])))
		var frame: Array = JSON.parse_string(FileAccess.get_file_as_string(sheets[0].file + ".json")).frame
		var from := middle - Vector2(sheets[0].at[0] + frame[0], sheets[0].at[1] + frame[1])
		for side in [from.x + row.own[0], from.y + row.own[1], frame[2] - from.x - row.own[2], frame[3] - from.y - row.own[3]]:
			check(side > 8000.0, "The hills around %s end after %.0f m" % [row.id, side])
			least = minf(least, side)
	print("hills go on for at least %.1f km beyond the ground of every stretch" % (least / 1000.0))


# Whoever stopped far down the road goes on there, and nothing is built of where the game begins.
func goes_on(last: String) -> void:
	scene.ride.driver.release()
	scene.ride.driver.drive.stop()
	# Save well inside this stretch, where a second one cannot be in the
	# first picture. The map origin can be closer to a join than SOON.
	var before: Dictionary = scene.road.list[-2]
	var here: Dictionary = scene.road.row(last)
	var away := Vector3(here.at[0] - before.at[0], 0.0, here.at[1] - before.at[1]).normalized()
	var middle := away * 500.0
	if scene.road.here.id != last: check(scene.open_at(last, middle), "The last stretch is there")
	var lane := lane_at(scene.road.here.net, middle)
	var at: Vector3 = scene.road.here.net.point(lane.lane, lane.s)
	check(scene.road.here.away(at) == 0.0, "The save belongs to " + last)
	check(scene.road._row_away(before, at) > scene.SOON, "The previous stretch is outside the first view")
	check(scene.ride.park(at), "It stands on the road in " + last)
	scene.ride.enter(scene.camera)
	scene._process(DT)
	var stood: Vector3 = scene.ride.car.position
	check(scene.keep.write("auto", scene.snapshot()), "It is saved")
	scene.free()
	await open()
	check(scene.road.here.id == last and scene.ride.seated and scene.ride.car.position.distance_to(stood) < 1.0, "It does not go on in %s at %s: %s, %s" % [last, stood, scene.road.here.id, scene.ride.car.position])
	check(built.slice(0, waited) == [last], "More is built first than where somebody stopped: %s" % [built.slice(0, waited)])
	# Somebody has walked far from the car and from every lane. It waits where it was.
	scene.ride.seated = false
	var wild := Vector3.INF
	for r in range(300, 1200, 100):
		for turn in 16:
			if wild.is_finite(): break
			var p: Vector3 = stood + Vector3(cos(turn * TAU / 16), 0, sin(turn * TAU / 16)) * r
			var on: Vector3 = scene.road.here.town.footing.standing(p) if scene.road.here.own.grow(-50).has_point(Vector2(p.x, p.z)) else Vector3.INF
			if on.is_finite() and lane_at(scene.road.here.net, on).away > 200.0: wild = on
	check(wild.is_finite(), "Nowhere is far from a road")
	scene.walker.place(wild)
	check(scene.keep.write("auto", scene.snapshot()), "It is saved")
	scene.free()
	await open()
	check(scene.walker.body.distance_to(wild) < 1.5, "Whoever walked is at %s and not at %s" % [scene.walker.body, wild])
	check(scene.ride != null and scene.ride.car.position.distance_to(stood) < 1.0, "The car is gone, or was moved")
	await end()


func end() -> void:
	scene.free()
	for file in DirAccess.get_files_at(saves.get_base_dir()): DirAccess.remove_absolute(saves.get_base_dir().path_join(file))
	DirAccess.remove_absolute(saves.get_base_dir())
	await create_timer(0.2).timeout
	if ok: print("ONWARD OK")
	quit(0 if ok else 1)


# Where the road goes over the line, in the stretch that somebody is in.
func gate(way := 1) -> Vector3:
	var here = scene.road.here
	var side: int = here.ends[-1 if way > 0 else 0]
	var axis := 0 if side in [0, 2] else 2
	var line: float = here.box().end[axis / 2] if side > 1 else here.box().position[axis / 2]
	var on: Vector3 = scene.road.onward(way)
	var net = here.net
	# A side road may part the lanes on the way there, so look at all of the same rank.
	var rank: int = net.lanes[lane_at(net, on).lane].rank
	var best := Vector3.INF
	for id in net.lanes.size():
		if net.is_turn(id) or net.lanes[id].rank != rank: continue
		for i in int(net.length(id) / 5.0) + 1:
			var p: Vector3 = net.point(id, i * 5.0)
			if absf(p[axis] - line) < 5.0 and p.distance_to(on) < best.distance_to(on): best = p
	check(best.is_finite(), "The road goes over the line")
	return best


func lane_at(net, at: Vector3, but := -1) -> Dictionary:
	var out := {"lane": -1, "away": INF, "s": 0.0}
	for id in net.lanes.size():
		if net.is_turn(id) or id == but: continue
		var on = net.project(id, at)
		if on.away < out.away: out = {"lane": id, "away": on.away, "s": on.s}
	return out


# Both sides of the line to the next stretch know the same road: where it is, and how high. Gives the lane that leads there.
func meet(next: String) -> Dictionary:
	var road = scene.road
	var at := gate()
	road.fill(at)
	check(road.stretches.has(next), "Near the end the next stretch, %s, is there" % next)
	var a = road.here
	var b = road.stretches[next]
	var side: int = a.ends[-1]
	var ahead: Vector3 = [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK][side]
	var lane := lane_at(a.net, at)
	if a.net.way(lane.lane, lane.s).dot(ahead) < 0.0: lane = lane_at(a.net, at, lane.lane)
	var worst := Vector2.ZERO
	for i in range(-120, 121, 10):
		var p: Vector3 = a.net.point(lane.lane, clampf(lane.s + i, 0.0, a.net.length(lane.lane)))
		var q: Vector3 = p - b.position
		worst.x = maxf(worst.x, lane_at(b.net, q).away)
		worst.y = maxf(worst.y, absf(a.town.footing.base(p.x, p.z) - b.town.footing.base(q.x, q.z)))
	print("beside the line from %s to %s the two know the lane %.2f m and its height %.3f m apart" % [a.id, next, worst.x, worst.y])
	check(worst.x < 0.6 and worst.y < 0.12, "The road does not meet itself")
	return lane


func vector_start() -> Vector3: return scene.vector(scene.place.start.at)
