extends SceneTree
# The yards before the shops on the hill side: a car turns in from the road at every entrance and backs out again, a walker comes from the pavement to every shop window and never into a house,
# a parked car or a tree, and nobody who walks there rises or drops by more than a step.
const PLAN := "res://data/yards.json"
var failed := 0
var scene
var road
var yards
var g


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	failed += 1
	if failed < 12: push_error(what)


func run():
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	g = scene.game
	g.set_process(false)
	g.autosave = false
	scene.sync_world(0.016, true)
	road = g.road
	yards = road.yards
	check(yards != null and road.lots.size() == 2, "the yards are there, and the car park with them")
	var cars: int = yards.standing.cars.size()
	check(cars >= 40 and cars <= 80, "%d cars stand in them" % cars)
	_ground()
	_parked()
	_poles()
	var gates := _gates()
	_driven(gates)
	_afoot(gates)
	_drawn()
	if not failed: print("YARDS OK, %d entrances, %d cars" % [gates.size(), cars])
	quit(1 if failed else 0)


func at(s: float, u: float) -> Vector3:
	return road.frame(s) * Vector3(u, 0, 0)


# Everything that is walked on lies where walkers and wheels are put, above the soil that is drawn, and free of walls.
func _ground():
	var spots := 0
	var walls := 0
	for s in range(15140, 17850, 3):
		var frame: Transform3D = road.frame(s)
		for step in 20:
			var p: Vector3 = frame * Vector3(15.6 + step, 0, 0)
			if not yards.walks(p.x, p.z, 0.1): continue
			spots += 1
			var high: float = yards.height(p.x, p.z)
			check(high > 0.05 and high < 0.1, "the ground is at %.2f, %d, %.1f out" % [high, s, 15.6 + step])
			check(absf(road.floor_y(p, s) - high - road.SOLE) < 0.002, "a walker stands on it at %d" % s)
			check(absf(s - road.shop_s) > 32.0, "the forecourt of the shop is its own, %d" % s)
			for wall in road.walls.get(floori(p.x / 32), []):
				var q: Vector3 = p * wall[0]
				if absf(q.x) < wall[1] - 0.1 and absf(q.z) < wall[2] - 0.1:
					walls += 1
					print("wall at ", s, ", ", 15.6 + step, ", ", wall[1], " x ", wall[2])
	check(spots > 1200, "%d spots" % spots)
	check(walls == 0, "%d of %d spots lie in a wall or a trunk" % [walls, spots])


# Every parked car stands with all of itself on level ground, in no wall, trunk or pole and in no other car.
func _parked():
	var cars: Array = yards.standing.cars
	for i in cars.size():
		var body: Transform3D = cars[i].body
		for a in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for b in [-1.0, 0.0, 1.0]:
				var p: Vector3 = body * Vector3(a * cars[i].half.x, 0, b * cars[i].half.y)
				check(absf(yards.height(p.x, p.z) - body.origin.y) < 0.01, "car %d stands over %.2f at %.0f" % [i, yards.height(p.x, p.z), road.project(p)])
				check(not road._walled(p, 0.0), "car %d stands in a wall at %.0f" % [i, road.project(p)])
				for j in cars.size(): check(i == j or not yards.Parked.hits(cars[j].body, cars[j].half, p, 0.0), "cars %d and %d stand in each other" % [i, j])


# What is drawn at the back of the pavement is as solid as it looks: these stand between it and a yard.
func _poles():
	for s in [15168.0, 16560.0, 16992.0]:
		var pole := at(s, 15.19)
		check(road.blocked(pole, 0.245, s), "one walks through the pole at %.0f" % s)
		check(not road.blocked(at(s + 1.0, 15.19), 0.245, s) and not road.blocked(at(s, 14.4), 0.245, s), "but past it at %.0f" % s)
	# Somebody whose trip was saved where there is a lamp now walks out of it, and does not get further in.
	var post: Dictionary = g.route.posts.filter(func(p): return p.offset > 13.0 and p.offset < 14.0)[0]
	var lamp := at(post.station, post.offset)
	check(road.blocked(lamp, 0.245, post.station) and road.blocked(at(post.station, post.offset - 0.2), 0.245, post.station, false, at(post.station, post.offset - 0.3)), "the lamp holds")
	for out in [-0.25, 0.25]: check(not road.blocked(at(post.station, post.offset + out), 0.245, post.station, false, at(post.station, post.offset + out * 0.5)), "who stands in a lamp gets out of it, %.2f" % out)


