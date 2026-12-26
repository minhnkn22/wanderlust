extends SceneTree
# The measured houses up the hill: all of them stand on their own ground, none on the pavement or in the café, and nothing of the browser's row is left.
# Those beside the road are as solid as they look, and a trip saved where one stands now goes on outside of it.
const Game = preload("res://game.gd")
const Houses = preload("res://beach_houses.gd")
const DATA := "res://data/hillside"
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
	g.save_base = "user://test-hillside-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	said = JSON.parse_string(FileAccess.get_file_as_string(DATA + "/houses.json"))
	_places()
	_older()
	await _seen()
	if not failed: print("HILL HOUSES OK, %d of them" % said.houses.size())
	quit(1 if failed else 0)


func _walled(p: Vector3) -> bool:
	return road.walls.get(floori(p.x / 32), []).any(func(wall):
		var q: Vector3 = p * wall[0]
		return absf(q.x) < wall[1] + 0.02 and absf(q.z) < wall[2] + 0.02)


func _at(one: Dictionary, x: float, z: float) -> Vector3:
	return Transform3D(Basis(Vector3.UP, one.yaw), Vector3(one.at[0], 0, one.at[1])) * Vector3(x, 0, z)


# How far up the hill from the middle of the road.
func _up(p: Vector3) -> float:
	return (p * road.frame(road.project(p))).x


func _places():
	check(said.houses.size() > 170, "only %d houses" % said.houses.size())
	var measured := 0
	var solid := 0
	for one in said.houses:
		if one.seen: measured += 1
		check(not one.seen or one.off < 2.5, "house %s is not what the laser saw" % one.id)
		check(one.base > -1.0 and one.base < 140.0 and one.deep >= 0.0, "house %s stands at %.1f m" % [one.id, one.base])
		var near := _up(Vector3(one.at[0], 0, one.at[1])) < 60.0
		if near: solid += 1
		for part in one.parts:
			var b: Array = part.box
			check(part.eave >= 1.15 and part.eave + part.rise < 26.0, "house %s is %.1f m high" % [one.id, part.eave + part.rise])
			for i in 9:
				var p := _at(one, lerpf(b[0], b[2], (i % 3) / 2.0), lerpf(b[1], b[3], (i / 3) / 2.0))
				var s: float = road.project(p)
				if s > road.data.start + 1.0 and s < road.data.end - 1.0: check(_up(p) > road.kerb + 2.7, "house %s stands %.2f m from the middle of the road at %.0f" % [one.id, _up(p), s])
				if near: check(_walled(_at(one, lerpf(b[0], b[2], 0.02 + 0.48 * (i % 3)), lerpf(b[1], b[3], 0.02 + 0.48 * (i / 3)))), "house %s is air" % one.id)
	check(measured > 160, "only %d were measured" % measured)
	check(solid > 40, "only %d beside the road" % solid)
	# From the kerb to the café's door, and along the pavement.
	var shut := 0
	for s in range(int(road.data.start) + 5, int(road.data.end) - 5):
		for u in [road.kerb + 0.9, road.kerb + 2.0]:
			var p: Vector3 = road.pose(s, u).origin
			for wall in road.walls.get(floori(p.x / 32), []):
				var q: Vector3 = p * wall[0]
				# A street lamp may stand at the back of it, if one gets past.
				if u > road.kerb + 1.5 and wall[1] < 0.2 and wall[2] < 0.2 and (wall[0].origin * road.frame(s)).x > road.kerb + 2.2: continue
				if absf(q.x) < wall[1] + 0.245 and absf(q.z) < wall[2] + 0.245: shut += 1
	check(shut == 0, "the pavement is shut in %d places" % shut)
	for k in 40:
		var p: Vector3 = road.pose(road.shop_s, road.kerb + 0.5 + k * (road.frontage - road.kerb) / 40.0).origin
		check(not _walled(p), "a house stands before the café")


# Somebody saved in what is a house now.
func _older():
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	check(g.save_trip(), "nothing saved")
	var file := FileAccess.open(g.save_base + ".manual", FileAccess.READ)
	var state: Dictionary = file.get_var(false)
	file.close()
	state.driving = false
	var tried := 0
	for one in said.houses:
		var b: Array = one.parts[0].box
		var p := _at(one, (b[0] + b[2]) / 2, (b[1] + b[3]) / 2)
		var s: float = road.project(p)
		if _up(p) > 45.0 or s < road.data.start + 40.0 or s > road.data.end - 40.0: continue
		tried += 1
		state.car = road.pose(s, g.route.mainLane, 1)
		state.station = s
		state.feet = p
		state.foot_s = road.project(p, s)
		file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(state)
		file.close()
		check(g.load_trip(), "not read at %.0f" % s)
		check(not g.driving and g.clear_foot(g.feet) and not road.blocked(g.feet, 0.244, g.foot_s), "inside house %s at %.0f" % [one.id, s])
		g.recovery.stand(g)
		check(g.recovery.boards(g), "R does not bring them to the car at %.0f" % s)
	DirAccess.remove_absolute(g.save_base + ".manual")
	check(tried > 25, "only %d tried" % tried)


