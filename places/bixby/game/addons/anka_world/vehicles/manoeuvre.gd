extends RefCounted
## Low-speed vehicle manoeuvres for any car, van or bus: turning round in a narrow road
## in as many moves as its wheelbase, steering lock and road width require, driving into
## a bay (nose-in, reverse-in, angled or parallel), and driving out of one.
##
## No game names, place names or hardcoded car sizes: dimensions, axle places, steering
## angle, static clearance (`free`), dynamic blockers (`blocked`) and optional slope
## (`stand` or `height_at`) all come from the caller.
##
##   var m := Manoeuvre.new({"length": 4.6, "width": 1.9, "front_axle": -1.4, "rear_axle": 1.4, "max_steer": 0.54})
##   m.turn_round(car_pose, {"side": "right", "lane_shift": 3.2, "free": is_free, "blocked": is_blocked})
##   while m.active():
##       var out := m.step(dt, 2500)      # time-budgeted planning + smooth execution
##       car_pose = out.pose

signal finished(ok: bool, reason: String)

enum State { IDLE, PLANNING, MOVING, WAITING, DONE, FAILED }

const DEFAULT_VEHICLE := {
	"length": 4.5,
	"width": 1.85,
	"wheelbase": 2.8,
	"max_steer": 0.54,
}
const GRAVITY := 9.81
const EPS := 1e-5

var state: int = State.IDLE
var reason := ""
var vehicle: Dictionary = {}
## Current pose in world space (tilted to the slope when `stand` or `height_at` is supplied).
var pose := Transform3D.IDENTITY
## Horizontal pose (Y = 0, pure yaw) used for planar kinematics and clearance callbacks.
var flat_pose := Transform3D.IDENTITY
## Signed rear-axle speed in m/s (negative in reverse).
var speed := 0.0
## Front bicycle wheel angle in radians (+ left, - right).
var wheel_angle := 0.0
## Normalized steering [-1, 1] (+ left, - right).
var steer := 0.0
## Active gear: 1 forward, -1 reverse, 0 stopped/idle.
var gear := 0
## Turn indicator convention matching driver.gd / traffic.gd: -1 left, 1 right, 0 off.
var blink := 0
## Number of gear legs in the current plan (1 = single U-turn, 3 = three-point turn, etc.).
var moves := 0
## Remaining segments: [{gear: int, curve: float, length: float}].
var plan: Array[Dictionary] = []
var elapsed := 0.0
var replans := 0

## Motion tuning (overridable by caller).
var forward_speed := 3.6
var reverse_speed := 2.1
var accel := 2.2
var brake := 3.2
var steer_rate := 2.6
var shift_pause := 0.20
var wait_limit := 2.5
var max_replans := 3
var timeout := 45.0
var max_grade := 0.28

# Internal planning & execution state.
var _goal := Transform3D.IDENTITY
var _goal_rear := Vector3.ZERO
var _goal_yaw := 0.0
var _goal_alt := false # also accept goal rotated by PI ("any" bay facing)
var _reach := 0.45
var _along_reach := INF
var _yaw_reach := 0.18
var _run_out := 0.0
var _prefer_reverse := false
var _allow_reverse := true
var _side_bias := 1.0 # +1 prefers initial left turn (right-hand road), -1 prefers right
var _free := Callable()
var _blocked := Callable()
var _stand := Callable()
var _height_at := Callable()
var _mode := ""
var _max_nodes := 2400
var _search_step := 1.4
var _min_step := 0.25
var _substep := 0.30
var _bound_x := 40.0
var _bound_z := 40.0

# Binary min-heap for Hybrid A*.
var _nodes: Array[Dictionary] = []
var _heap_idx := PackedInt32Array()
var _heap_f := PackedFloat64Array()
var _seen := {}
var _expanded := 0
var _curves := PackedFloat64Array()
var _gear_order := PackedInt32Array([1, -1])

# Execution timers.
var _pause := 0.0
var _waited := 0.0
var _replan_delay := 0.0
var _stalled := 0.0
var _last_origin := Vector3.ZERO
var _last_yaw := 0.0
var _initial_opts := {}


func _init(sheet := {}) -> void:
	setup(sheet)


## Configures vehicle dimensions, axle places and steering angle from caller data.
func setup(sheet := {}) -> void:
	vehicle = spec(sheet)


## Normalizes caller vehicle parameters into a self-consistent geometry dictionary.
## Accepts length, width, front_axle, rear_axle (Z in -Z-forward vehicle space),
## axles (float wheelbase or Vector2(front_z, rear_z)), wheelbase, max_steer / turn,
## ends ([front_reach, rear_reach] or Vector2), track.
static func spec(sheet: Dictionary) -> Dictionary:
	var length := maxf(0.5, float(sheet.get("length", DEFAULT_VEHICLE.length)))
	var width := maxf(0.3, float(sheet.get("width", DEFAULT_VEHICLE.width)))
	var front_reach := length * 0.5
	var rear_reach := length * 0.5
	if sheet.has("ends"):
		var e = sheet.ends
		if e is Vector2:
			front_reach = maxf(0.1, e.x)
			rear_reach = maxf(0.1, e.y)
		elif e is Array and e.size() >= 2:
			front_reach = maxf(0.1, float(e[0]))
			rear_reach = maxf(0.1, float(e[1]))
		length = front_reach + rear_reach
	else:
		if sheet.has("front_reach"): front_reach = maxf(0.1, float(sheet.front_reach))
		if sheet.has("rear_reach"): rear_reach = maxf(0.1, float(sheet.rear_reach))
		if sheet.has("front_reach") or sheet.has("rear_reach"):
			length = front_reach + rear_reach

	var front_axle := 0.0
	var rear_axle := 0.0
	if sheet.has("front_axle") and sheet.has("rear_axle"):
		front_axle = float(sheet.front_axle)
		rear_axle = float(sheet.rear_axle)
		if rear_axle < front_axle:
			var tmp := front_axle
			front_axle = rear_axle
			rear_axle = tmp
	elif sheet.has("axles"):
		var ax = sheet.axles
		if ax is Vector2:
			front_axle = minf(ax.x, ax.y)
			rear_axle = maxf(ax.x, ax.y)
		elif ax is Array and ax.size() >= 2:
			front_axle = minf(float(ax[0]), float(ax[1]))
			rear_axle = maxf(float(ax[0]), float(ax[1]))
		else:
			var wb := maxf(0.3, float(ax))
			front_axle = -wb * 0.5
			rear_axle = wb * 0.5
	elif sheet.has("wheelbase") or sheet.has("axle"):
		var wb := maxf(0.3, float(sheet.get("wheelbase", sheet.get("axle", length * 0.6))))
		front_axle = -wb * 0.5
		rear_axle = wb * 0.5
	else:
		var wb := maxf(0.3, length * 0.6)
		front_axle = -wb * 0.5
		rear_axle = wb * 0.5

	var wheelbase := maxf(0.3, rear_axle - front_axle)
	var max_steer := clampf(float(sheet.get("max_steer", sheet.get("turn", DEFAULT_VEHICLE.max_steer))), 0.05, 1.35)
	var max_curve := tan(max_steer) / wheelbase
	var min_radius := 1.0 / max_curve
	var track := clampf(float(sheet.get("track", width * 0.82)), 0.1, width)
	var front_from_rear := rear_axle + front_reach
	var rear_overhang := maxf(0.0, rear_reach - rear_axle)
	var outer_radius := sqrt(pow(min_radius + width * 0.5, 2.0) + front_from_rear * front_from_rear)
	return {
		"length": length,
		"width": width,
		"half": Vector2(width * 0.5, length * 0.5),
		"front_reach": front_reach,
		"rear_reach": rear_reach,
		"body_center_z": (rear_reach - front_reach) * 0.5,
		"front_axle": front_axle,
		"rear_axle": rear_axle,
		"wheelbase": wheelbase,
		"track": track,
		"max_steer": max_steer,
		"max_curve": max_curve,
		"min_radius": min_radius,
		"outer_radius": outer_radius,
		"front_from_rear": front_from_rear,
		"rear_overhang": rear_overhang,
	}


