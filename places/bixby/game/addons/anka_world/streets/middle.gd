extends RefCounted
## The middle of the through road, out of a network's lanes, for what lies on it by metres along and across: wheel tracks, seams, worn paint.
##
##   var middle := Middle.of(net)                # or null if no such road is there
##   middle.bind(material)                       # a shader that includes middle.gdshaderinc, such as Middle.aged(asphalt)
##
## Two lanes that pass each other share one middle, half a lane to the side of both, and lanes that go the same way side by side have it in common. One of them is taken and followed from lane to lane through every junction.

const AgedLook := preload("aged_road.gdshader")
# The roads that lead through, and the streets that take their part where no such road is.
const THROUGH := ["motorway", "trunk", "primary"]
const STREETS := ["secondary", "tertiary", "unclassified", "residential"]
const CELL := 24.0
# Around a cell, what may still lie nearest to a corner in it.
const MARGIN := 12.0
const WIDE := 512
## Metres that a straight piece may leave the line.
const OFF := 0.03

var line: Texture2D
var cells: Texture2D
var frame := Vector4.ZERO
## x, z, metres along, width of a lane.
var points := PackedColorArray()
# First and last point of each road.
var _roads: Array[Vector2i] = []


static func of(net: RefCounted, kinds := []) -> RefCounted:
	var made: RefCounted = (load("res://addons/anka_world/streets/middle.gd") as GDScript).new()
	made._read(net, kinds if kinds else THROUGH)
	if made.points.is_empty() and kinds.is_empty(): made._read(net, STREETS)
	if made.points.is_empty(): return null
	made._lay()
	return made


## Another finish for the same surface, with the years on it: `from` is a material of weather/wet.gd and stays as it is. `how`: `age` from 0 to 1, `marks`, `bleach`,
## `dust`, `half_width`, and for paint `under`, the colour of the asphalt.
static func aged(from: ShaderMaterial, how := {}) -> ShaderMaterial:
	var mat: ShaderMaterial = from.duplicate()
	mat.shader = AgedLook
	mat.resource_name = from.resource_name
	mat.set_shader_parameter("anka_age", how.get("age", 1.0))
	for word: Array in [["marks", "anka_age_marks"], ["bleach", "anka_age_bleach"], ["dust", "anka_age_dust"], ["half_width", "half_width"], ["under", "under"]]:
		if how.has(word[0]): mat.set_shader_parameter(word[1], how[word[0]])
	mat.set_shader_parameter("painted", how.has("under"))
	return mat


func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("anka_middle_line", line)
	mat.set_shader_parameter("anka_middle_cells", cells)
	mat.set_shader_parameter("anka_middle_frame", frame)


func _read(net: RefCounted, kinds: Array) -> void:
	var mine := {}
	for id in net.lanes.size():
		var lane: Dictionary = net.lanes[id]
		if lane.get("kind", "") in kinds and lane.get("turn", "straight") == "straight" and net.at[id].size() > 1: mine[id] = true
	var before := {}
	for id: int in mine:
		for next in net.lanes[id].get("next", []):
			if not before.has(int(next)): before[int(next)] = []
			before[int(next)].append(id)
	# The longest first: a road is best begun where nothing is in doubt.
	var order := mine.keys()
	order.sort_custom(func(a, b): return net.length(a) > net.length(b) if net.length(a) != net.length(b) else a < b)
	var used := {}
	var near := {}
	var lie := _lie(net, mine)
	for id: int in order:
		if used.has(id) or net.is_turn(id) or net.length(id) < 12.0: continue
		if _there(near, net, id, lie): continue
		var chain := [id]
		used[id] = true
		while true:
			var on := _straightest(net, chain.back(), net.lanes[chain.back()].get("next", []), mine, used, near, true, lie)
			if on < 0: break
			chain.append(on)
			used[on] = true
		while true:
			var on := _straightest(net, chain.front(), before.get(chain.front(), []), mine, used, near, false, lie)
			if on < 0: break
			chain.push_front(on)
			used[on] = true
		_add(net, chain, near, lie)


static func _left(way: Vector3) -> Vector3: return Vector3(way.z, 0, -way.x).normalized()


