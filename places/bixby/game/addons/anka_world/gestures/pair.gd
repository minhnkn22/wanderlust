extends RefCounted
## Shared host for synchronized two-person gestures: handshake, fist bump, give/take, toss/catch,
## or any custom row added via Gestures.add() with a "pair" specification.
##
## One clock drives both bodies. The meeting point is solved live from both skeletons (across
## different heights, slopes, steps, seated postures, left/right hands and carried items), kept
## outside both chests and inside both arms' comfortable reach, and finished with Wrists.limit().
##
##   var pair := Pair.new()
##   if pair.start("handshake", alice, bob, {"distance": 0.95}):
##       pair.prepare(dt)    # optional: steps standing partner(s) closer / faces them during approach
##       alice.step(dt)
##       bob.step(dt)
##       pair.step(dt)       # advances shared clock, solves meeting point, poses arms, runs wrist limits

const Controller := preload("../people/controller.gd")
const Gestures := preload("../people/gestures.gd")
const Wrists := preload("../people/wrists.gd")

const FLAT := Vector3(1, 0, 1)
const EASE_OUT := 0.38
const EASE_WALK := 0.24
const GRAVITY := 9.81
const MAX_APPROACH_TIME := 4.5
const WALK_INTERRUPT_SPEED := 0.48
const WALK_INTERRUPT_DRIFT := 0.38
# Whoever goes their own way by so many metres while the two come together is let go. Slower than so many metres a second is swaying.
const STRAYS := 0.10
const SWAYS := 0.25
# Seconds in which a thing that changed hands comes to lie as it lies in a hand.
const SETTLES := 0.28

## Current state: "idle", "approach", "active", "ending", or "refused".
var state := "idle"
## Non-empty explanation when refused or interrupted.
var reason := ""
## Gesture id that was started.
var kind := ""
## Shared clock in seconds (0 during approach).
var t := 0.0
## Total planned duration in seconds once active.
var duration := 0.0
var a: Controller
var b: Controller
var a_hand := "right"
var b_hand := "right"
var thing: Node3D
var transferred := false
var flying := false
var dropped := false
## Last solved world meeting point (or catch point for toss/catch), or Vector3.INF.
var meeting := Vector3.INF

var _spec := {}
var _opts := {}
var _wa := 0.0
var _wb := 0.0
var _ending_a := false
var _ending_b := false
var _yield_a := false
var _yield_b := false
var _last_a := {}
var _last_b := {}
var _start_a := Vector3.INF
var _start_b := Vector3.INF
var _base_doing_a := ""
var _base_doing_b := ""
var _base_seat_a := Callable()
var _base_seat_b := Callable()
var _can_move_a := true
var _can_move_b := true
var _approach_t := 0.0
var _target_dist := NAN
var _approach_speed := 1.2
var _prepared := false
var _world: Node
var _ground := Callable()
var _gravity := GRAVITY
var _arc_height := 0.32
var _p_release := Vector3.ZERO
var _p_catch := Vector3.ZERO
var _v0 := Vector3.ZERO
var _flight_t := 0.0
var _flight_dur := 0.48
var _released := false
var _falling := false
var _fall_pos := Vector3.ZERO
var _fall_vel := Vector3.ZERO
var _hold_fingers := "grip"
var _left := {}
var _strayed := {}
var _lies_from := Transform3D.IDENTITY
var _lies_t := INF
var _came_from: Variant = null
var _shakes := 3


## True while approaching, active, easing out, or while a dropped object is still falling.
func active() -> bool:
	return state in ["approach", "active", "ending"] or _falling or _lies_t < SETTLES


## Progress from 0 to 1 through the active gesture.
func progress() -> float:
	return clampf(t / maxf(duration, 0.001), 0.0, 1.0) if state in ["active", "ending"] else 0.0


