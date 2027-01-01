extends RefCounted
## The way on foot to a point, over any ground that answers for feet, without a grid made beforehand: for arrows on the ground and for somebody who walks by
## themselves. wayfinder.gd is better where tools/walking has made its grid. This one asks opens() as it goes, a little in each frame.
##
##   path.seek(town.footing, walker.body, door)
##   func _process(_dt): if path.step(): arrows.lay(path.way, walker.body)
##   var on := Footpath.along(path.way, walker.body)     # {left, off, to: a point a little ahead}
##
## Too far or shut off, it leads to the nearest place that it found, and `whole` is false. Ask again from there.

const Ground := preload("ground.gd")
const Underfoot := preload("../underfoot.gd")
# Metres between two places that it looks at. Two doorposts 90 cm apart always have one between them.
const PITCH := 0.45
# Somebody on the stairs is not where somebody under them is.
const STOREY := 1.2
# Straight on first. A way this much longer than the shortest is good enough and is found in a fraction of the time.
const EAGER := 1.25
const AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

## From the feet to the goal, on the floor. Empty until something was found.
var way := PackedVector3Array()
## Whether `way` gets there.
var whole := false
var busy := false
## Places looked at for the last way.
var looked := 0
## Metres from the goal that will do where the goal itself is in something, like a chair or behind a counter. More than the 40 cm that two sides of a thin
## wall are apart, and it may stop on the wrong side of one.
var near := 0.4
## Room beside the body, first as much as the first says, then as little as the last.
var rooms := [0.3, 0.184]
var step_height := 0.2
## Places that it looks at, at most, for each of these.
var limit := 3000

var _ground
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _try := 0
var _at := PackedVector3Array()
var _key: Array[Vector2i] = []
var _came := PackedInt32Array()
var _cost := PackedFloat32Array()
var _done := PackedByteArray()
var _known := {}
var _heap := PackedInt32Array()
var _rank := PackedFloat32Array()
var _best := 0
# What was found, while it is pulled tight: the points, the way so far, the point that it has come to and the one that it tries to go straight to.
var _found := PackedVector3Array()
var _tight := PackedVector3Array()
var _corner := 0
var _aim := 0
var _gets := false


func seek(ground, from: Vector3, to: Vector3) -> void:
	Underfoot.check(ground, Underfoot.FEET)
	_ground = ground
	_from = from
	_to = to
	_try = 0
	looked = 0
	busy = true
	_found.clear()
	_begin()


func stop() -> void:
	busy = false
	_ground = null
	way = PackedVector3Array()
	whole = false


## Goes on looking for about so many microseconds. True once, when there is a new `way`.
func step(usec := 1500) -> bool:
	if not busy: return false
	var until := Time.get_ticks_usec() + usec
	while true:
		if _found:
			if _pull(): return true
			if Time.get_ticks_usec() >= until: return false
			continue
		var found := _look()
		if found > 0 or _heap.is_empty() or looked > limit * (_try + 1):
			if found <= 0 and _try + 1 < rooms.size():
				_try += 1
				_begin()
			else:
				_end(found > 0)
		if Time.get_ticks_usec() >= until: return false
	return false


func _begin() -> void:
	_at = PackedVector3Array([_from])
	_key = [Vector2i.ZERO]
	_came = PackedInt32Array([-1])
	_cost = PackedFloat32Array([0.0])
	_done = PackedByteArray([0])
	_known = {Vector3i(0, 0, roundi(_from.y / STOREY)): 0}
	_heap = PackedInt32Array([0])
	_rank = PackedFloat32Array([0.0])
	_best = 0
	# Nothing in the way, as across a square.
	if _far(_from) < 40.0 and _straight(_from, _to):
		_at.append(_to)
		_came.append(0)
		_best = 1
		_heap.clear()


func _far(p: Vector3) -> float:
	return Vector2(p.x - _to.x, p.z - _to.z).length() + maxf(absf(p.y - _to.y) - 1.0, 0.0) * 2.0


# The floor is asked for at the height where one gets to, so that a stair is climbed and not walked under.
func _clear(from: Vector3, to: Vector3) -> bool:
	return _ground.opens(from, Vector3(to.x, from.y, to.z), rooms[_try], step_height) and absf(_ground.floor_height_at(Vector3(to.x, from.y, to.z)) - to.y) < 1.0


