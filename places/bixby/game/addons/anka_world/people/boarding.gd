extends RefCounted
## Shared two-sided mount, dismount and ejection state machine for anything a
## controlled person (`people/controller.gd`) rides: horses, carts and two-wheelers.
##
## Drives `progress` 0..1, binds and restores `person.seat`, reverses cleanly
## mid-mount or mid-dismount without a jump, waits for a moving mount to stop
## before stepping off, picks a clear landing spot with guaranteed fallback, and
## frees both mount and person if either disappears or the rider is thrown off.

const Controller := preload("controller.gd")

enum { IDLE, MOUNTING, RIDING, DISMOUNTING }

## Fraction of progress over which person.seat weight `w` ramps 0 -> 1 on mount
## (and 1 -> 0 on dismount).
const BLEND := 0.28

signal mounted
signal dismounted
signal thrown(at: Vector3, kick: Vector3)

var person: Node3D
var state := IDLE
## Progress from 0 (on foot) to 1 (fully seated).
var progress := 0.0
## -1 left side, +1 right side.
var side := -1.0
var up_time := 1.25
var down_time := 0.95
## Above this speed (m/s), mounting is refused.
var run_speed := 1.5
## Below this speed (m/s), the rider may step off immediately.
var stand_speed := 0.5
## Longest wait (s) for a moving mount to come to a stand before stepping off.
var wait_time := 6.0
## Optional func(world: Vector3) -> bool checking if a standing spot is clear.
var spot_clear := Callable()
## Call `person.step(dt)` automatically at the end of `step(dt)`.
var auto_step := true

var _prev_seat := Callable()
var _bound := false
var _stand_at := Vector3.ZERO
var _stand_yaw := 0.0
var _off_side := 0.0
var _waited := 0.0


func active() -> bool:
	return state != IDLE


func seated() -> bool:
	return state == RIDING


## Starts mounting from `side_sign` (-1 left, +1 right) and holds the mount meanwhile.
## If currently dismounting, reverses smoothly back into the seat without a jump.
func mount(side_sign := -1.0) -> bool:
	if not _has_vehicle() or not is_instance_valid(person): return false
	if state == RIDING: return true
	if state == DISMOUNTING:
		if progress >= 1.0:
			state = RIDING
			_hold(false)
		else:
			state = MOUNTING
		return true
	if state == MOUNTING: return true
	if absf(_vehicle_speed()) > run_speed: return false
	side = -1.0 if side_sign < 0.0 else 1.0
	if not _spot_ok(_stand_spot(side)) and _spot_ok(_stand_spot(-side)):
		side = -side
	_stand_at = _stand_spot(side)
	_stand_yaw = _stand_yaw_for(side)
	_wake_person()
	if person.global_position.distance_to(_stand_at) > 0.35:
		person.global_position = _stand_at
		person.global_rotation = Vector3(0.0, _stand_yaw, 0.0)
		if person.has_method("reset"): person.reset()
	else:
		_stand_at = person.global_position
		_stand_yaw = person.global_rotation.y
	_bind_person()
	progress = 0.0
	state = MOUNTING
	_hold(true)
	_on_mount_start()
	return true


## Starts dismounting on `side_sign` (0 keeps current side), falling back to the
## opposite side or a guaranteed spot so nobody is ever stuck.
## If called mid-mount, reverses back to standing without a jump.
func dismount(side_sign := 0.0) -> bool:
	if state == IDLE: return false
	if not _has_vehicle():
		_finish_dismount()
		return true
	if state == DISMOUNTING: return true
	if state == MOUNTING:
		state = DISMOUNTING
		return true
	_off_side = side if absf(side_sign) < 0.1 else (-1.0 if side_sign < 0.0 else 1.0)
	_waited = 0.0
	_hold(true)
	state = DISMOUNTING
	if _vehicle_stands(): _swing_off()
	return true


## Immediately puts the rider safely on their feet beside the mount.
func dismount_now(side_sign := 0.0) -> void:
	if state == IDLE: return
	if not _has_vehicle():
		_finish_dismount()
		return
	var want := side if absf(side_sign) < 0.1 else (-1.0 if side_sign < 0.0 else 1.0)
	var spot := _pick_dismount_spot(want)
	_stand_at = spot[0]
	_stand_yaw = _stand_yaw_for(float(spot[1]))
	_finish_dismount()


## Immediately throws the rider off (e.g. from streets/ride.gd `fell(at, kick)`),
## ending in a free person on the ground with both mount and person released.
func eject(at: Vector3, kick := Vector3.ZERO) -> void:
	if state == IDLE and not _bound: return
	var ground_at := at
	if not ground_at.is_finite():
		ground_at = _stand_at if _stand_at.is_finite() else (person.global_position if is_instance_valid(person) else Vector3.ZERO)
	else:
		var y := _ground_y(ground_at, ground_at.y)
		if is_finite(y): ground_at.y = y
	_stand_at = ground_at
	if is_instance_valid(person):
		_stand_yaw = person.global_rotation.y
	_finish_dismount(true)
	thrown.emit(_stand_at, kick)


