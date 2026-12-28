extends RefCounted
## The heights of a piece of ground on a grid. They never change once made, so any thread may ask, also after the land that they came from is gone.

var cell := 1.0
var x := 0.0
var z := 0.0
var columns := 0
var rows := 0
var y := PackedFloat32Array()


## `what` is { cell, x, z, columns, rows }, `values` the rows from north to south.
func _init(what: Dictionary, values: PackedFloat32Array) -> void:
	cell = what.cell
	x = what.x
	z = what.z
	columns = int(what.columns)
	rows = int(what.rows)
	y = values


## Incremental decoder for `land.bin` so large 2 m grids decode in ~4 ms row slices and release each temporary buffer immediately.
class Decoder:
	extends RefCounted
	var what := {}
	var done := false
	var result := {}
	var _wide := 0
	var _rows := 0
	var _points := 0
	var _unit := 0.0
	var _data := PackedByteArray()
	var _out := PackedFloat32Array()
	var _taken := PackedByteArray()
	var _row := 0
	var _phase := 0
	var _packed := PackedByteArray()
	var _heights_script: GDScript

	static func begin_bytes(what_: Dictionary, packed: PackedByteArray, heights_script: GDScript, already_inflated := false) -> Decoder:
		var d := Decoder.new()
		d.what = what_
		d._heights_script = heights_script
		d._wide = int(what_.columns)
		d._rows = int(what_.rows)
		d._points = d._wide * d._rows
		if not what_.has("unit") or packed.is_empty():
			d.done = true
			return d
		d._unit = float(what_.unit)
		if already_inflated:
			var cells := (d._wide - 1) * (d._rows - 1)
			var want := d._points * 2 + cells
			if packed.size() != want:
				push_error("%s does not hold %d by %d heights. Make it again with these tools" % [what_.get("file", "land.bin"), d._wide, d._rows])
				d.done = true
				return d
			d._data = packed
			d._taken = d._data.slice(d._points * 2)
			d._data.resize(d._points * 2)
			d._phase = 1
		else:
			d._packed = packed
		return d

	func cancel() -> void:
		_packed = PackedByteArray()
		_data = PackedByteArray()
		_out = PackedFloat32Array()
		_taken = PackedByteArray()
		result.clear()
		done = true

	func step(budget_usec := 0) -> bool:
		if done: return true
		var began := Time.get_ticks_usec()
		if _phase == 0:
			var cells := (_wide - 1) * (_rows - 1)
			var want := _points * 2 + cells
			_data = _packed.decompress(want, FileAccess.COMPRESSION_DEFLATE)
			_packed = PackedByteArray()
			if _data.size() != want:
				push_error("%s does not hold %d by %d heights. Make it again with these tools" % [what.get("file", "land.bin"), _wide, _rows])
				_data = PackedByteArray()
				done = true
				return true
			# Extract `taken` first and shrink `_data` so the 9 MB tail is freed before allocating `_out`.
			_taken = _data.slice(_points * 2)
			_data.resize(_points * 2)
			_phase = 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		if _phase == 1:
			_out.resize(_points)
			var run: float = float(what.first)
			for i in _wide:
				run += _data.decode_s16(i * 2) * _unit
				_out[i] = run
			_row = 1
			_phase = 2
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		var wide := _wide
		var unit := _unit
		var data := _data
		var out := _out
		while _row < _rows:
			var base := _row * wide
			var prev := base - wide
			var run := 0.0
			for k in wide:
				run += data.decode_s16((base + k) * 2) * unit
				out[base + k] = out[prev + k] + run
			_row += 1
			if budget_usec > 0 and (_row & 7) == 0 and Time.get_ticks_usec() - began >= budget_usec:
				return false
		_data = PackedByteArray()
		result = {"heights": _heights_script.new(what, _out), "taken": _taken}
		_out = PackedFloat32Array()
		_taken = PackedByteArray()
		done = true
		return true


## What tools/landscape/heights.py packed, as {heights, taken}, or {} if it is something else. It counts up millions of numbers: do it on another thread.
static func read(what: Dictionary, folder: String) -> Dictionary:
	return read_bytes(what, FileAccess.get_file_as_bytes(folder.path_join(what.file)))


## Same as read(), from an already-fetched compressed buffer (frees the buffer before decoding).
static func read_bytes(what: Dictionary, packed: PackedByteArray) -> Dictionary:
	var dec := Decoder.begin_bytes(what, packed, preload("heights.gd"))
	while not dec.step(0): pass
	return dec.result


## The ground there, on the planes that are drawn. Beyond the grid it is as high as at its edge.
func height_at(px: float, pz: float) -> float:
	var u := (px - x) / cell
	var v := (pz - z) / cell
	var i := clampi(floori(u), 0, columns - 2)
	var j := clampi(floori(v), 0, rows - 2)
	u = clampf(u - i, 0, 1)
	v = clampf(v - j, 0, 1)
	var at := j * columns + i
	var b := y[at + 1]
	var c := y[at + columns]
	if u + v <= 1.0: return y[at] + (b - y[at]) * u + (c - y[at]) * v
	var d := y[at + columns + 1]
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)