# Where the lanes lie, every 2 m: cell of 4 m -> [x, z, way x, way z].
static func _lie(net: RefCounted, mine: Dictionary) -> Dictionary:
	var lie := {}
	for id: int in mine:
		var at: PackedVector3Array = net.at[id]
		for k in at.size() - 1:
			var a := Vector2(at[k].x, at[k].z)
			var b := Vector2(at[k + 1].x, at[k + 1].z)
			var way := (b - a).normalized()
			var many := maxi(1, ceili(a.distance_to(b) / 2.0))
			for n in many:
				var q := a.lerp(b, float(n) / many)
				lie.get_or_add(Vector2i((q / 4.0).floor()), []).append(Vector4(q.x, q.y, way.x, way.y))
	return lie


# Metres from a lane to the middle on its left, negative to the right where they drive on the left: half a lane, and one more for each that goes the same way in between.
static func _half(net: RefCounted, id: int, p: Vector3, way: Vector3, lie: Dictionary) -> float:
	var wide: float = net.lanes[id].width
	var side := 1.0 if net.side == "right" else -1.0
	var left := _left(way)
	var on := Vector2(way.x, way.z).normalized()
	var between := 0
	while between < 6:
		var q := Vector2(p.x, p.z) + Vector2(left.x, left.z) * side * wide * (between + 1)
		var found := false
		for x in range(-1, 2): for z in range(-1, 2):
			for one: Vector4 in lie.get(Vector2i((q / 4.0).floor()) + Vector2i(x, z), []):
				if not found and absf((Vector2(one.x, one.y) - q).cross(on)) < wide * 0.45 and absf((Vector2(one.x, one.y) - q).dot(on)) < 2.0 and on.dot(Vector2(one.z, one.w)) > 0.8: found = true
		if not found: break
		between += 1
	return side * wide * (between + 0.5)


# Whether the middle beside that lane is known already, from the lane that comes the other way.
static func _there(near: Dictionary, net: RefCounted, id: int, lie: Dictionary) -> bool:
	var p: Vector3 = net.point(id, net.length(id) * 0.5)
	var way: Vector3 = net.way(id, net.length(id) * 0.5)
	p += _left(way) * _half(net, id, p, way, lie)
	for x in range(-1, 2): for z in range(-1, 2):
		for q: Vector2 in near.get(Vector2i(floori(p.x / 4.0) + x, floori(p.z / 4.0) + z), []):
			if q.distance_to(Vector2(p.x, p.z)) < 2.4: return true
	return false


static func _straightest(net: RefCounted, from: int, ids: Array, mine: Dictionary, used: Dictionary, near: Dictionary, ahead: bool, lie: Dictionary) -> int:
	var best := -1
	var straight := 0.7
	var way: Vector3 = net.way(from, net.length(from) if ahead else 0.0)
	for id in ids:
		if not mine.has(int(id)) or used.has(int(id)): continue
		var turn: float = way.dot(net.way(int(id), 0.0 if ahead else net.length(int(id))))
		# Where the way back joins a middle that another road has already, it ends.
		if turn > straight and not _there(near, net, int(id), lie):
			straight = turn
			best = int(id)
	return best


func _add(net: RefCounted, chain: Array, near: Dictionary, lie: Dictionary) -> void:
	var raw: Array[Vector2] = []
	var wide: Array[float] = []
	for id: int in chain:
		var at: PackedVector3Array = net.at[id]
		var half := 0.0
		var asked := -INF
		var gone := 0.0
		for i in at.size():
			var way := at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]
			if i > 0: gone += at[i].distance_to(at[i - 1])
			# Lanes begin and end rarely.
			if gone - asked >= 8.0:
				half = _half(net, id, at[i], way, lie)
				asked = gone
			var p := at[i] + _left(way) * half
			var q := Vector2(p.x, p.z)
			if raw and raw.back().distance_to(q) < 0.25: continue
			raw.append(q)
			wide.append(net.lanes[id].width)
	if raw.size() < 2: return
	for k in raw.size() - 1:
		for s in maxi(1, ceili(raw[k].distance_to(raw[k + 1]) / 2.0)):
			var q := raw[k].lerp(raw[k + 1], s * 2.0 / maxf(raw[k].distance_to(raw[k + 1]), 2.0))
			var key := Vector2i(floori(q.x / 4.0), floori(q.y / 4.0))
			if not near.has(key): near[key] = []
			near[key].append(q)
	var first := points.size()
	var s := 0.0
	var k := 0
	points.append(Color(raw[0].x, raw[0].y, 0.0, wide[0]))
	while k < raw.size() - 1:
		# As far as one straight piece does.
		var to := k + 1
		while to + 1 < raw.size() and to - k < 40 and raw[k].distance_to(raw[to + 1]) < CELL and _fits(raw, k, to + 1): to += 1
		s += raw[k].distance_to(raw[to])
		points.append(Color(raw[to].x, raw[to].y, s, wide[to]))
		k = to
	_roads.append(Vector2i(first, points.size() - 1))


