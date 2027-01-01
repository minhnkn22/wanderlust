extends RefCounted
## One piece of land for the distance: large cells where the ground is even, all of it where it is not.
##
##   var far := FarPiece.begin(first, heights, taken, only, deep, 128, 1.0)
##   while not far.step(2000): pass          # microseconds to spend at a time
##   # far.at, far.up and far.index are triangles in the piece's own metres, without an index if there is nothing to draw
##
## A cell of 32, 16, 8 or 4 grid steps stands for the ground below it if no point of the grid lies farther than `off` metres from it. Where a large cell takes up
## the points of finer neighbours that can add up to twice as much. Cells that are somebody else's
## to draw keep all their corners, and their neighbours in the same small cell keep the grid. Every large cell is a fan about its middle that takes up each point its neighbours use, and
## the rim of a piece keeps all its points, so neighbours of any two kinds meet without a gap.

const SIZES := [32, 16, 8, 4]

var first := Vector2i.ZERO
var at := PackedVector3Array()
var up := PackedVector3Array()
var index := PackedInt32Array()
var done := false
var _from: RefCounted
var _taken: PackedByteArray
var _only: Rect2i
var _deep := -INF
var _size := 128
var _off := 1.0
var _wide := 0
var _tall := 0
var _high := PackedFloat32Array()
var _skip := PackedByteArray()    # per grid cell: 1 somebody else's or under water
var _used := PackedByteArray()    # per grid point
var _index_of := PackedInt32Array()
var _leaves := PackedInt32Array() # x, z, size
var _todo: Array[Vector3i] = []
var _phase := 0
var _row := 0


static func begin(first_: Vector2i, from: RefCounted, taken: PackedByteArray, only: Rect2i, deep: float, size: int, off: float) -> RefCounted:
	var b: RefCounted = (load("res://addons/anka_world/landscape/far_piece.gd") as GDScript).new()
	b.first = first_
	b._from = from
	b._taken = taken
	b._only = only
	b._deep = deep
	b._size = size
	b._off = off
	b._wide = mini(size, from.columns - 1 - first_.x) + 1
	b._tall = mini(size, from.rows - 1 - first_.y) + 1
	b._high.resize(b._wide * b._tall)
	b._skip.resize(b._wide * b._tall)
	b._used.resize(b._wide * b._tall)
	b._index_of.resize(b._wide * b._tall)
	b._index_of.fill(-1)
	return b


## Goes on for so many microseconds, 0 for until it is done. True once it is.
func step(budget_usec := 0) -> bool:
	var began := Time.get_ticks_usec()
	while not done:
		match _phase:
			0: _read_row()
			1: _settle()
			2: _draw_leaf()
			_: _finish()
		if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: break
	return done


func _read_row() -> void:
	var y: PackedFloat32Array = _from.y
	var columns: int = _from.columns
	var base := (first.y + _row) * columns + first.x
	for i in _wide: _high[_row * _wide + i] = y[base + i]
	if _row > 0:
		# The cells between this row of points and the one before.
		var gj := first.y + _row - 1
		var inside := gj >= _only.position.y and gj < _only.end.y
		var cells := gj * (columns - 1) + first.x
		var a := (_row - 1) * _wide
		for i in _wide - 1:
			var gi := first.x + i
			var out := not inside or gi < _only.position.x or gi >= _only.end.x or _taken[cells + i] != 0
			if out:
				# Whoever draws that cell has all its corners.
				_used[a + i] = 1
				_used[a + i + 1] = 1
				_used[a + _wide + i] = 1
				_used[a + _wide + i + 1] = 1
			else:
				out = _high[a + i] < _deep and _high[a + i + 1] < _deep and _high[a + _wide + i] < _deep and _high[a + _wide + i + 1] < _deep
			if out: _skip[a + i] = 1
	_row += 1
	if _row < _tall: return
	for i in _wide:
		_used[i] = 1
		_used[(_tall - 1) * _wide + i] = 1
	for j in _tall:
		_used[j * _wide] = 1
		_used[j * _wide + _wide - 1] = 1
	for j in range(0, _tall - 1, SIZES[0]):
		for i in range(0, _wide - 1, SIZES[0]): _todo.append(Vector3i(i, j, SIZES[0]))
	_phase = 1


