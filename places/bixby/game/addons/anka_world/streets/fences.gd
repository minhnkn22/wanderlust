extends RefCounted
## Perimeter fences and compound walls (e.g. `grounds.json` `walls`) registered in a town's footing
## for walkers and vehicles, with spatial queries for camera clearance and line-of-sight checks.
##
##   var fences := Fences.new(town.footing, grounds_json_path)
##   fences.between(from, to)       # whether a fence stands between two points
##   fences.seen(walker)            # drop-in walker proxy adding fence boxes to camera sight

const BLOCK := 8.0
const THICK := 0.3
const RADIUS := 0.15


class Seen extends RefCounted:
	var ground
	var body: Vector3
	var rise: float
	var lift: float
	var stride
	var eye_height: float


var ground
var floors: Array:
	get: return ground.floors if ground != null else []
var _rows: Array[PackedFloat32Array] = []
var _near := {}
var _seen := Seen.new()


func _init(footing = null, source = []) -> void:
	ground = footing
	var rows: Array = []
	if source is String:
		if FileAccess.file_exists(source):
			var read = JSON.parse_string(FileAccess.get_file_as_string(source))
			if read is Dictionary and read.get("walls") is Array:
				rows = read.walls
	elif source is Array:
		rows = source
	if ground != null and not rows.is_empty() and ground.has_method("add_walls"):
		ground.add_walls(rows)
	for row: Array in rows:
		if row.size() >= 5:
			_add(PackedFloat32Array([float(row[0]), float(row[1]), float(row[2]), float(row[3]), float(row[5]) if row.size() > 5 else -60.0, float(row[4])]))


func count() -> int:
	return _rows.size()


func rows() -> Array[PackedFloat32Array]:
	return _rows


## Reduce lane clearance in `net` where a fence runs close to a road lane.
func lanes(net) -> void:
	clearances(net, _rows)


static func clearances(net, fence_rows: Array) -> void:
	for row in fence_rows:
		var a := Vector2(row[0], row[1])
		var b := Vector2(row[2], row[3])
		var middle := (a + b) * 0.5
		var pose := Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(middle.x, 0.0, middle.y))
		var room: Dictionary = net.passing({"pose": pose, "half": Vector2(a.distance_to(b), THICK) * 0.5}, 1.6)
		for id: int in room: net.lanes[id].clear = minf(net.lanes[id].clear, 2.0 * room[id])


func _add(row: PackedFloat32Array) -> void:
	var a := Vector2(row[0], row[1])
	var b := Vector2(row[2], row[3])
	var done := {}
	var steps := maxi(1, ceili(a.distance_to(b) / BLOCK * 2.0))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps) / BLOCK
		var key := Vector2i(floori(p.x), floori(p.y))
		if done.has(key): continue
		done[key] = true
		var here: PackedInt32Array = _near.get(key, PackedInt32Array())
		here.append(_rows.size())
		_near[key] = here
	_rows.append(row)


func _around(low: Vector2, high: Vector2) -> Dictionary:
	var out := {}
	for x in range(floori((low.x - 2.0) / BLOCK), floori((high.x + 2.0) / BLOCK) + 1):
		for z in range(floori((low.y - 2.0) / BLOCK), floori((high.y + 2.0) / BLOCK) + 1):
			for i: int in _near.get(Vector2i(x, z), PackedInt32Array()): out[i] = true
	return out


func seen(walker) -> Seen:
	_seen.ground = self
	_seen.body = walker.body
	_seen.rise = walker.rise
	_seen.lift = walker.lift
	_seen.stride = walker.stride
	_seen.eye_height = walker.eye_height
	return _seen


func height(of: Array, p: Vector3) -> float: return ground.height(of, p)
func over(floor_: Dictionary, p: Vector3) -> bool: return ground.over(floor_, p)
func base(x: float, z: float) -> float: return ground.base(x, z)


func sight(into, at: Vector3, far: float) -> void:
	if ground != null: ground.sight(into, at, far)
	boxes(at, far, into.add)


func boxes(at: Vector3, far: float, put: Callable) -> void:
	var here := Vector2(at.x, at.z)
	for i: int in _around(here - Vector2(far, far), here + Vector2(far, far)):
		var row := _rows[i]
		var a := Vector2(row[0], row[1])
		var b := Vector2(row[2], row[3])
		if Geometry2D.get_closest_point_to_segment(here, a, b).distance_to(here) > far: continue
		put.call(Vector3((a.x + b.x) * 0.5, (row[4] + row[5]) * 0.5, (a.y + b.y) * 0.5), Vector3(a.distance_to(b) + THICK, row[5] - row[4], THICK), -(b - a).angle())


func between(from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var past := b + (b - a).normalized() * (THICK * 0.5 + RADIUS)
	for i: int in _around(a.min(past), a.max(past)):
		var row := _rows[i]
		var hit = Geometry2D.segment_intersects_segment(a, past, Vector2(row[0], row[1]), Vector2(row[2], row[3]))
		if hit == null: continue
		var y := lerpf(from.y, to.y, minf(a.distance_to(hit) / maxf(a.distance_to(b), 0.001), 1.0))
		if y > row[4] - RADIUS and y < row[5] + RADIUS: return true
	return false