## Minimum straight-corridor width needed to execute a single-move 180-degree U-turn.
static func single_turn_width(s: Dictionary) -> float:
	return float(s.width) * 0.5 + float(s.min_radius) + float(s.outer_radius)


## Extracts the planar (Y = 0, yaw-only) Transform3D from any 3D pose.
static func flat(at: Transform3D) -> Transform3D:
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(at.origin.x, 0.0, at.origin.z))


## Shifts a pose to the geometric body center when front and rear overhangs are asymmetric.
static func footprint_pose(at: Transform3D, s: Dictionary) -> Transform3D:
	var shift := float(s.get("body_center_z", 0.0))
	if absf(shift) < 1e-6: return at
	return Transform3D(at.basis, at.origin + at.basis.z * shift)


## Exact rear-axle bicycle arc: moves the rear axle by signed `metres` along curvature `curve`
## (rad/m, + left, - right) with zero rear-wheel lateral scrub.
static func arc(at: Transform3D, curve: float, metres: float, rear_axle: float) -> Transform3D:
	var yaw0 := atan2(at.basis.z.x, at.basis.z.z)
	var d_yaw := metres * curve
	var yaw1 := yaw0 + d_yaw
	var back0 := Vector3(sin(yaw0), 0.0, cos(yaw0))
	var r0 := Vector3(at.origin.x, 0.0, at.origin.z) + back0 * rear_axle
	var chord := metres if absf(d_yaw) < 1e-5 else 2.0 * sin(0.5 * d_yaw) / curve
	var mid := yaw0 + 0.5 * d_yaw
	var r1 := r0 + Vector3(-sin(mid), 0.0, -cos(mid)) * chord
	var b1 := Basis(Vector3.UP, yaw1)
	return Transform3D(b1, r1 - b1.z * rear_axle)


## World positions of the four wheels and Ackermann front wheel angles (+ left, - right).
static func wheels(at: Transform3D, s: Dictionary, steer_angle: float) -> Dictionary:
	var half_t := float(s.track) * 0.5
	var fz := float(s.front_axle)
	var rz := float(s.rear_axle)
	var wb := float(s.wheelbase)
	var kappa := tan(steer_angle) / wb
	var left_ang := 0.0
	var right_ang := 0.0
	if absf(kappa) > 1e-6:
		left_ang = atan2(wb * kappa, maxf(0.05, 1.0 - half_t * kappa))
		right_ang = atan2(wb * kappa, maxf(0.05, 1.0 + half_t * kappa))
	return {
		"fl": at * Vector3(-half_t, 0.0, fz),
		"fr": at * Vector3(half_t, 0.0, fz),
		"rl": at * Vector3(-half_t, 0.0, rz),
		"rr": at * Vector3(half_t, 0.0, rz),
		"rear_center": at * Vector3(0.0, 0.0, rz),
		"front_center": at * Vector3(0.0, 0.0, fz),
		"left_angle": left_ang,
		"right_angle": right_ang,
	}


func active() -> bool:
	return state == State.PLANNING or state == State.MOVING or state == State.WAITING


## Immediately cancels any active manoeuvre so the player takes full control.
func cancel(why := "cancelled") -> void:
	if state == State.IDLE: return
	var was_active := active()
	plan.clear()
	_clear_search()
	state = State.FAILED if was_active else State.IDLE
	reason = why
	speed = 0.0
	gear = 0
	blink = 0
	if was_active:
		finished.emit(false, reason)


## Plans and executes a 180-degree turnaround (1-move U-turn or multi-point turn as room requires).
func turn_round(from: Transform3D, opts := {}) -> void:
	var cfg := opts.duplicate()
	cfg["mode"] = "turn_round"
	var side: String = str(cfg.get("side", "right"))
	var kerb := 1.0 if side == "right" else -1.0
	cfg["side_bias"] = cfg.get("side_bias", kerb)
	var base := flat(from)
	var goal: Transform3D
	if cfg.has("to") and cfg.to is Transform3D:
		goal = flat(cfg.to)
	else:
		var lane_shift := float(cfg.get("lane_shift", 0.0))
		# On right-hand roads the return lane lies to the left (-basis.x); on left-hand roads to the right (+basis.x).
		var shifted := base.origin - base.basis.x * (kerb * lane_shift)
		goal = Transform3D(base.basis.rotated(Vector3.UP, PI), shifted)
	if not cfg.has("reach"): cfg["reach"] = maxf(0.45, float(vehicle.width) * 0.25)
	if not cfg.has("along_reach"): cfg["along_reach"] = INF
	if not cfg.has("yaw_reach"): cfg["yaw_reach"] = 0.18
	if not cfg.has("run_out"): cfg["run_out"] = 0.0
	start(from, goal, cfg)


## Plans and executes driving into a parking bay (perpendicular, angled or parallel; nose-in or reverse-in).
func park_in(from: Transform3D, bay: Transform3D, opts := {}) -> void:
	var cfg := opts.duplicate()
	cfg["mode"] = "park_in"
	if not cfg.has("reach"): cfg["reach"] = 0.22
	if not cfg.has("along_reach"): cfg["along_reach"] = 0.30
	if not cfg.has("yaw_reach"): cfg["yaw_reach"] = 0.09
	if not cfg.has("run_out"): cfg["run_out"] = 0.0
	var facing: String = str(cfg.get("facing", "forward"))
	var target := flat(bay)
	if facing == "reverse":
		target = Transform3D(target.basis.rotated(Vector3.UP, PI), target.origin)
		cfg["prefer_reverse"] = true
	elif facing == "any":
		cfg["goal_alt"] = true
	start(from, target, cfg)


## Plans and executes driving out of a bay onto an aisle or road exit pose.
func leave_bay(from: Transform3D, exit: Transform3D, opts := {}) -> void:
	var cfg := opts.duplicate()
	cfg["mode"] = "leave_bay"
	if not cfg.has("reach"): cfg["reach"] = maxf(0.45, float(vehicle.width) * 0.25)
	if not cfg.has("along_reach"): cfg["along_reach"] = INF
	if not cfg.has("yaw_reach"): cfg["yaw_reach"] = 0.18
	if not cfg.has("run_out"): cfg["run_out"] = 3.0
	start(from, flat(exit), cfg)


