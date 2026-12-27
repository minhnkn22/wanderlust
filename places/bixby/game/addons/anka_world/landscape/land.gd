extends Node3D
## Open ground out of a survey: a height at every point of a grid, drawn to the horizon and walked on.
##
##   var land := Land.new()
##   add_child(land)
##   land.material = my_ground
##   land.open(town.plan.land, "res://data/town")       # or any { file, cell, x, z, columns, rows }
##   town.footing.beyond = land                         # feet and wheels go on where the streets end
##   land.follow(camera.position)                       # every frame, until complete()
##
## Reading it takes a second, which another thread can spend: land.take(Land.Heights.read(what, folder)). `own` keeps it to a part of its ground, where another land goes on beside it.
##
## Cells marked in the file are somebody else's to draw, such as a town's roads. Both lie on the same planes, so nothing shows where they meet.
## The engine draws far pieces with fewer triangles. Their edges keep every point, so no piece ever gapes at its neighbour.

const Heights := preload("heights.gd")
const Threads := preload("../threads.gd")
# Cells along the side of a piece (larger on web to cut WebGL buffer / Metal allocation overhead 4x with identical geometry).
var piece_size := 128 if OS.has_feature("web") else 64

var material: Material
var cell := 1.0
var x := 0.0
var z := 0.0
var columns := 0
var rows := 0
## Still water. Nobody walks below it.
var water := -INF
## The steepest ground that somebody can stand on, as rise over run.
var steepest := 1.0
var pieces := {}
## Only what lies in here is drawn, in its own metres and whole cells.
var own := Rect2(-1e9, -1e9, 2e9, 2e9)
## Pieces built per follow() call; smaller on threadless web so no frame stalls.
var batch_size := 1 if OS.has_feature("web") else 8
## When true, build pieces incrementally on the main thread without WorkerThreadPool.
var incremental := OS.has_feature("web")
## The heights alone, for whoever asks on another thread or longer than this land lasts.
var heights: Heights
var _y := PackedFloat32Array()
var _taken := PackedByteArray()
var _left: Array[Vector2i] = []
var _task := -1
var _batch: Array[Vector2i] = []
var _made: Array = []
var _blind := DisplayServer.get_name() == "headless"
var _compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"


func open(what: Dictionary, folder: String) -> bool: return take(Heights.read(what, folder))


## What Heights.read() gave.
func take(read: Dictionary) -> bool:
	close()
	if read.is_empty(): return false
	heights = read.heights
	_taken = read.taken
	_y = heights.y
	cell = heights.cell
	x = heights.x
	z = heights.z
	columns = heights.columns
	rows = heights.rows
	for j in range(0, rows - 1, piece_size):
		for i in range(0, columns - 1, piece_size):
			if own.intersects(Rect2(x + i * cell, z + j * cell, piece_size * cell, piece_size * cell)): _left.append(Vector2i(i, j))
	return true


func close() -> void:
	_wait()
	for one in pieces.values(): one.queue_free()
	pieces.clear()
	_left.clear()
	_taken = PackedByteArray()
	_y = PackedFloat32Array()
	heights = null


func _exit_tree() -> void:
	_wait()
	Threads.settle()


## The ground there, on the same planes that are drawn. Beyond the grid it is as high as at its edge.
func height_at(px: float, pz: float) -> float: return heights.height_at(px, pz)


func inside(px: float, pz: float) -> bool:
	return px >= x and pz >= z and px < x + (columns - 1) * cell and pz < z + (rows - 1) * cell


## Whether somebody else draws the ground there.
func taken(px: float, pz: float) -> bool:
	return inside(px, pz) and _taken[floori((pz - z) / cell) * (columns - 1) + floori((px - x) / cell)] == 1


