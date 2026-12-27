extends "res://addons/anka_world/people/gathering.gd"
# Who is on the beach and on the pier on a summer's day, by godot/regions/malibu_beach: an aerial photograph says where.
const DATA := "res://data/gathering.json"
const PIER := "res://data/pier.json"
const Bench := preload("res://addons/anka_world/props/bench.gd")
const Waterfront := preload("waterfront.gd")
const Soil := preload("soil.gd")
const Parked := preload("res://addons/anka_world/streets/lot_cars.gd")
const SEA: float = preload("sea.gd").LEVEL
# From a bench's middle to where one sits, as in road.gd.
const SEAT := 0.61
# Waves run up about a metre above still water. Whoever sits stays dry, whoever stands may get wet feet.
const DRY := SEA + 1.35
const WADE := SEA + 0.45
var blocks := {}
var _road
var _soil: Soil
var _area := Rect2()


static func available() -> bool:
	return FileAccess.file_exists(DATA)


func setup(scenery, road, stones: Array[Vector4], gently := false) -> void:
	_road = road
	if gently:
		await get_tree().process_frame
		if not is_inside_tree(): return
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var area := Rect2(plan.things[0].at[0], plan.things[0].at[1], 0, 0)
	for row in plan.people + plan.things: area = area.expand(Vector2(row.at[0], row.at[1]))
	_area = area.grow(3.0)
	_soil = Soil.new(scenery, _area)
	if gently:
		await get_tree().process_frame
		if not is_inside_tree(): return
	var rocks := {}
	for stone in stones:
		var cell := Vector2i(floori(stone.x / 4.0), floori(stone.y / 4.0))
		if not rocks.has(cell): rocks[cell] = []
		rocks[cell].append(stone)
	for kind in ["people", "things"]:
		if gently:
			var kept := []
			var since := Time.get_ticks_msec()
			for row in plan[kind]:
				if row.has("y") or _room(row, kind == "people" and not row.who.begins_with("chairs"), rocks): kept.append(row)
				if Time.get_ticks_msec() - since >= 10:
					await get_tree().process_frame
					if not is_inside_tree(): return
					since = Time.get_ticks_msec()
			plan[kind] = kept
		else:
			plan[kind] = plan[kind].filter(func(row): return row.has("y") or _room(row, kind == "people" and not row.who.begins_with("chairs"), rocks))
	if FileAccess.file_exists(PIER) and FileAccess.file_exists(Waterfront.PATH):
		var there := _on_the_pier(JSON.parse_string(FileAccess.get_file_as_string(PIER)).people)
		plan.people.append_array(there)
		for row in there: _area = _area.expand(Vector2(row.at[0], row.at[1]))
	await set_down(plan, "res://data/people", self, gently)
	_soil = null


# At the pier's rail, or on one of its benches, in the rows that the engine wants.
func _on_the_pier(rows: Array) -> Array:
	var bench: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Waterfront.PATH)).bench
	var out := []
	for row in rows:
		var at: Transform3D
		var made: Dictionary = row.duplicate()
		if row.has("bench"):
			var side: float = row.bench[1]
			var seat := Bench.seat(bench)
			# Somebody on a bench looks along its +Z, a person of the engine along -Z.
			at = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(side * _road.BENCH_OFFSET, 0, row.bench[0]))
			at = at * Transform3D(Basis(Vector3.UP, PI), Vector3(row.bench[2] * SEAT, 0, seat.z - _road.LEAN))
		else: at = Transform3D(Basis(Vector3.UP, PI + deg_to_rad(row.turn)), Vector3(row.u, 0, row.v))
		at = _road.deck * at
		made.merge({"at": [at.origin.x, at.origin.z], "y": at.origin.y, "yaw": at.basis.get_euler().y})
		out.append(made)
	return out


# The photograph's beach is not the game's to the metre: houses, boulders and the sea have the first right.
func _room(row: Dictionary, stands: bool, rocks: Dictionary) -> bool:
	var at := Vector3(row.at[0], 0, row.at[1])
	at.y = _soil.height(at.x, at.z)
	if is_nan(at.y) or at.y < (WADE if stands else DRY): return false
	for wall in _road.walls.get(floori(at.x / 32), []):
		var q: Vector3 = at * wall[0]
		if absf(q.x) < wall[1] + 0.8 and absf(q.z) < wall[2] + 0.8: return false
	if _road.on_deck(at): return false
	var cell := Vector2i(floori(at.x / 4.0), floori(at.z / 4.0))
	for i in 9:
		for stone in rocks.get(cell + Vector2i(i % 3 - 1, i / 3 - 1), []):
			if Vector2(stone.x - at.x, stone.y - at.z).length() < stone.z + 0.5: return false
	return true


# For those who are set down, in the terms of the engine.
func floor_height_at(p: Vector3) -> float:
	if _road.on_deck(p) and p.y < 1e3: return p.y
	return _soil.height(p.x, p.z) if _soil else NAN


func sync(delta: float, game, cut: bool) -> void:
	# A trip can be taken up again on a seat that somebody has taken meanwhile. They leave it to the player for as long as the player sits.
	kept_free = game.feet if game.seated else Vector3.INF
	step(delta, game.camera, full(game.hour, game.rain), cut)
	if cut: game.step_aside()


# Whether somebody or something of theirs stands in a walker's way. Who is already in it may step out.
func blocked(at: Vector3, r: float, before := Vector3.INF) -> bool:
	if not _area.has_point(Vector2(at.x, at.z)): return false
	for name in blocks:
		var block: Dictionary = blocks[name]
		if absf(block.at.x - at.x) > 1.5 or absf(block.at.z - at.z) > 1.5 or absf(block.at.y - at.y) > 2.0: continue
		if Parked.hits(Transform3D(Basis(Vector3.UP, block.rotation), block.at), Vector2(block.size.x, block.size.z) * 0.5, at, r, before): return true
	return false
