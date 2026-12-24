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
	# No wall ends above the sand that one walks on.
	var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts/styles.json"))
	var rows := FileAccess.get_file_as_bytes("res://data/fronts/boxes.bin").to_float32_array()
	check(rows.size() / 6 > 3000, "no walls")
	var foot: float = minf(styles.styles.plain.foot, styles.styles.plain.under.deep)
	var beside := 0
	for i in range(0, rows.size(), 6):
		if rows[i + 5] > 0.0: continue
		var a := Vector3(rows[i], 0, rows[i + 1])
		var b := Vector3(rows[i + 2], 0, rows[i + 3])
		var out := (a - b).cross(Vector3.UP).normalized()
		for t in [0.05, 0.5, 0.95]:
			for way in [0.35, -0.35]:
				var p: Vector3 = a.lerp(b, t) + out * float(way)
				var s: float = road.project(p)
				var sand: float = road.beach_y(s, (p * road.frame(s)).x)
				if not is_finite(sand): continue
				beside += 1
				check(sand > -foot, "a wall ends %.1f m over the sand at %.0f" % [-foot - sand, s])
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


# Somebody saved in the middle of what is a house now, and at each of its corners.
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