## Starts a two-person gesture between `first` and `second`.
## Returns false and sets `reason` if the gesture is refused; leaves both bodies untouched on refusal.
##
## `opts` keys (all optional):
##   distance       target horizontal distance in metres (caller-supplied)
##   a_hand, b_hand "right", "left", or "auto" (default "auto", picks free hand preferring right)
##   thing          Node3D to give or toss (or uses whatever the giver already holds)
##   step_closer    bool, default true; if false, refuses immediately when out of reach or not facing
##   max_approach   maximum horizontal distance willing to approach from (default 2.5 m, 6.5 m for toss)
##   approach_speed walking speed during approach in m/s (default 1.2)
##   can_move_a/b   bool, defaults to not person.is_seated()
##   gravity        m/s^2 for toss and dropped objects (default 9.81)
##   arc_height     extra metres above higher hand for toss arc (default 0.32)
##   world          Node, the parent for flying/dropped objects (defaults to first.get_parent())
##   ground         Callable(world: Vector3) -> float for dropped objects (defaults to floor_at)
##   require_thing  bool, default false; refuse with "no_thing" if neither opts.thing nor giver holds one
##   shakes         int, handshake oscillations (default 3)
func start(gesture_id: String, first: Controller, second: Controller, opts := {}) -> bool:
	# One at a time: what flies has to land. Another Pair may begin meanwhile.
	if active():
		reason = "busy"
		return false
	_clear()
	if not is_instance_valid(first) or not is_instance_valid(second) or not first.skeleton or not second.skeleton:
		return _refuse("invalid_person")
	if first == second:
		return _refuse("same_person")
	var row: Dictionary = Gestures.table().get(gesture_id, {})
	if row.is_empty() or not row.has("pair"):
		return _refuse("unknown_gesture")
	var spec: Dictionary = row.pair
	var swapped: bool = spec.get("role", "") == "receiver"
	var pa := second if swapped else first
	var pb := first if swapped else second
	var want_a: String = opts.get("b_hand" if swapped else "a_hand", "auto")
	var want_b: String = opts.get("a_hand" if swapped else "b_hand", "auto")
	var mode: String = spec.get("mode", "contact")
	var passed_thing: Node3D = opts.get("thing", null)
	var picked_a := _pick_hand(pa, want_a, mode in ["transfer", "throw"], passed_thing)
	if picked_a == "":
		return _refuse("hands_busy")
	var picked_b := _pick_hand(pb, want_b, false, null)
	if picked_b == "":
		return _refuse("hands_busy")

	var obj: Node3D = passed_thing if is_instance_valid(passed_thing) else (pa.holding(picked_a) if mode in ["transfer", "throw"] else null)
	if mode in ["transfer", "throw"] and opts.get("require_thing", false) and not is_instance_valid(obj):
		return _refuse("no_thing")

	var can_a: bool = opts.get("can_move_b" if swapped else "can_move_a", not pa.is_seated())
	var can_b: bool = opts.get("can_move_a" if swapped else "can_move_b", not pb.is_seated())
	var step_closer: bool = opts.get("step_closer", true)
	var max_approach: float = float(opts.get("max_approach", 6.5 if mode == "throw" else 2.5))
	var caller_dist: float = float(opts.get("distance", NAN))

	var d_now := ((pb.global_position - pa.global_position) * FLAT).length()
	var sa := _shoulder_world(pa, picked_a)
	var sb := _shoulder_world(pb, picked_b)
	var ra := _reach(pa, picked_a)
	var rb := _reach(pb, picked_b)
	var dy := absf(sa.y - sb.y)
	var d_min := 0.28 * (_body_scale(pa) + _body_scale(pb)) + 0.14
	var to_b := ((pb.global_position - pa.global_position) * FLAT)
	var fwd_ab := to_b.normalized() if to_b.length() > 1e-4 else -pa.global_basis.z
	var dot_a := (-pa.global_basis.z * FLAT).normalized().dot(fwd_ab)
	var dot_b := (-pb.global_basis.z * FLAT).normalized().dot(-fwd_ab)
	var target_dist := NAN
	var needs_approach := false

	if mode == "throw":
		if d_now > max_approach:
			return _refuse("too_far")
		if dy > 2.2:
			return _refuse("out_of_reach")
		if is_finite(caller_dist):
			if caller_dist > max_approach:
				return _refuse("too_far")
			if caller_dist < 0.65:
				return _refuse("out_of_reach")
			target_dist = caller_dist
			needs_approach = absf(d_now - caller_dist) > 0.15 or dot_a < 0.60 or dot_b < 0.60
		else:
			if d_now < 0.65:
				target_dist = 1.15
				needs_approach = true
			elif dot_a < 0.60 or dot_b < 0.60:
				target_dist = clampf(d_now, 0.90, max_approach)
				needs_approach = true
	else:
		var reach_sum := (ra + rb) * 0.96
		if dy >= reach_sum - 0.08:
			return _refuse("out_of_reach")
		var same_side := picked_a != picked_b
		var lat := 0.0 if same_side else 0.19 * (_body_scale(pa) + _body_scale(pb))
		var horiz_sq := reach_sum * reach_sum - dy * dy - lat * lat
		if horiz_sq <= 0.0:
			return _refuse("out_of_reach")
		var max_d := sqrt(horiz_sq)
		if max_d < d_min:
			return _refuse("out_of_reach")
		if is_finite(caller_dist):
			if caller_dist > max_d + 0.01:
				return _refuse("too_far")
			if caller_dist < d_min - 0.04:
				return _refuse("out_of_reach")
			target_dist = clampf(caller_dist, d_min, max_d)
			var m_check := _solve_meeting_pair(pa, picked_a, pb, picked_b, float(spec.get("drop", 0.20)), 0.0)
			if absf(d_now - target_dist) > 0.12 or dot_a < 0.68 or dot_b < 0.68 or not m_check.is_finite():
				needs_approach = true
		else:
			var m_now := _solve_meeting_pair(pa, picked_a, pb, picked_b, float(spec.get("drop", 0.20)), 0.0)
			var ok_now := d_now >= d_min - 0.03 and d_now <= max_d and dot_a > 0.68 and dot_b > 0.68 and m_now.is_finite()
			if not ok_now:
				if d_now > max_approach:
					return _refuse("too_far")
				target_dist = clampf(max_d * 0.86, d_min, max_d)
				needs_approach = true

	if needs_approach:
		if not step_closer:
			if d_now > max_approach or (mode != "throw" and d_now > (ra + rb) * 0.96):
				return _refuse("too_far")
			if dot_a <= 0.60 or dot_b <= 0.60:
				return _refuse("not_facing")
			return _refuse("out_of_reach")
		if not can_a and not can_b:
			return _refuse("out_of_reach")

	# Commit the pair state only after every validation check passed.
	kind = gesture_id
	_spec = spec
	_opts = opts
	a = pa
	b = pb
	a_hand = picked_a
	b_hand = picked_b
	_can_move_a = can_a
	_can_move_b = can_b
	_target_dist = target_dist
	_approach_speed = float(opts.get("approach_speed", 1.2))
	_gravity = float(opts.get("gravity", GRAVITY))
	_arc_height = float(opts.get("arc_height", 0.32))
	_shakes = int(opts.get("shakes", spec.get("shakes", 3)))
	_world = opts.get("world", a.get_parent())
	_ground = opts.get("ground", a.floor_at if a.floor_at.is_valid() else b.floor_at)
	_base_doing_a = a.doing()
	_base_doing_b = b.doing()
	_base_seat_a = a.seat
	_base_seat_b = b.seat

	if is_instance_valid(obj):
		thing = obj
		_hold_fingers = String(thing.get_meta("fingers", "grip"))
		if a.holding(a_hand) != thing:
			a.hold(thing, a_hand)

	duration = _planned_duration(d_now)
	state = "approach" if needs_approach else "active"
	if state == "active":
		_begin_active()
	return true