# One place more. 1: there.
func _look() -> int:
	if _heap.is_empty(): return 1 if _best > 0 and _far(_at[_best]) < near else 0
	var i := _pop()
	if _done[i]: return 0
	_done[i] = 1
	looked += 1
	var here := _at[i]
	if _far(here) < _far(_at[_best]): _best = i
	if _far(here) < PITCH * 0.75 or (_far(here) < 2.5 and _clear(here, _to)):
		_at.append(_to)
		_came.append(i)
		_best = _at.size() - 1
		return 1
	if _far(here) < near: return 1
	for k in 8:
		var key: Vector2i = _key[i] + AROUND[k]
		var to := Vector3(_from.x + key.x * PITCH, here.y, _from.z + key.y * PITCH)
		if not _ground.opens(here, to, rooms[_try], step_height): continue
		var y: float = _ground.floor_height_at(to)
		if is_nan(y): continue
		to.y = y
		var cost := _cost[i] + PITCH * (1.0 if k < 4 else sqrt(2.0))
		var at := Vector3i(key.x, key.y, roundi(y / STOREY))
		var j: int = _known.get(at, -1)
		if j < 0:
			j = _at.size()
			_known[at] = j
			_at.append(to)
			_key.append(key)
			_came.append(i)
			_cost.append(cost)
			_done.append(0)
		elif _done[j] or _cost[j] <= cost: continue
		else:
			_cost[j] = cost
			_came[j] = i
		_push(j, cost + _far(to) * EAGER)
	return 0


func _end(there: bool) -> void:
	if not there and _far(_at[_best]) < near: there = true
	_gets = there
	var i := _best
	while i >= 0:
		_found.append(_at[i])
		i = _came[i]
	_found.reverse()
	_tight = PackedVector3Array([_found[0]])
	_corner = 0
	_aim = mini(_found.size() - 1, 24)
	_known = {}
	_heap.clear()


# Tight like a string, wherever one can go straight. One try each time; true when it has come to the end.
func _pull() -> bool:
	if _corner < _found.size() - 1:
		if _aim > _corner + 1 and not _straight(_found[_corner], _found[_aim]):
			_aim -= maxi(1, (_aim - _corner) / 4)
			return false
		_tight.append(_found[_aim])
		_corner = _aim
		_aim = mini(_found.size() - 1, _corner + 24)
		if _corner < _found.size() - 1: return false
	way = _tight
	whole = _gets
	_found = PackedVector3Array()
	busy = false
	_ground = null
	return true


# Only where the floor runs evenly too: an arrow lies on the stairs and not in the air over them.
func _straight(from: Vector3, to: Vector3) -> bool:
	if not _clear(from, to): return false
	var count := ceili(Vector2(to.x - from.x, to.z - from.z).length() / 0.9)
	for i in range(1, count):
		var p := from.lerp(to, float(i) / count)
		# A floor that is not there at that height is no even one.
		if not absf(_ground.floor_height_at(p) - p.y) < 0.5: return false
	return true


func _push(i: int, rank: float) -> void:
	var at := _heap.size()
	_heap.append(i)
	_rank.append(rank)
	while at > 0:
		var up := (at - 1) >> 1
		if _rank[up] <= rank: break
		_heap[at] = _heap[up]
		_rank[at] = _rank[up]
		at = up
	_heap[at] = i
	_rank[at] = rank


func _pop() -> int:
	var top := _heap[0]
	var end := _heap.size() - 1
	var i := _heap[end]
	var rank := _rank[end]
	_heap.resize(end)
	_rank.resize(end)
	if end == 0: return top
	var at := 0
	while true:
		var child := at * 2 + 1
		if child >= end: break
		if child + 1 < end and _rank[child + 1] < _rank[child]: child += 1
		if _rank[child] >= rank: break
		_heap[at] = _heap[child]
		_rank[at] = _rank[child]
		at = child
	_heap[at] = i
	_rank[at] = rank
	return top


## Where somebody is on a way: metres `left` to its end, metres `off` it, metres `gone` since its beginning, and the point `to` walk towards, so much farther on.
static func along(points: PackedVector3Array, at: Vector3, ahead := 0.7) -> Dictionary:
	if points.size() < 2: return {}
	var best := {"off": INF}
	var gone := 0.0
	for i in points.size() - 1:
		var on := Geometry3D.get_closest_point_to_segment(at, points[i], points[i + 1])
		var off := Vector2(on.x - at.x, on.z - at.z).length() + maxf(absf(on.y - at.y) - 1.0, 0.0) * 2.0
		# Of two stretches as near as each other the later one: nobody goes back to a corner.
		if off <= best.off + 0.01: best = {"off": off, "gone": gone + points[i].distance_to(on), "i": i, "on": on}
		gone += points[i].distance_to(points[i + 1])
	best.left = gone - best.gone
	var to: Vector3 = best.on
	var more := ahead
	# Not past a corner before it is reached, or it is cut through the wall.
	var end: Vector3 = points[best.i + 1]
	if to.distance_to(end) < 0.15 and best.i + 2 < points.size():
		to = end
		end = points[best.i + 2]
	best.to = to.move_toward(end, more)
	return best
