extends Node3D
## Climbing rope and grappling hook: finds a safe anchor up or down a wall/cliff
## from walking/ground.gd blocks and/or Godot 3D physics, whirls and throws a hook
## (or hangs a fixed rope), computes physical sag from rope length and pendulum
## swing, verifies mid-span clearance, and exposes live points for hands to grip.
##
## Works at any elevation (-400 m, +2000 m, etc.), respects collision exceptions,
## and caches nearby ground.blocks so 4,000-wall districts never scan all blocks.
## Metres, seconds, radians, +Y up, forward -Z.

const Ground := preload("ground.gd")

enum { STOWED, WHIRLING, FLYING, ANCHORED, DETACHING }

const SWING_TIME := 0.98
const FLY_TIME := 0.42
const DETACH_TIME := 0.55
const TURNS := 2.6
const MAX_LENGTH := 19.5
const MIN_HEIGHT := 2.4
const ROPE_RADIUS := 0.012
const SEGMENTS := 16
const GRAVITY := 9.81
const STAND_HEIGHT := 1.78
const BODY_RADIUS := 0.28
const Near := preload("near.gd")

signal bitten(top: Vector3)
signal detached
signal refused(reason: String)

var state := STOWED
## Anchor dictionary: {top, foot, normal, yaw, height, land, up, length, free_swing}
var anchor := {}
## Total rope length in metres (>= chord distance gives visible catenary sag).
var rope_length := 0.0
## Pendulum swing state (radians about the axis perpendicular to anchor normal & up).
var swing_angle := 0.0
var swing_rate := 0.0
var swing_damping := 0.35
var max_swing := 0.65
## Whether the bottom end hangs freely (e.g. cliff overhang) vs tethered to foot.
var free_hang := false
var show_hook := true
var rope_colour := Color(0.38, 0.30, 0.19)
var hook_colour := Color(0.18, 0.18, 0.20)
## Optional live climber grip point in world space (set by Climb while on the rope).
var climber_grip := Vector3.INF
## Optional func() -> Vector3 returning the throwing hand world position during WHIRLING/FLYING.
var hand_at := Callable()
## Optional func() -> float returning thrower facing yaw during WHIRLING.
var thrower_yaw := Callable()

var _time := 0.0
var _from := Vector3.ZERO
var _points := PackedVector3Array()
var _hook := Node3D.new()
var _mesh := ImmediateMesh.new()
var _view := MeshInstance3D.new()
var _rope_mat := StandardMaterial3D.new()
var _hook_mat := StandardMaterial3D.new()
var _built_visuals := false


func _init() -> void:
	top_level = true
	_rope_mat.albedo_color = rope_colour
	_rope_mat.roughness = 0.95
	_rope_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hook_mat.albedo_color = hook_colour
	_hook_mat.metallic = 0.85
	_hook_mat.roughness = 0.45
	_view.mesh = _mesh
	_view.material_override = _rope_mat
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_view)
	add_child(_hook)
	_build_hook()
	visible = false


func _build_hook() -> void:
	if _built_visuals: return
	_built_visuals = true
	_rod(Vector3.ZERO, Vector3(0, 0.16, 0), 0.010)
	for i in 3:
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, i * TAU / 3.0)
		_rod(Vector3(0, 0.16, 0), Vector3(0, 0.20, 0) + out * 0.07, 0.008)
		_rod(Vector3(0, 0.20, 0) + out * 0.07, Vector3(0, 0.12, 0) + out * 0.115, 0.007)