static func _fits(raw: Array[Vector2], a: int, b: int) -> bool:
	# A road bends one way at a time over such a length: three places tell.
	for share: float in [0.25, 0.5, 0.75]:
		var k := a + roundi((b - a) * share)
		if k > a and k < b and Geometry2D.get_closest_point_to_segment(raw[k], raw[a], raw[b]).distance_squared_to(raw[k]) > OFF * OFF: return false
	return true


func _lay() -> void:
	var low := Vector2(INF, INF)
	var high := -low
	for p in points:
		low = low.min(Vector2(p.r, p.g))
		high = high.max(Vector2(p.r, p.g))
	low -= Vector2.ONE * MARGIN
	var size := Vector2i(((high + Vector2.ONE * MARGIN - low) / CELL).ceil())
	frame = Vector4(low.x, low.y, 1.0 / CELL, size.x)
	var runs := PackedFloat32Array()
	runs.resize(size.x * size.y * 4)
	for road in _roads:
		for k in range(road.x, road.y):
			var a := Vector2(points[k].r, points[k].g)
			var b := Vector2(points[k + 1].r, points[k + 1].g)
			var from := Vector2i(((a.min(b) - Vector2.ONE * MARGIN - low) / CELL).floor()).max(Vector2i.ZERO)
			var to := Vector2i(((a.max(b) + Vector2.ONE * MARGIN - low) / CELL).floor()).min(size - Vector2i.ONE)
			for z in range(from.y, to.y + 1):
				for x in range(from.x, to.x + 1):
					var at := (z * size.x + x) * 4
					if runs[at + 1] > 0.0 and k - int(runs[at] + runs[at + 1]) <= 2 and k >= int(runs[at]):
						runs[at + 1] = k + 1 - runs[at]
					elif runs[at + 1] == 0.0:
						runs[at] = k
						runs[at + 1] = 1.0
					elif runs[at + 3] == 0.0:
						runs[at + 2] = k
						runs[at + 3] = 1.0
					elif k - int(runs[at + 2] + runs[at + 3]) <= 2: runs[at + 3] = k + 1 - runs[at + 2]
	cells = ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, runs.to_byte_array()))
	var rows := ceili(points.size() / float(WIDE))
	var values := PackedFloat32Array()
	values.resize(rows * WIDE * 4)
	for k in points.size():
		values[k * 4] = points[k].r
		values[k * 4 + 1] = points[k].g
		values[k * 4 + 2] = points[k].b
		values[k * 4 + 3] = points[k].a
	line = ImageTexture.create_from_image(Image.create_from_data(WIDE, rows, false, Image.FORMAT_RGBAF, values.to_byte_array()))


## What the shader finds for a point there: metres along, metres to the right of the middle, width of a lane. 30 m to the side where no road is near.
func at(x: float, z: float) -> Vector3:
	var best := Vector3(0.0, 30.0, 3.6)
	var p := Vector2(x, z)
	var near := 30.0
	var image := cells.get_image()
	var cell := Vector2i(((p - Vector2(frame.x, frame.y)) * frame.z).floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= image.get_width() or cell.y >= image.get_height(): return best
	var runs := image.get_pixelv(cell)
	for run: Vector2i in [Vector2i(roundi(runs.r), roundi(runs.g)), Vector2i(roundi(runs.b), roundi(runs.a))]:
		for k in range(run.x, run.x + mini(run.y, 32)):
			var a := Vector2(points[k].r, points[k].g)
			var b := Vector2(points[k + 1].r, points[k + 1].g)
			var on := Geometry2D.get_closest_point_to_segment(p, a, b)
			var d := on.distance_to(p)
			if d >= near: continue
			near = d
			best = Vector3(points[k].b + a.distance_to(on), d * (-1.0 if (b - a).cross(p - a) < 0.0 else 1.0), points[k].a)
	return best
