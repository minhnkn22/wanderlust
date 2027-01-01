extends RefCounted
## Lanes, and the turns between them. Both are lines with a direction, called lanes here.

const LATERAL := 2.2     # metres a second squared that people accept in a bend
const LIVELY := 3.2      # and that somebody who set a speed of their own puts up with. ESTIMATE
const FREE := 100.0      # metres a second on a road without a sign or a bend
const EASE := 1.4        # and with which they slow down for one
const STEP := 2.0        # metres between two places of a lane that have a pace of their own, or a little less

var side := "right"
var lanes: Array = []
var at: Array[PackedVector3Array] = []
var along: Array[PackedFloat32Array] = []
## For every turn: the other turns from the same lane, and for how many metres they are still one path.
var forks: Array[Dictionary] = []
# Which pieces of which lanes come near a square of CELL metres: rows of a lane and the first point of a piece.
const CELL := 32.0
var _near := {}
var _boxes: Array[Rect2] = []
# The end of every lane, and the fewest seconds for a metre between the ends of any two lanes one after the other, for quickest(): so its estimate never promises too much, gaps and all.
var _end_at := PackedVector3Array()
var _inv_max_speed := 0.0


## Incremental loader for Network.setup() so dense street networks (e.g. 4 MB JSON, 160k points) build in ~4 ms slices.
class Loader:
	extends RefCounted
	var net: RefCounted
	var done := false
	var ok := false
	var _raw_bytes := PackedByteArray()
	var _phase := 0
	var _idx := 0
	var _beside := {}

	static func begin_bytes(target: RefCounted, bytes: PackedByteArray) -> Loader:
		var l := Loader.new()
		l.net = target
		l._raw_bytes = bytes
		return l

	static func begin_data(target: RefCounted, data: Dictionary) -> Loader:
		var l := Loader.new()
		l.net = target
		l._init_data(data)
		l._phase = 1
		return l

	func _init_data(data: Dictionary) -> void:
		net.side = data.side
		net.lanes = data.lanes
		net.at.clear()
		net.along.clear()
		net._boxes.clear()
		net._near.clear()
		net._end_at = PackedVector3Array()
		net._inv_max_speed = 0.0
		net.forks.clear()
		_beside.clear()
		_idx = 0

	func cancel() -> void:
		_raw_bytes = PackedByteArray()
		_beside.clear()
		done = true

	func step(budget_usec := 0) -> bool:
		if done: return true
		var began := Time.get_ticks_usec()
		if _phase == 0:
			var text := _raw_bytes.get_string_from_utf8()
			_raw_bytes = PackedByteArray()
			var got = JSON.parse_string(text)
			text = ""
			if not got is Dictionary or not got.get("lanes") is Array:
				done = true
				ok = false
				return true
			_init_data(got)
			_phase = 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		var lanes_: Array = net.lanes
		if _phase == 1:
			while _idx < lanes_.size():
				var row: Dictionary = lanes_[_idx]
				var pts: Array = row.points
				var p := PackedVector3Array()
				p.resize(pts.size() / 3)
				var s := PackedFloat32Array()
				s.resize(p.size())
				if p.size() > 0:
					p[0] = Vector3(pts[0], pts[1], pts[2])
					s[0] = 0.0
					for i in range(1, p.size()):
						var pi := Vector3(pts[i * 3], pts[i * 3 + 1], pts[i * 3 + 2])
						p[i] = pi
						s[i] = s[i - 1] + pi.distance_to(p[i - 1])
				net.at.append(p)
				net.along.append(s)
				row.next = PackedInt32Array(row.next)
				if row.has("cross"): row.cross = PackedInt32Array(row.cross)
				row.erase("points")
				if row.has("junction"): row.speed = minf(row.speed, net._bend(p))
				else:
					row.paces = net._paces(p, s, row.speed)
					var time := 0.0
					for v in row.paces: time += 1.0 / v
					row.speed = row.paces.size() / time
				if row.has("road"): _beside[row.road] = _beside.get(row.road, 0) + 1
				_idx += 1
				if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
			for row in lanes_: row.alone = _beside.get(row.get("road", -1), 1) == 1
			var end_at := PackedVector3Array()
			end_at.resize(lanes_.size())
			var least := INF
			for i in lanes_.size():
				if net.at[i].size() > 0: end_at[i] = net.at[i][-1]
			for i in lanes_.size():
				for n in lanes_[i].next:
					var far := end_at[i].distance_to(end_at[n])
					if far > 0.0: least = minf(least, net._seconds(n) / far)
			net._end_at = end_at
			# A little less, for places are kept in 32 bits.
			net._inv_max_speed = least * (1.0 - 1e-5) if is_finite(least) else 0.0
			_beside.clear()
			_idx = 0
			_phase = 2
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		if _phase == 2:
			var at_: Array[PackedVector3Array] = net.at
			var boxes_: Array[Rect2] = net._boxes
			var near_: Dictionary = net._near
			var cell_inv := 1.0 / CELL
			while _idx < at_.size():
				var line := at_[_idx]
				var box := Rect2(line[0].x, line[0].z, 0, 0)
				for pt in line: box = box.expand(Vector2(pt.x, pt.z))
				boxes_.append(box)
				if not net.is_turn(_idx):
					for i in line.size() - 1:
						var a := line[i]
						var b := line[i + 1]
						for x in range(floori(minf(a.x, b.x) * cell_inv), floori(maxf(a.x, b.x) * cell_inv) + 1):
							for z in range(floori(minf(a.z, b.z) * cell_inv), floori(maxf(a.z, b.z) * cell_inv) + 1):
								var key := Vector2i(x, z)
								if not near_.has(key): near_[key] = PackedInt32Array()
								near_[key].append(_idx)
								near_[key].append(i)
				_idx += 1
				if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
			net.forks.assign(lanes_.map(func(_row): return {}))
			_idx = 0
			_phase = 3
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		while _idx < lanes_.size():
			var row: Dictionary = lanes_[_idx]
			if not row.has("junction"):
				for a in row.next:
					for b in row.next:
						if a == b: continue
						var apart: float = (lanes_[a].width + lanes_[b].width) * 0.42
						var s := 0.0
						while s < minf(net.length(a), net.length(b)) and net.point(a, s).distance_to(net.point(b, s)) < apart: s += 0.5
						net.forks[a][b] = s
			_idx += 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return false
		done = true
		ok = true
		return true