## Advances mount/dismount progress, places the person root and steps `person.step(dt)`.
func step(dt: float) -> void:
	if dt <= 0.0 or not is_instance_valid(person): return
	if state != IDLE and not _has_vehicle():
		_finish_dismount()
		_before_person_step(dt)
		if auto_step and person.has_method("step"): person.step(dt)
		_after_person_step(dt)
		return
	match state:
		MOUNTING:
			progress = minf(1.0, progress + dt / maxf(up_time, 0.05))
			if progress >= 1.0:
				state = RIDING
				_hold(false)
				_on_mounted()
				_place_at_vehicle()
				mounted.emit()
			else:
				person.global_position = _stand_at
				person.global_rotation = Vector3(0.0, _stand_yaw, 0.0)
		RIDING:
			_place_at_vehicle()
		DISMOUNTING:
			if progress >= 1.0 and is_finite(_waited):
				_waited += dt
				if _vehicle_stands() or _waited > wait_time:
					_swing_off()
				else:
					_place_at_vehicle()
					_before_person_step(dt)
					if auto_step and person.has_method("step"): person.step(dt)
					_after_person_step(dt)
					return
			progress = maxf(0.0, progress - dt / maxf(down_time, 0.05))
			person.global_position = _stand_at
			person.global_rotation = Vector3(0.0, _stand_yaw, 0.0)
			if progress <= 0.0:
				_finish_dismount()
	_before_person_step(dt)
	if auto_step and person.has_method("step"): person.step(dt)
	_after_person_step(dt)


## Somebody from `People.spawn()` is a standing figure without a rig of its own. Give it one, or the
## seat would hold a pose that nobody takes.
func _wake_person() -> void:
	if not person is Controller or person.skeleton != null or not is_instance_valid(person.figure): return
	var body: Node3D = person.figure
	var contacts := body.get_node_or_null("Skeleton3D/Contacts")
	if contacts: contacts.active = false
	var clips := AnimationLibrary.new()
	if body.get("player") is AnimationPlayer:
		if body.player.has_animation_library(""): clips = body.player.get_animation_library("")
		body.player.stop()
	body.set_process(false)
	person.setup(body, clips, _person_floor())


func _person_floor() -> Callable:
	if person.floor_at.is_valid(): return person.floor_at
	return person.figure.floor_at as Callable if person.figure.get("floor_at") is Callable else Callable()


func _bind_person() -> void:
	if _bound or not is_instance_valid(person): return
	_prev_seat = person.seat
	person.seat = pose
	if not person.tree_exiting.is_connected(_on_person_exiting):
		person.tree_exiting.connect(_on_person_exiting)
	_bound = true


func _on_person_exiting() -> void:
	_finish_dismount()


func _swing_off() -> void:
	var spot := _pick_dismount_spot(_off_side)
	side = float(spot[1])
	_stand_at = spot[0]
	_stand_yaw = _stand_yaw_for(side)
	_on_swing_off()
	_waited = INF


func _finish_dismount(was_ejected := false) -> void:
	progress = 0.0
	state = IDLE
	_hold(false)
	_on_dismounted()
	if is_instance_valid(person):
		if _bound:
			if person.tree_exiting.is_connected(_on_person_exiting):
				person.tree_exiting.disconnect(_on_person_exiting)
			person.seat = _prev_seat
			_prev_seat = Callable()
			_bound = false
		person.global_position = _stand_at
		person.global_rotation = Vector3(0.0, _stand_yaw, 0.0)
		if was_ejected and person.has_method("reset"):
			person.reset()
	dismounted.emit()


func _place_at_vehicle() -> void:
	var xform := _vehicle_pose()
	person.global_position = xform.origin
	person.global_rotation = Vector3(0.0, xform.basis.get_euler(EULER_ORDER_YXZ).y, 0.0)


# ----------------------------------------------------------- hooks for subclasses

func _has_vehicle() -> bool:
	return false


func _vehicle_speed() -> float:
	return 0.0


func _vehicle_stands() -> bool:
	return absf(_vehicle_speed()) < stand_speed


func _vehicle_pose() -> Transform3D:
	return Transform3D.IDENTITY


func _hold(_on: bool) -> void:
	pass


func _on_mount_start() -> void:
	pass


func _on_mounted() -> void:
	pass


func _on_swing_off() -> void:
	pass


func _on_dismounted() -> void:
	pass


func _before_person_step(_dt: float) -> void:
	pass


func _after_person_step(_dt: float) -> void:
	pass


func _stand_spot(_side_sign: float) -> Vector3:
	return Vector3.ZERO


func _stand_yaw_for(_side_sign: float) -> float:
	return 0.0


func _spot_ok(at: Vector3) -> bool:
	return not spot_clear.is_valid() or bool(spot_clear.call(at))


func _pick_dismount_spot(want_side: float) -> Array:
	for s: float in [want_side, -want_side]:
		var at := _stand_spot(s)
		if _spot_ok(at): return [at, s]
	return [_stand_spot(want_side), want_side]


func _ground_y(at: Vector3, fallback: float) -> float:
	if is_instance_valid(person) and person.get("floor_at") is Callable:
		var cb: Callable = person.floor_at
		if cb.is_valid():
			var y: float = cb.call(at)
			if is_finite(y): return y
	return fallback


func pose() -> Dictionary:
	return {}
