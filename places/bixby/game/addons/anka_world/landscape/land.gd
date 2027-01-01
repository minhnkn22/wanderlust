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
const FarPiece := preload("far_piece.gd")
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
## Time budget per follow() call in incremental mode (milliseconds). 0 builds full batch_size pieces per frame.
var step_budget_ms := 4.5 if OS.has_feature("web") else 0.0
## When true, build pieces incrementally on the main thread without WorkerThreadPool.
var incremental := OS.has_feature("web")
## Coarser land for the distance, where the engine draws no mesh LODs (gl_compatibility): [[metres from the eye, metres it may differ], ...], nearest first.
## Such a piece comes from `far_piece.gd`, which shares every point along its rim, so nothing gapes. What the distance asks for is made first, and finer
## ones as the eye comes closer: call follow() for as long as the eye moves. Needs `incremental`. Empty draws every piece in full.
var farther := []
## Compress compatibility terrain vertices/normals with ARRAY_FLAG_COMPRESS_ATTRIBUTES on a shared seam-free grid (opt-in).
var compress_vertices := false
const _QUANT_SPAN_Y := 510.0 # 2 * 255 m -> 510 / 65535 = 2 / 257 m (~7.78 mm step, <= 3.9 mm error)
const _QUANT_INV_Y := 65535.0 / _QUANT_SPAN_Y
const _QUANT_STEP_Y := _QUANT_SPAN_Y / 65535.0
## The heights alone, for whoever asks on another thread or longer than this land lasts.
var heights: Heights
var _y := PackedFloat32Array()
var _taken := PackedByteArray()
var _left: Array[Vector2i] = []
var _task := -1
var _batch: Array[Vector2i] = []
var _made: Array = []
# The piece in the making, a _PieceBuilder or a _FarBuilder, and how coarse it is: 0 in full, n by the nth of `farther`.
var _builder: RefCounted = null
var _builder_level := 0
# With `farther`, for every piece: how coarse the mesh is that it shows, and the meshes that it has had.
var _levels := {}
var _meshes := {}
var _looked := Vector2.INF
var _blind := DisplayServer.get_name() == "headless"
var _compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"