func _rod(a: Vector3, b: Vector3, radius: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = a.distance_to(b)
	c.radial_segments = 6
	m.mesh = c
	m.material_override = _hook_mat
	var y := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	m.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	_hook.add_child(m)


## True while the rope is deployed (whirling, flying, or anchored).
func active() -> bool:
	return state != STOWED


## True once the hook/anchor holds and the rope can be climbed or swung on.
func anchored() -> bool:
	return state == ANCHORED


## Returns the current polyline of world-space points from anchor/hand to bottom/hook.
func points() -> PackedVector3Array:
	return _points


## Returns [top_end, bottom_end] of the current rope polyline.
func endpoints() -> Array[Vector3]:
	if _points.is_empty(): return [Vector3.ZERO, Vector3.ZERO]
	return [_points[0], _points[_points.size() - 1]]


## Returns the maximum perpendicular sag from the straight chord connecting the endpoints.
func sag_depth() -> float:
	if _points.size() < 3: return 0.0
	var a := _points[0]
	var b := _points[_points.size() - 1]
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 1e-8: return 0.0
	var best := 0.0
	for i in range(1, _points.size() - 1):
		var t := clampf((_points[i] - a).dot(ab) / len_sq, 0.0, 1.0)
		best = maxf(best, _points[i].distance_to(a + ab * t))
	return best


## Samples a world point along the live rope at fraction `u` in [0, 1] (0 = top, 1 = bottom).
func point_at(u: float) -> Vector3:
	if _points.is_empty(): return global_position
	var n := _points.size()
	if n == 1: return _points[0]
	var scaled := clampf(u, 0.0, 1.0) * float(n - 1)
	var i := mini(int(scaled), n - 2)
	return _points[i].lerp(_points[i + 1], scaled - float(i))


## Returns the world point on the live rope closest to world elevation `y`.
func point_at_height(y: float) -> Vector3:
	if _points.is_empty(): return global_position
	if _points.size() == 1: return _points[0]
	for i in _points.size() - 1:
		var a := _points[i]
		var b := _points[i + 1]
		var lo := minf(a.y, b.y)
		var hi := maxf(a.y, b.y)
		if y >= lo - 1e-4 and y <= hi + 1e-4:
			var dy := b.y - a.y
			var t := clampf((y - a.y) / dy, 0.0, 1.0) if absf(dy) > 1e-6 else 0.5
			return a.lerp(b, t)
	return _points[0] if y >= _points[0].y else _points[_points.size() - 1]


## Returns the world tangent pointing upward along the rope near elevation `y`.
func tangent_at_height(y: float) -> Vector3:
	if _points.size() < 2: return Vector3.UP
	for i in _points.size() - 1:
		var a := _points[i]
		var b := _points[i + 1]
		if y >= minf(a.y, b.y) - 1e-4 and y <= maxf(a.y, b.y) + 1e-4:
			var up := a - b
			return up.normalized() if up.length_squared() > 1e-8 else Vector3.UP
	return (_points[0] - _points[_points.size() - 1]).normalized()


## Whirls and throws the grappling hook up to `anch`, or hangs it down immediately if `anch.up` is false.
func throw(anch: Dictionary, start_hand := Vector3.ZERO) -> bool:
	if anch.is_empty() or not anch.has("top") or not anch.has("foot"):
		refused.emit("invalid_anchor")
		return false
	anchor = anch.duplicate()
	var top: Vector3 = anchor.top
	var foot: Vector3 = anchor.foot
	var chord := top.distance_to(foot)
	rope_length = maxf(float(anchor.get("length", chord * 1.02)), chord)
	free_hang = bool(anchor.get("free_swing", false))
	swing_angle = 0.0
	swing_rate = 0.0
	climber_grip = Vector3.INF
	_from = start_hand
	_time = 0.0
	visible = true
	_hook.visible = show_hook
	if bool(anchor.get("up", true)):
		state = WHIRLING
		_update_visual(0.0)
	else:
		state = ANCHORED
		_update_visual(0.0)
		bitten.emit(top)
	return true


## Attaches a declared/fixed rope between `top` and `bottom` immediately (no throw animation).
## Set `length_m > top.distance_to(bottom)` for physical catenary sag.
func attach(top: Vector3, bottom: Vector3, length_m := 0.0, outward := Vector3.BACK, land_at := Vector3.INF, is_free_hang := false) -> Dictionary:
	var out := Vector3(outward.x, 0.0, outward.z)
	out = out.normalized() if out.length_squared() > 1e-6 else Vector3.BACK
	var yaw := atan2(out.x, out.z)
	var chord := top.distance_to(bottom)
	var len_val := maxf(length_m, chord) if length_m > 0.0 else chord * 1.03
	var land := land_at if land_at.is_finite() else (top - out * 0.95)
	anchor = {
		"kind": "rope",
		"top": top,
		"foot": bottom,
		"at": bottom,
		"normal": out,
		"yaw": yaw,
		"height": maxf(0.1, top.y - bottom.y),
		"land": land,
		"up": true,
		"length": len_val,
		"free_swing": is_free_hang,
	}
	rope_length = len_val
	free_hang = is_free_hang
	swing_angle = 0.0
	swing_rate = 0.0
	climber_grip = Vector3.INF
	state = ANCHORED
	visible = true
	_hook.visible = show_hook
	_update_visual(0.0)
	return anchor


## Detaches and stows the rope cleanly.
func detach() -> void:
	if state == STOWED: return
	state = STOWED
	climber_grip = Vector3.INF
	swing_angle = 0.0
	swing_rate = 0.0
	_points.clear()
	_mesh.clear_surfaces()
	visible = false
	detached.emit()


## Advances hook whirl/flight, pendulum swing (with numeric `pump` in [-1, 1]), and rebuilds mesh.
func step(dt: float, pump := 0.0) -> void:
	if dt <= 0.0 or state == STOWED: return
	var left := dt
	const MAX_SUB := 1.0 / 60.0
	while left > 1e-9:
		var h := minf(left, MAX_SUB)
		left -= h
		_step_sub(h, pump)
	_update_visual(dt)


func _step_sub(h: float, pump: float) -> void:
	_time += h
	match state:
		WHIRLING:
			if _time >= SWING_TIME:
				state = FLYING
		FLYING:
			if _time >= SWING_TIME + FLY_TIME:
				state = ANCHORED
				bitten.emit(anchor.top)
		ANCHORED:
			if free_hang or absf(swing_angle) > 1e-4 or absf(swing_rate) > 1e-4 or absf(pump) > 0.01:
				var eff_len := maxf(1.2, rope_length * 0.72)
				if climber_grip.is_finite():
					eff_len = maxf(1.0, (anchor.top as Vector3).distance_to(climber_grip))
				var acc := -(GRAVITY / eff_len) * sin(swing_angle) - swing_damping * swing_rate
				if free_hang:
					acc += clampf(pump, -1.0, 1.0) * 2.6 / eff_len
				swing_rate += acc * h
				swing_angle += swing_rate * h
				if absf(swing_angle) > max_swing:
					swing_angle = signf(swing_angle) * max_swing
					swing_rate *= -0.15


func _update_visual(_dt: float) -> void:
	_mesh.clear_surfaces()
	if state == STOWED or anchor.is_empty():
		_points.clear()
		return
	var hand := _from
	if hand_at.is_valid():
		var p: Variant = hand_at.call()
		if p is Vector3 and (p as Vector3).is_finite(): hand = p
	var top: Vector3 = anchor.top
	var foot: Vector3 = anchor.foot
	var out: Vector3 = anchor.get("normal", Vector3.BACK)
	if state == WHIRLING:
		var k := clampf(_time / SWING_TIME, 0.0, 1.0)
		var angle := TAU * TURNS * k * (0.6 + 0.4 * k)
		var yaw: float = float(thrower_yaw.call()) if thrower_yaw.is_valid() else float(anchor.get("yaw", 0.0))
		var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var at := hand + (ahead * sin(angle) + Vector3.UP * -cos(angle)) * (0.45 + 0.35 * k)
		_place_hook(at, (at - hand).normalized())
		_from = at
		_build_sag_points(hand, at, hand.distance_to(at) * 1.005, out)
		_emit_rope_mesh()
		return
	if state == FLYING:
		var k := clampf((_time - SWING_TIME) / FLY_TIME, 0.0, 1.0)
		var arc_h := 0.5 + _from.distance_to(top) * 0.08
		var at := _from.lerp(top, k) + Vector3.UP * sin(PI * k) * arc_h
		_place_hook(at, (top - _from).normalized())
		var fly_len := hand.distance_to(at) + 0.32 * (1.0 - k)
		_build_sag_points(hand, at, fly_len, out)
		_emit_rope_mesh()
		return
	# ANCHORED
	_place_hook(top, Vector3.UP)
	if free_hang:
		_build_swing_points(top, foot, out)
	else:
		_build_anchored_points(top, foot, out)
	_emit_rope_mesh()


func _place_hook(at: Vector3, along: Vector3) -> void:
	if not show_hook: return
	var y := along.normalized() if along.length_squared() > 1e-8 else Vector3.UP
	var ref := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	_hook.global_transform = Transform3D(Basis(x, y, x.cross(y)), at)


## Builds a sagged catenary-like curve from `a` to `b` for a rope of total length `len_m`.
## Sag depth comes directly from the excess length: s = sqrt(3/8 * (L^2 - d^2)).
func _build_sag_points(a: Vector3, b: Vector3, len_m: float, out: Vector3) -> void:
	var ab := b - a
	var d := ab.length()
	var sag := _catenary_sag(d, len_m)
	var horiz := Vector3(ab.x, 0.0, ab.z).length()
	# Gravity sag acts downward; if the rope is nearly vertical, excess slack bows slightly outward
	# away from the wall so the rope never clips backward into the wall face.
	var sag_dir := Vector3.DOWN
	if horiz < d * 0.15:
		var flat_out := Vector3(out.x, 0.0, out.z)
		flat_out = flat_out.normalized() if flat_out.length_squared() > 1e-6 else Vector3.BACK
		var blend := 1.0 - clampf(horiz / maxf(d * 0.15, 1e-5), 0.0, 1.0)
		sag_dir = Vector3.DOWN.lerp(flat_out, blend).normalized()
	_points.resize(SEGMENTS + 1)
	for i in SEGMENTS + 1:
		var t := float(i) / float(SEGMENTS)
		var arch := 4.0 * t * (1.0 - t)
		_points[i] = a.lerp(b, t) + sag_dir * (sag * arch)


func _build_anchored_points(top: Vector3, foot: Vector3, out: Vector3) -> void:
	if climber_grip.is_finite():
		# Two-span loaded rope: upper span pulled taut from top to climber grip,
		# lower span hanging from climber grip to foot with remaining slack.
		var upper_d := top.distance_to(climber_grip)
		var lower_d := climber_grip.distance_to(foot)
		var rem_len := maxf(lower_d, rope_length - upper_d)
		var lower_sag := minf(_catenary_sag(lower_d, rem_len), 0.35)
		var flat_out := Vector3(out.x, 0.0, out.z)
		flat_out = flat_out.normalized() if flat_out.length_squared() > 1e-6 else Vector3.BACK
		var mid := clampi(int(roundf(float(SEGMENTS) * upper_d / maxf(upper_d + lower_d, 0.01))), 2, SEGMENTS - 2)
		_points.resize(SEGMENTS + 1)
		for i in mid + 1:
			var t := float(i) / float(mid)
			_points[i] = top.lerp(climber_grip, t)
		for i in range(mid + 1, SEGMENTS + 1):
			var t := float(i - mid) / float(SEGMENTS - mid)
			var arch := 4.0 * t * (1.0 - t)
			_points[i] = climber_grip.lerp(foot, t) + flat_out * (lower_sag * 0.45 * arch)
		return
	_build_sag_points(top, foot, rope_length, out)


func _build_swing_points(top: Vector3, _foot: Vector3, out: Vector3) -> void:
	var flat_out := Vector3(out.x, 0.0, out.z)
	flat_out = flat_out.normalized() if flat_out.length_squared() > 1e-6 else Vector3.BACK
	var swing_dir := (flat_out * sin(swing_angle) + Vector3.DOWN * cos(swing_angle)).normalized()
	var tip := top + swing_dir * rope_length
	_points.resize(SEGMENTS + 1)
	var whip := clampf(-swing_rate * 0.06, -0.18, 0.18)
	var perp := (flat_out * cos(swing_angle) - Vector3.DOWN * sin(swing_angle)).normalized()
	for i in SEGMENTS + 1:
		var t := float(i) / float(SEGMENTS)
		_points[i] = top.lerp(tip, t) + perp * (whip * sin(PI * t) * t)


## Parabolic approximation to catenary mid-span sag from chord `d` and arc length `L >= d`:
## L ≈ d * (1 + 8/3 * (s/d)^2) => s = sqrt(3/8 * (L^2 - d^2)).
static func _catenary_sag(d: float, len_m: float) -> float:
	if len_m <= d + 1e-6 or d < 1e-4: return 0.0
	return sqrt(maxf(0.0, 0.375 * (len_m * len_m - d * d)))


## Emits a 4-sided 3D tube along `_points` so the rope reads solidly from every angle.
func _emit_rope_mesh() -> void:
	var n := _points.size()
	if n < 2: return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_ring: Array[Vector3] = []
	var prev_norms: Array[Vector3] = []
	for i in n:
		var tangent := (_points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)])
		tangent = tangent.normalized() if tangent.length_squared() > 1e-8 else Vector3.DOWN
		var ref := Vector3.RIGHT if absf(tangent.x) < 0.85 else Vector3.FORWARD
		var u := tangent.cross(ref).normalized()
		var v := tangent.cross(u).normalized()
		var norms: Array[Vector3] = [u, v, -u, -v]
		var ring: Array[Vector3] = [
			_points[i] + u * ROPE_RADIUS,
			_points[i] + v * ROPE_RADIUS,
			_points[i] - u * ROPE_RADIUS,
			_points[i] - v * ROPE_RADIUS,
		]
		if i > 0:
			for k in 4:
				var kn := (k + 1) % 4
				_mesh.surface_set_normal(prev_norms[k])
				_mesh.surface_add_vertex(prev_ring[k])
				_mesh.surface_set_normal(prev_norms[kn])
				_mesh.surface_add_vertex(prev_ring[kn])
				_mesh.surface_set_normal(norms[k])
				_mesh.surface_add_vertex(ring[k])
				_mesh.surface_set_normal(prev_norms[kn])
				_mesh.surface_add_vertex(prev_ring[kn])
				_mesh.surface_set_normal(norms[kn])
				_mesh.surface_add_vertex(ring[kn])
				_mesh.surface_set_normal(norms[k])
				_mesh.surface_add_vertex(ring[k])
		prev_ring = ring
		prev_norms = norms
	_mesh.surface_end()