## The ground for feet and wheels: NAN in the water, where it is too steep, and off the grid.
func floor_at(px: float, pz: float) -> float:
	if not inside(px, pz): return NAN
	var y := height_at(px, pz)
	if y < water: return NAN
	var u := (px - x) / cell
	var v := (pz - z) / cell
	var at := floori(v) * columns + floori(u)
	var near := at if u - floorf(u) + v - floorf(v) <= 1.0 else at + columns + 1
	var rise := Vector2(_y[at + 1] - _y[near], _y[at + columns] - _y[near])
	return y if rise.length() <= steepest * cell else NAN


## All heights as a picture of metres, and the ground that it covers, for a sea that asks how deep it is.
func picture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(columns, rows, false, Image.FORMAT_RF, _y.to_byte_array()))


func frame() -> Rect2:
	return Rect2(x - cell * 0.5, z - cell * 0.5, columns * cell, rows * cell)


func complete() -> bool:
	return _left.is_empty() and _task < 0


## Makes the nearest missing pieces on other threads and shows them when they are done.
func follow(at: Vector3) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_task): return
		_show()
	if _left.is_empty(): return
	if is_inside_tree(): at -= global_position
	var here := Vector2((at.x - x) / cell, (at.z - z) / cell) - Vector2.ONE * piece_size * 0.5
	_left.sort_custom(func(a, b): return here.distance_squared_to(a) < here.distance_squared_to(b))
	var take_n := maxi(1, batch_size)
	if incremental:
		_make_inline(_left.slice(0, take_n))
		_left = _left.slice(take_n)
		return
	_make(_left.slice(0, take_n))
	_left = _left.slice(take_n)


func _only_rect() -> Rect2i:
	var only := Rect2i(Vector2i(maxi(ceili((own.position.x - x) / cell), 0), maxi(ceili((own.position.y - z) / cell), 0)), Vector2i.ZERO)
	only.end = Vector2i(mini(floori((own.end.x - x) / cell), columns), mini(floori((own.end.y - z) / cell), rows))
	return only


func _make_inline(batch: Array) -> void:
	var only := _only_rect()
	var deep := water - 3.0
	for first: Vector2i in batch:
		var res := _piece(first, heights, _taken, _blind, only, deep, piece_size, _compat)
		if res == null: continue
		var node := MeshInstance3D.new()
		node.mesh = res.get_mesh() if _blind else res
		node.position = Vector3(x + first.x * cell, 0, z + first.y * cell)
		node.material_override = material
		add_child(node)
		pieces[first] = node


# The threads get the heights and nothing of this node: Godot refuses to free whoever has a method running elsewhere.
func _make(batch: Array) -> void:
	var made := []
	made.resize(batch.size())
	var from := heights
	var taken_ := _taken
	var blind := _blind
	var compat := _compat
	var only := _only_rect()
	var ps := piece_size
	# Nobody sees through that much water, and waves never bare it.
	var deep := water - 3.0
	_batch = batch
	_made = made
	_task = WorkerThreadPool.add_group_task(func(k): made[k] = _piece(batch[k], from, taken_, blind, only, deep, ps, compat), batch.size())


## All of it at once: for a first picture, behind a curtain.
func fill(at: Vector3) -> void:
	_wait()
	if _left.is_empty(): return
	if incremental:
		_make_inline(_left)
		_left = []
		return
	_make(_left)
	_left = []
	_wait()


func _wait() -> void:
	if _task >= 0: _show()


func _show() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	for k in _batch.size():
		if _made[k] == null: continue
		var node := MeshInstance3D.new()
		node.mesh = _made[k].get_mesh() if _blind else _made[k]
		node.position = Vector3(x + _batch[k].x * cell, 0, z + _batch[k].y * cell)
		node.material_override = material
		add_child(node)
		pieces[_batch[k]] = node


