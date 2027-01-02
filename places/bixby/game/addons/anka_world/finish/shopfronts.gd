extends RefCounted
## Trade-matched shop pavement dressing: places tables, stools, carts, racks, flowers, boxes,
## tyres, boards and tubs in front of ground-floor shops according to each shop's trade and sign
## from `data/shopfronts.json` (and optional precomputed `shopfronts.bin`).
##
## Uses public `Fronts.sign_row()`, `fronts.shop_strips()` and `fronts.strip_place(i)` without
## touching private fields or story data.

const Trade := preload("../roadside/trade.gd")
const Fronts := preload("../fronts/fronts.gd")
const Threads := preload("../threads.gd")

const ACROSS := 13
const DEEP := 8
const SQUARE := 0.4
const ROW := 6
const KINDS := ["table", "chair", "easel", "sunshade", "stand", "crates", "coffee_table", "stool", "cart", "low_table"]
const TABLES := ["low_table", "coffee_table", "table"]
const LARGER := {"coffee_table": 1.25}
const SITS := ["sit", "sit_eat", "low", "low_eat", "low_talk"]
const PLASTIC := ["chair", "stool", "low_table"]
const OWN := ["board", "rail", "flowers", "boxes", "tyres"]
const BESIDE := [0.0, 0.4, -0.4, 0.8, -0.8]

var how := {}
var people: Array = []
var groups: Array = []
var _plants := {}
var _things := {}
var _taken := {}
var _task := -1


static func square(k: int) -> Vector3:
	return Vector3((k % ACROSS - (ACROSS - 1) / 2) * SQUARE, 0.0, 0.3 + (k / ACROSS) * SQUARE)


static func _under(middle: float, from: float, size: Vector2) -> PackedInt64Array:
	var out := PackedInt64Array([0, 0, 0, 0])
	if absf(middle) + size.x * 0.5 > (ACROSS * 0.5 + 0.25) * SQUARE or from + size.y > DEEP * SQUARE + 0.35:
		return PackedInt64Array()
	for k in ACROSS * DEEP:
		var at := square(k)
		if absf(at.x - middle) < size.x * 0.5 and at.z > from - 0.1 and at.z < from + size.y:
			out[k >> 5] |= 1 << (k & 31)
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		Threads.finish(_task)
		_task = -1


## Compute trade-matched pavement sets in background (if `bin_path` exists) or synchronously from `fronts` + `footing`.
func begin(finish: Node, cfg: Dictionary, words: Array, bin_path := "", footing: Object = null) -> void:
	if cfg.is_empty() or words.is_empty() or finish == null or finish.fronts == null:
		return
	how = cfg.duplicate(true)
	var base_sets: Dictionary = finish.how.get("things", {}).get("company", {}).get("kinds", {})
	how["sets"] = base_sets.merged(how.get("sets", {}), true)
	if not bin_path.is_empty() and FileAccess.file_exists(bin_path):
		var room := FileAccess.get_file_as_bytes(bin_path).to_int32_array()
		_task = WorkerThreadPool.add_task(_reckon_bin.bind(finish.fronts, words, room))
	else:
		_reckon_live(finish.fronts, words, footing)


## Replace finish's dressed company items with the trade-matched items before `_stand()`.
func apply_things(finish: Node) -> void:
	if _task >= 0:
		Threads.finish(_task)
		_task = -1
	if how.is_empty() or _things.is_empty():
		return
	for kind in KINDS + OWN:
		finish._things[kind] = _things.get(kind, [])
	for kind in _things:
		if kind not in KINDS + OWN:
			finish._things[kind] = finish._things.get(kind, []) + _things[kind]


## Add extra ware meshes (`board`, `rail`, `flowers`, `boxes`, `tyres`) to `finish.near` after `_stand()`.
func add_wares(finish: Node) -> void:
	if how.is_empty() or _things.is_empty():
		return
	for kind in OWN:
		var poses: Array[Transform3D] = finish.poses(kind)
		if poses.is_empty(): continue
		var mesh: ArrayMesh = _ware_mesh(kind)
		if mesh != null:
			finish.near.add(mesh, poses, true, finish._tints(kind, ["ffffff"]))


## Convenience wrapper: apply both `_things` and `near` wares.
func fit(finish: Node) -> void:
	apply_things(finish)
	add_wares(finish)


## Add potted shrubs from shopfront sets to `grove` before `grove.finish()`.
func plant(grove: Node) -> void:
	if grove == null: return
	for kind in _plants:
		grove.plant(kind, _plants[kind])
	_plants.clear()


