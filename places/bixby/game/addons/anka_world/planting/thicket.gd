extends "grove.gd"
## Plants by the hundred thousand, such as the scrub on a hillside, grown around the eye as it moves. The forms and materials are those of grove.gd, but nothing is
## kept that is out of sight: a function tells what stands in a square of ground, on other threads, whenever that square comes near.
##
##   var scrub := Thicket.new()
##   add_child(scrub)
##   scrub.open("res://assets/plants", {"far": 400.0})
##   scrub.take(growth, "scrub", ["coyote", "sage"])      # see growth.gd: scrub(Rect2) -> PackedFloat32Array
##   scrub.follow(camera.position)            # every frame
##   scrub.carry_over(by)                     # when the whole world moves under the eye, as onward/road.gd does. Whole tiles only: see fits()
##   scrub.forget(Rect2(...))                 # there is something else to tell about that ground
##
## Trees that stand by themselves are lit like balls and want {"level": 0.15} in open(). What closes into a cover, as scrub does, keeps the 0.62 that stands there.
##
## A kind may have been grown in several shapes, `shapes` in tools/planting: each plant takes the one nearest to its own height and breadth.
## A row is ROW floats: number of the kind, x, y, z, turn, height and breadth in metres, and its tone in sRGB as 65536 r + 256 g + b with bytes, or -1.
## If whoever tells of them also has slopes(what, rows) -> PackedFloat32Array, with how the ground climbs to the east and to the south under each row, or nothing, then plants lie along it.

const Threads := preload("../threads.gd")
const Simple := preload("../display/simple.gd")
const Bits := preload("../display/bits.gd")
const ROW := 8
## How much of a colour a plant takes, and how much lighter it gets.
const TAKES := [0.65, 1.2]
# "shade": metres to which plants throw shade, more than `near` and `mid` at most, whichever form is drawn there. None beyond, and so no "far_shadows".
# Without it each form throws its own as far as it is drawn.
const SCRUB := {"near": 24.0, "mid": 80.0, "far": 420.0, "band": 6.0, "tile": 48.0, "step": 4.0, "breeze": 0.06, "tasks": 6, "level": 0.62}

var kinds: Array = []
var _from: Object
var _what: StringName
var _tiles := {}
var _look: ShaderMaterial
var _shapes := []
var _task := -1
var _batch: Array = []
var _made: Array = []
var _sort := -1
var _sorting := []
var _gathered := Vector3.INF
# Squares that are wanted, the nearest last, and where the eye was when they were listed.
var _queue := []
var _listed := Vector3.INF
# Where the squares' own zero lies in the world: it moves with the world, so squares of any width go along over any distance.
var _grid := Vector2.ZERO
# With "spend" (milliseconds a frame) squares are grown here, piece by piece, and not on other threads: the square that is being grown, what is left of it and what there is.
var _slow := {}
var _pane: ArrayMesh
var _shown := 0
var _preparing := false
var _gen := 0
var _exited := false
var failed := false


func open(folder: String, more := {}) -> bool:
	if not super.open(folder, SCRUB.merged(more, true)): return false
	if profile.has("shade"):
		profile.shade = clampf(profile.shade, profile.near, profile.mid)
		profile.far_shadows = false
		if profile.shade <= profile.near: profile.mid_shadows = false
	return true


func _shade() -> float: return profile.get("shade", profile.near)


func clear() -> void:
	_rest()
	for tile in _tiles.values():
		if tile.node: tile.node.free()
	super()
	_from = null
	kinds = []
	_tiles = {}
	_shapes = []
	_sorting = []
	_gathered = Vector3.INF
	_queue = []
	_slow = {}
	_grid = Vector2.ZERO
	_listed = Vector3.INF
	_pane = null
	_look = null
	_shown = 0
	_preparing = false
	_gen += 1
	failed = false


# Until nobody else works for it. What they made is dropped.
func _rest() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_group_task_completion(_task)
	if _sort >= 0: WorkerThreadPool.wait_for_task_completion(_sort)
	_task = -1
	_sort = -1


