extends RefCounted
## Horizontal index. Read hits[0] through hits[count - 1] before the next query.

class Entry:
	var id: int
	var bounds: Rect2
	var stamp := 0

var hits: Array[int] = []
var _cell: float
var _cells := {}
var _entries := {}
var _stamp := 0


func _init(cell_metres: float) -> void:
	assert(cell_metres > 0.0)
	_cell = cell_metres


func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / _cell), floori(p.y / _cell))


## Same id replaces a point or box. Bounds include both ends.
func put(id: int, at: Vector3, size := Vector3.ZERO) -> void:
	var box := Rect2(Vector2(at.x, at.z), Vector2(size.x, size.z)).abs()
	var entry: Entry = _entries.get(id)
	if entry != null:
		if _key(entry.bounds.position) == _key(box.position) and _key(entry.bounds.end) == _key(box.end):
			entry.bounds = box
			return
		_unlink(entry)
	else:
		entry = Entry.new()
		entry.id = id
		_entries[id] = entry
		if hits.size() < _entries.size(): hits.append(0)
	entry.bounds = box
	var first := _key(box.position)
	var last := _key(box.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key): _cells[key] = []
			_cells[key].append(entry)


func erase(id: int) -> void:
	var entry: Entry = _entries.get(id)
	if entry == null: return
	_unlink(entry)
	_entries.erase(id)


func _unlink(entry: Entry) -> void:
	var first := _key(entry.bounds.position)
	var last := _key(entry.bounds.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			var bucket: Array = _cells[key]
			bucket.erase(entry)
			if bucket.is_empty(): _cells.erase(key)


func near(at: Vector3, half_width: float) -> int:
	return _query(at, half_width, false)


func in_radius(at: Vector3, radius: float) -> int:
	return _query(at, radius, true)


func _query(at: Vector3, r: float, circle: bool) -> int:
	if r < 0.0: return 0
	_stamp += 1
	var count := 0
	var centre := Vector2(at.x, at.z)
	var first := _key(centre - Vector2(r, r))
	var last := _key(centre + Vector2(r, r))
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var bucket: Variant = _cells.get(Vector2i(x, z))
			if bucket == null: continue
			for entry: Entry in bucket:
				if entry.stamp == _stamp: continue
				entry.stamp = _stamp
				var box := entry.bounds
				var closest := centre.clamp(box.position, box.end)
				if circle:
					if centre.distance_squared_to(closest) > r * r: continue
				elif absf(centre.x - closest.x) > r or absf(centre.y - closest.y) > r:
					continue
				hits[count] = entry.id
				count += 1
	return count