static func _ware_mesh(kind: String) -> ArrayMesh:
	match kind:
		"board": return Trade.board()
		"rail": return Trade.rail()
		"flowers": return Trade.flowers()
		"boxes": return Trade.boxes()
		"tyres": return Trade.tyres()
	return null


func _names_table(words: Array) -> Array:
	var share_map: Dictionary = how.get("share", {})
	var default_share := float(share_map.get("other", 0.5))
	var menus: Dictionary = how.get("menus", {})
	var trades: Dictionary = how.get("trades", {})
	var named_map: Dictionary = how.get("names", {})
	var out := []
	for word in words:
		var say := str(word.say) if word is Dictionary else str(word)
		var trade := str(word.get("trade", "")) if word is Dictionary else ""
		var entry: Dictionary = named_map.get(say, {}).duplicate(true)
		if not entry.has("menu"): entry["menu"] = int(menus.get(trade, -1))
		if not entry.has("sets"): entry["sets"] = trades.get(trade, {})
		if not entry.has("share"): entry["share"] = float(share_map.get(trade, default_share))
		out.append(entry)
	return out


func _reckon_bin(fronts: Node, words: Array, room: PackedInt32Array) -> void:
	if room.is_empty() or room[0] != fronts._records.size() / fronts.FIELDS:
		return
	var ways := {}
	for sid in how.sets:
		var one: Dictionary = how.sets[sid]
		ways[sid] = BESIDE.map(func(u): return _under(u, float(one.get("wall", how.get("wall", 0.9))), Vector2(float(one.size[0]), float(one.size[1]))))
	var dice := RandomNumberGenerator.new()
	var names := _names_table(words)
	var records: PackedFloat32Array = fronts._records
	for at in range(1, room.size(), ROW):
		var i := room[at]
		if records[i * fronts.FIELDS + 16] == 0.0: continue
		var row_idx := Fronts.sign_row(records[i * 20 + 19], words.size())
		var said: Dictionary = names[clampi(row_idx, 0, names.size() - 1)]
		dice.seed = i * 7919 + 13
		if dice.randf() > float(said.share): continue
		var wide := records[i * 20 + 16] * 0.5 + 0.4
		var sid := _pick(said.sets, dice, func(set_name): return _beside(ways[set_name], room, at, float(how.sets[set_name].size[0]), wide) >= 0)
		if sid.is_empty(): continue
		var one: Dictionary = how.sets[sid]
		var n := _beside(ways[sid], room, at, float(one.size[0]), wide)
		var shop: Transform3D = fronts.strip_place(i)
		shop.origin.y = float(room[at + 1]) / 1000.0
		_put(shop * Transform3D(Basis.IDENTITY, Vector3(BESIDE[n], 0.0, float(one.get("wall", how.get("wall", 0.9))))), one, said, dice)


func _reckon_live(fronts: Node, words: Array, footing: Object) -> void:
	var strips: PackedInt32Array = fronts.shop_strips()
	if strips.is_empty(): return
	var names := _names_table(words)
	var dice := RandomNumberGenerator.new()
	var records: PackedFloat32Array = fronts._records
	var base_y := float(footing.kerb) if footing != null and "kerb" in footing else 0.0
	for i in strips:
		if records[i * fronts.FIELDS + 16] == 0.0: continue
		var row_idx := Fronts.sign_row(records[i * 20 + 19], words.size())
		var said: Dictionary = names[clampi(row_idx, 0, names.size() - 1)]
		dice.seed = i * 7919 + 13
		if dice.randf() > float(said.share): continue
		var wide := records[i * 20 + 16] * 0.5 + 0.4
		var shop: Transform3D = fronts.strip_place(i)
		shop.origin.y = base_y
		var wall_off := float(how.get("wall", 0.9))
		var sid := _pick(said.sets, dice, func(set_name):
			var one: Dictionary = how.sets.get(set_name, {})
			if one.is_empty() or float(one.size[0]) * 0.5 > wide: return false
			if footing == null or not footing.has_method("hit"): return true
			var center := shop * Vector3(0.0, 0.5, float(one.get("wall", wall_off)) + float(one.size[1]) * 0.5)
			return footing.hit(shop.origin + Vector3.UP * 0.5, center, 0.35) < 0.0)
		if sid.is_empty(): continue
		var one: Dictionary = how.sets[sid]
		_put(shop * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, float(one.get("wall", wall_off)))), one, said, dice)


