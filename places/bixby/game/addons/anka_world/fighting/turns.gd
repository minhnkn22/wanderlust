extends RefCounted
## One reservation for the entire group, independent of visibility and range changes.
## Records can be dictionaries or objects. All timers are remaining seconds.
const FLAT := Vector3(1, 0, 1)
var active = null
var due := -INF
var _open := -INF
var _last := Vector3.ZERO


func _my_turn(g, crowd: Array, centre: Vector3, host, reach := 1.85) -> bool:
	if g.busy or g.reload > 0.0 or g.staggered > 0.0: return false
	var line: Vector3 = g.position - centre
	if absf(line.y) > 1.05 or line.length() > reach: return false
	if host.ray(centre + Vector3.UP, g.position + Vector3.UP): return false
	for other in crowd:
		if is_same(other, g): continue
		var point: Vector3 = Geometry3D.get_closest_point_to_segment(other.position, centre, g.position)
		if point.distance_squared_to(other.position) < 0.42 * 0.42: return false
	return true


func choose(crowd: Array, centre: Vector3, host, reach := 5.5):
	var now: float = host.now()
	if active != null or now < _open: return null
	var best := INF
	var next = null
	for g in crowd:
		if not _my_turn(g, crowd, centre, host, reach): continue
		var delta: Vector3 = (g.position - centre) * FLAT
		var repeat := smoothstep(0.18, 0.84, delta.normalized().dot(_last))
		var cost := delta.length() + repeat * 0.77 * (1.0 - smoothstep(1.0, 2.22, now - _open))
		if cost < best:
			best = cost
			next = g
	return next


func begin(crowd: Array, centre: Vector3, host, windup := 0.55):
	if active != null: return null
	active = choose(crowd, centre, host, 1.85)
	if active == null: return null
	_last = ((active.position - centre) * FLAT).normalized()
	due = host.now() + windup
	return active


## Poll each step. Returns the attacker exactly once, only if still in range.
func advance(crowd: Array, centre: Vector3, host):
	if active == null: return null
	if not crowd.any(func(g): return is_same(g, active)) or active.staggered > 0.0:
		deflected(host.now())
		return null
	if host.now() < due: return null
	var g = active
	deflected(host.now())
	return g if _my_turn(g, crowd, centre, host) else null


func deflected(now: float) -> void:
	active = null
	due = -INF
	_open = now + 0.27


## Approach in the free lane. Others peel away and keep a clear path for the lead.
func lane(g, crowd: Array, centre: Vector3, lead, host) -> Vector3:
	var from: Vector3 = g.position
	var radial := ((from - centre) * FLAT).normalized()
	if radial.is_zero_approx(): radial = Vector3.BACK
	var radius := 1.22 if is_same(g, lead) else 2.45
	for angle in [0.0, 0.52, -0.52, 1.05, -1.05]:
		var to := centre + radial.rotated(Vector3.UP, angle) * radius
		if host.ray(from + Vector3.UP, to + Vector3.UP): continue
		var ground: Dictionary = host.ray(to + Vector3.UP * 0.6, to - Vector3.UP * 0.6)
		if ground.is_empty() or ground.normal.y < 0.69: continue
		to.y = ground.position.y
		if not host.clear(to, 0.32): continue
		var free := true
		for other in crowd:
			if is_same(g, other): continue
			if to.distance_to(other.position) < 1.04:
				free = false
				break
			var near := Geometry3D.get_closest_point_to_segment(other.position, from, to)
			if near != from and near.distance_to(other.position) < 0.7:
				free = false
				break
		if free: return to
	return from