# ------------------------------------------------------ anchor & clearance API

## Verifies that every interior segment of the live rope polyline clears walls in
## `near_blocks` (ground.blocks subset) and Godot 3D physics (`space`, respecting `exclude`).
func verify_clear(near_blocks: Dictionary = {}, space: PhysicsDirectSpaceState3D = null,
		mask := 1, exclude: Array[RID] = [], end_margin := 0.08) -> bool:
	if _points.size() < 2: return true
	var n := _points.size()
	for i in n - 1:
		var a := _points[i]
		var b := _points[i + 1]
		var seg := b - a
		var d := seg.length()
		if d < 1e-5: continue
		if i == 0 and d > end_margin: a = a + seg / d * end_margin
		if i == n - 2 and d > end_margin: b = b - seg / d * end_margin
		if a.distance_to(b) < 1e-4: continue
		if not _segment_clear(a, b, near_blocks, space, mask, exclude):
			return false
	return true


## Finds a climbing rope anchor (up onto a high wall/roof/cliff, or down from an edge).
## Checks BOTH `ground.blocks` (using `near_blocks` if given, or filtering near `feet`)
## AND Godot 3D physics (`space`), ignoring `exclude` RIDs. Works at any elevation.
## Returns `{ok: bool, reason: String, anchor: Dictionary}`.
static func find_anchor(feet: Vector3, forward_dir: Vector3, ground: Object = null,
		space: PhysicsDirectSpaceState3D = null, opts := {}) -> Dictionary:
	var mask: int = int(opts.get("mask", 1))
	var exclude: Array[RID] = []
	for r in opts.get("exclude", []):
		exclude.append(r)
	var max_len: float = float(opts.get("max_length", MAX_LENGTH))
	var min_h: float = float(opts.get("min_height", MIN_HEIGHT))
	var near_blocks: Dictionary = opts.get("near_blocks", _gather_blocks(ground, feet, max_len + 6.0))
	var allow_cb: Callable = opts.get("allow_hold", Callable())
	var dir := Vector3(forward_dir.x, 0.0, forward_dir.z)
	dir = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.FORWARD

	var fail_reason := "no_hold"
	# 1. Upward throw: requires overhead room to swing the grappling hook.
	var can_up := _segment_clear(feet + Vector3(0, 0.9, 0), feet + Vector3(0, 3.8, 0), near_blocks, space, mask, exclude)
	if not can_up:
		fail_reason = "no_ceiling_room"
	else:
		# Probe wall directly ahead at chest height.
		var chest := feet + Vector3(0, 1.3, 0)
		var wall := _ray_world(chest, chest + dir * 3.4, near_blocks, space, mask, exclude)
		if not wall.is_empty() and absf((wall.normal as Vector3).y) < 0.35:
			var out := Vector3((wall.normal as Vector3).x, 0.0, (wall.normal as Vector3).z).normalized()
			var res := _probe_up_from_wall(feet, wall.position, out, max_len, min_h, near_blocks, ground, space, mask, exclude, allow_cb)
			if res.ok: return res
			if res.reason != "no_hold": fail_reason = res.reason
		# Open-legged structure or high ledge without a lower wall right at chest level.
		for off: float in [1.4, 2.2, 3.0, 3.8]:
			var over := feet + dir * off
			var top := _ray_world(over + Vector3(0, max_len + 0.4, 0), over + Vector3(0, min_h - 0.1, 0), near_blocks, space, mask, exclude)
			if top.is_empty(): continue
			var hit_n: Vector3 = top.normal
			if hit_n.y < 0.55:
				fail_reason = "too_steep"
				continue
			var rise: float = (top.position as Vector3).y - feet.y
			if rise < min_h:
				fail_reason = "too_low"
				continue
			if rise > max_len:
				fail_reason = "too_high"
				continue
			var land: Vector3 = (top.position as Vector3) + Vector3(0, 0.04, 0)
			if not _room_clear(land, STAND_HEIGHT, near_blocks, space, mask, exclude):
				fail_reason = "no_room"
				continue
			var out := -dir
			var edge := Vector3(feet.x, land.y, feet.z) + dir * maxf(0.45, off - 0.45)
			if not _corridor_clear(feet, land, near_blocks, space, mask, exclude, 1.5):
				fail_reason = "blocked_overhead"
				continue
			if not _segment_clear(edge + out * 0.12, feet + Vector3(0, 0.25, 0) + out * 0.12, near_blocks, space, mask, exclude):
				fail_reason = "rope_obstructed"
				continue
			var cand := {
				"kind": "rope", "top": edge, "foot": feet, "at": feet, "normal": out,
				"yaw": atan2(out.x, out.z), "height": rise, "land": land, "up": true,
				"length": edge.distance_to(feet) * 1.02, "free_swing": false,
			}
			if allow_cb.is_valid() and not bool(allow_cb.call(cand)):
				fail_reason = "forbidden"
				continue
			return {"ok": true, "reason": "", "anchor": cand}

	# 2. Downward rappel: look over an edge ahead.
	for off: float in [0.9, 1.5, 2.2]:
		var over := feet + dir * off
		# Check unobstructed horizontal step over the edge.
		if not _segment_clear(feet + Vector3(0, 1.0, 0), over + Vector3(0, 1.0, 0), near_blocks, space, mask, exclude):
			continue
		var bot := _ray_world(over + Vector3(0, 1.6, 0), over - Vector3(0, max_len + 0.5, 0), near_blocks, space, mask, exclude, ground)
		if bot.is_empty(): continue
		var drop: float = feet.y - (bot.position as Vector3).y
		if drop < min_h:
			if fail_reason == "no_hold": fail_reason = "too_low"
			continue
		if drop > max_len:
			fail_reason = "too_high"
			continue
		if (bot.normal as Vector3).y < 0.55:
			fail_reason = "too_steep"
			continue
		var bot_at: Vector3 = bot.position
		if not _room_clear(bot_at + Vector3(0, 0.04, 0), STAND_HEIGHT, near_blocks, space, mask, exclude):
			fail_reason = "no_room"
			continue
		var edge := Vector3(bot_at.x, feet.y + 0.03, bot_at.z) - dir * 0.42
		if not _segment_clear(edge + dir * 0.14 + Vector3(0, -0.15, 0), bot_at + Vector3(0, 0.25, 0), near_blocks, space, mask, exclude):
			fail_reason = "rope_obstructed"
			continue
		var cand := {
			"kind": "rope", "top": edge, "foot": bot_at, "at": bot_at, "normal": dir,
			"yaw": atan2(dir.x, dir.z), "height": drop, "land": feet, "up": false,
			"length": edge.distance_to(bot_at) * 1.02, "free_swing": false,
		}
		if allow_cb.is_valid() and not bool(allow_cb.call(cand)):
			fail_reason = "forbidden"
			continue
		return {"ok": true, "reason": "", "anchor": cand}

	return {"ok": false, "reason": fail_reason, "anchor": {}}