## Optional pre-step: moves standing partner(s) closer and turns them to face each other
## during the "approach" phase. Call before a.step(dt) and b.step(dt).
func prepare(dt: float) -> void:
	_prepared = true
	if state != "approach" or dt <= 0.0:
		return
	if not is_instance_valid(a) or not is_instance_valid(b):
		interrupt(null, "interrupted_freed")
		return
	_approach_t += dt
	if _approach_t > MAX_APPROACH_TIME:
		a.look(null)
		b.look(null)
		_clear()
		state = "refused"
		reason = "too_far"
		return
	if _taken():
		return

	var diff := (b.global_position - a.global_position) * FLAT
	var dist := diff.length()
	var dir := diff / dist if dist > 1e-4 else -a.global_basis.z
	# Whoever walks by themselves, and not towards the other, is not pulled back.
	for who: Controller in [a, b]:
		var went: Vector3 = (who.global_position - _left.get(who, who.global_position)) * FLAT
		var to: Vector3 = dir if who == a else -dir
		went -= to * maxf(went.dot(to), 0.0)
		_strayed[who] = maxf(_strayed.get(who, 0.0) + went.length() - SWAYS * dt, 0.0)
		if _strayed[who] > STRAYS:
			interrupt(who, "interrupted_walk")
			return
	var want_dist := _target_dist if is_finite(_target_dist) else dist
	var delta_d := dist - want_dist
	var step_max := _approach_speed * dt
	var move_a := 0.0
	var move_b := 0.0
	if absf(delta_d) > 0.025:
		var share := clampf(absf(delta_d) * 4.0, 0.25, 1.0)
		var step := minf(absf(delta_d), step_max * share) * signf(delta_d)
		if _can_move_a and _can_move_b:
			move_a = step * 0.5
			move_b = -step * 0.5
		elif _can_move_a:
			move_a = step
		elif _can_move_b:
			move_b = -step
	if absf(move_a) > 1e-5:
		a.global_position = _on_ground(a, a.global_position + dir * move_a)
	if absf(move_b) > 1e-5:
		b.global_position = _on_ground(b, b.global_position + dir * move_b)

	_left = {a: a.global_position, b: b.global_position}

	var yaw_a := atan2(-dir.x, -dir.z)
	var yaw_b := atan2(dir.x, dir.z)
	var turn_rate := 5.5 * dt
	if _can_move_a:
		a.global_rotation.y = _approach_angle(a.global_rotation.y, yaw_a, turn_rate)
	if _can_move_b:
		b.global_rotation.y = _approach_angle(b.global_rotation.y, yaw_b, turn_rate)

	a.look(b.eyes())
	b.look(a.eyes())


## Call after a.step(dt) and b.step(dt). Advances the single shared clock, detects interruptions,
## solves the live meeting point, poses both bodies, enforces wrist limits, and runs object transfer/flight.
func step(dt: float) -> void:
	if dt <= 0.0:
		return
	_go_on(dt)
	_settle_thing(dt)


func _go_on(dt: float) -> void:
	if _falling:
		_step_falling(dt)
	if state in ["idle", "refused"]:
		return
	if not is_instance_valid(a) or not is_instance_valid(b):
		interrupt(null, "interrupted_freed")

	if state == "approach":
		if not _prepared:
			prepare(dt)
		_prepared = false
		if state != "approach":
			return
		var diff := (b.global_position - a.global_position) * FLAT
		var dist := diff.length()
		var dir := diff / dist if dist > 1e-4 else -a.global_basis.z
		var dot_a := (-a.global_basis.z * FLAT).normalized().dot(dir)
		var dot_b := (-b.global_basis.z * FLAT).normalized().dot(-dir)
		var aligned := (dot_a > 0.85 or not _can_move_a) and (dot_b > 0.85 or not _can_move_b)
		var close_enough := absf(dist - _target_dist) <= 0.06
		var settled := (not _can_move_a or a.speed < 0.25) and (not _can_move_b or b.speed < 0.25)
		var reachable := true
		if _spec.get("mode", "contact") != "throw":
			reachable = _solve_meeting_pair(a, a_hand, b, b_hand, float(_spec.get("drop", 0.20)), 0.0).is_finite()
		if aligned and close_enough and settled and reachable:
			state = "active"
			_begin_active()
		return
	_prepared = false

	if state == "active":
		_check_interruptions()

	if state == "active":
		t += dt
		var mode: String = _spec.get("mode", "contact")
		if mode == "throw":
			_step_throw(dt)
		else:
			_step_contact_or_transfer(dt, mode)
		if t >= duration and not flying:
			_finish()
	elif state == "ending":
		_step_ending(dt)


## Explicitly interrupts the pair. `who` may be `a`, `b`, or `null` (both).
## The interrupted person yields cleanly while the other eases out gently.
## A flying object continues under real gravity until it lands on the ground.
func interrupt(who: Controller = null, why := "interrupted_caller", drop_held := false) -> void:
	if state in ["idle", "refused"]:
		return
	if state != "ending":
		reason = why if why.begins_with("interrupted_") else "interrupted_" + why
	state = "ending"
	var hit_or_scene := "hit" in reason or "scene" in reason or "freed" in reason
	if who == null:
		_ending_a = true
		_ending_b = true
		if hit_or_scene:
			_yield_a = true
			_yield_b = true
	elif who == a:
		_ending_a = true
		_ending_b = true
		if hit_or_scene:
			_yield_a = true
	elif who == b:
		_ending_a = true
		_ending_b = true
		if hit_or_scene:
			_yield_b = true
	else:
		_ending_a = true
		_ending_b = true

	if flying and is_instance_valid(thing):
		flying = false
		_start_falling(thing.global_position, _v0 + Vector3(0, -_gravity, 0) * _flight_t)
	elif drop_held and is_instance_valid(thing):
		if is_instance_valid(a) and a.holding(a_hand) == thing:
			var at := a.grasp(a_hand) * thing.transform
			a.release(a_hand)
			_attach_world(thing, at)
			_start_falling(at.origin, Vector3.ZERO)
		elif is_instance_valid(b) and b.holding(b_hand) == thing:
			var at := b.grasp(b_hand) * thing.transform
			b.release(b_hand)
			_attach_world(thing, at)
			_start_falling(at.origin, Vector3.ZERO)

	if is_instance_valid(a):
		a.look(null)
	if is_instance_valid(b):
		b.look(null)


# --- active modes

func _begin_active() -> void:
	t = 0.0
	_wa = 0.0
	_wb = 0.0
	_ending_a = false
	_ending_b = false
	_yield_a = false
	_yield_b = false
	_released = false
	transferred = false
	flying = false
	_start_a = a.global_position
	_start_b = b.global_position
	_base_doing_a = a.doing()
	_base_doing_b = b.doing()
	_base_seat_a = a.seat
	_base_seat_b = b.seat
	var d_now := ((b.global_position - a.global_position) * FLAT).length()
	duration = _planned_duration(d_now)


func _planned_duration(dist: float) -> float:
	if _spec.get("mode", "contact") == "throw":
		var rel := float(_spec.get("release", 0.48))
		var flight := clampf(0.30 + dist * 0.14, 0.34, 0.90)
		var cushion := float(_spec.get("cushion", 0.24))
		var retract_b := float(_spec.get("retract_b", 0.52))
		return maxf(float(_spec.get("end_a", 1.15)), rel + flight + cushion + retract_b)
	return float(_spec.get("duration", 1.60))


# Something else has one of them.
func _taken() -> bool:
	if a.air or b.air:
		interrupt(a if a.air else b, "interrupted_hit")
		return true
	if (a.doing() != _base_doing_a and a.doing() != "") or a.seat != _base_seat_a:
		interrupt(a, "interrupted_scene")
		return true
	if (b.doing() != _base_doing_b and b.doing() != "") or b.seat != _base_seat_b:
		interrupt(b, "interrupted_scene")
		return true
	return false


