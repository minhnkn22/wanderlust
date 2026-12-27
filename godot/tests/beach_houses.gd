extends SceneTree
# The measured houses between the highway and the beach: all of them stand, none on the pavement, on our home, on the pier or on the ways to the sea.
# They are as solid as they look, their doors are lit after dark, and a trip saved on the sand where a house stands now goes on outside of it.
const Game = preload("res://game.gd")
const Houses = preload("res://beach_houses.gd")
const DT := 1.0 / 60.0
var g: Game
var road
var said: Dictionary
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	g = Game.new()
	g.autosave = false
	g.save_base = "user://test-beach-houses-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	said = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts/houses.json"))
	_places()
	_ways()
	_clipped()
	_older()
	await _seen()
	if not failed: print("BEACH HOUSES OK, %d of them" % said.houses.size())
	quit(1 if failed else 0)


func _walled(p: Vector3) -> bool:
	return road.walls.get(floori(p.x / 32), []).any(func(wall):
		var q: Vector3 = p * wall[0]
		return absf(q.x) < wall[1] + 0.02 and absf(q.z) < wall[2] + 0.02)


func _at(one: Dictionary, x: float, z: float) -> Vector3:
	return Transform3D(Basis(Vector3.UP, one.yaw), Vector3(one.at[0], 0, one.at[1])) * Vector3(x, 0, z)


func _places():
	check(said.houses.size() > 110, "only %d houses" % said.houses.size())
	for one in said.houses:
		check(one.off < 2.5, "house %s is not what the laser saw" % one.id)
		for part in one.parts:
			var b: Array = part.box
			check(part.eave >= 1.5 and part.eave + part.rise < 22.0, "house %s is %.1f m high" % [one.id, part.eave + part.rise])
			for i in 9:
				var p := _at(one, lerpf(b[0], b[2], (i % 3) / 2.0), lerpf(b[1], b[3], (i / 3) / 2.0))
				var s: float = road.project(p)
				var u: float = (p * road.frame(s)).x
				if s > road.data.start + 1.0 and s < road.data.end - 1.0: check(u < -road.kerb - 2.7, "house %s stands %.2f m from the middle of the road at %.0f" % [one.id, u, s])
				check(not road.home.close_camera(p) and not road.on_deck(p), "house %s stands on something of ours at %.0f" % [one.id, s])
			# By a wall of its own, and not only because the game's ground ends before it.
			for i in 9: check(_walled(_at(one, lerpf(b[0], b[2], 0.02 + 0.48 * (i % 3)), lerpf(b[1], b[3], 0.02 + 0.48 * (i / 3)))), "house %s is air" % one.id)
	for edge in said.edges:
		var p := Vector3((edge.from[0] + edge.to[0]) / 2, 0, (edge.from[1] + edge.to[1]) / 2)
		check(_walled(p), "a wall between houses is air")
		check(not (road.lot and road.lot.near(p, 0.0)), "a wall of the row stands on the car park, at %.0f" % road.project(p))
	# No wall ends above the sand that one walks on. How deep it goes is read from what is drawn, and not from what was asked for.
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts/index.json"))
	var drawn := FileAccess.get_file_as_bytes("res://data/fronts/records.bin").to_float32_array()
	var feet := {}
	for section in index.sections:
		for i in range(int(section.strips[0]), int(section.strips[0] + section.strips[1])):
			var r := drawn.slice(i * int(index.fields), (i + 1) * int(index.fields))
			if r[7] > -0.01: continue
			var key := Vector2i(floori(r[3] / 16.0), floori(r[11] / 16.0))
			if not feet.has(key): feet[key] = []
			# Its two ends and how low it is.
			feet[key].append([Vector2(r[3], r[11]), Vector2(r[3] + r[0] * r[16], r[11] + r[8] * r[16]), r[7]])
	var rows := FileAccess.get_file_as_bytes("res://data/fronts/boxes.bin").to_float32_array()
	check(rows.size() / 6 > 3000, "no walls")
	var beside := 0
	for i in range(0, rows.size(), 6):
		if rows[i + 5] > 0.0: continue
		var a := Vector3(rows[i], 0, rows[i + 1])
		var b := Vector3(rows[i + 2], 0, rows[i + 3])
		var out := (a - b).cross(Vector3.UP).normalized()
		for t in [0.05, 0.5, 0.95]:
			var on: Vector3 = a.lerp(b, t)
			var sand := INF
			var s := 0.0
			for way in [0.35, -0.35]:
				var p: Vector3 = on + out * float(way)
				s = road.project(p)
				var here: float = road.beach_y(s, (p * road.frame(s)).x)
				if is_finite(here): sand = minf(sand, here)
			if not is_finite(sand): continue
			beside += 1
			var lowest := INF
			var flat := Vector2(on.x, on.z)
			# A wall is at most forty metres long, and is listed where it begins.
			for x in range(floori(on.x / 16.0) - 3, floori(on.x / 16.0) + 4):
				for z in range(floori(on.z / 16.0) - 3, floori(on.z / 16.0) + 4):
					for foot in feet.get(Vector2i(x, z), []):
						if foot[2] < lowest and Geometry2D.get_closest_point_to_segment(flat, foot[0], foot[1]).distance_to(flat) < 0.05: lowest = foot[2]
			check(lowest < sand, "a wall ends at %.1f m over sand at %.1f, at %.0f" % [lowest, sand, s])
	check(beside > 300, "only %d places on the sand looked at" % beside)