static func _probe_up_from_wall(feet: Vector3, wall_pos: Vector3, out: Vector3, max_len: float,
		min_h: float, near_blocks: Dictionary, ground: Object, space: PhysicsDirectSpaceState3D,
		mask: int, exclude: Array[RID], allow_cb: Callable) -> Dictionary:
	var reason := "no_hold"
	for standoff: float in [0.42, 1.0, 1.6]:
		var foot := Vector3(wall_pos.x, feet.y, wall_pos.z) + out * standoff
		if standoff > 0.5:
			if not _segment_clear(feet + Vector3(0, 0.9, 0), foot + Vector3(0, 0.9, 0), near_blocks, space, mask, exclude):
				continue
			if not _room_clear(foot + Vector3(0, 0.04, 0), STAND_HEIGHT, near_blocks, space, mask, exclude):
				continue
		for off: float in [0.25, 0.5, 0.9, 1.4, 2.0, 2.7, 3.5]:
			var over := Vector3(wall_pos.x, feet.y, wall_pos.z) - out * off
			var top := _ray_world(over + Vector3(0, max_len + 0.4, 0), over + Vector3(0, min_h - 0.1, 0), near_blocks, space, mask, exclude, ground)
			if top.is_empty(): continue
			if (top.normal as Vector3).y < 0.55:
				reason = "too_steep"
				continue
			var rise: float = (top.position as Vector3).y - feet.y
			if rise < min_h:
				reason = "too_low"
				continue
			if rise > max_len:
				reason = "too_high"
				continue
			var land: Vector3 = (top.position as Vector3) + Vector3(0, 0.04, 0)
			if not _room_clear(land, STAND_HEIGHT, near_blocks, space, mask, exclude):
				reason = "no_room"
				continue
			if not _corridor_clear(foot, land, near_blocks, space, mask, exclude, 1.7):
				reason = "blocked_overhead"
				continue
			var edge := Vector3(wall_pos.x, (top.position as Vector3).y + 0.03, wall_pos.z) + out * 0.08
			if not _segment_clear(edge + out * 0.10 + Vector3(0, -0.10, 0), foot + Vector3(0, 0.25, 0), near_blocks, space, mask, exclude):
				reason = "rope_obstructed"
				continue
			var cand := {
				"kind": "rope", "top": edge, "foot": foot, "at": foot, "normal": out,
				"yaw": atan2(out.x, out.z), "height": rise, "land": land, "up": true,
				"length": edge.distance_to(foot) * 1.02, "free_swing": false,
			}
			if allow_cb.is_valid() and not bool(allow_cb.call(cand)):
				reason = "forbidden"
				continue
			return {"ok": true, "reason": "", "anchor": cand}
	return {"ok": false, "reason": reason, "anchor": {}}


