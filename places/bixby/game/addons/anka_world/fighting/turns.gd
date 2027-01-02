extends RefCounted
## One reservation for the entire group, independent of visibility and range changes.
## Records can be dictionaries or objects. All timers are remaining seconds.
const FLAT := Vector3(1, 0, 1)
const GIVE_UP_S := 2.4

var active = null
var due := -INF
var give_up_s := GIVE_UP_S
var _open := -INF
var _last := Vector3.ZERO
var _reserved_at := -INF


static func _peeling(g, now: float) -> bool:
	if g is Dictionary:
		return float(g.get("peel_until", -INF)) > now
	if "peel_until" in g:
		return float(g.peel_until) > now
	return false


static func _set_peel(g, until: float) -> void:
	if g is Dictionary:
		g["peel_until"] = until
	elif "peel_until" in g:
		g.peel_until = until


## 0..1 overlap of `at` with the camera-to-focus sight triangle.
static func camera_overlap(at: Vector3, camera: Vector3, focus: Vector3) -> float:
	var lx := camera.x - focus.x
	var lz := camera.z - focus.z
	var l2 := lx * lx + lz * lz
	if l2 <= 1e-12: return 0.0
	var l_len := sqrt(l2)
	var inv_l := 1.0 / l_len
	var nx := lx * inv_l
	var nz := lz * inv_l
	var ox := at.x - focus.x
	var oz := at.z - focus.z
	var along := ox * nx + oz * nz
	if along < 0.084 or along > l_len + 0.497: return 0.0
	var sx := ox - nx * along
	var sz := oz - nz * along
	var across := sqrt(sx * sx + sz * sz)
	return (1.0 - smoothstep(0.33, 1.015, across)) * smoothstep(0.084, 0.49, along)


func _my_turn(g, crowd: Array, centre: Vector3, host, reach := 1.85) -> bool:
	if g.busy or g.reload > 0.0 or g.staggered > 0.0: return false
	if _peeling(g, host.now()): return false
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
	_reserved_at = host.now()
	due = _reserved_at + windup
	return active


## Poll each step. Returns the attacker exactly once, only if still in range.
## Releases the turn early if the attacker is blocked, staggered, or unable to reach.
func advance(crowd: Array, centre: Vector3, host):
	if active == null: return null
	var now: float = host.now()
	if not crowd.any(func(g): return is_same(g, active)) or active.staggered > 0.0:
		deflected(now)
		return null
	if now > due + give_up_s:
		_set_peel(active, now + 0.9)
		deflected(now)
		return null
	if now < due: return null
	var g = active
	deflected(now)
	var ok := _my_turn(g, crowd, centre, host)
	if not ok:
		_set_peel(g, now + 0.85)
	return g if ok else null


func deflected(now: float) -> void:
	active = null
	due = -INF
	_reserved_at = -INF
	_open = now + 0.27


func reset() -> void:
	active = null
	due = -INF
	_open = -INF
	_reserved_at = -INF
	_last = Vector3.ZERO


## Marks a fighter who cannot reach `centre` to peel away and open space for others.
func yield_unreachable(g, now: float, seconds := 0.95) -> void:
	if g == null: return
	_set_peel(g, now + seconds)
	if is_same(active, g):
		deflected(now)


## Opens a clear escape lane when `centre` is backed into a corner by walls and multiple foes.
func corner_relief(centre: Vector3, crowd: Array, host, lead = null) -> bool:
	var walls := 0
	var open_dir := Vector3.ZERO
	for i in 4:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.5)
		if host.ray(centre + Vector3.UP * 0.9, centre + Vector3.UP * 0.9 + dir * 1.25):
			walls += 1
		else:
			open_dir += dir
	if walls < 2 or open_dir.is_zero_approx(): return false
	open_dir = open_dir.normalized()
	var now: float = host.now()
	var relieved := false
	for g in crowd:
		if is_same(g, lead) or is_same(g, active): continue
		var d: Vector3 = (g.position - centre) * FLAT
		if d.length() < 2.2 and d.normalized().dot(open_dir) > 0.35:
			_set_peel(g, maxf(float(g.get("peel_until", -INF)) if g is Dictionary else -INF, now + 0.9))
			relieved = true
	return relieved


## Approach in the free lane. Others peel away and keep a clear path for the lead.
## Optional `camera_pos` prefers lanes that stay out of the camera-to-centre view triangle.
func lane(g, crowd: Array, centre: Vector3, lead, host, camera_pos := Vector3.INF) -> Vector3:
	var from: Vector3 = g.position
	var radial := ((from - centre) * FLAT).normalized()
	if radial.is_zero_approx(): radial = Vector3.BACK
	var now: float = host.now()
	var peeling := _peeling(g, now)
	var radius := 1.22 if (is_same(g, lead) and not peeling) else (2.75 if peeling else 2.45)
	var angles := [0.0, 0.52, -0.52, 1.05, -1.05]
	if peeling: angles = [0.78, -0.78, 1.35, -1.35, 0.0, 1.9, -1.9]
	var best_to := Vector3.INF
	var best_cost := INF
	var check_cam := camera_pos.is_finite()
	for angle in angles:
		var to := _try_lane(from, centre, radial, angle, radius, g, crowd, host)
		if not to.is_finite(): continue
		if not check_cam: return to
		var cost := absf(angle) * 0.4 + camera_overlap(to, camera_pos, centre) * 1.4
		if cost < best_cost:
			best_cost = cost
			best_to = to
	if best_to.is_finite(): return best_to
	# Corner / tight alley fallback: widen flank angles so nobody stays pinned in front of a trapped player.
	for angle in [1.57, -1.57, 2.09, -2.09]:
		var to := _try_lane(from, centre, radial, angle, radius, g, crowd, host)
		if to.is_finite(): return to
	return from


func _try_lane(from: Vector3, centre: Vector3, radial: Vector3, angle: float, radius: float, g, crowd: Array, host) -> Vector3:
	var to := centre + radial.rotated(Vector3.UP, angle) * radius
	if host.ray(from + Vector3.UP, to + Vector3.UP): return Vector3.INF
	var ground: Dictionary = host.ray(to + Vector3.UP * 0.6, to - Vector3.UP * 0.6)
	if ground.is_empty() or ground.normal.y < 0.69: return Vector3.INF
	to.y = ground.position.y
	if not host.clear(to, 0.32): return Vector3.INF
	for other in crowd:
		if is_same(g, other): continue
		if to.distance_to(other.position) < 1.04: return Vector3.INF
		var near := Geometry3D.get_closest_point_to_segment(other.position, from, to)
		if near != from and near.distance_to(other.position) < 0.7: return Vector3.INF
	return to