# The middles of the entrances, as [station, half its width]: where one may drive between kerb and yard.
func _gates() -> Array:
	var gates := []
	var from := -1.0
	for i in range(0, 27200):
		var s := 15120.0 + i * 0.1
		var p := at(s, 14.0)
		var on: bool = yards.drives(p.x, p.z)
		if on and from < 0.0: from = s
		if not on and from >= 0.0:
			gates.append([(from + s) * 0.5, (s - from) * 0.5])
			from = -1.0
	check(gates.size() >= 28, "%d entrances" % gates.size())
	return gates


func _driven(gates: Array):
	var deep := 0
	for gate in gates:
		var s: float = gate[0]
		var frame: Transform3D = road.frame(s)
		var nose := Basis(Vector3.UP, frame.basis.get_euler().y - PI * 0.5)
		# At the best place of the entrance, for a tree may stand behind another. Everywhere on the way in is free, and so it is on the way back.
		var u := 0.0
		for aside in range(-6, 7):
			var here: float = s + aside * 0.5
			if absf(here - s) > gate[1] - 1.1: continue
			var far := 8.0
			while far < 24.0 and road.body_clear(Transform3D(nose, at(here, far + 0.2)), here): far += 0.2
			var out := far
			while out > 8.0 and road.body_clear(Transform3D(nose, at(here, out - 0.2)), here, Transform3D(nose, at(here, out))): out -= 0.2
			if out < 8.3: u = maxf(u, far)
		# Its middle at 17.5: the whole car is off the road.
		check(u >= 17.35, "a car gets %.1f m far at the entrance at %.0f" % [u, s])
		if u > 19.9: deep += 1
		# Beside the entrance the pavement stays closed to it, on either hand.
		for hand in [-1, 1]:
			var beside := at(s + hand * (gate[1] + 2.6), 15.2)
			check(yards.drives(beside.x, beside.z) or road.blocked(beside, 1.02, s), "the kerb beside the entrance at %.0f holds a car" % s)
			var kerb := at(s + hand * (gate[1] + 2.6), 14.4)
			check(road.blocked(kerb, 1.02, s), "and before it, %.0f" % s)
		var inner := at(s, 17.5)
		check(road.in_lot(inner) == yards.drives(inner.x, inner.z) and not road.in_lot(at(s, 9.0)), "it is known who is in a yard at %.0f" % s)
	check(deep > gates.size() * 0.6, "only %d of %d are deep" % [deep, gates.size()])
	# With pedals and wheel, in at one entrance of the big lot and up its ramp.
	g.preset(3)
	g.flow.density = 0
	g.flow.place(g)
	var s: float = 0.0
	for gate in gates: if absf(gate[0] - 17022.0) < 6.0: s = gate[0]
	check(s > 0.0, "the big lot has an entrance")
	var turn: float = road.frame(s).basis.get_euler().y - PI * 0.5
	g.car.transform = Transform3D(Basis(Vector3.UP, turn), at(s, 7.0))
	g.heading = turn
	g.station = s
	g.speed = 0.0
	var before := 0.0
	var steepest := 0.0
	for tick in 60 * 12:
		g.step(1.0 / 60.0, 0.4 if g.speed < 2.5 else -0.1, 0.0)
		steepest = maxf(steepest, absf(g.car.position.y - before))
		before = g.car.position.y
		if (g.car.position * road.frame(g.station)).x > 20.0: break
	check((g.car.position * road.frame(g.station)).x > 19.9, "the car drove in, it is at %v" % (g.car.position * road.frame(g.station)))
	check(absf(g.car.position.y - 0.085) < 0.01 and steepest < 0.03, "at %.3f, its largest step %.3f" % [g.car.position.y, steepest])
	g.pilot()
	check(not g.assist, "the pilot leaves the way out to the driver")
	# And backwards out again.
	g.speed = 0.0
	for tick in 60 * 20:
		g.step(1.0 / 60.0, -0.4 if g.speed > -2.0 else 0.1, 0.0)
		if (g.car.position * road.frame(g.station)).x < 8.0: break
	check((g.car.position * road.frame(g.station)).x < 8.1 and absf(g.car.position.y) < 0.02, "the car came out again, it is at %v" % (g.car.position * road.frame(g.station)))