# -------------------------------------------- shared geometry helpers (blocks + physics)

static func _gather_blocks(ground: Object, at: Vector3, radius: float) -> Dictionary:
	return Near.gather(ground.blocks, at, radius) if ground != null and "blocks" in ground else {}


## Raycasts against both `near_blocks` (3D oriented boxes), optional `ground.floors`/`meshes`,
## and Godot 3D physics (`space`). Returns closest hit `{position, normal, source, id}` or `{}`.
static func _ray_world(a: Vector3, b: Vector3, near_blocks: Dictionary,
		space: PhysicsDirectSpaceState3D, mask: int, exclude: Array[RID],
		ground: Object = null) -> Dictionary:
	var best_t := 2.0
	var best := {}
	var d := b - a
	var length := d.length()
	if length < 1e-6: return best
	# 1. Physics ray
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
		var ph := space.intersect_ray(q)
		if not ph.is_empty():
			var t := a.distance_to(ph.position) / length
			if t < best_t:
				best_t = t
				best = {"position": ph.position, "normal": ph.normal, "source": "physics", "collider": ph.collider}
	# 2. Ground blocks (oriented 3D boxes)
	var bh := Near.ray(a, b, near_blocks)
	if not bh.is_empty() and float(bh.t) < best_t:
		best_t = float(bh.t)
		best = {"position": bh.position, "normal": bh.normal, "source": "block", "id": bh.id, "block": bh.block}
	# 3. Ground floors / meshes (for downward rays)
	if ground != null and d.y < -0.1:
		var horiz_small := Vector2(d.x, d.z).length() < 0.05
		if horiz_small:
			var top_y := a.y
			var bot_y := b.y
			var surf := _ground_surface_in_band(ground, Vector3(a.x, top_y, a.z), top_y, bot_y)
			if surf.ok:
				var hy: float = surf.y
				var t := (a.y - hy) / maxf(a.y - b.y, 1e-6)
				if t >= 0.0 and t <= 1.0 and t < best_t:
					best_t = t
					best = {"position": Vector3(a.x, hy, a.z), "normal": surf.normal, "source": "ground"}
	return best