# One cell stands as it is, or falls into four, and at last into the grid.
func _settle() -> void:
	if _todo.is_empty():
		_phase = 2
		return
	var one: Vector3i = _todo.pop_back()
	var s := one.z
	if one.x >= _wide - 1 or one.y >= _tall - 1: return
	var whole := one.x + s < _wide and one.y + s < _tall
	var some := false
	var all := true
	var i1 := mini(one.x + s, _wide - 1)
	for j in range(one.y, mini(one.y + s, _tall - 1)):
		var row := j * _wide
		for i in range(one.x, i1):
			if _skip[row + i] != 0: all = false
			else: some = true
		if some and not all: break
	if not some: return
	if whole and all and _even(one.x, one.y, s):
		for g in [one.y * _wide + one.x, one.y * _wide + one.x + s, (one.y + s) * _wide + one.x, (one.y + s) * _wide + one.x + s]: _used[g] = 1
		_leaves.append_array([one.x, one.y, s])
		return
	if s > SIZES[-1]:
		var h := s >> 1
		for part in [Vector3i(one.x, one.y, h), Vector3i(one.x + h, one.y, h), Vector3i(one.x, one.y + h, h), Vector3i(one.x + h, one.y + h, h)]: _todo.append(part)
		return
	_leaves.append_array([one.x, one.y, 0])
	for j in range(one.y, mini(one.y + s, _tall - 1)):
		for i in range(one.x, i1):
			var g := j * _wide + i
			if _skip[g] != 0: continue
			_used[g] = 1
			_used[g + 1] = 1
			_used[g + _wide] = 1
			_used[g + _wide + 1] = 1


# Whether the fan about its middle stays within `_off` of every point of the grid.
func _even(x: int, z: int, s: int) -> bool:
	var h := s >> 1
	var nw := _high[z * _wide + x]
	var ne := _high[z * _wide + x + s]
	var sw := _high[(z + s) * _wide + x]
	var se := _high[(z + s) * _wide + x + s]
	var mid := _high[(z + h) * _wide + x + h]
	var part := 1.0 / h
	for j in s + 1:
		var v := (j - h) * part
		var row := (z + j) * _wide + x
		for i in s + 1:
			var u := (i - h) * part
			var y := mid
			# Linear in each quarter: the middle and two corners.
			if absf(u) >= absf(v):
				if u > 0.0: y += (ne + se - 2.0 * mid) * 0.5 * u + (se - ne) * 0.5 * v
				else: y -= (nw + sw - 2.0 * mid) * 0.5 * u - (sw - nw) * 0.5 * v
			elif v > 0.0: y += (sw + se - 2.0 * mid) * 0.5 * v + (se - sw) * 0.5 * u
			else: y -= (nw + ne - 2.0 * mid) * 0.5 * v - (ne - nw) * 0.5 * u
			if absf(_high[row + i] - y) > _off: return false
	return true


func _draw_leaf() -> void:
	if _row * 3 - _tall * 3 >= _leaves.size():
		_phase = 3
		return
	var k := (_row - _tall) * 3
	_row += 1
	var x := _leaves[k]
	var z := _leaves[k + 1]
	var s := _leaves[k + 2]
	if s == 0:
		for j in range(z, mini(z + SIZES[-1], _tall - 1)):
			for i in range(x, mini(x + SIZES[-1], _wide - 1)):
				if _skip[j * _wide + i] != 0: continue
				var a := _point(i, j)
				var b := _point(i + 1, j)
				var c := _point(i, j + 1)
				index.append_array([a, b, c, b, _point(i + 1, j + 1), c])
		return
	var mid := _point(x + (s >> 1), z + (s >> 1))
	var was := _point(x, z)
	# Once around, the way that faces up.
	for side: Array in [[x, z, 1, 0], [x + s, z, 0, 1], [x + s, z + s, -1, 0], [x, z + s, 0, -1]]:
		for n in range(1, s + 1):
			var i: int = side[0] + side[2] * n
			var j: int = side[1] + side[3] * n
			if _used[j * _wide + i] == 0: continue
			var now := _point(i, j)
			index.append_array([mid, was, now])
			was = now


func _point(i: int, j: int) -> int:
	var g := j * _wide + i
	if _index_of[g] >= 0: return _index_of[g]
	var y: PackedFloat32Array = _from.y
	var columns: int = _from.columns
	var gi := first.x + i
	var gj := first.y + j
	var north := maxi(gj - 1, 0)
	var south := mini(gj + 1, _from.rows - 1)
	var west := maxi(gi - 1, 0)
	var east := mini(gi + 1, columns - 1)
	_index_of[g] = at.size()
	at.append(Vector3(i * _from.cell, _high[g], j * _from.cell))
	up.append(Vector3((y[gj * columns + west] - y[gj * columns + east]) / (east - west), _from.cell, (y[north * columns + gi] - y[south * columns + gi]) / (south - north)).normalized())
	return _index_of[g]


func _finish() -> void:
	done = true
	_from = null
	_taken = PackedByteArray()
	_high = PackedFloat32Array()
	_skip = PackedByteArray()
	_used = PackedByteArray()
	_index_of = PackedInt32Array()
	_leaves = PackedInt32Array()