func _check_interruptions() -> void:
	if _taken():
		return
	var moved_a := ((a.global_position - _start_a) * FLAT).length()
	var moved_b := ((b.global_position - _start_b) * FLAT).length()
	if a.speed > WALK_INTERRUPT_SPEED or moved_a > WALK_INTERRUPT_DRIFT:
		interrupt(a, "interrupted_walk")
		return
	if b.speed > WALK_INTERRUPT_SPEED or moved_b > WALK_INTERRUPT_DRIFT:
		interrupt(b, "interrupted_walk")
		return
	var diff := (b.global_position - a.global_position) * FLAT
	if diff.length() > 1e-4:
		var dir := diff.normalized()
		if (-a.global_basis.z * FLAT).normalized().dot(dir) < 0.05:
			interrupt(a, "interrupted_walk")
			return
		if (-b.global_basis.z * FLAT).normalized().dot(-dir) < 0.05:
			interrupt(b, "interrupted_walk")
			return


func _step_contact_or_transfer(_dt: float, mode: String) -> void:
	var meet_t := float(_spec.get("meet", 0.50))
	var hold_t := float(_spec.get("hold", 1.00))
	var env := 1.0
	if t < meet_t:
		env = smoothstep(0.0, meet_t, t)
	elif t > hold_t:
		env = 1.0 - smoothstep(hold_t, duration, t)
	_wa = env
	_wb = env

	var sa0 := _shoulder_world(a, a_hand)
	var sb0 := _shoulder_world(b, b_hand)
	var lean_a := clampf(0.05 + maxf(0.0, sa0.y - sb0.y - 0.10) * 0.42, 0.0, 0.22)
	var lean_b := clampf(0.05 + maxf(0.0, sb0.y - sa0.y - 0.10) * 0.42, 0.0, 0.22)
	var twist_a := (0.11 if a_hand == "right" else -0.11)
	var twist_b := (0.11 if b_hand == "right" else -0.11)
	_apply_torso(a, lean_a * _wa, twist_a * _wa)
	_apply_torso(b, lean_b * _wb, twist_b * _wb)

	var shake_y := 0.0
	var shake_amp := float(_spec.get("shake", 0.0))
	if shake_amp > 0.0 and t >= meet_t and t <= hold_t and hold_t > meet_t:
		var u := (t - meet_t) / (hold_t - meet_t)
		shake_y = sin(u * TAU * float(_shakes)) * shake_amp * sin(PI * u)

	var m := _solve_meeting_pair(a, a_hand, b, b_hand, float(_spec.get("drop", 0.20)), shake_y)
	if not m.is_finite():
		interrupt(null, "interrupted_walk")
		_step_ending(_dt)
		return
	meeting = m

	var diff := (b.global_position - a.global_position) * FLAT
	var fwd := diff.normalized() if diff.length() > 1e-4 else -a.global_basis.z
	var target_a := m
	var target_b := m
	var wind_t := float(_spec.get("wind", 0.0))
	if wind_t > 0.0 and t < meet_t:
		var pull := sin(PI * clampf(t / meet_t, 0.0, 1.0)) * 0.10
		target_a = _clear_point_for_pair(m - fwd * pull, a, b, fwd)
		target_b = _clear_point_for_pair(m + fwd * pull, b, a, -fwd)

	var palm_style: String = _spec.get("palm", "clasp")
	var ori_a := _hand_orient(a, a_hand, target_a, fwd, true, palm_style, a_hand != b_hand)
	var ori_b := _hand_orient(b, b_hand, target_b, -fwd, false, palm_style, a_hand != b_hand)

	var shape_a := _contact_shape(true, mode, meet_t, hold_t)
	var shape_b := _contact_shape(false, mode, meet_t, hold_t)

	_last_a = _pose_arm(a, a_hand, target_a, ori_a[0], ori_a[1], shape_a, _wa, lean_a, twist_a)
	_last_b = _pose_arm(b, b_hand, target_b, ori_b[0], ori_b[1], shape_b, _wb, lean_b, twist_b)

	a.wrists.limit()
	b.wrists.limit()
	_settle_palm(a, a_hand, target_a, _last_a, _wa)
	_settle_palm(b, b_hand, target_b, _last_b, _wb)
	a.look(b.eyes())
	b.look(a.eyes())

	# Once both hands are where they meet: the pose of the last step is gone.
	if mode == "transfer" and not transferred and t >= float(_spec.get("transfer", 0.68)):
		if not is_instance_valid(thing) or a.holding(a_hand) != thing:
			# Nothing to give, or the game took it back meanwhile.
			thing = null
			transferred = true
		elif b.holding(b_hand) != null:
			interrupt(b, "interrupted_hands_busy")
			return
		else:
			transferred = true
			_came_from = a.grasp(a_hand) * thing.transform
			a.release(a_hand)
			b.hold(thing, b_hand)


func _contact_shape(is_a: bool, mode: String, meet_t: float, hold_t: float) -> Array:
	if mode == "transfer":
		var transfer_t := float(_spec.get("transfer", 0.68))
		var u := smoothstep(transfer_t - 0.08, transfer_t + 0.08, t)
		if is_a:
			var before_name: String = _hold_fingers if is_instance_valid(thing) else String(_spec.get("shape_a", "pinch"))
			var after_name: String = _spec.get("after_a", "open")
			return Wrists.between(Wrists.SHAPES[before_name], Wrists.SHAPES[after_name], u)
		var before_b: String = _spec.get("shape_b", "open")
		var after_b: String = _hold_fingers if is_instance_valid(thing) else String(_spec.get("after_b", "pinch"))
		return Wrists.between(Wrists.SHAPES[before_b], Wrists.SHAPES[after_b], u)
	var base_name: String = _spec.get("shape_a" if is_a else "shape_b", "wide")
	var clasp_name: String = _spec.get("clasp_a" if is_a else "clasp_b", base_name)
	if clasp_name == base_name:
		return Wrists.SHAPES[base_name]
	var c := smoothstep(meet_t - 0.08, meet_t + 0.06, t) * (1.0 - smoothstep(hold_t - 0.04, hold_t + 0.10, t))
	return Wrists.between(Wrists.SHAPES[base_name], Wrists.SHAPES[clasp_name], c)