## Whether the world can move by that much without anything being grown anew: by any, since the squares' zero moves along.
func fits(_by: Vector3) -> bool: return true


## Everything moves by that much, the function that tells what stands somewhere as well. `origin` as in origin.gdshaderinc.
func carry_over(by: Vector3, origin := Vector2.ZERO) -> void:
	_wait()
	for mat in _materials: mat.set_shader_parameter("anka_origin", origin)
	_slow = {}
	_grid += Vector2(by.x, by.z)
	for key in _tiles:
		var tile: Dictionary = _tiles[key]
		tile.base += by
		if tile.node: tile.node.position = tile.base
	for kind in _kinds.values():
		for node in kind.forms + kind.shades: node.position += by
	if _gathered.is_finite(): _gathered += by
	_listed = Vector3.INF


## What stands there is asked for again.
func forget(part: Rect2) -> void:
	_wait()
	_slow = {}
	var size: float = profile.tile
	for key in _tiles.keys():
		if Rect2(Vector2(key) * size + _grid, Vector2.ONE * size).intersects(part): _let_go(key)


func _let_go(key: Vector2i) -> void:
	if _tiles[key].node: _tiles[key].node.queue_free()
	_shown -= _tiles[key].rows.size() / ROW
	_tiles.erase(key)
	_listed = Vector3.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: _rest()


## Whose method tells what stands in a square, and the kinds that its rows count. It is called on other threads. Other plants than before begin anew,
## with materials that want their light and air again.
func take(from: Object, what: StringName, names: Array) -> void:
	if _pane: clear()
	_from = from
	_what = what
	kinds = names


## Somebody else tells from now on, of the same kinds. What has been told already stays: see forget().
func ask(from: Object) -> void:
	_wait()
	_slow = {}
	_listed = Vector3.INF
	_from = from


## The material of all that stands far off, for whoever adds air to it.
func afar() -> ShaderMaterial:
	if _pane == null: _begin()
	return _look


func _begin() -> void:
	if failed: return
	var seen := _begin_head()
	var state := {"image": null}
	for kind in kinds:
		if failed: return
		_begin_kind(kind, seen, state)
	if not failed: _begin_tail()


## Frame-budgeted setup of materials and species meshes via Bits (1 species per step).
func begin_bits(bits: Bits) -> void:
	if _pane != null or _preparing or failed or _exited: return
	_preparing = true
	var gen := _gen
	var state := {"seen": null, "image": null}
	bits.add(func():
		if not is_instance_valid(self) or _exited or _gen != gen: return
		state.seen = _begin_head()
		if failed: _preparing = false)
	for kind in kinds:
		var k: String = kind
		bits.add(func():
			if not is_instance_valid(self) or _exited or _gen != gen or failed: return
			_begin_kind(k, state.seen, state)
			if failed: _preparing = false)
	bits.add(func():
		if not is_instance_valid(self) or _exited or _gen != gen: return
		if not failed: _begin_tail()
		_preparing = false)


func _begin_head() -> ImageTexture:
	var seen := picture(_folder.path_join("far.bin"))
	var faces := picture(_folder.path_join("far_n.bin"))
	if seen == null or faces == null:
		failed = true
		return null
	_pane = _panes()
	_look = _material(_afar(), profile.mid, profile.far)
	_look.set_shader_parameter("map", seen)
	_look.set_shader_parameter("faces", faces)
	_look.set_shader_parameter("cells", Vector2(book.far.across * 3, book.far.down))
	_look.set_shader_parameter("level", profile.level)
	return seen