## Unified entry point for any planar-kinematic manoeuvre with optional 3D slope projection.
func start(from: Transform3D, goal: Transform3D, opts := {}) -> void:
	if opts.has("vehicle") and opts.vehicle is Dictionary:
		setup(opts.vehicle)
	_initial_opts = opts.duplicate()
	flat_pose = flat(from)
	_goal = flat(goal)
	_mode = str(opts.get("mode", "goto"))
	_reach = maxf(0.05, float(opts.get("reach", 0.35)))
	_along_reach = float(opts.get("along_reach", 0.45))
	_yaw_reach = maxf(0.02, float(opts.get("yaw_reach", 0.12)))
	_run_out = maxf(0.0, float(opts.get("run_out", 0.0)))
	_goal_alt = bool(opts.get("goal_alt", false))
	_prefer_reverse = bool(opts.get("prefer_reverse", false))
	_allow_reverse = bool(opts.get("allow_reverse", true))
	_side_bias = float(opts.get("side_bias", 1.0))
	_free = opts.get("free", Callable())
	_blocked = opts.get("blocked", Callable())
	_stand = opts.get("stand", Callable())
	_height_at = opts.get("height_at", Callable())
	_max_nodes = maxi(64, int(opts.get("max_nodes", 2800)))
	if opts.has("timeout"): timeout = maxf(1.0, float(opts.timeout))
	if opts.has("wait_limit"): wait_limit = maxf(0.1, float(opts.wait_limit))
	if opts.has("max_replans"): max_replans = maxi(0, int(opts.max_replans))

	var r_min := float(vehicle.min_radius)
	var span := maxf(float(vehicle.length), r_min * 2.0)
	_search_step = clampf(float(opts.get("step_length", clampf(r_min * 0.32, 0.75, 2.0))), 0.45, 2.5)
	_min_step = clampf(float(opts.get("min_step", minf(0.25, float(vehicle.width) * 0.16))), 0.10, 0.5)
	_substep = clampf(float(opts.get("substep", minf(0.32, float(vehicle.width) * 0.22))), 0.12, 0.5)
	var d_goal := flat_pose.origin.distance_to(_goal.origin)
	_bound_x = maxf(float(opts.get("bound", maxf(24.0, d_goal + span * 2.5))), 12.0)
	_bound_z = _bound_x

	_goal_yaw = atan2(_goal.basis.z.x, _goal.basis.z.z)
	_goal_rear = _rear_of(_goal)

	speed = 0.0
	wheel_angle = 0.0
	steer = 0.0
	gear = 0
	blink = 0
	moves = 0
	elapsed = 0.0
	replans = 0
	reason = ""
	_pause = 0.0
	_waited = 0.0
	_replan_delay = 0.0
	_stalled = 0.0
	_last_origin = flat_pose.origin
	_last_yaw = atan2(flat_pose.basis.z.x, flat_pose.basis.z.z)
	pose = _stand_on(flat_pose)

	var k := float(vehicle.max_curve)
	var s := 1.0 if _side_bias >= 0.0 else -1.0
	_curves = PackedFloat64Array([s * k, -s * k, 0.0, s * k * 0.5, -s * k * 0.5])
	_gear_order = PackedInt32Array([-1, 1] if _prefer_reverse else [1, -1]) if _allow_reverse else PackedInt32Array([1])

	_begin_search(false)


func _begin_search(ignore_dynamic: bool) -> void:
	plan.clear()
	_clear_search()
	# Quick sanity: if already at goal, finish immediately.
	if _is_goal(flat_pose, ignore_dynamic):
		state = State.DONE
		reason = "arrived"
		moves = 0
		finished.emit(true, reason)
		return
	# Quick analytic check before spawning Hybrid A*: solves wide U-turns, direct bay entries
	# and smooth S-curve parallel entries in sub-millisecond time.
	var direct := _try_analytic(flat_pose, ignore_dynamic)
	if not direct.is_empty():
		_accept_plan(direct)
		return
	state = State.PLANNING
	_push_node(flat_pose, -1, 0.0, 0, 0.0, 0.0, 0)


func _clear_search() -> void:
	_nodes.clear()
	_heap_idx = PackedInt32Array()
	_heap_f = PackedFloat64Array()
	_seen.clear()
	_expanded = 0


## Advances incremental planning by up to `steps` expansions (and `budget_usec` if > 0).
## Returns true once planning has reached MOVING, DONE, or FAILED.
func think(steps := 48, budget_usec := 0) -> bool:
	if state != State.PLANNING:
		return true
	var began := Time.get_ticks_usec() if budget_usec > 0 else 0
	var rear_z := float(vehicle.rear_axle)
	for i in steps:
		if state != State.PLANNING:
			return true
		if i > 0 and budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec:
			return false
		if _heap_idx.is_empty() or _expanded >= _max_nodes:
			_clear_search()
			state = State.FAILED
			reason = _diagnose_failure()
			speed = 0.0
			gear = 0
			blink = 0
			finished.emit(false, reason)
			return true
		var nid := _pop_heap()
		var node := _nodes[nid]
		_expanded += 1
		var cur_pose: Transform3D = node.pose

		if nid > 0 and _is_goal(cur_pose, false):
			_accept_plan(_reconstruct(nid))
			return true

		# Periodically try exact analytic connection into the goal pose from promising nodes.
		if nid > 0 and (_expanded <= 24 or (_expanded & 7) == 0 or node.h < float(vehicle.min_radius) * 3.0):
			var shot := _try_analytic(cur_pose, false)
			if not shot.is_empty():
				var full := _reconstruct(nid)
				full.append_array(shot)
				_accept_plan(full)
				return true

		for g in _gear_order:
			for c in _curves:
				var len_clear := _max_clear_arc(cur_pose, c, float(g) * _search_step, false)
				if len_clear < _min_step:
					continue
				var next_pose := arc(cur_pose, c, float(g) * len_clear, rear_z)
				var shifted: bool = int(node.gear) != 0 and g != int(node.gear)
				var next_shifts: int = node.shifts + (1 if shifted else 0)
				# Cap excessive shuffles so bounded searches converge on realistic manoeuvres.
				if next_shifts > 16:
					continue
				var rev_pen := 0.22 if (g < 0 and not _prefer_reverse) else (0.22 if (g > 0 and _prefer_reverse) else 0.0)
				var shift_cost := (0.55 if _mode == "turn_round" else 1.4) if shifted else 0.0
				var steer_change := absf(c - float(node.curve)) * 0.25
				# Slight bias toward the preferred turning side on tie-breaks.
				var side_pen := 0.02 if (c * _side_bias < 0.0) else 0.0
				var next_g: float = node.g + len_clear * (1.0 + rev_pen) + shift_cost + steer_change + side_pen
				_push_node(next_pose, nid, c, g, len_clear, next_g, next_shifts)
	return state != State.PLANNING