func _step_throw(dt: float) -> void:
	var wind_t := float(_spec.get("wind", 0.28))
	var rel_t := float(_spec.get("release", 0.48))
	var follow_t := float(_spec.get("follow", 0.64))
	var end_a := float(_spec.get("end_a", 1.15))
	var cushion_t := float(_spec.get("cushion", 0.24))
	var retract_b := float(_spec.get("retract_b", 0.52))

	var diff := (b.global_position - a.global_position) * FLAT
	var fwd := diff.normalized() if diff.length() > 1e-4 else -a.global_basis.z

	# Weight envelopes
	if t < wind_t:
		_wa = smoothstep(0.0, wind_t, t)
	elif t <= follow_t:
		_wa = 1.0
	else:
		_wa = 1.0 - smoothstep(follow_t, end_a, t)

	var t_catch := rel_t + _flight_dur
	if t < rel_t:
		_wb = smoothstep(0.0, rel_t, t) * 0.85
	elif t < t_catch:
		_wb = lerpf(0.85, 1.0, smoothstep(rel_t, rel_t + _flight_dur * 0.55, t))
	elif t <= t_catch + cushion_t:
		_wb = 1.0
	else:
		_wb = 1.0 - smoothstep(t_catch + cushion_t, t_catch + cushion_t + retract_b, t)

	# Torso lean/twist
	var lean_a := lerpf(0.06, 0.10, smoothstep(wind_t, rel_t, t))
	var twist_a := lerpf(-0.12, 0.14, smoothstep(wind_t, rel_t, t)) * (1.0 if a_hand == "right" else -1.0)
	var lean_b := 0.04
	var twist_b := (0.06 if b_hand == "right" else -0.06)
	_apply_torso(a, lean_a * _wa, twist_a * _wa)
	_apply_torso(b, lean_b * _wb, twist_b * _wb)

	# Thrower hand trajectory (all solved inside A's reach and outside A's torso)
	var sa := _shoulder_world(a, a_hand)
	var sc_a := _body_scale(a)
	var side_a := (-Vector3.UP.cross(fwd) if a_hand == "right" else Vector3.UP.cross(fwd)).normalized()
	var p_wind := _fit_single_hand(a, a_hand, sa + side_a * (0.28 * sc_a) - fwd * (0.08 * sc_a) - Vector3.UP * (0.26 * sc_a), fwd)
	var p_rel := _fit_single_hand(a, a_hand, sa + side_a * (0.06 * sc_a) + fwd * (0.36 * sc_a) - Vector3.UP * (0.14 * sc_a), fwd)
	var p_fol := _fit_single_hand(a, a_hand, sa + side_a * (0.04 * sc_a) + fwd * (0.38 * sc_a) + Vector3.UP * (0.04 * sc_a), fwd)

	var target_a := p_rel
	if t <= wind_t:
		target_a = p_wind
	elif t <= rel_t:
		target_a = p_wind.lerp(p_rel, smoothstep(wind_t, rel_t, t))
	else:
		target_a = p_rel.lerp(p_fol, smoothstep(rel_t, follow_t, t))

	# Catcher hand trajectory (solved inside B's reach and outside B's torso)
	var sb := _shoulder_world(b, b_hand)
	var sc_b := _body_scale(b)
	var side_b := (-Vector3.UP.cross(-fwd) if b_hand == "right" else Vector3.UP.cross(-fwd)).normalized()
	var catch_spot := _fit_single_hand(b, b_hand, sb + side_b * (0.06 * sc_b) - fwd * (0.36 * sc_b) - Vector3.UP * (0.08 * sc_b), -fwd)
	if not _released:
		_p_catch = catch_spot
	var p_cush := _fit_single_hand(b, b_hand, _p_catch + fwd * (0.08 * sc_b) - Vector3.UP * (0.10 * sc_b), -fwd)
	var target_b := _p_catch if t <= t_catch else _p_catch.lerp(p_cush, smoothstep(t_catch, t_catch + cushion_t, t))
	meeting = _p_catch

	var ori_a := _hand_orient(a, a_hand, target_a, fwd, true, "toss", false)
	var ori_b := _hand_orient(b, b_hand, target_b, -fwd, false, "catch", false)

	var shape_a := Wrists.between(Wrists.SHAPES[_hold_fingers if is_instance_valid(thing) else String(_spec.get("shape_a", "grip"))],
		Wrists.SHAPES[_spec.get("after_a", "open")], smoothstep(rel_t - 0.05, rel_t + 0.04, t))
	var shape_b := Wrists.between(Wrists.SHAPES[_spec.get("shape_b", "open")],
		Wrists.SHAPES[_hold_fingers if is_instance_valid(thing) else String(_spec.get("after_b", "grip"))], smoothstep(t_catch - 0.04, t_catch + 0.06, t))

	var sign_a := 1.0 if a_hand == "left" else -1.0
	var wind_u := smoothstep(wind_t, rel_t, t)
	var elbow_a := Vector3(sign_a * 0.55, -0.35, -0.85).lerp(Vector3(sign_a * 0.62, -1.0, -0.22), wind_u)
	_last_a = _pose_arm(a, a_hand, target_a, ori_a[0], ori_a[1], shape_a, _wa, lean_a, twist_a, elbow_a)
	_last_b = _pose_arm(b, b_hand, target_b, ori_b[0], ori_b[1], shape_b, _wb, lean_b, twist_b)

	a.wrists.limit()
	b.wrists.limit()
	_settle_palm(b, b_hand, target_b, _last_b, _wb)

	# Release into ballistic flight on the exact release tick, starting from A's real palm position.
	if not _released and t >= rel_t:
		_released = true
		_p_release = a.palm(a_hand)
		_p_catch = catch_spot
		meeting = _p_catch
		var span := _p_release.distance_to(_p_catch)
		var peak_y := maxf(_p_release.y, _p_catch.y) + _arc_height
		var t_up := sqrt(maxf(0.0, 2.0 * (peak_y - _p_release.y) / _gravity))
		var t_down := sqrt(maxf(0.0, 2.0 * (peak_y - _p_catch.y) / _gravity))
		_flight_dur = maxf(clampf(0.30 + span * 0.14, 0.34, 0.90), t_up + t_down)
		_v0 = (_p_catch - _p_release - 0.5 * Vector3(0, -_gravity, 0) * _flight_dur * _flight_dur) / _flight_dur
		_flight_t = 0.0
		t_catch = rel_t + _flight_dur
		duration = maxf(end_a, t_catch + cushion_t + retract_b)
		if is_instance_valid(thing) and a.holding(a_hand) == thing:
			var leaves := a.grasp(a_hand) * thing.transform
			_p_release = leaves.origin
			_v0 = (_p_catch - _p_release - 0.5 * Vector3(0, -_gravity, 0) * _flight_dur * _flight_dur) / _flight_dur
			a.release(a_hand)
			_attach_world(thing, leaves)
		else:
			thing = null
		flying = true

	if flying:
		_flight_t += dt
		var tau := minf(_flight_t, _flight_dur)
		var pos := _p_release + _v0 * tau + 0.5 * Vector3(0, -_gravity, 0) * tau * tau
		if is_instance_valid(thing):
			thing.global_position = pos
			thing.global_rotate(Vector3.UP.cross(_v0 * FLAT).normalized() if (_v0 * FLAT).length() > 0.01 else Vector3.RIGHT, dt * 4.5)
		b.look(pos)
		a.look(pos)
		if _flight_t >= _flight_dur:
			flying = false
			transferred = true
			if is_instance_valid(thing):
				if b.holding(b_hand) == null:
					_came_from = thing.global_transform
					b.hold(thing, b_hand)
				else:
					# The hand has something by now. It bounces off.
					_start_falling(pos, (_v0 + Vector3(0, -_gravity, 0) * _flight_dur) * 0.15)
	else:
		a.look(b.eyes())
		b.look(a.palm(a_hand) if not _released else a.eyes())