func _begin_kind(kind: String, seen: ImageTexture, state: Dictionary) -> void:
	if failed or seen == null: return
	if not book.get("plants", {}).has(kind):
		push_error("No plant " + kind)
		failed = true
		return
	if _open_kind(kind).is_empty():
		failed = true
		return
	var variants := []
	var mean := Vector3.ZERO
	# Sheets that tools/planting grew before it told the mean colours have none.
	for v in book.plants[kind].variants:
		variants.append([int(v.far), float(v.side), float(v.height), 2.0 * float(v.reach)])
		var one := Vector3.ZERO
		if v.has("mean"): one = Vector3(v.mean[0], v.mean[1], v.mean[2]).max(Vector3.ONE * 0.004)
		else:
			if state.image == null:
				state.image = seen.get_image()
				if state.image.is_compressed(): state.image.decompress()
			one = _mean(state.image, int(v.far))
		mean += one / book.plants[kind].variants.size()
	var takes: Array = book.plants[kind].get("takes", TAKES)
	_shapes.append({"variants": variants, "mean": mean, "takes": Vector2(takes[0], takes[1])})
	for many in _kinds[kind].forms + _kinds[kind].shades:
		many.multimesh.use_custom_data = true
		many.multimesh.custom_aabb = AABB(-Vector3.ONE * profile.mid * 2.0, Vector3.ONE * profile.mid * 4.0)


func _begin_tail() -> void:
	for mat in _materials: mat.set_shader_parameter("toned", true)


# What a plant's picture looks like on the whole, linear.
func _mean(image: Image, n: int) -> Vector3:
	var size: int = book.far.cell
	var across: int = book.far.across
	var part := image.get_region(Rect2i(n % across * 3 * size, n / across * size, size, size))
	var sum := Vector3.ZERO
	var all := 0.0
	for y in range(0, size, 4):
		for x in range(0, size, 4):
			var c := part.get_pixel(x, y)
			if c.a < 0.5: continue
			c = c.srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b)
			all += 1.0
	return (sum / maxf(all, 1.0)).max(Vector3.ONE * 0.004)


## Every drawn frame.
func follow(eye: Vector3) -> void:
	if _from == null or _preparing or failed or _exited: return
	if _pane == null:
		_begin()
		if failed: return
	var seen := in_world(self, eye)
	for mat in _materials: mat.set_shader_parameter("eye", seen)
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task): _show()
	if _sort >= 0 and WorkerThreadPool.is_task_completed(_sort): _lay_near()
	if _task < 0: _ask(eye)
	# What stands near is sorted anew when the eye has moved, or more of it has grown.
	if _sort < 0 and eye.distance_to(_gathered) > profile.step:
		_gathered = eye
		var rows := []
		var reach: float = profile.mid + profile.step
		for key in _tiles:
			if _tiles[key].rows.size() and _away(key, eye) < reach: rows.append([_tiles[key].rows, _tiles[key].base, _tiles[key].climbs])
		var how := profile
		var shapes := _shapes
		var out := [{}]
		_sorting = out
		_sort = WorkerThreadPool.add_task(func(): out[0] = _gather(rows, eye, how, shapes))


## All that is in sight, at once: for a first picture, behind a curtain.
func fill(eye: Vector3) -> void:
	# During a restore the loading curtain can ask before the first
	# species arrives. Only begin_bits owns that unfinished setup.
	if _from == null or _preparing or failed or _exited: return
	_wait()
	_gathered = Vector3.INF
	follow(eye)
	while _task >= 0:
		_show()
		_ask(eye)
	while _slow or not _queue.is_empty(): _ask(eye, INF)
	if _sort >= 0: _lay_near()
	_gathered = Vector3.INF
	follow(eye)
	if _sort >= 0: _lay_near()


func _wait() -> void:
	if _task >= 0: _show()
	if _sort >= 0: _lay_near()


func _enter_tree() -> void:
	_exited = false


func _exit_tree() -> void:
	_exited = true
	_gen += 1
	_preparing = false
	_wait()
	Threads.settle()


func _away(key: Vector2i, eye: Vector3) -> float:
	var size: float = profile.tile
	var low := Vector2(key) * size + _grid
	var at := Vector2(eye.x, eye.z)
	return at.distance_to(at.clamp(low, low + Vector2.ONE * size))