class _PieceBuilder:
	extends RefCounted
	var first := Vector2i.ZERO
	var from: Heights
	var taken_: PackedByteArray
	var i0 := 0
	var i1 := 0
	var j0 := 0
	var j1 := 0
	var wide := 0
	var deep := -INF
	var ps := 64
	var compress := true
	var remap := PackedInt32Array()
	var at := PackedVector3Array()
	var up := PackedVector3Array()
	var index := PackedInt32Array()
	var cur_i := 0
	var done := false
	var mesh: Resource = null

	static func begin(first_: Vector2i, from_: Heights, taken__: PackedByteArray, only: Rect2i, deep_: float, ps_: int, compress_ := true) -> _PieceBuilder:
		var b := _PieceBuilder.new()
		b.first = first_
		b.from = from_
		b.taken_ = taken__
		b.ps = ps_
		b.compress = compress_
		var nx := mini(ps_, from_.columns - 1 - first_.x)
		var nz := mini(ps_, from_.rows - 1 - first_.y)
		b.i0 = maxi(0, only.position.x - first_.x)
		b.i1 = mini(nx, only.end.x - first_.x)
		b.j0 = maxi(0, only.position.y - first_.y)
		b.j1 = mini(nz, only.end.y - first_.y)
		if b.i0 >= b.i1 or b.j0 >= b.j1:
			b.done = true
			return b
		b.wide = nx + 1
		b.deep = deep_
		b.remap.resize(b.wide * (nz + 1))
		b.remap.fill(-1)
		b.cur_i = b.i0
		return b

	func step(budget_usec: int) -> bool:
		if done: return true
		var began := Time.get_ticks_usec()
		var columns_ := from.columns
		var rows_ := from.rows
		var cell_ := from.cell
		var y := from.y
		var stride_t := columns_ - 1
		var fx := first.x
		var fy := first.y
		var wide_ := wide
		var deep_ := deep
		var remap_ := remap
		var at_ := at
		var up_ := up
		var index_ := index
		var t_ := taken_
		while cur_i < i1:
			var i := cur_i
			var gi := fx + i
			var j := j0
			while j < j1:
				var gj := fy + j
				var row_y := gj * columns_ + gi
				var cell_ok := t_[gj * stride_t + gi] == 0 and (
					y[row_y] >= deep_ or y[row_y + 1] >= deep_ or
					y[row_y + columns_] >= deep_ or y[row_y + columns_ + 1] >= deep_
				)
				if not cell_ok:
					j += 1
					continue
				var r0 := j
				j += 1
				while j < j1:
					var gj2 := fy + j
					var ry2 := gj2 * columns_ + gi
					if t_[gj2 * stride_t + gi] != 0 or (
						y[ry2] < deep_ and y[ry2 + 1] < deep_ and
						y[ry2 + columns_] < deep_ and y[ry2 + columns_ + 1] < deep_
					):
						break
					j += 1
				# Emit (i, r0) and (i+1, r0) inline without Callable dispatch overhead.
				var g0 := r0 * wide_ + i
				var v0 := remap_[g0]
				if v0 < 0:
					var vgj := fy + r0
					var north := maxi(vgj - 1, 0)
					var south := mini(vgj + 1, rows_ - 1)
					var west := maxi(gi - 1, 0)
					var east := mini(gi + 1, columns_ - 1)
					v0 = at_.size()
					remap_[g0] = v0
					at_.append(Vector3(i * cell_, y[vgj * columns_ + gi], r0 * cell_))
					up_.append(Vector3((y[vgj * columns_ + west] - y[vgj * columns_ + east]) / (east - west), cell_, (y[north * columns_ + gi] - y[south * columns_ + gi]) / (south - north)).normalized())
				var g1 := g0 + 1
				var v1 := remap_[g1]
				if v1 < 0:
					var vgi := gi + 1
					var vgj := fy + r0
					var north := maxi(vgj - 1, 0)
					var south := mini(vgj + 1, rows_ - 1)
					var west := maxi(vgi - 1, 0)
					var east := mini(vgi + 1, columns_ - 1)
					v1 = at_.size()
					remap_[g1] = v1
					at_.append(Vector3((i + 1) * cell_, y[vgj * columns_ + vgi], r0 * cell_))
					up_.append(Vector3((y[vgj * columns_ + west] - y[vgj * columns_ + east]) / (east - west), cell_, (y[north * columns_ + vgi] - y[south * columns_ + vgi]) / (south - north)).normalized())
				if not index_.is_empty():
					index_.append(index_[index_.size() - 1])
					index_.append(v0)
				index_.append(v0)
				index_.append(v1)
				for rj in range(r0 + 1, j + 1):
					var ga := rj * wide_ + i
					var va := remap_[ga]
					if va < 0:
						var vgj := fy + rj
						var north := maxi(vgj - 1, 0)
						var south := mini(vgj + 1, rows_ - 1)
						var west := maxi(gi - 1, 0)
						var east := mini(gi + 1, columns_ - 1)
						va = at_.size()
						remap_[ga] = va
						at_.append(Vector3(i * cell_, y[vgj * columns_ + gi], rj * cell_))
						up_.append(Vector3((y[vgj * columns_ + west] - y[vgj * columns_ + east]) / (east - west), cell_, (y[north * columns_ + gi] - y[south * columns_ + gi]) / (south - north)).normalized())
					var gb := ga + 1
					var vb := remap_[gb]
					if vb < 0:
						var vgi := gi + 1
						var vgj := fy + rj
						var north := maxi(vgj - 1, 0)
						var south := mini(vgj + 1, rows_ - 1)
						var west := maxi(vgi - 1, 0)
						var east := mini(vgi + 1, columns_ - 1)
						vb = at_.size()
						remap_[gb] = vb
						at_.append(Vector3((i + 1) * cell_, y[vgj * columns_ + vgi], rj * cell_))
						up_.append(Vector3((y[vgj * columns_ + west] - y[vgj * columns_ + east]) / (east - west), cell_, (y[north * columns_ + vgi] - y[south * columns_ + vgi]) / (south - north)).normalized())
					index_.append(va)
					index_.append(vb)
			cur_i += 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec:
				return false
		if not index_.is_empty():
			mesh = make_compat_mesh(at_, up_, index_, cell_, ps, i0, i1, j0, j1, compress)
		remap = PackedInt32Array()
		at = PackedVector3Array()
		up = PackedVector3Array()
		index = PackedInt32Array()
		done = true
		return true

	# Builds a gl_compatibility triangle-strip ArrayMesh, optionally compressing vertices/normals with
	# Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES (20 -> 12 B/vert) on a shared seam-free quantization grid:
	# - X/Z anchor [0, 257 * cell]: since 65535 = 255 * 257, every grid point vi * cell maps to exact uint16 vi * 255 (0.0 m X/Z error).
	# - Y anchor [y0, y0 + 510] with y0 a multiple of 2.0 m (257 steps): pre-snapping to bin centers gives identical uint16 across all pieces and stretch joins (<= 3.9 mm height error, <= 0.03 mm ULP seam).
	# Two unreferenced anchor vertices fix the surface quantization AABB while custom_aabb keeps frustum culling tight.
	static func make_compat_mesh(at_: PackedVector3Array, up_: PackedVector3Array, index_: PackedInt32Array, cell_: float, ps_: int, i0_: int, i1_: int, j0_: int, j1_: int, compress_: bool, kind := Mesh.PRIMITIVE_TRIANGLE_STRIP) -> ArrayMesh:
		var min_y := INF
		var max_y := -INF
		for k in at_.size():
			var yv := at_[k].y
			if yv < min_y: min_y = yv
			if yv > max_y: max_y = yv
		var tight := AABB(Vector3(i0_ * cell_, min_y, j0_ * cell_), Vector3((i1_ - i0_) * cell_, maxf(0.1, max_y - min_y), (j1_ - j0_) * cell_))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_INDEX] = index_
		var am := ArrayMesh.new()
		if compress_ and ps_ <= 256 and (max_y - min_y) <= _QUANT_SPAN_Y - 4.0:
			var y0 := floorf(min_y * 0.5) * 2.0
			var span_xz := 257.0 * cell_
			var half_xz := 0.5 * (span_xz / 65535.0)
			var qat := PackedVector3Array()
			qat.resize(at_.size() + 2)
			for k in at_.size():
				var p := at_[k]
				qat[k] = Vector3(p.x + half_xz, (roundf(p.y * _QUANT_INV_Y) + 0.5) * _QUANT_STEP_Y, p.z + half_xz)
			qat[at_.size()] = Vector3(0.0, y0, 0.0)
			qat[at_.size() + 1] = Vector3(span_xz, y0 + _QUANT_SPAN_Y, span_xz)
			var qup := up_.duplicate()
			qup.append(Vector3.UP)
			qup.append(Vector3.UP)
			arrays[Mesh.ARRAY_VERTEX] = qat
			arrays[Mesh.ARRAY_NORMAL] = qup
			am.add_surface_from_arrays(kind, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			am.custom_aabb = tight
		else:
			arrays[Mesh.ARRAY_VERTEX] = at_
			arrays[Mesh.ARRAY_NORMAL] = up_
			am.add_surface_from_arrays(kind, arrays)
		return am


# A coarser piece by far_piece.gd, step by step like the full one and on the same heights to the last bit.
class _FarBuilder:
	extends RefCounted
	var first := Vector2i.ZERO
	var mesh: Resource = null
	var _far: FarPiece
	var _cell := 1.0
	var _size := 64
	var _compress := true
	var _within := Rect2i()

	static func begin(first_: Vector2i, from: Heights, taken_: PackedByteArray, only: Rect2i, deep: float, size: int, compress: bool, off: float) -> _FarBuilder:
		var b := _FarBuilder.new()
		b.first = first_
		b._far = FarPiece.begin(first_, from, taken_, only, deep, size, off)
		b._cell = from.cell
		b._size = size
		b._compress = compress
		b._within = Rect2i(first_, Vector2i(mini(size, from.columns - 1 - first_.x), mini(size, from.rows - 1 - first_.y))).intersection(only)
		return b

	func step(budget_usec: int) -> bool:
		if not _far.step(budget_usec): return false
		if _far.index:
			var a := _within.position - first
			var b := _within.end - first
			mesh = _PieceBuilder.make_compat_mesh(_far.at, _far.up, _far.index, _cell, _size, a.x, b.x, a.y, b.y, _compress, Mesh.PRIMITIVE_TRIANGLES)
		return true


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
	_builder = null
	_levels.clear()
	_meshes.clear()
	_looked = Vector2.INF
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
	return _left.is_empty() and _task < 0 and (_builder == null or pieces.has(_builder.first))


## True when every piece without a mesh, however coarse, lies farther than `radius` metres from `at`.
func near_complete(at: Vector3, radius: float) -> bool:
	if _task >= 0: return false
	var local_at := at - global_position if is_inside_tree() else at
	var p := Vector2(local_at.x, local_at.z)
	var span := piece_size * cell
	if _builder != null and not pieces.has(_builder.first):
		var b := Rect2(x + _builder.first.x * cell, z + _builder.first.y * cell, span, span)
		if p.distance_to(p.clamp(b.position, b.end)) <= radius: return false
	for first in _left:
		var b := Rect2(x + first.x * cell, z + first.y * cell, span, span)
		if p.distance_to(p.clamp(b.position, b.end)) <= radius: return false
	return true


## Synchronously build only unbuilt pieces within `radius` metres of `at` (avoids multi-second full-stretch stalls on cross()).
func fill_near(at: Vector3, radius: float) -> void:
	_wait()
	var local_at := at - global_position if is_inside_tree() else at
	var p := Vector2(local_at.x, local_at.z)
	var span := piece_size * cell
	if _builder != null:
		var b := Rect2(x + _builder.first.x * cell, z + _builder.first.y * cell, span, span)
		if p.distance_to(p.clamp(b.position, b.end)) <= radius:
			_builder.step(0)
			_finish()
	var near_batch: Array[Vector2i] = []
	var keep_left: Array[Vector2i] = []
	for first in _left:
		var b := Rect2(x + first.x * cell, z + first.y * cell, span, span)
		if p.distance_to(p.clamp(b.position, b.end)) <= radius: near_batch.append(first)
		else: keep_left.append(first)
	_left = keep_left
	if not near_batch.is_empty(): _make_inline(near_batch, p)
	_refine(p, radius)


## Makes the nearest missing pieces on other threads and shows them when they are done.
func follow(at: Vector3) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_task): return
		_show()
	if incremental and (_compat and not _blind or farther):
		_follow_budgeted(at)
		return
	if _left.is_empty(): return
	if is_inside_tree(): at -= global_position
	var here := Vector2((at.x - x) / cell, (at.z - z) / cell) - Vector2.ONE * piece_size * 0.5
	_left.sort_custom(func(a, b): return here.distance_squared_to(a) < here.distance_squared_to(b))
	var take_n := maxi(1, batch_size)
	if incremental:
		_make_inline(_left.slice(0, take_n), Vector2(at.x, at.z))
		_left = _left.slice(take_n)
		return
	_make(_left.slice(0, take_n))
	_left = _left.slice(take_n)