func _step_ending(dt: float) -> void:
	var rate_a := EASE_WALK if reason == "interrupted_walk" and _ending_a else EASE_OUT
	var rate_b := EASE_WALK if reason == "interrupted_walk" and _ending_b else EASE_OUT
	if _yield_a:
		_wa = 0.0
	else:
		_wa = move_toward(_wa, 0.0, dt / rate_a)
	if _yield_b:
		_wb = 0.0
	else:
		_wb = move_toward(_wb, 0.0, dt / rate_b)

	if _wa > 0.001 and is_instance_valid(a) and not _last_a.is_empty():
		_replay_local(a, a_hand, _last_a, _wa)
		a.wrists.limit()
	if _wb > 0.001 and is_instance_valid(b) and not _last_b.is_empty():
		_replay_local(b, b_hand, _last_b, _wb)
		b.wrists.limit()

	if _wa <= 0.001 and _wb <= 0.001:
		state = "idle"


# What changed hands comes to lie in the new one without a jump.
func _settle_thing(dt: float) -> void:
	if _came_from == null and _lies_t >= SETTLES:
		return
	if not is_instance_valid(thing) or not is_instance_valid(b) or b.holding(b_hand) != thing:
		_came_from = null
		_lies_t = INF
		return
	var lies: Transform3D = thing.get_meta("in_hand", Transform3D.IDENTITY)
	if _came_from != null:
		_lies_from = b.grasp(b_hand).affine_inverse() * (_came_from as Transform3D)
		_came_from = null
		_lies_t = 0.0
	_lies_t += dt
	thing.transform = _lies_from.interpolate_with(lies, smoothstep(0.0, SETTLES, _lies_t)) if _lies_t < SETTLES else lies


func _step_falling(dt: float) -> void:
	if not is_instance_valid(thing):
		_falling = false
		return
	_fall_vel.y -= _gravity * dt
	_fall_pos += _fall_vel * dt
	var floor_y := _sample_ground(_fall_pos)
	if _fall_pos.y <= floor_y + 0.03:
		_fall_pos.y = floor_y + 0.03
		_fall_vel = Vector3.ZERO
		_falling = false
	thing.global_position = _fall_pos


func _start_falling(pos: Vector3, vel: Vector3) -> void:
	_falling = true
	dropped = true
	_fall_pos = pos
	_fall_vel = vel
	if is_instance_valid(thing):
		thing.global_position = pos


func _finish() -> void:
	if is_instance_valid(a):
		a.look(null)
	if is_instance_valid(b):
		b.look(null)
	state = "idle"


# --- geometry, reach and chest clearance

func _pick_hand(who: Controller, want: String, allows_held: bool, passed: Node3D) -> String:
	if want != "auto" and want != "left" and want != "right":
		return ""
	var candidates := ["right", "left"] if want == "auto" else [want]
	if allows_held:
		if is_instance_valid(passed):
			for s in ["right", "left"]:
				if who.holding(s) == passed:
					return s if want in ["auto", s] else ""
		for s in candidates:
			if who.holding(s) != null and not is_instance_valid(passed):
				return s
		for s in candidates:
			if not _hand_busy(who, s):
				return s
		return ""
	for s in candidates:
		if not _hand_busy(who, s):
			return s
	return ""


func _hand_busy(who: Controller, hand: String) -> bool:
	if who.holding(hand) != null:
		return true
	var key := "L" if hand == "left" else "R"
	for one in who._plays:
		if one.ends or not one.one.get("carries", false):
			continue
		for k in one.one.keys:
			if k[1].has(key):
				return true
	return false


func _shoulder_world(who: Controller, hand: String) -> Vector3:
	var h: Wrists.Hand = who.wrists.hands[hand]
	return who.skeleton.global_transform * who.skeleton.get_bone_global_pose(h.upper).origin


func _reach(who: Controller, hand: String) -> float:
	var h: Wrists.Hand = who.wrists.hands[hand]
	return (h.to_elbow.length() + h.to_wrist.length()) * 0.92 + h.hollow.length() * 0.55


func _body_scale(who: Controller) -> float:
	var la := who.skeleton.get_bone_global_rest(who.wrists.hands.left.upper).origin
	var ra := who.skeleton.get_bone_global_rest(who.wrists.hands.right.upper).origin
	return clampf(la.distance_to(ra) / 0.40, 0.5, 1.8)


func _torso_box(who: Controller) -> Dictionary:
	var rig := who.skeleton
	var hips_b := rig.find_bone("Hips")
	var neck_b := rig.find_bone("Neck")
	var chest_b := rig.find_bone("UpperChest")
	if chest_b < 0:
		chest_b = rig.find_bone("Chest")
	var hips_p := rig.global_transform * rig.get_bone_global_pose(hips_b).origin
	var neck_p := rig.global_transform * rig.get_bone_global_pose(neck_b).origin
	var chest_t := rig.global_transform * rig.get_bone_global_pose(chest_b)
	var up := (neck_p - hips_p)
	var h := maxf(up.length(), 0.25)
	var up_n := up / h
	var fwd := (chest_t.basis.z).slide(up_n)
	fwd = fwd.normalized() if fwd.length() > 1e-4 else (-who.global_basis.z).slide(up_n).normalized()
	var left := up_n.cross(fwd).normalized()
	var sc := _body_scale(who)
	var basis := Basis(left, up_n, fwd).orthonormalized()
	var half := Vector3(0.185 * sc + 0.045, h * 0.5 + 0.04, 0.115 * sc + 0.055)
	return {"xform": Transform3D(basis, (hips_p + neck_p) * 0.5), "half": half}