static func _pick(sets: Dictionary, dice: RandomNumberGenerator, fits: Callable) -> String:
	var left := sets.duplicate()
	while not left.is_empty():
		var sum := 0.0
		for sid in left: sum += float(left[sid])
		var lot := dice.randf() * sum
		for sid: String in left:
			lot -= float(left[sid])
			if lot > 0.0: continue
			if sid == "nothing": return ""
			if fits.call(sid): return sid
			left.erase(sid)
			break
		if lot > 0.0: break
	return ""


static func _fits(need: PackedInt64Array, room: PackedInt32Array, at: int) -> bool:
	if need.is_empty(): return false
	for k in 4:
		if need[k] & room[at + 2 + k] != need[k]: return false
	return true


static func _beside(ways: Array, room: PackedInt32Array, at: int, size: float, wide: float) -> int:
	for n in BESIDE.size():
		if absf(BESIDE[n]) + size * 0.5 <= wide and _fits(ways[n], room, at): return n
	return -1


func _put(foot: Transform3D, one: Dictionary, said: Dictionary, dice: RandomNumberGenerator) -> void:
	var ground := {}
	var nx := maxi(ceili(float(one.size[0]) / 0.5), 1)
	var nz := maxi(ceili(float(one.size[1]) / 0.5), 1)
	for u in nx + 1:
		for v in nz + 1:
			var p := foot * Vector3((float(u) / nx - 0.5) * float(one.size[0]), 0.0, float(v) / nz * float(one.size[1]))
			ground[Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))] = true
	for key in ground:
		if _taken.has(key): return
	_taken.merge(ground)
	var turn := foot.basis.get_euler().y
	var plastic: String = Trade.TONES[dice.randi() % Trade.TONES.size()]
	var tables: Array = one.things.filter(func(row): return row[0] in TABLES).map(func(row): return [Vector2(float(row[1]), float(row[2])), Vector2(dice.randfn(0.0, 0.04), dice.randfn(0.0, 0.04))])
	var moved := func(row: Array, by: float) -> Vector3:
		var at := Vector2(float(row[1]), float(row[2]))
		for table: Array in tables:
			if table[0].distance_to(at) < 0.9 and tables.all(func(other): return other[0].distance_to(at) >= table[0].distance_to(at)):
				return Vector3(at.x + table[1].x, 0.0, at.y + table[1].y)
		return Vector3(at.x + dice.randfn(0.0, by), 0.0, at.y + dice.randfn(0.0, by))
	var tones_map: Dictionary = how.get("tones", {})
	var plant_kind := str(how.get("plant", "shrub"))
	for row: Array in one.things:
		var kind: String = str(row[0])
		if kind == "easel" and int(said.get("menu", -1)) < 0: continue
		var p: Vector3 = foot * moved.call(row, 0.04)
		var out := [p.x, p.y, p.z, turn + deg_to_rad(float(row[3]) if row.size() > 3 else 0.0) + dice.randfn(0.0, 0.03 if kind in TABLES else 0.09), float(LARGER.get(kind, 1.0))]
		if kind == "plant":
			out[4] = dice.randf_range(0.62, 0.85)
			_things.get_or_add("tub", []).append(out)
			_plants.get_or_add(plant_kind, PackedFloat32Array()).append_array(PackedFloat32Array([p.x, p.y + 0.42 * out[4], p.z, out[3], out[4]]))
			continue
		if kind in PLASTIC: out.append_array([1.0, 1.0, 1.0, plastic])
		elif kind == "easel": out.append_array([1.0, 1.0, 1.0, "ffffff", int(said.menu)])
		elif tones_map.has(kind):
			var palette: Array = tones_map[kind]
			out.append_array([1.0, 1.0, 1.0, str(palette[dice.randi() % palette.size()])])
		_things.get_or_add(kind, []).append(out)
	var busy: bool = dice.randf() < float(said.get("busy", how.get("busy", 0.45)))
	for row: Array in one.get("people", []):
		var stays: bool = dice.randf() < float(said.get("there", how.get("there", 0.7)))
		if str(row[0]) != "serve" and not (busy and stays): continue
		var p: Vector3 = foot * moved.call(row, 0.03)
		people.append([row[0], p.x, p.y, p.z, turn + PI + deg_to_rad(float(row[3])) + dice.randfn(0.0, 0.06 if row[0] in SITS else 0.12)])
	var middle := foot * Vector3(0.0, 0.0, float(one.size[1]) * 0.5)
	groups.append([middle.x, middle.y, middle.z, turn, float(one.size[0]), float(one.size[1])])