func _follow_budgeted(at: Vector3) -> void:
	var budget := int(step_budget_ms * 1000.0)
	var began := Time.get_ticks_usec()
	var local_at := at - global_position if is_inside_tree() else at
	var p := Vector2(local_at.x, local_at.z)
	while true:
		if _builder == null and not _next(p): return
		var left_usec := maxi(200, budget - (Time.get_ticks_usec() - began)) if budget > 0 else 0
		if not _builder.step(left_usec): return
		_finish()
		if budget <= 0 or Time.get_ticks_usec() - began >= budget: return


# Begins the piece that is most wanted: the nearest that is missing or too coarse, and when there is none, one that may be coarser. False if all is well.
func _next(p: Vector2) -> bool:
	var half := Vector2.ONE * piece_size * 0.5
	var here := (p - Vector2(x, z)) / cell - half
	var best_i := -1
	var best_d := INF
	for k in _left.size():
		var d := here.distance_squared_to(_left[k])
		if d < best_d:
			best_d = d
			best_i = k
	if farther and (_looked == Vector2.INF or p.distance_squared_to(_looked) > 64.0):
		var first := Vector2i.ZERO
		var level := -1
		var coarser := Vector2i.ZERO
		var coarser_level := -1
		for one: Vector2i in _levels:
			var want := _level_at(one, p)
			if want == _levels[one] or _show_level(one, want): continue
			var d := here.distance_squared_to(one)
			if want > _levels[one]:
				coarser = one
				coarser_level = want
			elif d < best_d:
				best_d = d
				first = one
				level = want
		if level < 0 and best_i < 0:
			first = coarser
			level = coarser_level
		if level >= 0:
			_builder = _begin(first, level)
			_builder_level = level
			return true
		# Coarser ones wait for what is missing, so they are asked for again after that.
		if coarser_level < 0: _looked = p
	if best_i < 0: return false
	var missing := _left[best_i]
	_left.remove_at(best_i)
	_builder_level = _level_at(missing, p)
	_builder = _begin(missing, _builder_level)
	return true