func _in_torso_box(point: Vector3, box: Dictionary, margin := 0.0) -> bool:
	var local: Vector3 = (box.xform as Transform3D).affine_inverse() * point
	var half: Vector3 = (box.half as Vector3) - Vector3.ONE * margin
	return absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z


func _clear_torso_box(point: Vector3, box: Dictionary, prefer_world: Vector3) -> Vector3:
	var xf: Transform3D = box.xform
	var half: Vector3 = box.half
	var local := xf.affine_inverse() * point
	if absf(local.x) >= half.x or absf(local.y) >= half.y or absf(local.z) >= half.z:
		return point
	var pref_local := xf.basis.inverse() * prefer_world
	# Push forward out of the chest when in the front half; push sideways/back if behind the chest
	# so a winding arm never teleports across the torso depth.
	if local.z >= 0.0 and pref_local.z >= -0.1:
		local.z = half.z + 0.015
	else:
		var dx := half.x - absf(local.x)
		var dz := half.z - absf(local.z)
		if dx <= dz:
			local.x = (half.x + 0.015) * (1.0 if local.x >= 0.0 else -1.0)
		else:
			local.z = (half.z + 0.015) * (1.0 if local.z >= 0.0 else -1.0)
	return xf * local


func _clear_torso(point: Vector3, who: Controller, prefer_world: Vector3) -> Vector3:
	return _clear_torso_box(point, _torso_box(who), prefer_world)


func _clear_point_for_pair(point: Vector3, p1: Controller, p2: Controller, fwd: Vector3) -> Vector3:
	var out := _clear_torso(point, p1, fwd)
	return _clear_torso(out, p2, -fwd)


static func _project_sphere_pair(pref: Vector3, sa: Vector3, ra: float, sb: Vector3, rb: float, down_hint: Vector3) -> Vector3:
	var d_vec := sb - sa
	var d := d_vec.length()
	if d > ra + rb - 1e-4:
		return Vector3.INF
	if pref.distance_to(sa) <= ra and pref.distance_to(sb) <= rb:
		return pref
	if d < 1e-5:
		var rmin := minf(ra, rb)
		var v0 := pref - sa
		return sa + (v0.normalized() * rmin if v0.length() > rmin else v0)
	var da := pref - sa
	if da.length() > ra:
		var pa := sa + da.normalized() * ra
		if pa.distance_to(sb) <= rb + 1e-5:
			return pa
	var db := pref - sb
	if db.length() > rb:
		var pb := sb + db.normalized() * rb
		if pb.distance_to(sa) <= ra + 1e-5:
			return pb
	# Closest point lies on the intersection circle of the two spheres.
	var u := d_vec / d
	var h := (d * d + ra * ra - rb * rb) / (2.0 * d)
	var center := sa + u * h
	var radius := sqrt(maxf(0.0, ra * ra - h * h))
	var radial := (pref - center) - u * (pref - center).dot(u)
	if radial.length() < 1e-5:
		radial = down_hint - u * down_hint.dot(u)
		if radial.length() < 1e-5:
			radial = u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.UP)
	return center + radial.normalized() * radius


func _solve_meeting_pair(pa: Controller, ha: String, pb: Controller, hb: String, drop: float, shake_y: float) -> Vector3:
	var sa := _shoulder_world(pa, ha)
	var sb := _shoulder_world(pb, hb)
	var ra := _reach(pa, ha)
	var rb := _reach(pb, hb)
	if sa.distance_to(sb) > ra + rb - 0.005:
		return Vector3.INF
	var u := ra / (ra + rb)
	var diff := (pb.global_position - pa.global_position) * FLAT
	var fwd := diff.normalized() if diff.length() > 1e-4 else -pa.global_basis.z
	var box_a := _torso_box(pa)
	var box_b := _torso_box(pb)
	var mid_chest: Vector3 = (box_a.xform as Transform3D).origin.lerp((box_b.xform as Transform3D).origin, u)
	var mid_sh := sa.lerp(sb, u)
	var y_pref := lerpf(sa.y - drop * _body_scale(pa), sb.y - drop * _body_scale(pb), u) + shake_y
	var m := Vector3(lerpf(mid_chest.x, mid_sh.x, 0.45), y_pref, lerpf(mid_chest.z, mid_sh.z, 0.45))

	for _pass in 4:
		m = _project_sphere_pair(m, sa, ra, sb, rb, Vector3.DOWN)
		if not m.is_finite():
			return Vector3.INF
		m = _clear_torso_box(m, box_a, fwd)
		m = _clear_torso_box(m, box_b, -fwd)
	m = _project_sphere_pair(m, sa, ra, sb, rb, Vector3.DOWN)
	if not m.is_finite():
		return Vector3.INF
	if _in_torso_box(m, box_a, 0.015) or _in_torso_box(m, box_b, 0.015):
		return Vector3.INF
	return m


func _fit_single_hand(who: Controller, hand: String, want: Vector3, fwd: Vector3) -> Vector3:
	var s := _shoulder_world(who, hand)
	var r := _reach(who, hand)
	var p := want
	for _pass in 3:
		var v := p - s
		if v.length() > r:
			p = s + v.normalized() * r
		p = _clear_torso(p, who, fwd)
	var v2 := p - s
	if v2.length() > r:
		p = s + v2.normalized() * r
	return p


# --- orientations, torso and arm posing