# As zlib has it.
static func _crc(bytes: PackedByteArray) -> int:
	var table := PackedInt64Array()
	for i in 256:
		var c := i
		for k in 8: c = (0xEDB88320 ^ (c >> 1)) if c & 1 else c >> 1
		table.append(c)
	var crc := 0xFFFFFFFF
	for b in bytes: crc = table[(crc ^ b) & 0xFF] ^ (crc >> 8)
	return crc ^ 0xFFFFFFFF


func _seen():
	var row := Houses.new()
	row.data = DATA
	root.add_child(row)
	check(row.setup(null, {"color": "ffd9a0", "glow": 2.0, "dusk": [0.25, 0.7], "away": 0.0}), "the houses do not open")
	check(row.houses == said.houses.size(), "the houses and the walls are not of one kind")
	# The walls that are drawn were made of the very houses that one bumps into, and each kind of door that has a lamp has one.
	var index: Dictionary = row.fronts.index
	var text := FileAccess.get_file_as_string(DATA + "/houses.json").strip_edges(false, true).to_utf8_buffer()
	check(index.made_from.buildings == said.houses.size() and index.made_from.houses == _crc(text), "the walls were made of other houses")
	var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "/styles.json"))
	var drawn := FileAccess.get_file_as_bytes(DATA + "/records.bin").to_float32_array()
	var due := 0
	for section in index.sections:
		for i in range(int(section.strips[0]), int(section.strips[0] + section.strips[1])):
			if index.kinds[int(drawn[i * int(index.fields) + 12])] in styles.lamps: due += 1
	check(due > 150 and row.lamps.reduce(func(sum, l): return sum + l.lights.size(), 0) == due, "%d doors want a lamp" % due)
	row.fronts.fill(road.pose(16350, 0).origin)
	await process_frame
	check(row.counts().near_triangles > 1000, "no walls near by")
	_shops(row, drawn)
	row.queue_free()
	# The beach has homes only, and theirs light the street as well.
	var beach := Houses.new()
	root.add_child(beach)
	check(beach.setup(null, {}), "the beach houses do not open")
	_evening(beach, 0)


# Every shop has a name in letters that are there, and none hangs twice where one reads both.
func _shops(row, drawn: PackedFloat32Array):
	var signs: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA + "/styles.json")).signs
	var faces: Dictionary = Houses.Fronts.Boards.fonts("res://data/shops")
	for one in signs: check(faces.has(one.font) and one.say, "no letters for %s" % one.say)
	var hung := []
	for i in range(0, drawn.size(), int(row.fronts.index.fields)):
		if row.fronts.index.kinds[int(drawn[i + 12])] == "store": hung.append([Vector2(drawn[i + 3], drawn[i + 11]) + Vector2(drawn[i], drawn[i + 8]) * drawn[i + 16] / 2.0, int(fposmod(drawn[i + 19] * 3.0, 1.0) * signs.size() * 0.9999)])
	check(hung.size() > 60, "only %d shops" % hung.size())
	check(row.fronts.materials()[0].get_shader_parameter("anka_front_trade") != null, "nobody asked for the names")
	for i in hung.size():
		for k in i: check(hung[i][1] != hung[k][1] or hung[i][0].distance_to(hung[k][0]) > 150.0, "%s hangs twice within %.0f m" % [signs[hung[i][1]].say, hung[i][0].distance_to(hung[k][0])])
	_evening(row, 5)


# A sky for sync().
class Rig extends RefCounted:
	var sun_direction := Vector3(0.0, 0.7, 0.7)
	var bright := 1.0
	func sky_light() -> Vector3: return Vector3.ONE * bright
	func sun_light() -> Vector3: return Vector3.ONE * bright


# As the game calls it each frame. By day no lamp stands behind a window. In the evening some do wherever one drives, those of shops among them.
func _evening(row, shops: int):
	var rig := Rig.new()
	row.sync(road.pose(16500, 0).origin, rig, 0.0, 0.0, true)
	check(row.glow.burning == 0 and row.glow.get_child_count() == 0, "lamps by day")
	rig.bright = 0.01
	var most := 0
	var sold := 0
	for s in range(int(road.data.start) + 200, int(road.data.end) - 200, 100):
		row.sync(road.pose(s, 0).origin, rig, 1.0, 0.0, true)
		most = maxi(most, row.glow.burning)
		for one in row.glow._shown.values(): sold += one.lamps.filter(func(l): return l[0].shop and l[1].visible).size()
	check(most > 20 and most < 140, "%d windows light the road at once" % most)
	check(sold >= shops, "%d shops are lit along the road" % sold)
	rig.bright = 1.0
	row.sync(road.pose(16500, 0).origin, rig, 0.0, 0.0)
	check(row.glow.burning == 0 and row.glow.get_child_count() == 0, "lamps stay on in the morning")
	# Whoever chose the low setting has none, and is not sent looking for them.
	var low := Houses.new()
	low.data = row.data
	root.add_child(low)
	check(low.setup(null, {}, true) and low.glow == null, "lamps in the low setting")
	low.sync(road.pose(16500, 0).origin, rig, 1.0, 0.0, true)
	low.queue_free()
