extends RefCounted
## What a camera near some place may not get into: walls, boxes, the ground and the ceilings of rooms, each as high as it is. A garden wall does not stop the eye that looks over it.
##
##   sight = Sight.about(ground, focus, 4.0, sight, dt)     # every drawn frame: it only looks round again when somebody has gone on, or a tenth of a second later
##   sight.reach(focus, ray, 3.3)                           # clear metres along a ray
##   boom.place(sight, focus, ray, ...)                     # boom.gd takes it in place of a function
##
## `ground` is whatever has sight() of walking/ground.gd: a house, or a town. Costs one test for each thing near and ray, however long the ray.

## Metres that the eye keeps from everything.
const RADIUS := 0.15
## Seconds after which it looks round again, and metres.
const KEEPS := 0.1
const SLACK := 1.0
## Metres from an indoor floor to the ceiling over it, unless the floor says `ceiling`.
const CEILING := 2.35
const PACE := 0.9
## A street that lies so far above somebody is a bridge over them.
const BRIDGE := 2.5

## Eight numbers each: the middle, half the size with the radius, and the cosine and sine of its turn.
var _boxes := PackedFloat32Array()
var _floors := []
var _from := Vector3.INF
var _far := 0.0
var _age := 0.0
var _ground


static func about(ground, at: Vector3, far: float, last = null, dt := 0.0):
	if last:
		last._age += dt
		if last._age < KEEPS and last._ground == ground and last._far >= far and last._from.distance_to(at) < SLACK: return last
	var out = new()
	out._ground = ground
	out._from = at
	out._far = far
	ground.sight(out, at, far + SLACK)
	return out


## `at` is the middle, `turn` radians to the left.
func add(at: Vector3, size: Vector3, turn := 0.0) -> void:
	_boxes.append_array(PackedFloat32Array([at.x, at.y, at.z, size.x * 0.5 + RADIUS, size.y * 0.5 + RADIUS, size.z * 0.5 + RADIUS, cos(turn), sin(turn)]))


## A wall without thickness, from its foot to its top.
func add_wall(a: Vector2, b: Vector2, foot: float, top: float) -> void:
	foot = maxf(foot, _from.y - 60.0)
	top = minf(top, _from.y + 60.0)
	if top <= foot: return
	var way := b - a
	add(Vector3((a.x + b.x) * 0.5, (foot + top) * 0.5, (a.y + b.y) * 0.5), Vector3(way.length(), top - foot, 0.0), -way.angle())


## A floor of walking/ground.gd.
func add_floor(one: Dictionary) -> void: _floors.append(one)


## Whether the eye has room there.
func fits(p: Vector3) -> bool:
	for i in range(0, _boxes.size(), 8):
		var x := p.x - _boxes[i]
		var z := p.z - _boxes[i + 2]
		var c := _boxes[i + 6]
		var s := _boxes[i + 7]
		if absf(p.y - _boxes[i + 1]) < _boxes[i + 4] and absf(x * c - z * s) < _boxes[i + 3] and absf(x * s + z * c) < _boxes[i + 5]: return false
	return not _under(p) and not _above(p)


func _under(p: Vector3) -> bool:
	if not _ground.has_method("base"): return false
	var y: float = _ground.base(p.x, p.z)
	return not is_nan(y) and p.y < y + 0.1 and y - p.y < BRIDGE


func _ceiling_of(f: Dictionary) -> float:
	if f.has("ceiling"):
		var c: Variant = f.ceiling
		if (c is float or c is int) and is_finite(float(c)) and float(c) > 0.0:
			return float(c)
		return INF
	var is_indoor: bool = bool(f.indoor) if f.has("indoor") else (_ground != null and bool(_ground.get("indoor")))
	return CEILING if is_indoor else INF


func _above(p: Vector3) -> bool:
	for f in _floors:
		var ceil_h := _ceiling_of(f)
		if not is_finite(ceil_h): continue
		var top: float = float(f.y) + ceil_h
		if p.y > top and p.y < top + 1.0 and _ground.over(f, p): return true
	return false


## Clear metres from `from` along the unit vector `ray`, no more than `most`.
func reach(from: Vector3, ray: Vector3, most: float) -> float:
	var best := most
	for i in range(0, _boxes.size(), 8):
		var c := _boxes[i + 6]
		var s := _boxes[i + 7]
		var x := from.x - _boxes[i]
		var z := from.z - _boxes[i + 2]
		var p := Vector3(x * c - z * s, from.y - _boxes[i + 1], x * s + z * c)
		var d := Vector3(ray.x * c - ray.z * s, ray.y, ray.x * s + ray.z * c)
		var low := -INF
		var high := INF
		for axis in 3:
			var half := _boxes[i + 3 + axis]
			if absf(d[axis]) < 1e-9:
				if absf(p[axis]) >= half:
					high = -INF
					break
				continue
			var t0 := (-half - p[axis]) / d[axis]
			var t1 := (half - p[axis]) / d[axis]
			low = maxf(low, minf(t0, t1))
			high = minf(high, maxf(t0, t1))
			if low >= high: break
		if low >= high or high <= 0.0 or low >= best: continue
		if low >= 0.0:
			best = low
			continue
		# It begins inside: whoever leans on a wall may look away from it, not through it.
		var near := 0
		for axis in [1, 2]:
			if _boxes[i + 3 + axis] - absf(p[axis]) < _boxes[i + 3 + near] - absf(p[near]): near = axis
		if p[near] * d[near] < 0.0: return 0.0
	# The ground in paces, and the ceiling over whoever stands under it.
	if best > PACE * 0.5:
		var steps := ceili(best / PACE)
		for i in range(1, steps + 1):
			var at := from + ray * (best * i / steps)
			if _under(at):
				best *= float(i - 1) / steps
				break
	if ray.y > 1e-6:
		for f in _floors:
			var ceil_h := _ceiling_of(f)
			if not is_finite(ceil_h): continue
			var t: float = (float(f.y) + ceil_h - from.y) / ray.y
			if t >= 0.0 and t < best and _ground.over(f, from + ray * t): best = t
	return best