## Steps planning or active motion by `dt` seconds. Always finishes cleanly (DONE or FAILED).
func step(dt: float, budget_usec := 0) -> Dictionary:
	if dt < 0.0: dt = 0.0
	if state == State.PLANNING:
		elapsed += dt
		if elapsed > timeout:
			_fail("timeout")
			return _report()
		think(64, budget_usec)
		if state != State.MOVING:
			return _report()
	if state == State.WAITING:
		elapsed += dt
		_waited += dt
		speed = 0.0
		if elapsed > timeout:
			_fail("timeout")
			return _report()
		if not plan.is_empty() and _lookahead_clear(minf(3.0, float(plan[0].length))):
			_waited = 0.0
			state = State.MOVING
		elif _waited >= wait_limit:
			_trigger_replan("blocked")
		return _report()
	if state != State.MOVING:
		return _report()
	if dt <= 0.0:
		return _report()
	elapsed += dt
	if elapsed > timeout:
		_fail("timeout")
		return _report()
	if plan.is_empty():
		_succeed()
		return _report()

	var piece := plan[0]
	var want_gear: int = int(piece.gear)
	var want_curve: float = float(piece.curve)
	var want_wheel := clampf(atan(want_curve * float(vehicle.wheelbase)), -float(vehicle.max_steer), float(vehicle.max_steer))
	gear = want_gear
	_update_blink(want_curve, want_gear)

	# Brief steering/gear-shift pause while stationary so front wheels turn visibly before rolling.
	if _pause > 0.0:
		speed = 0.0
		wheel_angle = move_toward(wheel_angle, want_wheel, steer_rate * dt)
		steer = clampf(wheel_angle / float(vehicle.max_steer), -1.0, 1.0)
		_pause -= dt
		if _pause <= 0.0 and absf(wheel_angle - want_wheel) > 0.08:
			_pause = 0.02
		pose = _stand_on(flat_pose)
		return _report()

	# Remaining continuous distance in the current gear before the next gear shift or final stop.
	var leg_remain := 0.0
	for seg in plan:
		if int(seg.gear) != want_gear: break
		leg_remain += float(seg.length)

	var grade_along := _grade_along(flat_pose, want_gear)
	# Downhill reduces available braking deceleration and caps peak speed so we never overshoot!
	var eff_brake := maxf(0.9, brake + GRAVITY * clampf(grade_along, -max_grade, max_grade))
	var eff_accel := maxf(0.7, accel - GRAVITY * clampf(grade_along, -max_grade, max_grade))
	var base_cap := forward_speed if want_gear > 0 else reverse_speed
	if grade_along < -0.02:
		base_cap *= clampf(1.0 + grade_along * 1.4, 0.55, 1.0)
	var cur_spd := absf(speed)
	# The speed from which it can still stop where this step ends, or it would come to the end of a leg at 2 to 4 km/h and stand.
	var half_brake := eff_brake * dt * 0.5
	var stop_cap := maxf(0.0, sqrt(maxf(0.0, half_brake * half_brake + 2.0 * eff_brake * (leg_remain - cur_spd * dt * 0.5))) - half_brake)
	var target_spd := minf(base_cap, stop_cap)
	var next_spd := clampf(target_spd, maxf(0.0, cur_spd - eff_brake * dt), cur_spd + eff_accel * dt)
	var dist := minf((cur_spd + next_spd) * 0.5 * dt, float(piece.length))
	# Prevent sub-millimetre crawl stalls right at the end of a segment.
	if dist < 1e-4 and leg_remain > 1e-4:
		dist = minf(float(piece.length), maxf(0.05 * dt, next_spd * dt))
		next_spd = dist / maxf(dt, 1e-4)

	var next_flat := arc(flat_pose, want_curve, float(want_gear) * dist, float(vehicle.rear_axle))
	if not _is_static_free(next_flat):
		speed = 0.0
		_trigger_replan("no_room")
		return _report()
	if _is_dynamic_blocked(next_flat) or not _lookahead_clear(minf(1.5, leg_remain)):
		speed = 0.0
		state = State.WAITING
		_waited = 0.0
		return _report()

	flat_pose = next_flat
	pose = _stand_on(flat_pose)
	wheel_angle = move_toward(wheel_angle, want_wheel, steer_rate * 2.0 * dt)
	steer = clampf(wheel_angle / float(vehicle.max_steer), -1.0, 1.0)
	piece.length = float(piece.length) - dist
	if float(piece.length) <= 1e-4:
		plan.pop_front()
		if plan.is_empty():
			_succeed()
			return _report()
		if int(plan[0].gear) != want_gear:
			speed = 0.0
			_pause = shift_pause
		else:
			speed = next_spd * float(want_gear)
	else:
		speed = next_spd * float(want_gear)

	# Guard against unforeseen zero-progress stalling.
	var moved := flat_pose.origin.distance_to(_last_origin) + absf(angle_difference(_last_yaw, atan2(flat_pose.basis.z.x, flat_pose.basis.z.z))) * float(vehicle.wheelbase)
	if moved > 0.05:
		_last_origin = flat_pose.origin
		_last_yaw = atan2(flat_pose.basis.z.x, flat_pose.basis.z.z)
		_stalled = 0.0
	else:
		_stalled += dt
		if _stalled > 2.0:
			_trigger_replan("blocked")
	return _report()


## Upcoming poses along the active manoeuvre so nearby traffic can yield or give way early.
func corridor(lookahead := 6.0, spacing := 1.0) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if not active() or plan.is_empty():
		return out
	var p := flat_pose
	var left := maxf(0.5, lookahead)
	var step_m := maxf(0.25, spacing)
	var rear_z := float(vehicle.rear_axle)
	for seg in plan:
		var seg_left := float(seg.length)
		var c := float(seg.curve)
		var g := float(seg.gear)
		while seg_left > 1e-4 and left > 0.0:
			var d := minf(step_m, minf(seg_left, left))
			p = arc(p, c, g * d, rear_z)
			out.append(_stand_on(p))
			seg_left -= d
			left -= d
		if left <= 0.0: break
	return out


## Summary dictionary of current manoeuvre state and intent for traffic or HUD consumers.
func intent() -> Dictionary:
	return {
		"active": active(),
		"state": state,
		"mode": _mode,
		"reason": reason,
		"gear": gear,
		"blink": blink,
		"speed": speed,
		"wheel_angle": wheel_angle,
		"steer": steer,
		"moves": moves,
		"waiting": state == State.WAITING,
		"pose": pose,
		"flat_pose": flat_pose,
	}


func _report() -> Dictionary:
	return {
		"state": state,
		"reason": reason,
		"pose": pose,
		"flat_pose": flat_pose,
		"speed": speed,
		"wheel_angle": wheel_angle,
		"steer": steer,
		"gear": gear,
		"blink": blink,
		"moves": moves,
	}


func _succeed() -> void:
	plan.clear()
	_clear_search()
	speed = 0.0
	gear = 0
	blink = 0
	state = State.DONE
	reason = "arrived"
	pose = _stand_on(flat_pose)
	finished.emit(true, reason)