func open(folder: String) -> bool:
	var got = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("network.json")))
	if not got is Dictionary or not got.get("lanes") is Array:
		push_error("No lanes in " + folder)
		return false
	setup(got)
	return true


func setup(data: Dictionary) -> void:
	var loader := Loader.begin_data(self, data)
	while not loader.step(0): pass


## Release heavy arrays immediately on stretch eviction.
func release_memory() -> void:
	lanes.clear()
	at.clear()
	along.clear()
	forks.clear()
	_near.clear()
	_boxes.clear()
	_end_at = PackedVector3Array()
	_inv_max_speed = 0.0


## Whether a vehicle that wide belongs there: it fits between the walls, may drive there, and where others come towards it
## or beside it, each keeps to a lane as wide as itself. `who` is "car", "motorcycle" or "bus".
func takes(id: int, width: float, who := "") -> bool:
	var lane: Dictionary = lanes[id]
	# A long body needs more room round a corner than the line that it follows.
	var room: float = lane.clear if width <= 1.0 else minf(lane.clear, lane.get("swept", INF))
	if room < width + 0.3 or not (who == "" or lane.get("who", [who]).has(who)): return false
	return is_turn(id) or lane.alone or lane.width >= width + 0.1


## Bodies that stand still and reach into lanes, { pose, half } each: a lane is only as wide there as they leave it on both sides of its middle. What is passed
## by does not count. An empty list gives everything back.
func narrow(bodies: Array) -> void:
	for lane in lanes:
		if not lane.has("open"): continue
		lane.clear = lane.open
		lane.erase("open")
		lane.erase("beside")
	if bodies.is_empty(): return
	const WIDEST := 4.0
	for id in lanes.size():
		var line := at[id]
		var least := INF
		for body in bodies:
			var middle := Vector2(body.pose.origin.x, body.pose.origin.z)
			var reach: float = body.half.length() + WIDEST
			if not _boxes[id].grow(reach).has_point(middle): continue
			for i in line.size() - 1:
				var a := Vector2(line[i].x, line[i].z)
				var b := Vector2(line[i + 1].x, line[i + 1].z)
				if middle.distance_to(Geometry2D.get_closest_point_to_segment(middle, a, b)) > reach: continue
				# Neither on the bridge above nor on the road below.
				var high: float = body.pose.origin.y
				if high < minf(line[i].y, line[i + 1].y) - 2.5 or high > maxf(line[i].y, line[i + 1].y) + 2.5: continue
				least = minf(least, _from_box(a, b, body.pose, body.half))
		if least > WIDEST: continue
		lanes[id].open = lanes[id].clear
		lanes[id].beside = least * 2.0
		lanes[id].clear = minf(lanes[id].clear, least * 2.0)