func _ask(eye: Vector3, spend := -1.0) -> void:
	var size: float = profile.tile
	# What is wanted, and in which order, changes with the eye and not with every frame.
	if eye.distance_to(_listed) > size * 0.25:
		for key in _tiles.keys():
			if _away(key, eye) > profile.far + size * 2.0: _let_go(key)
		_listed = eye
		var n := ceili(profile.far / size)
		var middle := Vector2i(floori((eye.x - _grid.x) / size), floori((eye.z - _grid.y) / size))
		var wanted := []
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var key := middle + Vector2i(i, j)
				if _tiles.has(key) or (_slow and _slow.key == key): continue
				var away := _away(key, eye)
				if away < profile.far: wanted.append([away, key])
		wanted.sort_custom(func(a, b): return a[0] > b[0])
		# The nearest last, where it is cheapest to take away.
		_queue = wanted.map(func(row): return row[1])
	if spend < 0.0: spend = profile.get("spend", 0.0)
	if spend > 0.0:
		_grow_some(spend)
		return
	if _queue.is_empty(): return
	# Godot refuses to free whoever has a method running on another thread. So those get all that they need, and nothing of this node.
	var batch := []
	while batch.size() < int(profile.tasks) and not _queue.is_empty(): batch.append(_queue.pop_back())
	var made := []
	made.resize(batch.size())
	var from := _from
	var what := _what
	var shapes := _shapes
	var across: int = book.far.across
	var grid := _grid
	_batch = batch
	_made = made
	_task = WorkerThreadPool.add_group_task(func(k): made[k] = _grow(Rect2(Vector2(batch[k]) * size + grid, Vector2.ONE * size), from, what, shapes, across), batch.size())


# Metres to a side of the pieces in which a square is grown where no other thread does it.
const PIECE := 48.0


# Some milliseconds of growing, here: at least one piece of one square, the nearest square first, and each square shown as soon as it is whole.
func _grow_some(spend: float) -> void:
	var end := Time.get_ticks_usec() + (int(spend * 1000.0) if is_finite(spend) else 1 << 40)
	while true:
		if _slow.is_empty():
			if _queue.is_empty(): return
			var key: Vector2i = _queue.pop_back()
			var size: float = profile.tile
			var n := maxi(1, ceili(size / PIECE - 0.01))
			var parts := []
			for i in n:
				for j in n: parts.append(Rect2(Vector2(key) * size + _grid + Vector2(i, j) * size / n, Vector2.ONE * size / n))
			_slow = {"key": key, "parts": parts, "made": {}}
		var part: Rect2 = _slow.parts.pop_back()
		var more := _grow(part, _from, _what, _shapes, book.far.across)
		_slow.made = more if _slow.made.is_empty() else _joined(_slow.made, more)
		if _slow.parts.is_empty():
			_show_one(_slow.key, _slow.made)
			_slow = {}
		if Time.get_ticks_usec() >= end: return


static func _joined(a: Dictionary, b: Dictionary) -> Dictionary:
	if b.rows.is_empty(): return a
	if a.rows.is_empty(): return b
	a.rows.append_array(b.rows)
	a.far.append_array(b.far)
	# Slopes are told for all or for none.
	if a.climbs.size() and b.climbs.size(): a.climbs.append_array(b.climbs)
	else: a.climbs = PackedFloat32Array()
	a.box = a.box.merge(b.box)
	return a


static var _simple := Simple.needed()