func _fail(why: String) -> void:
	plan.clear()
	_clear_search()
	speed = 0.0
	gear = 0
	blink = 0
	state = State.FAILED
	reason = why
	pose = _stand_on(flat_pose)
	finished.emit(false, reason)


func _trigger_replan(fallback_reason: String) -> void:
	if replans >= max_replans:
		_fail(fallback_reason)
		return
	replans += 1
	_waited = 0.0
	_stalled = 0.0
	speed = 0.0
	_begin_search(false)


func _diagnose_failure() -> String:
	# Check whether static walls leave no room vs a dynamic blocker sits in the way.
	if _blocked.is_valid():
		var static_shot := _try_analytic(flat_pose, true)
		if not static_shot.is_empty():
			return "blocked"
	return "no_room"


func _update_blink(curve: float, g: int) -> void:
	if absf(curve) > 0.02:
		# Left turn (+curve in forward, or -curve in reverse swings nose left? Use steering lock direction: +curve = left = -1).
		blink = -1 if curve > 0.0 else 1
	elif _mode == "turn_round":
		blink = -1 if _side_bias >= 0.0 else 1
	else:
		blink = 0
	if g == 0: blink = 0


func _accept_plan(raw: Array) -> void:
	plan = _merge_segments(raw)
	_clear_search()
	if plan.is_empty():
		_succeed()
		return
	moves = _count_moves(plan)
	state = State.MOVING
	_pause = shift_pause * 0.5
	_waited = 0.0
	_stalled = 0.0
	_last_origin = flat_pose.origin
	_last_yaw = atan2(flat_pose.basis.z.x, flat_pose.basis.z.z)