func _hand_orient(who: Controller, hand: String, target_world: Vector3, fwd_world: Vector3, is_a: bool, style: String, crossed_hands: bool) -> Array:
	var s := _shoulder_world(who, hand)
	var reach_dir := (target_world - s)
	reach_dir = reach_dir.normalized() if reach_dir.length() > 1e-4 else fwd_world
	var left_w := Vector3.UP.cross(fwd_world).normalized()
	var inward := left_w if hand == "right" else -left_w
	var palm_w := inward
	match style:
		"clasp":
			if crossed_hands:
				palm_w = (inward * 0.45 + Vector3.UP * (0.85 if is_a else -0.85)).normalized()
			else:
				palm_w = (inward + Vector3.UP * 0.05).normalized()
		"down":
			palm_w = (-Vector3.UP * 0.88 + inward * 0.45).normalized()
		"offer":
			palm_w = (Vector3.UP * 0.72 + inward * 0.65).normalized() if is_a else (Vector3.UP * 0.35 + inward * 0.90).normalized()
		"toss":
			palm_w = (Vector3.UP * 0.78 + fwd_world * 0.45 + inward * 0.35).normalized()
		"catch":
			palm_w = (Vector3.UP * 0.48 + fwd_world * 0.80 + inward * 0.25).normalized()
	# Let Wrists.place align the fingers naturally along the forearm (ahead = Vector3.ZERO),
	# so wrist flex and side deviation stay near zero at every height difference.
	var palm_perp := palm_w.slide(reach_dir)
	if palm_perp.length() > 0.15:
		palm_w = palm_perp.normalized()
	return [palm_w, Vector3.ZERO]


func _pose_arm(who: Controller, hand: String, target_world: Vector3, palm_world: Vector3, ahead_world: Vector3, shape: Array, share: float, lean: float, twist: float, elbow_override := Vector3.ZERO) -> Dictionary:
	var rig := who.skeleton
	var into := rig.global_transform.affine_inverse()
	var turn := into.basis.orthonormalized()
	var at_local := into * target_world
	var palm_local := (turn * palm_world).normalized()
	var ahead_local := (turn * ahead_world).normalized() if ahead_world != Vector3.ZERO else Vector3.ZERO
	var sign_ := 1.0 if hand == "left" else -1.0
	var elbow_local := elbow_override if elbow_override != Vector3.ZERO else Vector3(sign_ * 0.62, -1.0, -0.22)
	if share > 0.001:
		who.wrists.place(hand, at_local, elbow_local, palm_local, ahead_local, 0.0, share)
		who.wrists.shape(hand, shape, share)
	return {"at": at_local, "elbow": elbow_local, "palm": palm_local, "ahead": ahead_local, "shape": shape, "lean": lean, "twist": twist}


# Compensates any small palm offset introduced when Wrists.limit() clamps forearm/wrist roll,
# keeping the final post-limit palm at target_world while preserving Wrists.limit() as final.
func _settle_palm(who: Controller, hand: String, target_world: Vector3, snap: Dictionary, share: float) -> void:
	if share < 0.999 or snap.is_empty():
		return
	var rig := who.skeleton
	var into := rig.global_transform.affine_inverse()
	var goal_local := into * target_world
	var corrected: Vector3 = snap.at
	for _pass in 2:
		var got_world := who.palm(hand)
		var err_world := target_world - got_world
		if err_world.length() < 0.0015:
			break
		var delta_local := goal_local - (into * got_world)
		corrected += delta_local.limit_length(0.05)
		who.wrists.place(hand, corrected, snap.elbow, snap.palm, snap.ahead, 0.0, 1.0)
		who.wrists.shape(hand, snap.shape, 1.0)
		who.wrists.limit()
	snap.at = corrected


func _replay_local(who: Controller, hand: String, snap: Dictionary, share: float) -> void:
	_apply_torso(who, float(snap.lean) * share, float(snap.twist) * share)
	who.wrists.place(hand, snap.at, snap.elbow, snap.palm, snap.ahead, 0.0, share)
	who.wrists.shape(hand, snap.shape, share)


func _apply_torso(who: Controller, lean: float, twist: float) -> void:
	if absf(lean) < 1e-4 and absf(twist) < 1e-4:
		return
	var third := Basis(Vector3.UP, twist / 3.0) * Basis(Vector3.RIGHT, lean / 3.0)
	for bone_name in ["Spine", "Chest", "UpperChest"]:
		_spin(who.skeleton, bone_name, third)
	_spin(who.skeleton, "Neck", Basis(Vector3.RIGHT, -lean * 0.45) * Basis(Vector3.UP, -twist * 0.5))


static func _spin(rig: Skeleton3D, bone_name: String, by: Basis) -> void:
	var i := rig.find_bone(bone_name)
	if i < 0:
		return
	var parent := rig.get_bone_parent(i)
	var above := rig.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(i, (above.inverse() * by * rig.get_bone_global_pose(i).basis).get_rotation_quaternion())


func _on_ground(who: Controller, pos: Vector3) -> Vector3:
	var fn := who.floor_at if who.floor_at.is_valid() else _ground
	if fn.is_valid():
		var y: float = fn.call(pos)
		if is_finite(y):
			pos.y = y
	return pos


func _sample_ground(pos: Vector3) -> float:
	if _ground.is_valid():
		var y: float = _ground.call(pos)
		if is_finite(y):
			return y
	var y_fallback := 0.0
	if is_instance_valid(a) and is_instance_valid(b):
		y_fallback = minf(a.global_position.y, b.global_position.y)
	elif is_instance_valid(a):
		y_fallback = a.global_position.y
	elif is_instance_valid(b):
		y_fallback = b.global_position.y
	return y_fallback


func _attach_world(obj: Node3D, at: Transform3D) -> void:
	if obj.get_parent():
		obj.get_parent().remove_child(obj)
	var parent: Node = _world if is_instance_valid(_world) else (a.get_parent() if is_instance_valid(a) else (b.get_parent() if is_instance_valid(b) else null))
	if is_instance_valid(parent):
		parent.add_child(obj)
	obj.top_level = false
	obj.global_transform = at


static func _approach_angle(from: float, to: float, max_step: float) -> float:
	var diff := wrapf(to - from, -PI, PI)
	return from + clampf(diff, -max_step, max_step)


func _refuse(why: String) -> bool:
	state = "refused"
	reason = why
	return false


func _clear() -> void:
	state = "idle"
	reason = ""
	kind = ""
	t = 0.0
	duration = 0.0
	a = null
	b = null
	thing = null
	transferred = false
	flying = false
	dropped = false
	meeting = Vector3.INF
	_spec = {}
	_opts = {}
	_wa = 0.0
	_wb = 0.0
	_ending_a = false
	_ending_b = false
	_yield_a = false
	_yield_b = false
	_last_a = {}
	_last_b = {}
	_approach_t = 0.0
	_target_dist = NAN
	_prepared = false
	_released = false
	_falling = false
	_left = {}
	_strayed = {}
	_lies_t = INF
	_came_from = null