# How coarse a piece may be as seen from there, in the land's own metres. One that is finer already stays so for another tenth of the way.
func _level_at(first: Vector2i, p: Vector2) -> int:
	if farther.is_empty(): return 0
	var near := Vector2(x + first.x * cell, z + first.y * cell)
	var d := p.distance_to(p.clamp(near, near + Vector2.ONE * piece_size * cell))
	var now: int = _levels.get(first, farther.size())
	var level := 0
	for k in farther.size():
		if d >= farther[k][0] * (1.1 if now <= k else 1.0): level = k + 1
	return level


func _begin(first: Vector2i, level: int) -> RefCounted:
	if level == 0: return _PieceBuilder.begin(first, heights, _taken, _only_rect(), water - 3.0, piece_size, compress_vertices)
	return _FarBuilder.begin(first, heights, _taken, _only_rect(), water - 3.0, piece_size, compress_vertices, farther[level - 1][1])


# The piece in the making is done.
func _finish() -> void:
	var done := _builder
	_builder = null
	_built(done, _builder_level)


# One piece at once. The one in the making stays as it is: nobody else would build it.
func _build_now(first: Vector2i, level: int) -> void:
	var one := _begin(first, level)
	one.step(0)
	_built(one, level)


func _built(done: RefCounted, level: int) -> void:
	var first: Vector2i = done.first
	var mesh: Resource = done.mesh
	if mesh == null: return
	if not pieces.has(first): _put(first, mesh)
	if farther.is_empty(): return
	if not _meshes.has(first): _meshes[first] = {}
	_meshes[first][level] = mesh
	_show_level(first, level)