static func _piece(first: Vector2i, from: Heights, taken_: PackedByteArray, blind: bool, only: Rect2i, deep: float, ps := 64, compat := false) -> Resource:
	var columns_ := from.columns
	var rows_ := from.rows
	var cell_ := from.cell
	var y := from.y
	var nx := mini(ps, columns_ - 1 - first.x)
	var nz := mini(ps, rows_ - 1 - first.y)
	var i0 := maxi(0, only.position.x - first.x)
	var i1 := mini(nx, only.end.x - first.x)
	var j0 := maxi(0, only.position.y - first.y)
	var j1 := mini(nz, only.end.y - first.y)
	if i0 >= i1 or j0 >= j1: return null
	var wide := nx + 1
	var tall := nz + 1
	# Compact vertex map: only vertices belonging to non-taken, in-own, above-deep cells are allocated.
	var remap := PackedInt32Array()
	remap.resize(wide * tall)
	remap.fill(-1)
	var at := PackedVector3Array()
	var up := PackedVector3Array()
	var index := PackedInt32Array()
	var stride_t := columns_ - 1
	var emit_vert := func(vi: int, vj: int) -> int:
		var g := vj * wide + vi
		var existing := remap[g]
		if existing >= 0: return existing
		var gi := first.x + vi
		var gj := first.y + vj
		var north := maxi(gj - 1, 0)
		var south := mini(gj + 1, rows_ - 1)
		var west := maxi(gi - 1, 0)
		var east := mini(gi + 1, columns_ - 1)
		var idx := at.size()
		remap[g] = idx
		at.append(Vector3(vi * cell_, y[gj * columns_ + gi], vj * cell_))
		up.append(Vector3((y[gj * columns_ + west] - y[gj * columns_ + east]) / (east - west), cell_, (y[north * columns_ + gi] - y[south * columns_ + gi]) / (south - north)).normalized())
		return idx

	# Compatibility (GLES3/WebGL2) does not draw mesh LODs: emit a single stitched vertical PRIMITIVE_TRIANGLE_STRIP
	# whose triangles, diagonals and winding match [a, a+1, a+wide, a+1, a+wide+1, a+wide] bit-for-bit at ~3x smaller IBO.
	if compat and not blind:
		for i in range(i0, i1):
			var gi := first.x + i
			var j := j0
			while j < j1:
				var gj := first.y + j
				var row_y := gj * columns_ + gi
				var cell_ok := taken_[gj * stride_t + gi] == 0 and (
					y[row_y] >= deep or y[row_y + 1] >= deep or
					y[row_y + columns_] >= deep or y[row_y + columns_ + 1] >= deep
				)
				if not cell_ok:
					j += 1
					continue
				var r0 := j
				j += 1
				while j < j1:
					var gj2 := first.y + j
					var ry2 := gj2 * columns_ + gi
					if taken_[gj2 * stride_t + gi] != 0 or (
						y[ry2] < deep and y[ry2 + 1] < deep and
						y[ry2 + columns_] < deep and y[ry2 + columns_ + 1] < deep
					):
						break
					j += 1
				var v0: int = emit_vert.call(i, r0)
				var v1: int = emit_vert.call(i + 1, r0)
				if not index.is_empty():
					index.append(index[index.size() - 1])
					index.append(v0)
				index.append(v0)
				index.append(v1)
				for rj in range(r0 + 1, j + 1):
					index.append(emit_vert.call(i, rj))
					index.append(emit_vert.call(i + 1, rj))
		if index.is_empty(): return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = up
		arrays[Mesh.ARRAY_INDEX] = index
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
		return am

	for j in range(j0, j1):
		var gj := first.y + j
		var row_t := gj * stride_t + first.x
		var row_y := gj * columns_ + first.x
		for i in range(i0, i1):
			if taken_[row_t + i] != 0: continue
			if y[row_y + i] < deep and y[row_y + i + 1] < deep and y[row_y + columns_ + i] < deep and y[row_y + columns_ + i + 1] < deep:
				continue
			var a: int = emit_vert.call(i, j)
			var b: int = emit_vert.call(i + 1, j)
			var c: int = emit_vert.call(i, j + 1)
			var d: int = emit_vert.call(i + 1, j + 1)
			index.append_array([a, b, c, b, d, c])
	if index.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(25.0, 60.0, [])
	# Godot 4.7 without a screen loses count of meshes that several threads make at once, so there _show makes them.
	return mesh if blind else mesh.get_mesh()