# Metres between a stretch from a to b and the outline of a body, seen from above. Nothing if they meet.
static func _from_box(a: Vector2, b: Vector2, pose: Transform3D, half: Vector2) -> float:
	var corners := []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = pose * Vector3(c.x * half.x, 0, c.y * half.y)
		corners.append(Vector2(p.x, p.z))
	if Geometry2D.is_point_in_polygon(a, PackedVector2Array(corners)): return 0.0
	var least := INF
	for i in 4:
		var on := Geometry2D.get_closest_points_between_segments(a, b, corners[i], corners[(i + 1) % 4])
		least = minf(least, on[0].distance_to(on[1]))
	return least


## How fast one drives there, in metres a second, already slowing down for the bend to come.
func pace(id: int, s: float) -> float:
	var row: Dictionary = lanes[id]
	return row.speed if not row.has("paces") else row.paces[clampi(roundi(s / length(id) * (row.paces.size() - 1)), 0, row.paces.size() - 1)]


## The same without the sign: only as fast as its bends allow somebody in no hurry to be comfortable, `LIVELY` instead of `LATERAL`. Worked out when it is first asked for.
func bends(id: int, s: float) -> float:
	var row: Dictionary = lanes[id]
	if not row.has("bends"):
		row.bends = PackedFloat32Array([_bend(at[id]) * sqrt(LIVELY / LATERAL)]) if row.has("junction") else _paces(at[id], along[id], FREE, LIVELY)
	return row.bends[clampi(roundi(s / length(id) * (row.bends.size() - 1)), 0, row.bends.size() - 1)]


# The same for every two metres or so of a lane between junctions, from its first point to its last. The points lie as close as slopes and rounding put
# them, so two neighbours point anywhere. What counts is how far the road turns over some way: 12 metres, as a wide bend is drawn with corners that
# far apart, or 4 round a real corner.
static func _paces(line: PackedVector3Array, s: PackedFloat32Array, limit: float, lateral := LATERAL) -> PackedFloat32Array:
	# A short lane may bend as well.
	var parts := maxi(ceili(s[-1] / STEP), 1 if line.size() < 3 else 4)
	var step := s[-1] / parts
	var points := PackedVector3Array()
	var i := 0
	for k in parts + 1:
		var from := minf(k * step, s[-1])
		while i < s.size() - 2 and s[i + 1] < from: i += 1
		points.append(line[i].lerp(line[i + 1], (from - s[i]) / maxf(s[i + 1] - s[i], 1e-6)))
	# How far it has turned up to each place, seen over the two parts beside it.
	var turned := PackedFloat32Array([0.0])
	for k in range(1, parts + 1):
		var a := points[k] - points[maxi(k - 2, 0)]
		var b := points[mini(k + 1, parts)] - points[k - 1]
		turned.append(turned[k - 1] + _turn(a, b))
	var out := PackedFloat32Array()
	out.resize(parts + 1)
	for k in parts + 1:
		var close := absf(turned[mini(k + 1, parts)] - turned[maxi(k - 1, 0)])
		var from := maxi(k - 3, 0)
		var to := mini(k + 3, parts)
		var bend := absf(turned[to] - turned[from]) / maxf((to - from) * step, 4.0)
		if close > 0.5: bend = maxf(bend, close / 4.0)
		out[k] = minf(maxf(sqrt(lateral / maxf(bend, 1e-6)), 2.0), maxf(limit, 0.1))
	for k in range(parts - 1, -1, -1): out[k] = minf(out[k], sqrt(out[k + 1] * out[k + 1] + 2.0 * EASE * step))
	return out