# From the road over the pavement into every yard and around in it, in twelve directions.
func _afoot(gates: Array):
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	g.car.position = at(15500, 5.0)
	var walked := 0
	var furthest := 0.0
	var steepest := 0.0
	var worst := ""
	for k in gates.size():
		var s: float = gates[k][0]
		for turn in 12:
			var from := at(s, 17.0 if turn % 2 else 13.8)
			if road.blocked(from, 0.245, s): continue
			g.feet = from
			g.foot_s = s
			g.feet.y = road.floor_y(from, s)
			g.foot.reset()
			g.traversal.reset()
			g.yaw = turn * TAU / 12.0
			for i in 60:
				var y: float = g.feet.y
				g.walk(1.0 / 15.0, 1.0, 0.0, false)
				if g.traversal.active: break
				var u: float = (g.feet * road.frame(g.foot_s)).x
				if u < 11.0: break
				if absf(g.feet.y - y) > steepest: worst = "at %.0f, turn %d, %.1f out" % [s, turn, u]
				steepest = maxf(steepest, absf(g.feet.y - y))
				if i % 4: continue
				for car in yards.standing.cars:
					if car.body.origin.distance_squared_to(g.feet) < 16.0: check(not yards.Parked.hits(car.body, car.half, g.feet, 0.23), "a walker is in a car at %.0f" % s)
				for wall in road.walls.get(floori(g.feet.x / 32), []):
					var q: Vector3 = g.feet * wall[0]
					check(absf(q.x) > wall[1] or absf(q.z) > wall[2], "a walker is in a wall at %.0f, %.1f out" % [g.foot_s, u])
			walked += 1
			furthest = maxf(furthest, from.distance_to(g.feet))
	check(walked > 300 and furthest > 5.4, "%d walks, the longest of %.1f m" % [walked, furthest])
	check(steepest < 0.2, "a walker goes up or down by %.2f m at once %s" % [steepest, worst])
	# Not only at entrances: over the back of the pavement wherever a yard begins behind it, but for the poles.
	var over := 0
	for s in range(15140, 17850, 2):
		var inside := at(s, 15.8)
		if [-0.8, 0.0, 0.8].any(func(aside):
			var p := at(s + aside, 15.45)
			return not yards.walks(p.x, p.z)) or road.blocked(inside, 0.245, s): continue
		# But for a mast of the lights or a lamp, past which there is room.
		if g.route.posts.any(func(p): return p.offset > 14.0 and absf(p.station - s) < 0.6):
			check(not road.blocked(at(s, 13.4), 0.245, s), "no way past the mast at %d" % s)
			continue
		over += 1
		for step in 14: check(not road.blocked(at(s, 14.4 + step * 0.1), 0.245, s) or road._walled(at(s, 14.4 + step * 0.1), 0.245), "something holds a walker at the back of the pavement, %d, %.1f out" % [s, 14.4 + step * 0.1])
	check(over > 300, "%d places to step over" % over)
	print("afoot: ", walked, " walks, largest step ", snappedf(steepest, 0.001), ", over the pavement at ", over)


# The ground of a street is drawn wherever one is: no piece of it is so long that its middle is out of sight.
func _drawn():
	var pieces := 0
	for node in yards.get_children():
		if not node is MeshInstance3D: continue
		pieces += 1
		var box: AABB = node.get_aabb()
		check(maxf(box.size.x, box.size.z) < 520.0, "%s is %.0f m long" % [node.name, maxf(box.size.x, box.size.z)])
	check(pieces > 12, "%d pieces" % pieces)