# The pavement from end to end, and the public ways to the beach.
func _ways():
	var shut := 0
	for s in range(int(road.data.start) + 5, int(road.data.end) - 5):
		for u in [-road.kerb - 0.9, -road.kerb - 2.0]:
			var p: Vector3 = road.pose(s, u).origin
			for wall in road.walls.get(floori(p.x / 32), []):
				var q: Vector3 = p * wall[0]
				if absf(q.x) < wall[1] + 0.245 and absf(q.z) < wall[2] + 0.245: shut += 1
	check(shut == 0, "the pavement is shut in %d places" % shut)
	for way in [["our home", 15291.0, 15399.0], ["the way to the second beach", 15772.0, 15783.0]]:
		var open := false
		for s in range(int(way[1]), int(way[2])):
			open = open or range(0, 80).all(func(k):
				var p: Vector3 = road.pose(s + 0.5, -road.kerb - 1.0 - k * 0.25).origin
				return not road.blocked(p, 0.245, s))
		check(open, "nobody gets to the sand by " + way[0])


# Whoever walks into a hedge is stopped by it, and none grows across a way in, in the car park or on our ground.
func _clipped():
	check(said.hedges.size() > 40, "only %d hedges" % said.hedges.size())
	var long := 0.0
	var kerb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/kerb.json"))
	var drives: Array = kerb.sides.left.drops if kerb.sides.has("left") else []
	check(not drives.is_empty(), "no drives on the side of the sea")
	for one in said.hedges:
		check(one.line.size() == one.wide.size() and one.line.size() == one.high.size(), "a hedge with numbers missing")
		var shut := 0
		var over := {}
		for i in one.line.size():
			var p := Vector3(one.line[i][0], 0, one.line[i][1])
			if i: long += p.distance_to(Vector3(one.line[i - 1][0], 0, one.line[i - 1][1]))
			check(one.high[i] > 0.3 and one.high[i] < 9.0 and one.wide[i] > 0.2 and one.wide[i] < 6.0, "a hedge %.1f m high and %.1f broad" % [one.high[i], one.wide[i]])
			shut += int(_walled(p))
			var s: float = road.project(p)
			check(not (road.lot and (road.lot.walks(p.x, p.z) or road.lot.drives(p.x, p.z))) and not road.home.close_camera(p) and not road.on_deck(p), "a hedge on something of ours, at %.0f" % s)
			# The ways in that have bumps are crossings.
			for d in drives:
				if d.size() == 2 and s > d[0] and s < d[1]: over[d] = [minf(s, over.get(d, [s])[0]), maxf(s, over.get(d, [s, s])[1])]
		# One hangs over the slope of a kerb. A car comes by beside it.
		for d in over: check(maxf(over[d][0] - d[0], d[1] - over[d][1]) > 3.0, "a hedge before a way in, at %.0f" % d[0])
		check(shut >= one.line.size() - 2, "a hedge is air in %d of %d places" % [one.line.size() - shut, one.line.size()])
	check(long > 300.0, "only %.0f m of hedges" % long)
	print("%d hedges, %.0f m" % [said.hedges.size(), long])


