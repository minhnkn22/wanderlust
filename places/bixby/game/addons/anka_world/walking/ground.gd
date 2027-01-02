extends RefCounted
# What a walker can stand on and what stops them: level floors as rectangles, and boxes. One
# storey, in metres, Y up, within 1000 m of the origin: numbers there have no finer steps than HAIR.

# Rounding neither makes a step too high nor puts someone on the very edge beside the floor.
const HAIR := 1e-4

## A house with rooms over rooms: a floor or a box that has `low` and `high` counts only for somebody whose feet are between them, in
## metres. Give a floor its own height less half a storey and plus half a storey, a wall the floor it stands on and its top. Whatever
## has neither counts at every height, as it always did. `STOREYS` tells a game that this copy of the engine knows them.
const STOREYS := true

# { min_x, max_x, min_z, max_z, y, rotation: radians about Y round its own middle, or none, low, high: or none }. Where two
# overlap the first one counts, of those on whose storey the point is.
var floors: Array = []
# name -> { at: Vector3, the middle, size: Vector3, rotation: radians about Y, or none }. Whatever
# is in here stops the walker at any height, so leave out what hangs above a head.
var blocks: Dictionary = {}
## The same for what does hang above a head: the wall over a door, a beam, a low roof. It stops nobody who walks, and the eye behind them stays out of it.
var overheads: Dictionary = {}


func floor_height_at(p: Vector3) -> float:
	return height(floors, p)


static func height(of: Array, p: Vector3) -> float:
	for f in of:
		if f.has("low") and (p.y < f.low or p.y > f.high): continue
		var q := _along(f, p) if f.has("rotation") else p
		if (q.x >= f.min_x - HAIR and q.x <= f.max_x + HAIR and q.z >= f.min_z - HAIR
				and q.z <= f.max_z + HAIR): return f.y
	return NAN


## Whether a point lies over a floor or under it.
static func over(f: Dictionary, p: Vector3) -> bool:
	var q := _along(f, p) if f.has("rotation") else p
	return q.x >= f.min_x and q.x <= f.max_x and q.z >= f.min_z and q.z <= f.max_z


## Tells camera/sight.gd what stands within `far` metres of a place.
func sight(into, at: Vector3, far: float) -> void:
	for some: Dictionary in [blocks, overheads]:
		for b: Dictionary in some.values():
			if Vector2(b.at.x - at.x, b.at.z - at.z).length() < far + (b.size.x + b.size.z) * 0.5: into.add(b.at, b.size, b.get("rotation", 0.0))
	for f in floors:
		var half := Vector2(f.max_x - f.min_x, f.max_z - f.min_z) * 0.5
		if Vector2(f.min_x + half.x - at.x, f.min_z + half.y - at.z).length() < far + half.length(): into.add_floor(f)


static func _along(f: Dictionary, p: Vector3) -> Vector3:
	# Where a point lies for a floor that is turned, as if the floor were not.
	var middle := Vector3((f.min_x + f.max_x) * 0.5, 0, (f.min_z + f.max_z) * 0.5)
	return middle + (p - middle).rotated(Vector3.UP, -f.rotation)


static func inside(b: Dictionary, p: Vector3, radius: float) -> float:
	# How deep a body stands in a box, or 0.
	var q: Vector3 = (p - b.at).rotated(Vector3.UP, -b.get("rotation", 0.0))
	return maxf(0.0, minf(b.size.x * 0.5 + radius - absf(q.x), b.size.z * 0.5 + radius - absf(q.z)))


static func leaves(b: Dictionary, from: Vector3, to: Vector3, radius: float) -> bool:
	# Whether someone who stands in a box is on the way out, on the side where they are. Nobody
	# changes sides of the thin way through, or else a door that shuts on someone lets them pass.
	if inside(b, to, radius) >= inside(b, from, radius): return false
	var turn: float = -b.get("rotation", 0.0)
	var p: Vector3 = (from - b.at).rotated(Vector3.UP, turn)
	var q: Vector3 = (to - b.at).rotated(Vector3.UP, turn)
	var thin := 0 if b.size.x <= b.size.z else 2
	var near := 0 if b.size.x * 0.5 - absf(q.x) < b.size.z * 0.5 - absf(q.z) else 2
	return p[thin] * q[thin] >= 0.0 and p[near] * q[near] >= 0.0


static func crosses(b: Dictionary, from: Vector3, to: Vector3, radius: float) -> bool:
	# The whole way against the grown box, not samples along it.
	var turn: float = -b.get("rotation", 0.0)
	var p: Vector3 = (from - b.at).rotated(Vector3.UP, turn)
	var d := (to - from).rotated(Vector3.UP, turn)
	var low := 0.0
	var high := 1.0
	for axis in [0, 2]:
		var half: float = b.size[axis] * 0.5 + radius
		if absf(d[axis]) < 1e-9:
			if absf(p[axis]) >= half: return false
			continue
		var t0 := (-half - p[axis]) / d[axis]
		var t1 := (half - p[axis]) / d[axis]
		low = maxf(low, minf(t0, t1))
		high = minf(high, maxf(t0, t1))
		if low >= high: return false
	return true


func level(from: Vector3, to: Vector3, step: float) -> bool:
	# Floor all the way, and no edge higher than a step. Looks once between every two edges, so
	# neither a crack nor a kerb is too thin to count.
	var cuts := [0.0, 1.0]
	var under := []
	for f in floors:
		var a := _along(f, from) if f.has("rotation") else from
		var b := _along(f, to) if f.has("rotation") else to
		if (maxf(a.x, b.x) < f.min_x - HAIR or minf(a.x, b.x) > f.max_x + HAIR or maxf(a.z, b.z) < f.min_z - HAIR
				or minf(a.z, b.z) > f.max_z + HAIR): continue
		under.append(f)
		for edge in [[0, f.min_x - HAIR], [0, f.max_x + HAIR], [2, f.min_z - HAIR], [2, f.max_z + HAIR]]:
			var d := b[edge[0]] - a[edge[0]]
			var t: float = (edge[1] - a[edge[0]]) / d if absf(d) > 1e-9 else -1.0
			if t > 0.0 and t < 1.0: cuts.append(t)
	cuts.sort()
	var last := height(under, from)
	for i in cuts.size():
		# The last look is at the end itself, which may lie on an edge.
		var y := height(under, from.lerp(to, (cuts[i] + cuts[i + 1]) * 0.5) if i + 1 < cuts.size() else to)
		if is_nan(y) or is_nan(last) or absf(y - last) > step + HAIR: return false
		last = y
	return true


func opens(from: Vector3, to: Vector3, radius: float, step: float, without := []) -> bool:
	# Whether a body can go straight from one point to another. Someone who already stands in a
	# block may leave it.
	return level(from, to, step) and passes(blocks, from, to, radius, without)


static func passes(boxes: Dictionary, from: Vector3, to: Vector3, radius: float, without := []) -> bool:
	for id in boxes:
		var b: Dictionary = boxes[id]
		if b.has("low") and (from.y < b.low or from.y > b.high): continue
		if id in without or not crosses(boxes[id], from, to, radius): continue
		if inside(boxes[id], from, radius) <= 0.0 or not leaves(boxes[id], from, to, radius): return false
	return true