static func _merge_segments(raw: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for seg in raw:
		var l := float(seg.length)
		if l < 1e-4: continue
		var g := int(seg.gear)
		var c := float(seg.curve)
		if not out.is_empty() and int(out[-1].gear) == g and absf(float(out[-1].curve) - c) < 1e-4:
			out[-1].length = float(out[-1].length) + l
		else:
			out.append({"gear": g, "curve": c, "length": l})
	return out


static func _count_moves(segs: Array[Dictionary]) -> int:
	if segs.is_empty(): return 0
	var count := 1
	var prev := int(segs[0].gear)
	for i in range(1, segs.size()):
		if int(segs[i].gear) != prev:
			count += 1
			prev = int(segs[i].gear)
	return count


func _reconstruct(nid: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cur := nid
	while cur > 0:
		var n := _nodes[cur]
		out.push_front({"gear": int(n.gear), "curve": float(n.curve), "length": float(n.length)})
		cur = int(n.parent)
	return out


# ---- Spatial & Goal Checks ----

func _rear_of(at: Transform3D) -> Vector3:
	return at.origin + at.basis.z * float(vehicle.rear_axle)


func _is_static_free(at: Transform3D) -> bool:
	return not _free.is_valid() or bool(_free.call(at))


func _is_dynamic_blocked(at: Transform3D) -> bool:
	return _blocked.is_valid() and bool(_blocked.call(at))


func _pose_clear(at: Transform3D, ignore_dynamic: bool) -> bool:
	if not _is_static_free(at): return false
	if not ignore_dynamic and _is_dynamic_blocked(at): return false
	return true


func _arc_clear(at: Transform3D, curve: float, signed_len: float, ignore_dynamic: bool) -> bool:
	var total := absf(signed_len)
	if total < 1e-5: return _pose_clear(at, ignore_dynamic)
	var rear_z := float(vehicle.rear_axle)
	var samples := maxi(2, ceili(total / _substep))
	for i in range(1, samples + 1):
		var p := arc(at, curve, signed_len * (float(i) / float(samples)), rear_z)
		if not _pose_clear(p, ignore_dynamic):
			return false
	return true


## Returns the longest clear arc length up to |signed_len| (bisecting if the full step hits a static wall).
func _max_clear_arc(at: Transform3D, curve: float, signed_len: float, ignore_dynamic: bool) -> float:
	if _arc_clear(at, curve, signed_len, ignore_dynamic):
		return absf(signed_len)
	# Bisect only when the first substep is clear — lets tight multi-point turns drive right up to a kerb!
	var sgn := 1.0 if signed_len >= 0.0 else -1.0
	var hi := absf(signed_len)
	var lo := 0.0
	if not _arc_clear(at, curve, sgn * _min_step, ignore_dynamic):
		return 0.0
	lo = _min_step
	for _k in 5:
		var mid := (lo + hi) * 0.5
		if _arc_clear(at, curve, sgn * mid, ignore_dynamic):
			lo = mid
		else:
			hi = mid
	return lo


func _lookahead_clear(dist: float) -> bool:
	if not _blocked.is_valid() or plan.is_empty(): return true
	var p := flat_pose
	var left := dist
	var rear_z := float(vehicle.rear_axle)
	for seg in plan:
		var seg_l := minf(float(seg.length), left)
		var samples := maxi(1, ceili(seg_l / maxf(0.4, _substep)))
		for i in range(1, samples + 1):
			var q := arc(p, float(seg.curve), float(seg.gear) * seg_l * (float(i) / float(samples)), rear_z)
			if _is_dynamic_blocked(q): return false
		p = arc(p, float(seg.curve), float(seg.gear) * seg_l, rear_z)
		left -= seg_l
		if left <= 0.01: break
	return true


func _goal_error(at: Transform3D) -> Dictionary:
	var local := _goal.affine_inverse() * at.origin
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	var yaw_err := absf(angle_difference(_goal_yaw, yaw))
	var flipped := false
	if _goal_alt:
		var alt_err := absf(angle_difference(_goal_yaw + PI, yaw))
		if alt_err < yaw_err:
			yaw_err = alt_err
			flipped = true
	return {"lat": absf(local.x), "along": absf(local.z), "yaw": yaw_err, "local": local, "flipped": flipped}


func _is_goal(at: Transform3D, ignore_dynamic: bool) -> bool:
	var err := _goal_error(at)
	if err.lat > _reach or err.yaw > _yaw_reach:
		return false
	if is_finite(_along_reach) and err.along > _along_reach:
		return false
	if not _pose_clear(at, ignore_dynamic):
		return false
	if _run_out > 0.0:
		var ahead := _arc_clear(at, 0.0, _run_out, ignore_dynamic)
		if not ahead:
			return false
	return true


# ---- Analytic Exact Connectors (S, CS, SC, CSC, S-curve parallel) ----

func _try_analytic(from: Transform3D, ignore_dynamic: bool) -> Array[Dictionary]:
	var targets := [_goal]
	if _goal_alt:
		targets.append(Transform3D(_goal.basis.rotated(Vector3.UP, PI), _goal.origin))
	var best: Array[Dictionary] = []
	var best_cost := INF
	var rear_z := float(vehicle.rear_axle)
	var k_max := float(vehicle.max_curve)
	var r_min := float(vehicle.min_radius)

	for target: Transform3D in targets:
		var g_rear := _rear_of(target)
		var g_basis := target.basis
		var g_frame := Transform3D(g_basis, g_rear)
		var g_inv := g_frame.affine_inverse()
		var s_rear := _rear_of(from)
		var loc := g_inv * s_rear
		var x := loc.x
		var z := loc.z
		var phi := angle_difference(atan2(g_basis.z.x, g_basis.z.z), atan2(from.basis.z.x, from.basis.z.z))
		var candidates: Array = []

		# For turn_round / leave_bay where along position is free, also aim directly onto the target
		# lane at the nearest natural longitudinal station (1-move U-turn or 1-arc lane entry!).
		if not is_finite(_along_reach):
			# 1. Single arc onto target lane heading (1-move U-turn when road is wide enough!).
			if absf(phi) > 0.05:
				for sgn: float in [_side_bias, -_side_bias]:
					var k_u := sgn * k_max
					var dphi := angle_difference(phi, 0.0)
					# Choose the turn direction matching sgn even near PI.
					if absf(phi) > PI - 0.15:
						dphi = sgn * PI
					elif dphi * sgn < 0.0:
						continue
					var ds := dphi / k_u
					if ds < 0.0 and not _allow_reverse: continue
					if absf(ds) > 0.1 and absf(ds) < 4.5 * r_min:
						candidates.append([{"gear": 1 if ds >= 0.0 else -1, "curve": k_u, "length": absf(ds)}])
			# 2. Classic 3-point turn: forward full-lock -> reverse opposite-lock -> forward full-lock.
			if _mode == "turn_round" and _allow_reverse and absf(phi) > 1.2:
				var three := _analytic_three_point(from, target, ignore_dynamic)
				if not three.is_empty():
					var c3 := _plan_cost(three)
					if c3 < best_cost:
						best_cost = c3
						best = three

		# A. Direct straight line.
		if absf(phi) < _yaw_reach and absf(x) < _reach:
			var ds_s := 0.0 if not is_finite(_along_reach) else z
			if absf(ds_s) > 0.01 and (ds_s > 0.0 or _allow_reverse):
				candidates.append([{"gear": 1 if ds_s >= 0.0 else -1, "curve": 0.0, "length": absf(ds_s)}])

		# B. Arc + Straight (CS): cancel phi to 0 while landing on x = 0, then straight to z = 0.
		if absf(phi) > 0.02 and absf(x) > 0.02:
			var k_cs := -(1.0 - cos(phi)) / x
			if absf(k_cs) > 1e-4 and absf(k_cs) <= k_max * 1.001:
				k_cs = clampf(k_cs, -k_max, k_max)
				var ds1 := -phi / k_cs
				var z1 := z + sin(phi) / k_cs
				var ds2 := 0.0 if not is_finite(_along_reach) else z1
				if (ds1 >= 0.0 or _allow_reverse) and (ds2 >= 0.0 or _allow_reverse):
					var segs: Array[Dictionary] = [{"gear": 1 if ds1 >= 0.0 else -1, "curve": k_cs, "length": absf(ds1)}]
					if absf(ds2) > 0.02:
						segs.append({"gear": 1 if ds2 >= 0.0 else -1, "curve": 0.0, "length": absf(ds2)})
					candidates.append(segs)

		# C. Straight + Arc (SC): drive straight along current heading, then turn into goal.
		if absf(phi) > 0.02:
			var denom := x * cos(phi) - z * sin(phi)
			if absf(denom) > 0.02:
				var k_sc := (1.0 - cos(phi)) / denom
				if absf(k_sc) > 1e-4 and absf(k_sc) <= k_max * 1.001:
					k_sc = clampf(k_sc, -k_max, k_max)
					var x_mid := -(1.0 - cos(phi)) / k_sc
					var z_mid := -sin(phi) / k_sc
					var ds1 := (x_mid - x) * (-sin(phi)) + (z_mid - z) * (-cos(phi))
					var ds2 := -phi / k_sc
					if (ds1 >= 0.0 or _allow_reverse) and (ds2 >= 0.0 or _allow_reverse):
						var segs: Array[Dictionary] = []
						if absf(ds1) > 0.02:
							segs.append({"gear": 1 if ds1 >= 0.0 else -1, "curve": 0.0, "length": absf(ds1)})
						segs.append({"gear": 1 if ds2 >= 0.0 else -1, "curve": k_sc, "length": absf(ds2)})
						candidates.append(segs)

		# D. Parallel-bay S-curve + Straight (CCS / SCC) when roughly aligned with target.
		if absf(phi) < 0.25 and absf(x) > 0.05 and absf(x) < 3.9 * r_min:
			var s_dir := 1.0 if x > 0.0 else -1.0
			for r_scale: float in [1.0, 1.35]:
				var k_s := k_max / r_scale
				var cos_a := 1.0 - absf(x) * k_s * 0.5
				if cos_a < -0.95 or cos_a > 0.9999: continue
				var alpha := acos(clampf(cos_a, -1.0, 1.0))
				var arc_l := alpha / k_s
				var dz_s := 2.0 * sin(alpha) / k_s
				# Forward S-curve, then straight (or reverse straight).
				var z_after_fwd := z - dz_s
				var seg_fwd: Array[Dictionary] = [
					{"gear": 1, "curve": s_dir * k_s, "length": arc_l},
					{"gear": 1, "curve": -s_dir * k_s, "length": arc_l},
				]
				if is_finite(_along_reach) and absf(z_after_fwd) > 0.02:
					if z_after_fwd > 0.0 or _allow_reverse:
						seg_fwd.append({"gear": 1 if z_after_fwd >= 0.0 else -1, "curve": 0.0, "length": absf(z_after_fwd)})
						candidates.append(seg_fwd)
				else:
					candidates.append(seg_fwd)
				if _allow_reverse:
					# Classic parallel park: drive straight forward to align beside space ahead, then reverse S-curve in!
					var ds_pre := z + dz_s
					var seg_rev: Array[Dictionary] = []
					if is_finite(_along_reach) and absf(ds_pre) > 0.02:
						seg_rev.append({"gear": 1 if ds_pre >= 0.0 else -1, "curve": 0.0, "length": absf(ds_pre)})
					seg_rev.append({"gear": -1, "curve": s_dir * k_s, "length": arc_l})
					seg_rev.append({"gear": -1, "curve": -s_dir * k_s, "length": arc_l})
					candidates.append(seg_rev)

		# E. Tangent Circle-Straight-Circle (LSL, RSR, LSR, RSL) at R_min (when targeting an exact bay).
		if is_finite(_along_reach) and Vector2(x, z).length() < r_min * 6.0:
			candidates.append_array(_csc_candidates(x, z, phi, r_min))

		for cand in candidates:
			var cost := _plan_cost(cand)
			if cost >= best_cost: continue
			var end_p := _validate_plan(from, cand, ignore_dynamic)
			if end_p.is_empty(): continue
			if _is_goal(end_p.pose, ignore_dynamic):
				best_cost = cost
				best = _merge_segments(cand)
	return best


func _csc_candidates(x: float, z: float, phi: float, R: float) -> Array:
	var out := []
	var k := 1.0 / R
	for s1: float in [1.0, -1.0]:
		var c1 := Vector2(x - s1 * R * cos(phi), z + s1 * R * sin(phi))
		for s2: float in [1.0, -1.0]:
			var c2 := Vector2(-s2 * R, 0.0)
			var v := c2 - c1
			var d := v.length()
			if d < 1e-4: continue
			var phi_v := atan2(-v.x, -v.y)
			if s1 == s2:
				for dir_mid: int in ([1, -1] if _allow_reverse else [1]):
					var theta := phi_v if dir_mid > 0 else phi_v + PI
					var ds1 := angle_difference(phi, theta) / (s1 * k)
					var ds2 := angle_difference(theta, 0.0) / (s2 * k)
					if not _allow_reverse and (ds1 < 0.0 or ds2 < 0.0): continue
					if absf(ds1) + d + absf(ds2) > R * 12.0: continue
					var segs: Array[Dictionary] = []
					if absf(ds1) > 0.02: segs.append({"gear": 1 if ds1 >= 0.0 else -1, "curve": s1 * k, "length": absf(ds1)})
					segs.append({"gear": dir_mid, "curve": 0.0, "length": d})
					if absf(ds2) > 0.02: segs.append({"gear": 1 if ds2 >= 0.0 else -1, "curve": s2 * k, "length": absf(ds2)})
					out.append(segs)
			elif d >= 2.0 * R + 1e-4:
				var seg_len := sqrt(maxf(0.0, d * d - 4.0 * R * R))
				var beta := asin(clampf(2.0 * R / d, -1.0, 1.0))
				for dir_mid: int in ([1, -1] if _allow_reverse else [1]):
					var theta := (phi_v + s1 * beta) if dir_mid > 0 else (phi_v + PI - s1 * beta)
					var ds1 := angle_difference(phi, theta) / (s1 * k)
					var ds2 := angle_difference(theta, 0.0) / (s2 * k)
					if not _allow_reverse and (ds1 < 0.0 or ds2 < 0.0): continue
					if absf(ds1) + seg_len + absf(ds2) > R * 12.0: continue
					var segs: Array[Dictionary] = []
					if absf(ds1) > 0.02: segs.append({"gear": 1 if ds1 >= 0.0 else -1, "curve": s1 * k, "length": absf(ds1)})
					if seg_len > 0.02: segs.append({"gear": dir_mid, "curve": 0.0, "length": seg_len})
					if absf(ds2) > 0.02: segs.append({"gear": 1 if ds2 >= 0.0 else -1, "curve": s2 * k, "length": absf(ds2)})
					out.append(segs)
	return out


## Analytic multi-point turnaround (3, 5, 7, 9+ moves) driven greedily up to static/dynamic bounds.
## Serves as a fast exact shortcut on straight or curved narrow roads before Hybrid A* explores.
func _analytic_three_point(from: Transform3D, target: Transform3D, ignore_dynamic: bool) -> Array[Dictionary]:
	var rear_z := float(vehicle.rear_axle)
	var k_max := float(vehicle.max_curve)
	var r_min := float(vehicle.min_radius)
	var target_yaw := atan2(target.basis.z.x, target.basis.z.z)
	var best: Array[Dictionary] = []
	var best_cost := INF

	for sgn: float in [_side_bias, -_side_bias]:
		for first_gear: int in [1, -1]:
			var p := from
			var segs: Array[Dictionary] = []
			var g := first_gear
			var cur_sgn := sgn if g > 0 else -sgn
			var ok := false
			for leg in 17:
				var yaw := atan2(p.basis.z.x, p.basis.z.z)
				var rem_yaw := angle_difference(yaw, target_yaw)
				if absf(rem_yaw) < 0.75:
					var tail := _finish_lane_align(p, target, ignore_dynamic)
					if not tail.is_empty():
						segs.append_array(tail)
						ok = true
						break
				var turn_need := rem_yaw if rem_yaw * sgn > 0.0 else (sgn * (TAU - absf(rem_yaw)) if absf(rem_yaw) > 0.2 else rem_yaw)
				var k := cur_sgn * k_max
				# Desired arc to finish the remaining rotation (capped to 0.65*PI per leg).
				var want_len := minf(absf(turn_need) / k_max, r_min * 2.1)
				if want_len < _min_step:
					want_len = _min_step
				var max_len := _max_clear_arc(p, k, float(g) * want_len, ignore_dynamic)
				if max_len < _min_step:
					break
				# Leave a small 0.05 m buffer off the wall if we clipped against it.
				var use_len := max_len if max_len >= want_len - 0.01 else maxf(_min_step, max_len - 0.05)
				var q := arc(p, k, float(g) * use_len, rear_z)
				if not _pose_clear(q, ignore_dynamic):
					break
				segs.append({"gear": g, "curve": k, "length": use_len})
				p = q
				if _is_goal(p, ignore_dynamic):
					ok = true
					break
				# Alternate gear and flip steering lock to continue rotating in the same `sgn` sense!
				g = -g
				cur_sgn = -cur_sgn
			if ok and not segs.is_empty():
				var c := _plan_cost(segs)
				if c < best_cost:
					best_cost = c
					best = segs
	return best


## Finishes alignment onto a target lane (free longitudinal station) using a single arc or gentle S-curve.
func _finish_lane_align(from: Transform3D, target: Transform3D, ignore_dynamic: bool) -> Array[Dictionary]:
	if _is_goal(from, ignore_dynamic): return []
	var k_max := float(vehicle.max_curve)
	var r_min := float(vehicle.min_radius)
	var g_rear := _rear_of(target)
	var g_inv := Transform3D(target.basis, g_rear).affine_inverse()
	var loc := g_inv * _rear_of(from)
	var x := loc.x
	var phi := angle_difference(atan2(target.basis.z.x, target.basis.z.z), atan2(from.basis.z.x, from.basis.z.z))
	var tries := []
	# 1. Exact single arc to cancel phi and land on x = 0.
	if absf(phi) > 0.02 and absf(x) > 0.02:
		var k_cs := -(1.0 - cos(phi)) / x
		if absf(k_cs) > 1e-4 and absf(k_cs) <= k_max * 1.001:
			k_cs = clampf(k_cs, -k_max, k_max)
			var ds := -phi / k_cs
			if ds >= 0.0 or _allow_reverse:
				tries.append([{"gear": 1 if ds >= 0.0 else -1, "curve": k_cs, "length": absf(ds)}])
	# 2. Straighten phi at max_curve (forward or reverse), then S-curve laterally onto x = 0.
	if absf(phi) > 0.03:
		for sgn_g: int in ([1, -1] if _allow_reverse else [1]):
			var k_fix := -signf(phi) * float(sgn_g) * k_max
			var ds_fix := -phi / k_fix
			if ds_fix * float(sgn_g) > 0.0:
				var seg1 := [{"gear": sgn_g, "curve": k_fix, "length": absf(ds_fix)}]
				var v1 := _validate_plan(from, seg1, ignore_dynamic)
				if not v1.is_empty():
					if _is_goal(v1.pose, ignore_dynamic):
						tries.append(seg1)
					else:
						var loc2 := g_inv * _rear_of(v1.pose)
						if absf(loc2.x) > 0.03 and absf(loc2.x) < 3.8 * r_min:
							var sd := 1.0 if loc2.x > 0.0 else -1.0
							var alpha := acos(clampf(1.0 - absf(loc2.x) * k_max * 0.5, -1.0, 1.0))
							var al := alpha / k_max
							for sg2: int in ([1, -1] if _allow_reverse else [1]):
								var comb := seg1 + [
									{"gear": sg2, "curve": sd * k_max, "length": al},
									{"gear": sg2, "curve": -sd * k_max, "length": al},
								]
								tries.append(comb)
	elif absf(x) > 0.03 and absf(x) < 3.8 * r_min:
		var sd := 1.0 if x > 0.0 else -1.0
		var alpha := acos(clampf(1.0 - absf(x) * k_max * 0.5, -1.0, 1.0))
		var al := alpha / k_max
		for sg2: int in ([1, -1] if _allow_reverse else [1]):
			tries.append([
				{"gear": sg2, "curve": sd * k_max, "length": al},
				{"gear": sg2, "curve": -sd * k_max, "length": al},
			])
	var best: Array[Dictionary] = []
	var best_c := INF
	for cand in tries:
		var c := _plan_cost(cand)
		if c >= best_c: continue
		var res := _validate_plan(from, cand, ignore_dynamic)
		if not res.is_empty() and _is_goal(res.pose, ignore_dynamic):
			best_c = c
			best = _merge_segments(cand)
	return best


func _validate_plan(from: Transform3D, segs: Array, ignore_dynamic: bool) -> Dictionary:
	var p := from
	var rear_z := float(vehicle.rear_axle)
	for seg in segs:
		var l := float(seg.length)
		if l < 1e-5: continue
		var signed_l := float(seg.gear) * l
		if not _arc_clear(p, float(seg.curve), signed_l, ignore_dynamic):
			return {}
		p = arc(p, float(seg.curve), signed_l, rear_z)
	return {"pose": p}


func _plan_cost(segs: Array) -> float:
	var total := 0.0
	var prev_g := 0
	for seg in segs:
		var g := int(seg.gear)
		var l := float(seg.length)
		total += l * (1.28 if (g < 0 and not _prefer_reverse) else 1.0)
		if prev_g != 0 and g != prev_g:
			total += 1.6
		prev_g = g
	return total


# ---- Hybrid A* Binary Heap & Heuristic ----

func _heuristic(at: Transform3D) -> float:
	var err := _goal_error(at)
	var yaw_arc := float(err.yaw) * float(vehicle.min_radius)
	if not is_finite(_along_reach):
		return yaw_arc * 1.65 + float(err.lat) * 0.65 + maxf(0.0, float(err.along) - float(vehicle.min_radius) * 1.5) * 0.35
	var pos_dist := Vector2(float(err.lat), float(err.along)).length()
	return maxf(pos_dist, yaw_arc) + float(err.yaw) * float(vehicle.wheelbase) * 0.25


func _push_node(at: Transform3D, parent: int, curve: float, g_gear: int, length: float, g_cost: float, shifts: int) -> void:
	var loc := _goal.affine_inverse() * at.origin
	if absf(loc.x) > _bound_x or absf(loc.z) > _bound_z:
		return
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	var cell_xy := maxf(0.22, float(vehicle.width) * 0.20)
	var yaw_bin := 0.08 if _mode == "turn_round" else 0.14
	var key := Vector4i(
		roundi(loc.x / cell_xy),
		roundi(loc.z / cell_xy),
		posmod(roundi(yaw / yaw_bin), roundi(TAU / yaw_bin)),
		g_gear + 2
	)
	if _seen.get(key, INF) <= g_cost + 1e-4:
		return
	_seen[key] = g_cost
	var h := _heuristic(at)
	var f := g_cost + h * 1.15
	var nid := _nodes.size()
	_nodes.append({
		"pose": at,
		"parent": parent,
		"curve": curve,
		"gear": g_gear,
		"length": length,
		"g": g_cost,
		"h": h,
		"shifts": shifts,
	})
	var pos := _heap_idx.size()
	_heap_idx.append(nid)
	_heap_f.append(f)
	while pos > 0:
		var p := (pos - 1) >> 1
		if _heap_f[p] <= f: break
		_heap_idx[pos] = _heap_idx[p]
		_heap_f[pos] = _heap_f[p]
		pos = p
	_heap_idx[pos] = nid
	_heap_f[pos] = f


func _pop_heap() -> int:
	var top := _heap_idx[0]
	var last := _heap_idx.size() - 1
	if last > 0:
		var move_id := _heap_idx[last]
		var move_f := _heap_f[last]
		_heap_idx.resize(last)
		_heap_f.resize(last)
		var idx := 0
		while true:
			var left := idx * 2 + 1
			if left >= last: break
			var child := left
			var right := left + 1
			if right < last and _heap_f[right] < _heap_f[left]:
				child = right
			if move_f <= _heap_f[child]: break
			_heap_idx[idx] = _heap_idx[child]
			_heap_f[idx] = _heap_f[child]
			idx = child
		_heap_idx[idx] = move_id
		_heap_f[idx] = move_f
	else:
		_heap_idx.clear()
		_heap_f.clear()
	return top


# ---- Slope Projection & Grade ----

func _stand_on(at: Transform3D) -> Transform3D:
	if _stand.is_valid():
		return _stand.call(at)
	if not _height_at.is_valid():
		return at
	var w := wheels(at, vehicle, 0.0)
	var y_fl := float(_height_at.call(w.fl.x, w.fl.z))
	var y_fr := float(_height_at.call(w.fr.x, w.fr.z))
	var y_rl := float(_height_at.call(w.rl.x, w.rl.z))
	var y_rr := float(_height_at.call(w.rr.x, w.rr.z))
	if is_nan(y_fl) or is_nan(y_fr) or is_nan(y_rl) or is_nan(y_rr):
		return at
	var ahead := -at.basis.z * float(vehicle.wheelbase) + Vector3.UP * ((y_fl + y_fr - y_rl - y_rr) * 0.5)
	var right := at.basis.x * maxf(float(vehicle.track), 0.1) + Vector3.UP * ((y_fr + y_rr - y_fl - y_rl) * 0.5)
	var up := right.cross(ahead).normalized()
	var mean_y := (y_fl + y_fr + y_rl + y_rr) * 0.25
	# Shift height to origin when front and rear axles are not symmetric about origin.
	# `slope_z` is height rise along -Z (from rear to front), so dy/dz = -slope_z.
	var mid_z := (float(vehicle.front_axle) + float(vehicle.rear_axle)) * 0.5
	var slope_z := ((y_fl + y_fr) - (y_rl + y_rr)) * 0.5 / float(vehicle.wheelbase)
	return Transform3D(Basis.looking_at(ahead, up), Vector3(at.origin.x, mean_y + slope_z * mid_z, at.origin.z))


func _grade_along(at: Transform3D, g: int) -> float:
	if g == 0: return 0.0
	var stood := _stand_on(at)
	var dir := -stood.basis.z * float(g)
	return clampf(dir.y, -0.5, 0.5)