# Many threads at once run this and what it calls: see threads.gd about types.
static func _grow(square: Rect2, from: Object, what: StringName, shapes: Array, across: int) -> Dictionary:
	var rows: PackedFloat32Array = from.call(what, square)
	var climbs: PackedFloat32Array = from.call(&"slopes", what, rows) if from.has_method(&"slopes") else PackedFloat32Array()
	if climbs.size() != rows.size() / ROW * 2: climbs = PackedFloat32Array()
	var out := PackedFloat32Array()
	out.resize(rows.size() / ROW * 16)
	var low := Vector3.INF
	var high := -Vector3.INF
	var n := 0
	for i in range(0, rows.size(), ROW):
		var shape: Dictionary = shapes[int(rows[i])]
		var variant: Array = shape.variants[_variant(rows, i, shape.variants)]
		_pose(out, n, rows, i, variant)
		if climbs: _lean(out, n, climbs[i / ROW * 2], climbs[i / ROW * 2 + 1])
		var tint := _tint(rows[i + 7], shape.mean, shape.takes)
		out[n + 12] = variant[0]
		out[n + 13] = variant[1]
		out[n + 14] = across
		if _simple:
			# Numbers of half the length there: whole up to 2048 and no further.
			out[n + 14] = across + 64.0 * floorf(minf(tint.z * 16.0, 31.0))
			out[n + 15] = floorf(minf(tint.x * 16.0, 31.0)) * 64.0 + floorf(minf(tint.y * 32.0, 63.0))
		else:
			out[n + 15] = floorf(minf(tint.x * 128.0, 255.0)) * 65536.0 + floorf(minf(tint.y * 128.0, 255.0)) * 256.0 + floorf(minf(tint.z * 128.0, 255.0))
		var at := Vector3(rows[i + 1], rows[i + 2], rows[i + 3])
		var tall: float = variant[2]
		var reach: float = variant[3]
		var broad := rows[i + 6] if rows[i + 6] > 0.0 else rows[i + 5] / tall * reach
		var side := Vector3(broad, broad * (absf(climbs[i / ROW * 2]) + absf(climbs[i / ROW * 2 + 1])) if climbs else 0.0, broad)
		low = low.min(at - side)
		high = high.max(at + side + Vector3(0, rows[i + 5] * 1.1, 0))
		n += 16
	return {"rows": rows, "climbs": climbs, "far": out, "box": AABB(low, high - low) if n else AABB()}


# Of a kind that was grown in several shapes, the one that is stretched least to be as high and as broad as this plant: a slender crown pulled wide lies
# in plates, with leaves as long as a hand is broad. Among those about as good it is a throw of dice, and so among all where every one has the same shape.
static func _variant(rows: PackedFloat32Array, i: int, variants: Array) -> int:
	var dice := hash(Vector2i(roundi(rows[i + 1] * 10.0), roundi(rows[i + 3] * 10.0)))
	var many := variants.size()
	if many < 2 or rows[i + 6] <= 0.0: return posmod(dice, many)
	var fits := PackedFloat32Array()
	var best := INF
	for variant: Array in variants:
		var up := log(rows[i + 5] / float(variant[2]))
		var out := log(rows[i + 6] / float(variant[3]))
		# How much it is pulled out of shape counts whole, how much larger it is made a third.
		fits.append(absf(out - up) + absf(out + up) / 6.0)
		best = minf(best, fits[-1])
	var good := PackedInt32Array()
	for v in many:
		if fits[v] < best + 0.08: good.append(v)
	return good[posmod(dice, good.size())]


static func _pose(out: PackedFloat32Array, n: int, rows: PackedFloat32Array, i: int, variant: Array) -> void:
	var reach: float = variant[3]
	var tall: float = variant[2]
	# 0 for as broad as it is made.
	var wide := rows[i + 6] / reach if rows[i + 6] > 0.0 else rows[i + 5] / tall
	var c := cos(rows[i + 4]) * wide
	var s := sin(rows[i + 4]) * wide
	out[n] = c
	out[n + 2] = s
	out[n + 3] = rows[i + 1]
	out[n + 5] = rows[i + 5] / tall
	out[n + 7] = rows[i + 2]
	out[n + 8] = -s
	out[n + 10] = c
	out[n + 11] = rows[i + 3]


# Along a slope that climbs so much to the east and to the south. What is upright stays so. Up and down the slope it gets narrower on the map, halfway to as long as it was, or its leaves would be drawn out.
static func _lean(out: PackedFloat32Array, n: int, east: float, south: float) -> void:
	var steep := east * east + south * south
	if steep < 1e-6: return
	var less := (pow(1.0 + steep, -0.25) - 1.0) / steep
	for k in [0, 2]:
		var up := less * (east * out[n + k] + south * out[n + k + 8])
		out[n + k] += up * east
		out[n + k + 8] += up * south
	out[n + 4] = east * out[n] + south * out[n + 8]
	out[n + 6] = east * out[n + 2] + south * out[n + 10]