static func _bend(line: PackedVector3Array) -> float:
	# Points on a straight line, as slopes put there, say nothing about a bend.
	var p := PackedVector3Array()
	for i in line.size():
		if i == 0 or i == line.size() - 1 or absf(_turn(line[i] - p[-1], line[i + 1] - line[i])) > 0.004: p.append(line[i])
	# The tightest bend sets the pace of a whole lane, unless it is only a corner of a long one.
	var least := INF
	for i in range(1, p.size() - 1):
		var a := p[i] - p[i - 1]
		var b := p[i + 1] - p[i]
		var turn := absf(_turn(a, b))
		if turn > 0.02: least = minf(least, maxf((a.length() + b.length()) * 0.5, 4.0) / turn)
	return maxf(sqrt(LATERAL * least), 2.0) if least < INF else INF


static func _turn(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))


func length(id: int) -> float:
	return along[id][-1]


func is_turn(id: int) -> bool:
	return lanes[id].has("junction")


func point(id: int, s: float) -> Vector3:
	var a := along[id]
	var i := clampi(a.bsearch(s) - 1, 0, a.size() - 2)
	return at[id][i].lerp(at[id][i + 1], clampf((s - a[i]) / maxf(a[i + 1] - a[i], 1e-6), 0, 1))


func way(id: int, s: float) -> Vector3:
	var a := along[id]
	var i := clampi(a.bsearch(s) - 1, 0, a.size() - 2)
	return (at[id][i + 1] - at[id][i]).normalized()


## { s, off, away }: the place on that lane nearest to a point, how far to the right of it and how far from it.
func project(id: int, p: Vector3) -> Dictionary:
	var best := {"away": INF}
	for i in at[id].size() - 1:
		var a := at[id][i]
		var b := at[id][i + 1]
		var on := Geometry3D.get_closest_point_to_segment(p, a, b)
		var d := on.distance_to(p)
		if d < best.away: best = {"s": along[id][i] + a.distance_to(on), "off": (p - on).dot((b - a).normalized().cross(Vector3.UP)), "away": d}
	return best


## { lane, s, off }: the lane nearest to a point, `off` metres to the right of it. With a heading, only
## lanes that go that way.
func nearest(p: Vector3, heading := Vector3.ZERO, within := 40.0) -> Dictionary:
	var best := {}
	var pieces: Array[PackedInt32Array] = []
	if within < CELL * 4.0:
		for x in range(floori((p.x - within) / CELL), floori((p.x + within) / CELL) + 1):
			for z in range(floori((p.z - within) / CELL), floori((p.z + within) / CELL) + 1):
				if _near.has(Vector2i(x, z)): pieces.append(_near[Vector2i(x, z)])
	else: pieces.assign(_near.values())
	for some in pieces:
		for k in range(0, some.size(), 2):
			var id := some[k]
			var i := some[k + 1]
			var a := at[id][i]
			var b := at[id][i + 1]
			var on := Geometry3D.get_closest_point_to_segment(p, a, b)
			var d := on.distance_to(p)
			if d >= within or (heading != Vector3.ZERO and heading.dot(b - a) <= 0.0): continue
			within = d
			best = {"lane": id, "s": along[id][i] + a.distance_to(on), "off": (p - on).dot((b - a).normalized().cross(Vector3.UP))}
	return best


