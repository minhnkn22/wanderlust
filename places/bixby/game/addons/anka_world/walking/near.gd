extends RefCounted
## The walls round about, out of a district of thousands, and what a line through them meets. `blocks` is that of ground.gd:
## name -> {at, size, rotation}. What moves stays in it, since the rows are shared; what comes from farther away is seen after
## `every` seconds at most, by the computer's clock, so that somebody who stands idle is not left with old walls.
##
##   var near := Near.new(18.0, 4.0)
##   for id in near.of(ground, feet): ...

const Ground := preload("ground.gd")

var radius := 18.0
## Metres that the middle may move before they are gathered again. Whoever looks `radius` far has radius less this for sure.
var moved := 4.0
var every := 0.25

var _rows := {}
var _all := {}
var _count := -1
var _at := Vector3.INF
var _until := 0


func _init(of_radius := 18.0, of_moved := 4.0, of_every := 0.25) -> void:
	radius = of_radius
	moved = of_moved
	every = of_every


## The walls near `at`. Belongs to this object: read it, do not keep it.
func of(ground: Object, at: Vector3) -> Dictionary:
	if ground == null or not ("blocks" in ground): return {}
	var all: Dictionary = ground.blocks
	if _at.is_finite() and is_same(all, _all) and all.size() == _count and Time.get_ticks_msec() < _until:
		var x := at.x - _at.x
		var z := at.z - _at.z
		if x * x + z * z < moved * moved: return _rows
	_rows = gather(all, at, radius)
	_all = all
	_count = all.size()
	_at = at
	_until = Time.get_ticks_msec() + int(every * 1000.0)
	return _rows


func forget() -> void: _at = Vector3.INF


static func gather(all: Dictionary, at: Vector3, far: float) -> Dictionary:
	var out := {}
	for id in all:
		var b: Dictionary = all[id]
		var size: Vector3 = b.size
		var there: Vector3 = b.at
		var reach := far + (size.x + size.z) * 0.5
		var x := there.x - at.x
		var z := there.z - at.z
		if x * x + z * z <= reach * reach: out[id] = b
	return out


## The first wall between two points: {t, position, normal, id, block}, or {}. `normal` is ZERO if `a` is inside it.
static func ray(a: Vector3, b: Vector3, blocks: Dictionary) -> Dictionary:
	var best := {}
	var middle := (a + b) * 0.5
	var half := (b - a).abs() * 0.5
	for id in blocks:
		var row: Dictionary = blocks[id]
		# Most are nowhere near.
		var away := ((row.at as Vector3) - middle).abs()
		var size: Vector3 = row.size
		var flat := (size.x + size.z) * 0.5
		if away.y > half.y + size.y * 0.5 or away.x > half.x + flat or away.z > half.z + flat: continue
		var hit := ray_box(a, b, row)
		if hit.is_empty() or (not best.is_empty() and hit.t >= best.t): continue
		hit.id = id
		hit.block = row
		best = hit
	return best


## One box, turned about Y by its `rotation`: {t, position, normal}, or {}.
static func ray_box(a: Vector3, b: Vector3, block: Dictionary) -> Dictionary:
	var turned: float = float(block.get("rotation", 0.0))
	var half: Vector3 = (block.size as Vector3) * 0.5
	var p := (a - (block.at as Vector3)).rotated(Vector3.UP, -turned)
	var d := (b - a).rotated(Vector3.UP, -turned)
	var first := 0.0
	var last := 1.0
	var side := Vector3.ZERO
	for axis in 3:
		if absf(d[axis]) < 1e-9:
			if absf(p[axis]) > half[axis]: return {}
			continue
		var one := (-half[axis] - p[axis]) / d[axis]
		var other := (half[axis] - p[axis]) / d[axis]
		var into := -1.0
		if one > other:
			var was := one
			one = other
			other = was
			into = 1.0
		if one > first:
			first = one
			side = Vector3.ZERO
			side[axis] = into
		last = minf(last, other)
		if first > last: return {}
	return {"t": first, "position": a.lerp(b, first), "normal": side.rotated(Vector3.UP, turned)}


# Metres between two looks at the ground along a line, and how far it may rise between them: more is a wall, or something overhead.
const LOOKS := 0.4
const STEEP := 0.6

## Where a line comes down through the ground's floors and meshes: {t, position, normal}, or {}. It knows the top of a surface only.
## An upright face of a mesh and the underside of a floor let it through: those are `blocks`, or physics.
static func ray_ground(ground: Object, a: Vector3, b: Vector3) -> Dictionary:
	if ground == null or not ground.has_method("surface_at"): return {}
	var looks := clampi(ceili(Vector2(b.x - a.x, b.z - a.z).length() / LOOKS), 1, 256)
	var over := _over(ground, a, 0.05)
	for i in range(1, looks + 1):
		var was := a.lerp(b, float(i - 1) / looks)
		var p := a.lerp(b, float(i) / looks)
		var now := _over(ground, p, maxf(was.y - p.y, 0.0) + STEEP)
		if over.gap > -0.02 and now.gap <= 0.0:
			# Under a floor that was not there a step ago it has come from the side.
			if is_finite(over.gap) or was.y >= p.y - now.gap:
				var share: float = over.gap / (over.gap - now.gap) if is_finite(over.gap) and over.gap > now.gap else 1.0
				var t := (i - 1 + clampf(share, 0.0, 1.0)) / looks
				var at := a.lerp(b, t)
				if not is_finite(over.gap): at.y = p.y - now.gap
				return {"t": t, "position": at, "normal": now.normal}
		over = now
	return {}


static func _over(ground: Object, p: Vector3, climb: float) -> Dictionary:
	var s: Dictionary = ground.surface_at(p, climb, 3.0)
	if not s.ok or p.y - s.y > 3.0 or s.y - p.y > climb: return {"gap": INF, "normal": Vector3.UP}
	return {"gap": p.y - s.y, "normal": s.normal}