static func _ground_surface_in_band(ground: Object, at: Vector3, top_y: float, bot_y: float) -> Dictionary:
	var best_y := -INF
	var best_n := Vector3.UP
	var ok := false
	if "floors" in ground:
		for f: Dictionary in ground.floors:
			var fy: float = float(f.y)
			if fy > top_y + 1e-4 or fy < bot_y - 1e-4: continue
			if Ground.over(f, at) and fy > best_y:
				best_y = fy
				best_n = Vector3.UP
				ok = true
	if ground.has_method("surface_at") and ground.get("meshes") != null:
		var mid_y := (top_y + bot_y) * 0.5
		var half := maxf(0.2, (top_y - bot_y) * 0.5)
		var s: Dictionary = ground.surface_at(Vector3(at.x, mid_y, at.z), half, half)
		if s.get("ok", false) and float(s.y) <= top_y + 1e-4 and float(s.y) >= bot_y - 1e-4 and float(s.y) > best_y:
			best_y = float(s.y)
			best_n = s.normal
			ok = true
	return {"ok": ok, "y": best_y, "normal": best_n}


static func _segment_clear(a: Vector3, b: Vector3, near_blocks: Dictionary,
		space: PhysicsDirectSpaceState3D, mask: int, exclude: Array[RID]) -> bool:
	return _ray_world(a, b, near_blocks, space, mask, exclude).is_empty()