## The lanes that may come within so many metres of a point, seen from above, turns as well. project() tells which do.
func about(p: Vector3, within: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var there := Vector2(p.x, p.z)
	for id in _boxes.size():
		if there.distance_to(there.clamp(_boxes[id].position, _boxes[id].end)) <= within: out.append(id)
	return out


# What it costs to go along a lane, a turn a little more than its metres.
func _seconds(id: int) -> float: return along[id][-1] / lanes[id].speed + (1.5 if lanes[id].has("junction") else 0.0)


## The quickest lanes and turns from one lane to another, both included. Empty if there is no way. `wide` leaves out
## what does not take a vehicle of that width, and `who` where its like may not drive.
func route(from: int, to: int, wide := 0.0, who := "") -> PackedInt32Array:
	if from == to and from >= 0 and from < lanes.size(): return PackedInt32Array([to])
	return quickest(PackedInt32Array([from]), PackedFloat32Array([0.0]), to, wide, who)


## As route(), but one may begin on any of several lanes, and `already` says how many seconds each of them costs before its end is reached. One search for all of them; the first of what it
## returns is where to begin.
func quickest(from: PackedInt32Array, already: PackedFloat32Array, to: int, wide := 0.0, who := "") -> PackedInt32Array:
	var count := lanes.size()
	if to < 0 or to >= count: return PackedInt32Array()
	var g_cost := PackedFloat64Array()
	g_cost.resize(count)
	g_cost.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(count)
	parent.fill(-1)
	var use_h := _inv_max_speed > 0.0 and _end_at.size() == count
	var goal_p := _end_at[to] if use_h else Vector3.ZERO
	var inv_spd := _inv_max_speed
	var begin := []
	for i in from.size():
		if from[i] < 0 or from[i] >= count: continue
		if already[i] >= g_cost[from[i]]: continue
		g_cost[from[i]] = already[i]
		begin.append([g_cost[from[i]] + (_end_at[from[i]].distance_to(goal_p) * inv_spd if use_h else 0.0), from[i]])
	# In order of size they are a heap already.
	begin.sort()
	var heap_id := PackedInt32Array()
	var heap_f := PackedFloat64Array()
	for row in begin:
		heap_f.append(row[0])
		heap_id.append(row[1])
	while not heap_id.is_empty():
		var here := heap_id[0]
		var hf := heap_f[0]
		var last := heap_id.size() - 1
		if last > 0:
			var move_id := heap_id[last]
			var move_f := heap_f[last]
			heap_id.resize(last)
			heap_f.resize(last)
			var idx := 0
			while true:
				var left := idx * 2 + 1
				if left >= last: break
				var child := left
				var right := left + 1
				if right < last and heap_f[right] < heap_f[left]: child = right
				if move_f <= heap_f[child]: break
				heap_id[idx] = heap_id[child]
				heap_f[idx] = heap_f[child]
				idx = child
			heap_id[idx] = move_id
			heap_f[idx] = move_f
		else:
			heap_id.clear()
			heap_f.clear()
		var g_here := g_cost[here]
		var h_here := _end_at[here].distance_to(goal_p) * inv_spd if use_h else 0.0
		if hf > g_here + h_here + 1e-9: continue
		if here == to:
			var found := PackedInt32Array([to])
			var cur := to
			while parent[cur] >= 0:
				cur = parent[cur]
				found.append(cur)
			found.reverse()
			return found
		var nexts: PackedInt32Array = lanes[here].next
		for n in nexts:
			if not takes(n, wide, who): continue
			var c := g_here + _seconds(n)
			if c < g_cost[n]:
				g_cost[n] = c
				parent[n] = here
				var nf: float = c + (_end_at[n].distance_to(goal_p) * inv_spd if use_h else 0.0)
				var pos := heap_id.size()
				heap_id.append(n)
				heap_f.append(nf)
				while pos > 0:
					var p := (pos - 1) >> 1
					if heap_f[p] <= nf: break
					heap_id[pos] = heap_id[p]
					heap_f[pos] = heap_f[p]
					pos = p
				heap_id[pos] = n
				heap_f[pos] = nf
	return PackedInt32Array()