# Somebody saved in what is a house now: in the middle of its first part, in a corner of that and at one side.
func _older():
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	check(g.save_trip(), "nothing saved")
	var file := FileAccess.open(g.save_base + ".manual", FileAccess.READ)
	var state: Dictionary = file.get_var(false)
	file.close()
	state.driving = false
	var far := 0.0
	for one in said.houses:
		var s: float = road.project(Vector3(one.at[0], 0, one.at[1]))
		if s < road.data.start + 40.0 or s > road.data.end - 40.0: continue
		var part: Dictionary = one.parts[0]
		var b: Array = part.box
		for corner in [[0.5, 0.5], [0.02, 0.02], [0.98, 0.5]]:
			var p := _at(one, lerpf(b[0], b[2], corner[0]), lerpf(b[1], b[3], corner[1]))
			state.car = road.pose(s, g.route.mainLane, 1)
			state.station = s
			state.feet = p
			state.foot_s = road.project(p, s)
			file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
			file.store_var(state)
			file.close()
			check(g.load_trip(), "not read at %.0f" % s)
			check(not g.driving and g.clear_foot(g.feet) and not road.blocked(g.feet, 0.244, g.foot_s), "inside house %s at %.0f" % [one.id, s])
			check(absf(g.feet.y - road.floor_y(g.feet, g.foot_s)) < 0.01, "not on the ground at %.0f" % s)
			far = maxf(far, g.feet.distance_to(p))
			if corner[0] != 0.5: continue
			g.recovery.stand(g)
			check(g.recovery.boards(g), "R does not bring them to the car at %.0f" % s)
	# The same in the middle of every hedge.
	for one in said.hedges:
		var m: Array = one.line[one.line.size() / 2]
		var p := Vector3(m[0], 0, m[1])
		var s: float = road.project(p)
		if s < road.data.start + 40.0 or s > road.data.end - 40.0: continue
		state.car = road.pose(s, g.route.mainLane, 1)
		state.station = s
		state.feet = p
		state.foot_s = s
		file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(state)
		file.close()
		check(g.load_trip(), "not read by the hedge at %.0f" % s)
		check(not g.driving and g.clear_foot(g.feet) and not road.blocked(g.feet, 0.244, g.foot_s), "inside a hedge at %.0f" % s)
		check(absf(g.feet.y - road.floor_y(g.feet, g.foot_s)) < 0.01, "not on the ground by the hedge at %.0f" % s)
		far = maxf(far, g.feet.distance_to(p))
	DirAccess.remove_absolute(g.save_base + ".manual")
	print("the furthest was set down %.0f m away" % far)


func _seen():
	var row := Houses.new()
	root.add_child(row)
	check(row.setup(null, {"color": "ffd9a0", "glow": 2.0, "dusk": [0.25, 0.7], "away": 0.0}), "the row does not open")
	check(row.houses == said.houses.size(), "the row and the walls are not of one kind")
	var doors: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts/doors.json"))
	check(row.lamps.reduce(func(sum, l): return sum + l.lights.size(), 0) == doors.size(), "a door without a lamp")
	for door in doors: check(door.height > 1.9 and door.width > 0.8, "nobody gets through a door of %s by %s" % [door.width, door.height])
	row.fronts.fill(road.pose(16350, 0).origin)
	await process_frame
	check(row.counts().near_triangles > 1000, "no walls near by")