# A plant keeps some of its own green: a photograph has the ground between its leaves as well. `takes` in the sheet says how much of a colour it takes and how much lighter than itself it may get, at most 1.9: for shrubs of many kinds and for blossom, whose colours somebody chose.
static func _tint(tone: float, mean: Vector3, takes := Vector2(TAKES[0], TAKES[1])) -> Vector3:
	if tone < 0.0: return Vector3.ONE
	var all := int(tone)
	var c := Color8(all >> 16, (all >> 8) & 255, all & 255).srgb_to_linear()
	return Vector3.ONE.lerp(Vector3(c.r, c.g, c.b) / mean, takes.x).clamp(Vector3.ONE * 0.45, Vector3.ONE * minf(takes.y, 1.9))


func _show() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	for k in _batch.size(): _show_one(_batch[k], _made[k])


func _show_one(key: Vector2i, made: Dictionary) -> void:
	var tile := {"rows": made.rows, "climbs": made.climbs, "node": null, "base": Vector3.ZERO}
	_tiles[key] = tile
	if made.far.is_empty(): return
	_shown += made.rows.size() / ROW
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.custom_aabb = made.box
	many.mesh = _pane
	many.instance_count = made.far.size() / 16
	Simple.pour(many, made.far)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if profile.get("far_shadows", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	tile.node = node
	# New ones near the eye have to show in the forms for near as well.
	if _away(key, _gathered) < profile.mid: _gathered = Vector3.INF


static func _gather(tiles: Array, eye: Vector3, how: Dictionary, shapes: Array) -> Dictionary:
	var lists := {}
	var step: float = how.step
	var near: float = how.near
	var from: float = near - float(how.band) - step
	var mid := float(how.mid) + step
	var shade := float(how.get("shade", near)) + step
	near += step
	for tile: Array in tiles:
		var rows: PackedFloat32Array = tile[0]
		var base: Vector3 = tile[1]
		var climbs: PackedFloat32Array = tile[2]
		for i in range(0, rows.size(), ROW):
			var d := (Vector3(rows[i + 1], rows[i + 2], rows[i + 3]) + base).distance_to(eye)
			if d > mid: continue
			var k := int(rows[i])
			var shape: Dictionary = shapes[k]
			var v := _variant(rows, i, shape.variants)
			var row := PackedFloat32Array()
			row.resize(16)
			_pose(row, 0, rows, i, shape.variants[v])
			if climbs: _lean(row, 0, climbs[i / ROW * 2], climbs[i / ROW * 2 + 1])
			row[3] += base.x
			row[7] += base.y
			row[11] += base.z
			var tint := _tint(rows[i + 7], shape.mean, shape.takes)
			row[12] = tint.x
			row[13] = tint.y
			row[14] = tint.z
			if d < near: _add(lists, Vector3i(k, v, 0), row)
			if d > from: _add(lists, Vector3i(k, v, 1), row)
			if d < shade: _add(lists, Vector3i(k, v, 2), row)
	return lists


static func _add(lists: Dictionary, key: Vector3i, row: PackedFloat32Array) -> void:
	if not lists.has(key): lists[key] = []
	lists[key].append(row)


func _lay_near() -> void:
	WorkerThreadPool.wait_for_task_completion(_sort)
	_sort = -1
	for k in kinds.size():
		var kind: Dictionary = _kinds[kinds[k]]
		for f in kind.forms.size():
			var rows: Array = _sorting[0].get(Vector3i(k, f / 2, f % 2), [])
			_put(kind.forms[f], rows)
			if f % 2 == 0: _put(kind.shades[f / 2], _sorting[0].get(Vector3i(k, f / 2, 2), []))


static func _put(node: MultiMeshInstance3D, rows: Array) -> void:
	node.position = Vector3.ZERO
	var all := PackedFloat32Array()
	for row in rows: all.append_array(row)
	var many := node.multimesh
	node.visible = not rows.is_empty()
	many.instance_count = rows.size()
	if rows.is_empty(): return
	many.custom_aabb = AABB(Vector3(all[3], all[7], all[11]) - Vector3.ONE * 300.0, Vector3.ONE * 600.0)
	Simple.pour(many, all)


func counts() -> Dictionary:
	var out := super.counts()
	out.plants = _shown
	return out
