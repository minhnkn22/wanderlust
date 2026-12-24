extends SceneTree
# Over the end of a stretch into the next and back, in the car's own hands, on foot and out of a saved game. Nothing is seen of it: the car and all traffic drive on, the road has no step,
# and the world's zero has moved.

const DT := 1.0 / 60

var ok := true
var scene: Node3D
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
	root.add_child(scene)
	await process_frame
	scene.set_process(false)


# Where something in the world lies on the road's map.
func on_map(at: Vector3) -> Vector3: return at + Vector3(scene.road.origin.x, 0, scene.road.origin.y)


func run() -> void:
	await open()
	var road = scene.road
	var ride = scene.ride
	check(road.here.id == "bixby" and ride != null, "It begins at the bridge, with a car")
	# Both sides of the line know the same road: where it is, and how high.
	road.fill(gate())
	check(road.stretches.has("little_sur"), "Near the end the next stretch is there")
	var a = road.here
	var b = road.stretches.little_sur
	var worst := Vector2.ZERO
	# Southwards.
	var lane := lane_at(a.net, gate())
	if a.net.way(lane.lane, lane.s).z < 0.0: lane = lane_at(a.net, gate(), lane.lane)
	for i in range(-120, 121, 10):
		var p: Vector3 = a.net.point(lane.lane, clampf(lane.s + i, 0.0, a.net.length(lane.lane)))
		var q: Vector3 = p - b.position
		var there := lane_at(b.net, q)
		worst.x = maxf(worst.x, there.away)
		worst.y = maxf(worst.y, absf(a.town.footing.base(p.x, p.z) - b.town.footing.base(q.x, q.z)))
	print("beside the line the two know the lane %.2f m and its height %.3f m apart" % [worst.x, worst.y])
	check(worst.x < 0.6 and worst.y < 0.12, "The road does not meet itself")
	for go in [["south", "little_sur", 1], ["north", "bixby", -1]]:
		scene._way = go[2]
		var from = road.here
		if go[2] > 0: check(ride.park(from.net.point(lane.lane, lane.s - 200.0)), "It stands before the line")
		ride.enter(scene.camera)
		scene.road.fill(ride.car.position)
		check(scene.go_on(), "There is a way on to the " + go[0])
		var last := on_map(ride.car.position)
		var step := 0.0
		var rise := 0.0
		var longest := 0
		var others := {}
		var jumped := 0.0
		var after := 0.0
		var time := 0.0
		var seated := true
		while time < 90.0 and after < 12.0:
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
			if road.here.id == go[1]: after += DT
			time += DT
		print("%s: at most %.2f m and %.3f m up in a frame, other cars %.2f m at the line, longest frame %.0f ms" % [go[0], step, rise, jumped, longest * 0.001])
		check(road.here.id == go[1], "It did not get into " + go[1])
		check(step < 0.6 and rise < 0.08, "The car jumps: %.2f m, %.2f m up" % [step, rise])
		check(jumped < 1.5, "Another car jumps %.1f m" % jumped)
		check(seated, "It lost its way")
		check(scene.camera.position.distance_to(ride.car.position) < 5.0, "The eye stays with the car")
	# Where the road ends for now, asking once more turns it round.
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
	scene.free()
	for file in DirAccess.get_files_at(saves.get_base_dir()): DirAccess.remove_absolute(saves.get_base_dir().path_join(file))
	DirAccess.remove_absolute(saves.get_base_dir())
	await create_timer(0.2).timeout
	if ok: print("ONWARD OK")
	quit(0 if ok else 1)


# Where the road goes over the line, in the stretch that somebody is in.
func gate() -> Vector3:
	var here = scene.road.here
	var side := 3 if here.id == "bixby" else 1
	var z: float = here.box().end.y if side == 3 else here.box().position.y
	var on: Vector3 = scene.road.onward(1 if side == 3 else -1)
	var net = here.net
	var there := lane_at(net, on)
	var best := on
	for i in range(-700, 701, 5):
		var s: float = there.s + i
		if s < 0.0 or s > net.length(there.lane): continue
		var p: Vector3 = net.point(there.lane, s)
		if absf(p.z - z) < absf(best.z - z): best = p
	return best


func lane_at(net, at: Vector3, but := -1) -> Dictionary:
	var out := {"lane": -1, "away": INF, "s": 0.0}
	for id in net.lanes.size():
		if net.is_turn(id) or id == but: continue
		var on = net.project(id, at)
		if on.away < out.away: out = {"lane": id, "away": on.away, "s": on.s}
	return out