## Checks that a climber's upright capsule fits at `at` (feet position) against both
## `near_blocks` and Godot 3D physics (`space`).
static func _room_clear(at: Vector3, tall: float, near_blocks: Dictionary,
		space: PhysicsDirectSpaceState3D, mask: int, exclude: Array[RID],
		radius := BODY_RADIUS) -> bool:
	var lo_y := at.y + 0.08
	var hi_y := at.y + tall - 0.04
	for id in near_blocks:
		var blk: Dictionary = near_blocks[id]
		var by: float = (blk.at as Vector3).y
		var hy: float = (blk.size as Vector3).y * 0.5
		if by + hy <= lo_y or by - hy >= hi_y: continue
		if Ground.inside(blk, at, radius) > 0.002: return false
	if space != null:
		var cap := CapsuleShape3D.new()
		cap.radius = radius - 0.02
		cap.height = maxf(cap.radius * 2.0 + 0.05, tall - 0.12)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = mask
		q.exclude = exclude
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, tall * 0.5 + 0.04, 0))
		if not space.intersect_shape(q, 1).is_empty(): return false
	return true


## Veil's _free_way generalized: checks overhead & shoulder clearance along the whole climb
## from `from` up to `land.y + 1.0 + over`, across to `land`, and down to `land + 0.6`.
static func _corridor_clear(from: Vector3, land: Vector3, near_blocks: Dictionary,
		space: PhysicsDirectSpaceState3D, mask: int, exclude: Array[RID], over := 0.0) -> bool:
	var way := Vector3(land.x - from.x, 0.0, land.z - from.z)
	var side := way.normalized().cross(Vector3.UP) * 0.22 if way.length() > 0.05 else Vector3(0.22, 0.0, 0.0)
	var more := 0.0
	while more <= over + 1e-4:
		var high := land.y - from.y + 1.0 + more
		var free := true
		for off: Vector3 in [Vector3.ZERO, side, -side]:
			var a := from + off + Vector3(0, high, 0)
			var b := land + off + Vector3(0, 1.0 + more, 0)
			free = (free
				and _segment_clear(from + off + Vector3(0, 0.9, 0), a, near_blocks, space, mask, exclude)
				and _segment_clear(a, b, near_blocks, space, mask, exclude)
				and _segment_clear(b, land + off + Vector3(0, 0.6, 0), near_blocks, space, mask, exclude))
			if not free: break
		if free: return true
		more += 0.8
	return false