func _show_level(first: Vector2i, level: int) -> bool:
	if not _meshes[first].has(level): return false
	pieces[first].mesh = _meshes[first][level]
	_levels[first] = level
	return true


# Gives every piece within `radius` metres the mesh that it should have from there.
func _refine(p: Vector2, radius := INF) -> void:
	for first: Vector2i in _levels:
		var near := Vector2(x + first.x * cell, z + first.y * cell)
		if p.distance_to(p.clamp(near, near + Vector2.ONE * piece_size * cell)) > radius: continue
		var want := _level_at(first, p)
		if want == _levels[first] or _show_level(first, want): continue
		_build_now(first, want)


func _put(first: Vector2i, mesh: Resource) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(x + first.x * cell, 0, z + first.y * cell)
	node.material_override = material
	add_child(node)
	pieces[first] = node


func _only_rect() -> Rect2i:
	var only := Rect2i(Vector2i(maxi(ceili((own.position.x - x) / cell), 0), maxi(ceili((own.position.y - z) / cell), 0)), Vector2i.ZERO)
	only.end = Vector2i(mini(floori((own.end.x - x) / cell), columns), mini(floori((own.end.y - z) / cell), rows))
	return only


func _make_inline(batch: Array, p: Vector2) -> void:
	for first: Vector2i in batch:
		if _compat and not _blind or farther:
			_build_now(first, _level_at(first, p))
			continue
		var res := _piece(first, heights, _taken, _blind, _only_rect(), water - 3.0, piece_size, _compat, compress_vertices)
		if res != null: _put(first, res.get_mesh() if _blind else res)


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
	var comp := compress_vertices
	# Nobody sees through that much water, and waves never bare it.
	var deep := water - 3.0
	_batch = batch
	_made = made
	_task = WorkerThreadPool.add_group_task(func(k): made[k] = _piece(batch[k], from, taken_, blind, only, deep, ps, compat, comp), batch.size())


## All of it at once: for a first picture, behind a curtain.
func fill(at: Vector3) -> void:
	_wait()
	if _builder != null:
		_builder.step(0)
		_finish()
	if incremental:
		var local_at := at - global_position if is_inside_tree() else at
		var p := Vector2(local_at.x, local_at.z)
		_make_inline(_left, p)
		_left = []
		_refine(p)
		return
	if _left.is_empty(): return
	_make(_left)
	_left = []
	_wait()


func _wait() -> void:
	if _task >= 0: _show()


func _show() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	for k in _batch.size():
		if _made[k] != null: _put(_batch[k], _made[k].get_mesh() if _blind else _made[k])


static func _piece(first: Vector2i, from: Heights, taken_: PackedByteArray, blind: bool, only: Rect2i, deep: float, ps := 64, compat := false, compress := true) -> Resource:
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
		return _PieceBuilder.make_compat_mesh(at, up, index, cell_, ps, i0, i1, j0, j1, compress)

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
