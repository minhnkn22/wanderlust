extends RefCounted
## The player's car in a town. By hand it goes where it can: others are shoved aside, walls slid along. By itself it is one
## more vehicle in the traffic, on its way to a point. Nothing leaves it stuck.
##
##   driver.setup(town.footing, traffic)
##   driver.place(net.point(lane, 20), yaw)
##   func _physics_process(dt):
##       driver.step(dt, pedal, wheel, handbrake)
##       traffic.step(dt, people + driver.seen())
##       car.transform = driver.stand(dt)
##   driver.go(point)              # self-driving, until a key is pressed
##   driver.stuck.connect(func(): await dark(); driver.rescue(); await light())

signal arrived
signal stuck
signal pulled_in(stop: Dictionary)
signal rejoined
signal pull_in_aborted(reason: String)
signal cruise_changed(speed_mps: float, holding: bool)
signal manoeuvre_finished(ok: bool, reason: String)
## How hard something was touched, in metres a second, and from which side.
signal bumped(closing: float, normal: Vector3)
## The same in full, for what it leaves in the metal: {at, normal: from what was met to this car, way: where this car went, closing, energy: joules for this car, wide: half the width that touches} and, if it was one of the
## traffic, {id, vehicle, velocity: how that moved, other: how it stood}. All on flat ground, `from` is how this car stood: see wrecks.gd for a hill.
signal crashed(what: Dictionary)

const Underfoot := preload("../underfoot.gd")
const Contact := preload("../vehicles/contact.gd")
const Drive := preload("../vehicles/drive.gd")
const Manoeuvre := preload("../vehicles/manoeuvre.gd")
const Parking := preload("parking.gd")
const Traffic := preload("traffic.gd")
# Seconds without getting anywhere, with the pedal down.
const HELD := 2.6
# How much farther from a place than the nearest lane the other side of the street may be, in metres.
const ACROSS := 6.0

## footing.gd, or whatever answers to WHEELS in underfoot.gd.
var ground:
	set(on):
		ground = on
		Underfoot.check(on, Underfoot.WHEELS)
var traffic: Traffic
## The same while it drives itself. Longer than the longest queue of the place, or it will be lifted out of an honest one.
var queued := 45.0
var drive: Drive
var kind := {}
## True: what goes into a wall or a car is gone at once, by the weights of both, and it bounces back a little. False: it is made for driving on, and loses a quarter at most.
var hard := false
## Whoever knows walls that break: is given what `crashed` tells, with `mass` and `half` of the car's width, and says which share of its speed is left behind one, or -1 if it holds. ruins.gd.
var wall_gives := Callable()
## What a wreck.gd leaves of it, from its limits(), or empty.
var worn := {}
## On flat ground. For the drawing, stand().
var pose := Transform3D()
## Its vehicle in the traffic while it drives itself, or empty.
var me := {}
## Where the front wheels turn, 1 for left. Same for both kinds of driving.
var wheel_angle := 0.0
var goal := Vector3.INF
## Metres a second that it holds while it drives itself, whatever the signs say: see traffic.wish(). 0 goes by the signs.
var cruise := 0.0:
	set(to):
		cruise = maxf(to, 0.0)
		if cruise <= 0.0:
			cruise_hold = false
		_hold()
## True while player-nudged cruise holds speed during manual steering; braking or handbrake turns it off at once.
var cruise_hold := false
## Step, minimum and maximum speed in metres a second for nudge_cruise() / set_cruise(). Pure SI; games pass their own units.
var cruise_step := 2.5
var cruise_min := 5.0
var cruise_max := 36.0
## Seconds blinking in wait_gap before showing a gentle nose-out merge intent to approaching traffic (<= 0 disables).
var gap_courtesy_after := Parking.GAP_COURTESY_AFTER
## Seconds waiting in wait_gap with zero gap before settling back to parked and emitting pull_in_aborted("no_gap") (<= 0 waits indefinitely).
var gap_wait_max := Parking.GAP_MAX_WAIT
var _half := Vector2.ONE
var _hit := {}
var _rubs := false
var _anchor := Vector3.INF
var _still := 0.0
var _waits := 0.0
# How often it had to be rescued on its way to one goal.
var _rescues := 0
var _told := false
var _drawn := Transform3D()
var _fresh := true
# Seconds since somebody wanted a car to go that does not, and TOLD once it was said.
var _dead := 0.0
const TOLD := 1e9
const APART := 0.25 # s between two blows of walls, or a corner that rattles along one would tell of each frame. ESTIMATE
var _struck := 1.0
const AFTER := 1.0 # s without a touch of the same car after which it is another crash
var _met := {}
var _clock := 0.0
var _park_state := ""
var _park_stop := {}
var _park_t := 0.0
var _park_dur := 0.0
var _park_s0 := 0.0
var _park_off0 := 0.0
var _park_spline := {}
var _park_anchor := Vector3.ZERO
var _park_prev_local := Vector3.ZERO
var _park_vel := Vector3.ZERO
var _park_prev_lat_a := 0.0
var _park_prev_v := Vector3.ZERO
var _park_next_goal := Vector3.INF
var _park_stats := {"max_lat_accel": 0.0, "max_lat_jerk": 0.0, "pull_time": 0.0, "join_time": 0.0}
## Active low-speed manoeuvre (turn_round, park_in_bay, leave_bay), or null when idle.
var manoeuvre: Manoeuvre = null
# What begins once the car stands: asked for at speed it brakes first.
var _once_still := Callable()
const STILL := 0.3
const OF_WALL := 0.15 # share of a crash that stays in the car when the wall breaks. By the weights of both a quarter is lost, and the blocks take the most of that. ESTIMATE
var _blunt := false
const SQUARE := 0.9 # radians that it has to turn aside, from which on it has run into something and not along it
const STRIDE := 0.5 # metres along a wall that show which way it runs
# Share of the speed with which metal springs back: 56.6 km/h into a wall and 12.8 out of it (NHTSA test 11288).
const BACK := 0.22


## `sheet` is for drive.gd, `size` for the traffic: length, width, axles.
func setup(on, among: Traffic, sheet := {}, size := {}) -> void:
	release()
	if traffic and traffic.lost.is_connected(_lost): traffic.lost.disconnect(_lost)
	ground = on
	traffic = among
	traffic.ground = on
	drive = Drive.new(sheet)
	_hit.clear()
	_met.clear()
	_struck = 1.0
	_rubs = false
	_blunt = false
	worn = {}
	wheel_angle = 0.0
	kind = Traffic.kind(size.merged({"length": 4.75, "width": 1.92, "axles": drive.car.axle}))
	_half = Vector2(kind.width, kind.length) * 0.5
	if not traffic.lost.is_connected(_lost): traffic.lost.connect(_lost)


func place(at: Vector3, yaw: float) -> void:
	release()
	pose = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	_drawn = Transform3D(pose.basis, at)
	drive.stop(yaw)
	_fresh = true
	_calm()


## Into the streets of the next place, as traffic.carry_over() says, after the traffic. `to` is where it is going there, while it drives itself.
func carry_over(on, by: Vector3, to := Vector3.INF) -> void:
	ground = on
	pose.origin += by
	_drawn.origin += by
	if _anchor.is_finite(): _anchor += by
	if goal.is_finite(): goal += by
	if _park_next_goal.is_finite(): _park_next_goal += by
	if _park_state != "": _clear_parking()
	_clear_manoeuvre("cancelled")
	if to.is_finite(): goal = to
	if driving_itself() and not _aim(): release()


func _hold() -> void:
	if me.is_empty(): return
	if cruise > 0.0: me.cruise = cruise
	else: me.erase("cruise")


## Nudges cruise speed up or down by `steps` increments of `cruise_step` (m/s).
## When cruise is off or not holding during manual driving, starts from the current speed snapped to `cruise_step`
## (after braking, nudging up restores the previous setpoint). Returns the resulting cruise speed in m/s (0 = off).
func nudge_cruise(steps: int) -> float:
	if steps == 0:
		return cruise
	var step_mps := maxf(cruise_step, 0.5)
	var base := cruise
	if cruise <= 0.0 or (not cruise_hold and not driving_itself()):
		var cur := snappedf(absf(drive.speed) if drive != null else 0.0, step_mps)
		if cruise > cur and steps > 0:
			base = cruise - step_mps
		else:
			base = cur
	var target := base + float(steps) * step_mps
	if steps > 0 and target < cruise_min:
		target = cruise_min
	return set_cruise(target, true)


## Sets cruise speed in m/s, clamping to [0, cruise_max] and snapping to `cruise_step`.
## Values below `cruise_min` turn cruise off (0). Emits `cruise_changed`.
func set_cruise(speed_mps: float, hold := true) -> float:
	var step_mps := maxf(cruise_step, 0.5)
	var next := clampf(snappedf(speed_mps, step_mps), 0.0, maxf(cruise_max, cruise_min))
	if next < cruise_min - 1e-3:
		next = 0.0
	cruise = next
	cruise_hold = hold and cruise > 0.0
	cruise_changed.emit(cruise, cruise_hold)
	return cruise


## Turns cruise control off without braking the car.
func clear_cruise() -> void:
	var was := cruise > 0.0 or cruise_hold
	cruise = 0.0
	cruise_hold = false
	if was:
		cruise_changed.emit(0.0, false)


## Throttle [0..0.75] that maintains `want_mps` while the player steers manually.
func pedal_for(want_mps: float) -> float:
	if drive == null or want_mps <= 0.0:
		return 0.0
	var v := drive.speed
	if v > want_mps + 0.3:
		return 0.0
	var c: Dictionary = drive.car
	var pull := minf(float(c.pull), float(c.power) / maxf(float(c.mass), 1.0) / maxf(v, 1.0))
	return clampf((float(c.roll) + float(c.drag) * v * v + (want_mps - v) * 0.9) / maxf(pull, 0.1), 0.0, 0.75)


## True when stopped clear of traffic lanes (either parked by pull_in or manually pulled over).
## When `near_point` is finite, also requires horizontal distance <= `radius`.
func is_pulled_over(near_point := Vector3.INF, radius := INF) -> bool:
	if near_point.is_finite():
		var d := Vector2(pose.origin.x - near_point.x, pose.origin.z - near_point.z).length()
		if d > radius:
			return false
	if _park_state == "parked":
		return true
	if absf(speed()) > 0.5:
		return false
	if traffic != null and traffic.net != null:
		return not Parking._overlaps_any_lane(traffic.net, pose, _half)
	return true


# Its place in the traffic gets the way to its goal, without stopping for it.
func _aim(ends := []) -> bool:
	for end in (ends if not ends.is_empty() else _ends(goal)):
		me.to = end.lane
		me.to_s = end.s
		if _finds(): return true
	return false


func _finds() -> bool:
	if me.loose:
		var lane := traffic._lane_for(me)
		if lane < 0: return false
		me.loose.lane = lane
		return true
	# Past the place on the same lane it cannot.
	if me.lane == me.to and me.s > me.to_s: return false
	me.route = traffic.net.route(me.lane, me.to, kind.width, kind.as)
	if me.route.is_empty(): return false
	me.stop = me.to_s if me.lane == me.to else INF
	me.plan = PackedInt32Array()
	traffic.choose(me)
	# What it was let into and does not take now is free for others.
	for id in me.holds.duplicate():
		if id != me.lane and not me.plan.has(id) and not me.tail.has(id): traffic._release(me, id)
	return true


# The lanes beside a point, the nearest first, and where on each to stop. Nobody stops with the nose over the end of a lane. Where only the other side of the street can be reached, that will do.
func _ends(to: Vector3) -> Array:
	var found := []
	# Close by first, for there is nearly always a lane.
	for within in [30.0, 80.0, 200.0, INF]:
		for id in traffic.net.about(to, within):
			if not traffic.net.is_turn(id) and traffic.fits(id, kind): found.append([traffic.net.project(id, to).away, id])
		found.sort()
		if found and found[0][0] < within - ACROSS: break
		if within == INF: break
		found.clear()
	var out := []
	for row in found:
		if row[0] > found[0][0] + ACROSS: break
		var last: float = traffic.net.length(row[1]) - _half.y - kind.gap - 0.4
		out.append({"lane": row[1], "s": clampf(traffic.net.project(row[1], to).s, minf(_half.y, last), last) if last > 0.0 else traffic.net.length(row[1]) * 0.5})
	return out


func speed() -> float:
	return drive.speed


## What its indicators say while it drives itself: -1 left, 1 right.
func blink() -> int:
	if _park_state == "pull_off":
		return int(signf(float(_park_stop.get("kerb", 1.0))))
	if _park_state == "approach" and not me.is_empty():
		var dist_to_leave := _dist_to_park_leave()
		if dist_to_leave < 55.0:
			return int(signf(float(_park_stop.get("kerb", 1.0))))
	if _park_state in ["wait_gap", "rejoin"]:
		return -int(signf(float(_park_stop.get("kerb", 1.0))))
	if _park_state == "parked":
		return 0
	if manoeuvre != null and manoeuvre.active():
		return manoeuvre.blink
	return me.blink if (not me.is_empty() and not me.has("gone")) else 0


## Metres a second, over the ground.
func velocity() -> Vector3:
	if _park_state in ["pull_off", "parked", "wait_gap", "rejoin"]:
		return _park_vel
	return Drive.forward(drive.heading) * drive.speed


func driving_itself() -> bool:
	return (not me.is_empty() and not me.has("gone")) or _park_state != "" or manoeuvring()


func manoeuvring() -> bool:
	return _once_still.is_valid() or (manoeuvre != null and manoeuvre.active())


# True if the car has to stop first. The same is then asked again from where it stands.
func _stops_for(what: Callable) -> bool:
	release()
	if absf(drive.speed) <= STILL:
		drive.stop(pose.basis.get_euler().y)
		return false
	_once_still = what
	return true


## Turns the car round in place or into the opposite lane in as many moves as the road and car require. A car that
## moves brakes first: true then says that it will try, and `manoeuvre_finished` how it went.
func turn_round(opts := {}) -> bool:
	if ground == null: return false
	if _stops_for(turn_round.bind(opts)): return true
	var cfg := _manoeuvre_opts(opts)
	if not cfg.has("side") and traffic != null and traffic.net != null:
		cfg["side"] = traffic.net.side
	var turn := _begin_manoeuvre()
	turn.turn_round(pose, cfg)
	return turn.active() or turn.state == Manoeuvre.State.DONE


## Drives into a parking bay (nose-in, reverse-in, angled or parallel).
func park_in_bay(bay: Transform3D, opts := {}) -> bool:
	if ground == null: return false
	if _stops_for(park_in_bay.bind(bay, opts)): return true
	var cfg := _manoeuvre_opts(opts)
	var turn := _begin_manoeuvre()
	turn.park_in(pose, bay, cfg)
	return turn.active() or turn.state == Manoeuvre.State.DONE


## Drives out of a bay onto an aisle or lane exit pose.
func leave_bay(exit: Transform3D, opts := {}) -> bool:
	if ground == null: return false
	if _stops_for(leave_bay.bind(exit, opts)): return true
	var cfg := _manoeuvre_opts(opts)
	var turn := _begin_manoeuvre()
	turn.leave_bay(pose, exit, cfg)
	return turn.active() or turn.state == Manoeuvre.State.DONE


func _begin_manoeuvre() -> Manoeuvre:
	release()
	manoeuvre = Manoeuvre.new({
		"length": kind.length,
		"width": kind.width,
		"axles": kind.axles,
		"max_steer": drive.car.turn,
	})
	manoeuvre.finished.connect(_turn_ended, CONNECT_ONE_SHOT)
	return manoeuvre


func _follow_turn() -> void:
	pose = manoeuvre.flat_pose
	drive.speed = manoeuvre.speed
	drive.heading = pose.basis.get_euler().y
	drive.slide = 0.0
	drive.steer = manoeuvre.steer
	wheel_angle = manoeuvre.wheel_angle


func _turn_ended(ok: bool, why: String) -> void:
	# The listener can place the car or start another turn before step() returns.
	if manoeuvre != null:
		_follow_turn()
		manoeuvre = null
	manoeuvre_finished.emit(ok, why)


func _manoeuvre_opts(opts: Dictionary) -> Dictionary:
	var cfg := opts.duplicate()
	if not cfg.has("free"):
		cfg["free"] = func(p: Transform3D) -> bool:
			if not ground.body_clear(p, _half): return false
			if traffic != null:
				for parked_car in traffic.parked:
					if parked_car is Dictionary and parked_car.has("pose") and parked_car.has("half"):
						if Contact.overlap(p, parked_car.pose, _half + Vector2(0.08, 0.12), parked_car.half).depth > 0.0:
							return false
			return true
	if not cfg.has("blocked") and traffic != null:
		cfg["blocked"] = func(p: Transform3D) -> bool:
			return not traffic.touched(p, _half + Vector2(0.15, 0.25)).is_empty()
	if not cfg.has("stand"):
		cfg["stand"] = func(p: Transform3D) -> Transform3D:
			return Underfoot.stand(ground, p, kind)
	return cfg


func _clear_manoeuvre(why := "") -> void:
	if _once_still.is_valid():
		_once_still = Callable()
		if why != "": manoeuvre_finished.emit(false, why)
	if manoeuvre == null: return
	var m := manoeuvre
	manoeuvre = null
	if why != "" and m.active():
		m.cancel(why)


func parking_state() -> String:
	return _park_state


func parking_stop() -> Dictionary:
	return _park_stop


func last_lateral_stats() -> Dictionary:
	return _park_stats.duplicate()


## Plans and starts a smooth pull-in to an explicit stop Dictionary or a target Vector3 point.
## Returns `{ok: true, stop: ...}` or `{ok: false, reason: ...}`. Never leaves the car stopped in a busy lane.
func pull_in(target, opts := {}) -> Dictionary:
	if traffic == null or traffic.net == null or ground == null:
		return {"ok": false, "reason": "no_network"}
	var info := opts.duplicate()
	if not me.is_empty() and not me.has("gone") and not me.loose:
		info["from_lane"] = me.lane
		info["from_s"] = me.s
	else:
		var near := traffic.net.nearest(Underfoot.set_down(ground, pose.origin), -pose.basis.z, 25.0)
		if not near.is_empty():
			info["from_lane"] = int(near.lane)
			info["from_s"] = float(near.s)
	info["heading"] = -pose.basis.z
	var stop: Dictionary
	if target is Dictionary:
		stop = Parking.validate(target, traffic.net, ground, traffic, _half, info)
	elif target is Vector3:
		if info.has("radii") or info.has("max_bay_distance") or bool(info.get("progressive", false)):
			stop = Parking.turnout_progressive(traffic.net, ground, traffic, kind, _half, target, info)
		else:
			stop = Parking.turnout(traffic.net, ground, traffic, kind, _half, target, info)
	else:
		return {"ok": false, "reason": "invalid_target"}
	if not stop.get("ok", false):
		return stop
	var continue_to: Vector3 = opts.get("continue_to", goal)
	var already_on_lane: bool = not me.is_empty() and not me.has("gone") and me.loose.is_empty()
	if already_on_lane:
		var saved_to = me.get("to", -1)
		var saved_to_s = me.get("to_s", 0.0)
		me.to = stop.lane
		me.to_s = minf(traffic.net.length(stop.lane) - _half.y - 0.4, stop.bay_s + 2.0)
		if not _finds():
			me.to = saved_to
			me.to_s = saved_to_s
			_finds()
			return {"ok": false, "reason": "no_route"}
	elif not go(traffic.net.point(stop.lane, stop.bay_s)):
		return {"ok": false, "reason": "no_route"}
	else:
		me.to = stop.lane
		me.to_s = minf(traffic.net.length(stop.lane) - _half.y - 0.4, stop.bay_s + 2.0)
		_finds()
	_park_stop = stop
	_park_next_goal = continue_to
	_park_state = "approach"
	_park_t = 0.0
	_park_vel = velocity()
	_park_prev_lat_a = 0.0
	_park_prev_v = _park_vel
	_park_stats = {"max_lat_accel": 0.0, "max_lat_jerk": 0.0, "pull_time": 0.0, "join_time": 0.0}
	return {"ok": true, "stop": stop}


## Signals, waits for a safe gap in traffic, smoothly rejoins the lane, and continues to `to` (or previous goal).
func rejoin(to := Vector3.INF) -> bool:
	if _park_state == "" or _park_stop.is_empty():
		return false
	if to.is_finite():
		_park_next_goal = to
	if _park_state == "approach":
		return cancel_pull_in(_park_next_goal)
	if _park_state in ["wait_gap", "rejoin"]:
		return true
	_park_state = "wait_gap"
	_park_t = 0.0
	_park_vel = Vector3.ZERO
	_park_prev_lat_a = 0.0
	_park_prev_v = Vector3.ZERO
	drive.stop(pose.basis.get_euler().y)
	return true


## Refuses or aborts a pull-in while staying in assisted driving towards `resume_to` (or previous goal).
func cancel_pull_in(resume_to := Vector3.INF) -> bool:
	if _park_state == "":
		return false
	var target: Vector3 = resume_to if resume_to.is_finite() else _park_next_goal
	if _park_state == "approach":
		_clear_parking()
		if target.is_finite():
			return go(target)
		return true
	return rejoin(target)


func _clear_parking() -> void:
	_park_state = ""
	_park_stop = {}
	_park_spline = {}
	_park_t = 0.0
	_park_dur = 0.0
	_park_vel = Vector3.ZERO
	_park_prev_lat_a = 0.0
	_park_prev_v = Vector3.ZERO


func _dist_to_park_leave() -> float:
	if me.is_empty() or _park_stop.is_empty():
		return INF
	if me.lane == _park_stop.lane:
		return maxf(0.0, float(_park_stop.leave_s) - float(me.s))
	var d: float = traffic.net.length(me.lane) - float(me.s)
	for id in me.plan:
		if id == _park_stop.lane:
			return d + float(_park_stop.leave_s)
		d += traffic.net.length(id)
		if d > 120.0 + me.v * me.v / (2.0 * Traffic.Network.EASE):
			return INF
	return INF


## The lanes go(to) would choose from here and how far into the last to stop. Never starts the car.
func route_to(to: Vector3) -> Dictionary:
	if not to.is_finite(): return {}
	var trial := {"kind": kind, "loose": {"pose": pose, "tries": 0}}
	for end in _ends(to):
		trial.to = end.lane
		trial.to_s = end.s
		var path := traffic._way_for(trial)
		if not path.is_empty(): return {"path": path, "stop": end.s}
	return {}


## Self-driving to the lane nearest to a point. False if no lane leads there.
func go(to: Vector3) -> bool:
	release()
	var ends := _ends(to)
	if ends.is_empty(): return false
	goal = to
	me = traffic.add_loose(kind, pose, maxf(drive.speed, 0.0), ends[0].lane, ends[0].s)
	if worn.has("power"): me.drive_limit = worn
	_hold()
	# Whether any lane near it leads there is known at once.
	if not _aim(ends):
		release()
		return false
	# A moving car can be on its route already. Starting the way back
	# from a parking spot here would brake it nearly to rest.
	traffic.join_moving(me)
	_calm()
	_rescues = 0
	return true


## Somebody gets in: a car that is dead says so again.
func entered() -> void: _dead = 0.0


func release() -> void:
	if me: traffic.remove(me)
	me = {}
	_clear_parking()
	_clear_manoeuvre("cancelled")


func _on_ground() -> Transform3D:
	var at := pose
	at.origin = Underfoot.set_down(ground, at.origin)
	return at


## What the traffic must know of it.
func seen() -> Array:
	if not me.is_empty() and not me.has("gone"):
		return []
	var out: Array = [{"pose": _on_ground(), "half": _half, "velocity": velocity()}]
	# After blinking patiently at the kerb, advertise a gentle nose-out merge intent near the lane edge
	# so approaching traffic yields and opens a gap instead of stranding the car forever.
	if _park_state == "wait_gap" and gap_courtesy_after > 0.0 and _park_t >= gap_courtesy_after and not _park_stop.is_empty() and traffic != null and traffic.net != null:
		var lane := int(_park_stop.lane)
		var bay_s := float(_park_stop.bay_s)
		var off := float(_park_stop.offset)
		var intent_pose := Parking.pose_at_offset(traffic.net, lane, minf(traffic.net.length(lane), bay_s + 2.5), off * 0.25)
		intent_pose.origin = Underfoot.set_down(ground, intent_pose.origin)
		if traffic.touched(intent_pose, _half + Vector2(0.15, 1.2)).is_empty():
			out.append({"pose": intent_pose, "half": Vector2(_half.x * 0.8, _half.y), "velocity": Vector3.ZERO})
	if manoeuvre != null and manoeuvre.active():
		for ahead in manoeuvre.corridor(4.5, 1.5):
			out.append({"pose": ahead, "half": _half, "velocity": Vector3.ZERO})
	return out


func step(dt: float, pedal := 0.0, wheel := 0.0, hand := false, wet := 0.0) -> void:
	if dt <= 0.0: return
	if me and me.has("gone"): me = {}
	_struck += dt
	_clock += dt
	if worn.is_empty() or not worn.dead: _dead = 0.0
	if worn:
		if worn.dead:
			# It rolls out, and somebody has to help.
			if me or _park_state != "" or pedal != 0.0 or _dead > 0.0: _dead += dt
			if driving_itself() or me: release()
			pedal = 0.0
			if _dead > HELD + 1.0 and _dead < TOLD:
				_dead = TOLD
				stuck.emit()
		# Damage reduces propulsion in either gear, never pedal braking.
		if pedal * drive.speed >= 0. and worn.has("power"): pedal *= worn.power
		wheel = clampf(wheel + worn.pull * clampf(absf(drive.speed) * 0.2, 0.0, 1.0), -1.0, 1.0) if not driving_itself() else wheel
		drive.speed = move_toward(drive.speed, 0.0, worn.drag * dt)
	if _park_state != "":
		if pedal != 0.0 or wheel != 0.0 or hand:
			var keep_v := velocity()
			var was_park := _park_state
			release()
			_take_velocity(keep_v)
			if hand or pedal < -0.05:
				cruise_hold = false
			_calm()
			if was_park != "parked":
				pull_in_aborted.emit("player")
		else:
			_step_parking(dt)
			return
	if _once_still.is_valid():
		if pedal != 0.0 or wheel != 0.0 or hand:
			release()
			_calm()
		elif absf(drive.speed) > STILL: pedal = -signf(drive.speed)
		else:
			var what := _once_still
			_once_still = Callable()
			what.call()
			return
	if manoeuvre != null:
		if pedal != 0.0 or wheel != 0.0 or hand:
			release()
			_calm()
		else:
			var turn := manoeuvre
			turn.step(dt, traffic.patience if traffic != null else 0)
			if manoeuvre == turn: _follow_turn()
			return
	if me:
		if pedal == 0.0 and wheel == 0.0 and not hand:
			_ride_along(dt)
			return
		release()
		if hand or pedal < -0.05:
			cruise_hold = false
		_calm()
	if cruise_hold and cruise > 0.0:
		if hand or pedal < -0.05:
			cruise_hold = false
			cruise_changed.emit(cruise, false)
		elif absf(pedal) <= 0.01:
			pedal = pedal_for(cruise)
	var next := _skid(dt, pedal, hand, wet) if hard and drive.skidding else drive.step(pose, pedal, wheel, hand, dt, wet, worn.get("top", INF))
	if hard: next = _collide(next, dt)
	if (not hard and not _make_way(next)) or not ground.body_clear(next, _half):
		drive.skidding = false
		drive.spin = 0.0
		next = _past(next, dt)
	else: _rubs = false
	pose = next
	wheel_angle = drive.wheel_angle
	_watch(dt, pedal != 0.0, HELD)


func _ride_along(dt: float) -> void:
	var was := pose
	pose = Traffic.flat(traffic.pose(me))
	if worn: me.v = minf(me.v, worn.top)
	if worn.has("power"): me.drive_limit = worn
	else: me.erase("drive_limit")
	drive.speed = me.v
	drive.heading = pose.basis.get_euler().y
	drive.slide = 0.0
	drive.steer = 0.0
	var turned := angle_difference(was.basis.get_euler().y, drive.heading)
	var went := (pose.origin - was.origin).length()
	if went > 0.001: wheel_angle = lerpf(wheel_angle, atan(clampf(turned / went, -0.25, 0.25) * drive.car.axle) * (1.0 if went * me.v >= 0.0 else -1.0), 1.0 - exp(-10.0 * dt))
	if me.loose:
		_watch(dt, true, queued)
		return
	# Somebody may be standing where it wanted to stop.
	_waits = _waits + dt if me.lane == me.to and me.v < 0.05 else 0.0
	if _waits > 0.0 and me.to_s - me.s < (2.5 if _waits < 6.0 else 8.0):
		release()
		drive.stop()
		# It has come to where it was sent. The held speed is for a hand on the wheel, not for nobody.
		cruise_hold = false
		arrived.emit()
		return
	_watch(dt, true, queued)


func _step_parking(dt: float) -> void:
	var net := traffic.net
	match _park_state:
		"approach":
			if me.is_empty() or me.has("gone"):
				var next_g := _park_next_goal
				_clear_parking()
				pull_in_aborted.emit("lost_lane")
				if next_g.is_finite(): go(next_g)
				return
			# Slow down for leave_s from as far as it takes to do so gently. Asked late, it brakes as hard as it can.
			var dist := _dist_to_park_leave()
			if dist < INF:
				var want_v := sqrt(Parking.MAX_ENTRY_SPEED * Parking.MAX_ENTRY_SPEED + 2.0 * Traffic.Network.EASE * dist)
				me.v = minf(me.v, maxf(want_v, me.v - Traffic.HARD * dt))
			_ride_along(dt)
			if me.is_empty():
				return
			if not me.loose and me.lane == _park_stop.lane and me.s >= float(_park_stop.leave_s) - 0.5:
				# Re-check clearance right before leaving the lane.
				var fast: bool = me.v > Parking.MAX_ENTRY_SPEED + 3.0
				if fast or not Parking.bay_clear(net, ground, traffic, _park_stop.bay, _half, int(_park_stop.lane), float(_park_stop.bay_s), bool(_park_stop.clear_of_lane), me):
					# If the bay became blocked while approaching, try an alternate clear bay further along the same lane before aborting.
					if not fast:
						var alt_pt := net.point(int(_park_stop.lane), minf(net.length(int(_park_stop.lane)) - _half.y - 6.0, float(_park_stop.bay_s) + 18.0))
						var alt := Parking.turnout(net, ground, traffic, kind, _half, alt_pt, {
							"from_lane": me.lane, "from_s": me.s, "heading": -pose.basis.z, "search_radius": 32.0,
							"allow_kerb_fallback": false,
						})
						if alt.get("ok", false) and int(alt.lane) == int(_park_stop.lane) and float(alt.leave_s) > float(me.s) + 1.0:
							_park_stop = alt
							me.to = alt.lane
							me.to_s = minf(net.length(alt.lane) - _half.y - 0.4, float(alt.bay_s) + 2.0)
							_finds()
							return
					var next_g := _park_next_goal
					_clear_parking()
					pull_in_aborted.emit("too_fast" if fast else "blocked")
					if next_g.is_finite(): go(next_g)
					return
				var proj := net.project(int(_park_stop.lane), Underfoot.set_down(ground, pose.origin))
				_park_s0 = clampf(float(proj.s), 0.0, float(_park_stop.bay_s) - 2.0)
				_park_off0 = float(proj.off)
				_park_spline = Parking.build_spline(net, int(_park_stop.lane), int(_park_stop.join_lane), _park_s0, float(_park_stop.bay_s))
				var s0_sample := Parking.sample_spline(net, _park_spline, _park_s0, _park_off0)
				_park_anchor = Vector3(pose.origin.x, 0.0, pose.origin.z) - s0_sample.pos
				_park_prev_local = s0_sample.local + _park_anchor
				var shift := float(_park_stop.offset) - _park_off0
				var v_now := maxf(absf(drive.speed), 3.0)
				var s_dist := maxf(4.0, float(_park_stop.bay_s) - _park_s0)
				_park_dur = maxf(Parking.transition_time(shift, Parking.MIN_PULL_TIME), 2.0 * s_dist / maxf(v_now, 3.0))
				_park_t = 0.0
				_park_vel = Drive.forward(drive.heading) * drive.speed
				_park_prev_v = _park_vel
				_park_prev_lat_a = 0.0
				traffic.remove(me)
				me = {}
				_park_state = "pull_off"
		"pull_off":
			_park_t = minf(_park_t + dt, _park_dur)
			var u := _park_t / maxf(_park_dur, 0.001)
			var s_now := lerpf(_park_s0, float(_park_stop.bay_s), Parking.decel_progress(u))
			var off_now := lerpf(_park_off0, float(_park_stop.offset), Parking.smooth7(u))
			var sample := Parking.sample_spline(net, _park_spline, s_now, off_now)
			var anchor_now := _park_anchor * (1.0 - Parking.smooth7(u))
			_apply_park_pose(sample.pos + anchor_now, sample.local + anchor_now, sample.way, sample.right, dt, u)
			if _park_t >= _park_dur:
				pose = Transform3D(Basis.looking_at(sample.way), sample.pos)
				drive.stop(pose.basis.get_euler().y)
				wheel_angle = 0.0
				_park_vel = Vector3.ZERO
				_park_stats.pull_time = _park_dur
				_park_state = "parked"
				pulled_in.emit(_park_stop.duplicate(true))
		"parked":
			drive.speed = 0.0
			_park_vel = Vector3.ZERO
			wheel_angle = move_toward(wheel_angle, 0.0, dt * 1.5)
		"wait_gap":
			_park_t += dt
			drive.speed = 0.0
			_park_vel = Vector3.ZERO
			if _park_t >= Parking.SIGNAL_HOLD and Parking.gap_clear(net, traffic, _park_stop, _half):
				_park_s0 = float(_park_stop.bay_s)
				_park_off0 = float(_park_stop.offset)
				_park_spline = Parking.build_spline(net, int(_park_stop.lane), int(_park_stop.join_lane), _park_s0, _park_s0 + float(_park_stop.join_len))
				var j0_sample := Parking.sample_spline(net, _park_spline, _park_s0, _park_off0)
				_park_anchor = Vector3(pose.origin.x, 0.0, pose.origin.z) - j0_sample.pos
				_park_prev_local = j0_sample.local + _park_anchor
				_park_dur = Parking.transition_time(-_park_off0, Parking.MIN_JOIN_TIME)
				_park_t = 0.0
				_park_vel = Vector3.ZERO
				_park_prev_v = Vector3.ZERO
				_park_prev_lat_a = 0.0
				_park_state = "rejoin"
			elif gap_wait_max > 0.0 and _park_t >= gap_wait_max:
				# Continuous traffic with no gap: return cleanly to parked rather than waiting forever.
				_park_t = 0.0
				_park_state = "parked"
				pull_in_aborted.emit("no_gap")
		"rejoin":
			_park_t = minf(_park_t + dt, _park_dur)
			var u := _park_t / maxf(_park_dur, 0.001)
			var target_s := float(_park_stop.bay_s) + float(_park_stop.join_len)
			var s_now := lerpf(_park_s0, target_s, Parking.accel_progress(u))
			var off_now := lerpf(_park_off0, 0.0, Parking.smooth7(u))
			var sample := Parking.sample_spline(net, _park_spline, s_now, off_now)
			var anchor_now := _park_anchor * (1.0 - Parking.smooth7(u))
			_apply_park_pose(sample.pos + anchor_now, sample.local + anchor_now, sample.way, sample.right, dt, u)
			if _park_t >= _park_dur:
				var end_v := absf(drive.speed)
				var next_g := _park_next_goal
				_park_stats.join_time = _park_dur
				_clear_parking()
				drive.speed = end_v
				if next_g.is_finite():
					var joined := traffic.add(kind, int(sample.lane), float(sample.s))
					if not joined.is_empty():
						me = joined
						_hold()
						me.v = end_v
						goal = next_g
						if not _aim():
							release()
							go(next_g)
					else:
						go(next_g)
				rejoined.emit()


func _apply_park_pose(next_pos: Vector3, next_local: Vector3, road_way: Vector3, road_right: Vector3, dt: float, u: float) -> void:
	var disp := next_local - _park_prev_local
	_park_prev_local = next_local
	var vel := disp / maxf(dt, 1e-4)
	var spd := vel.length()
	if _park_t <= dt * 1.5:
		_park_prev_v = vel
		_park_prev_lat_a = 0.0
	else:
		var acc := (vel - _park_prev_v) / maxf(dt, 1e-4)
		var lat_a := acc.dot(road_right)
		if u > 0.05 and u < 0.95:
			var lat_j := absf(lat_a - _park_prev_lat_a) / maxf(dt, 1e-4)
			_park_stats.max_lat_accel = maxf(_park_stats.max_lat_accel, absf(lat_a))
			_park_stats.max_lat_jerk = maxf(_park_stats.max_lat_jerk, lat_j)
		_park_prev_lat_a = lat_a
		_park_prev_v = vel
	_park_vel = vel
	var was_yaw := pose.basis.get_euler().y
	var face := road_way
	if spd > 0.35:
		var move_dir := vel / spd
		var blend := smoothstep(0.35, 1.5, spd)
		face = road_way.lerp(move_dir, blend).normalized()
	var next_pose := Transform3D(Basis.looking_at(face), next_pos)
	pose = next_pose
	drive.speed = spd
	drive.heading = pose.basis.get_euler().y
	drive.slide = 0.0
	drive.steer = 0.0
	var turned := angle_difference(was_yaw, drive.heading)
	if disp.length() > 0.001:
		var target_w := atan(clampf(turned / disp.length(), -0.25, 0.25) * drive.car.axle)
		wheel_angle = lerpf(wheel_angle, target_w, 1.0 - exp(-10.0 * dt))


## Apply an external change in velocity in world space and a yaw kick.
func shunt(delta_velocity: Vector3, delta_spin: float) -> void:
	# Parking carries its own velocity until release clears the manoeuvre.
	var v := velocity() + delta_velocity * Vector3(1, 0, 1)
	if me or _park_state != "" or manoeuvring(): release()
	drive.spin += delta_spin
	drive.skidding = hard
	_take_velocity(v)


func _take_velocity(v: Vector3) -> void:
	var gear := 1.0 if v.dot(-pose.basis.z) >= 0.0 else -1.0
	drive.speed = gear * v.length()
	drive.heading = atan2(-v.x * gear, -v.z * gear) if absf(drive.speed) > 0.001 else pose.basis.get_euler().y


# Keep drift independent of chassis heading until the tyres have caught up.
func _skid(dt: float, pedal: float, hand: bool, wet: float) -> Transform3D:
	var braking := hand or pedal * drive.speed < 0.0
	var drag := 7.0 if braking else (2.1 if pedal == 0.0 else 0.2)
	var slide := Contact.scrub(pose, velocity(), drive.spin, kind.axles, _half, dt, drag, 1.0 - wet * 0.24)
	drive.spin = slide.spin
	_take_velocity(slide.velocity)
	if absf(drive.spin) < 0.025 and absf(pose.basis.x.dot(slide.velocity)) < 0.04:
		drive.spin = 0.0
		drive.skidding = false
	return Contact.advance(pose, slide.velocity, drive.spin, dt)


func _collide(next: Transform3D, dt: float) -> Transform3D:
	var first := {}
	var target := {}
	var going := Vector3.ZERO
	var spin := 0.0
	var other := Vector2.ZERO
	for v in traffic.vehicles:
		if v.away or v.loose.has("flying"): continue
		var body := Traffic.flat(traffic.pose(v))
		var half := Traffic._half(v)
		var speed: Vector3 = v.loose.velocity if v.loose else -body.basis.z * v.v
		var reach := _half.length() + half.length() + speed.length() * dt
		if next.origin.distance_squared_to(body.origin) > reach * reach: continue
		var rate: float = v.loose.spin if v.loose else 0.0
		var hit := Contact.meet(pose, next, _half, body, Contact.advance(body, speed, rate, dt), half)
		if not hit or first and first.fraction <= hit.fraction: continue
		first = hit
		target = v
		going = speed
		spin = rate
		other = half
	if not first: return next
	var mass: float = drive.car.mass
	var weight: float = target.kind.get("mass", mass * 0.85 * target.kind.width / kind.width)
	var incoming := velocity()
	var result := Contact.exchange(first, incoming, drive.spin, mass, _half, going, spin, weight, other, BACK)
	if not result: return next
	# Time before contact has already been integrated for both vehicles.
	var left: float = dt * (1.0 - first.fraction)
	traffic.struck_car(target, first.b, result.vb, result.wb, left, weight)
	drive.skidding = true
	drive.spin = result.wa
	_take_velocity(result.va)
	var again: bool = _clock - _met.get(target.id, -INF) < AFTER
	_met[target.id] = _clock
	if not again and result.closing > 0.6:
		bumped.emit(result.closing, first.n)
		crashed.emit({"from": first.a, "other": first.b, "at": first.at + 0.5 * Vector3.UP,
			"normal": -first.n, "way": incoming.normalized() if incoming.length() > 0.1 else first.n,
			"closing": result.closing, "energy": result.energy, "wide": first.wide,
			"id": target.id, "vehicle": target, "velocity": going, "kick": result.kick_a, "other_kick": result.kick_b})
	return Contact.advance(first.a, result.va, result.wa, left)


# Whoever is in the way goes out of it. False if somebody is pinned.
func _make_way(next: Transform3D) -> bool:
	var still := {}
	for v in traffic.touched(next, _half):
		var body := Traffic.flat(traffic.pose(v))
		var other := Vector2(v.kind.width, v.kind.length) * 0.5
		var touch := Contact.overlap(next, body, _half, other)
		# Coming out of a touch is always allowed.
		if touch.depth <= Contact.overlap(pose, body, _half, other).depth: continue
		var way := Drive.forward(drive.heading)
		var heads := signf(drive.speed)
		var going: Vector3 = v.loose.velocity if v.loose else -body.basis.z * v.v
		var mass: float = drive.car.mass
		var blow := Contact.impact(next, way, drive.speed, mass, body, going, mass * 0.85 * v.kind.width / kind.width, touch.normal)
		var weight: float = mass * 0.85 * v.kind.width / kind.width
		if not traffic.shove(v, next, _half, way * signf(drive.speed), absf(drive.speed), blow): return false
		still[v.id] = true
		# Only the first blow costs speed. Pushing on is a steady drag.
		if _hit.has(v.id): drive.speed *= 0.99
		else:
			drive.speed = blow.speed
			bumped.emit(blow.closing, touch.normal)
			var lands := _touching(next, _half, body, other)
			# Both give way alike, so each keeps half.
			var mine := mass * _bears(next, lands.at, touch.normal)
			var theirs := weight * _bears(body, lands.at, touch.normal)
			crashed.emit({"from": next, "other": body, "at": lands.at, "normal": -touch.normal, "way": way * heads, "closing": blow.closing, "energy": 0.25 * mine * theirs / (mine + theirs) * blow.closing * blow.closing * (1.0 - BACK * BACK), "wide": lands.wide,
				"id": v.id, "vehicle": v, "velocity": going})
	_hit = still
	return true


# Along, round or off what it has met.
func _past(next: Transform3D, dt: float) -> Transform3D:
	var yaw := pose.basis.get_euler().y
	var aim := yaw
	var at := Underfoot.set_down(ground, pose.origin)
	var near := traffic.net.nearest(at, -pose.basis.z, 14.0)
	if near:
		var way := traffic.net.way(near.lane, near.s)
		aim = atan2(-way.x, -way.z)
	var rubs := _rubs
	var came := absf(drive.speed)
	_rubs = true
	var past := Contact.brush(pose, next.origin - pose.origin, aim, dt, func(p): return ground.body_clear(p, _half) and traffic.touched(p, _half).is_empty())
	if not rubs and came > 1.0: next = _into(next, came)
	if _bounced:
		_bounced = false
		return next
	if past.is_empty():
		drive.stop(yaw)
		return pose
	if not rubs and past.bend > 0.5 and absf(drive.speed) > 1.0: bumped.emit(absf(drive.speed) * sin(past.bend) * 0.5, -pose.basis.z * signf(drive.speed))
	# What it meets square takes its speed at once. Rubbing along takes it little by little, and it would be round a trunk before that has slowed it.
	if not rubs: _blunt = false
	if not _blunt and past.bend > SQUARE:
		_blunt = true
		drive.speed *= cos(past.bend)
	drive.speed *= past.share
	drive.heading = past.pose.basis.get_euler().y
	drive.slide = 0.0
	return past.pose


# What a wall does to it. Returns how far it gets: up to the wall.
var _bounced := false
func _into(next: Transform3D, came: float) -> Transform3D:
	var motion := next.origin - pose.origin
	if motion.length() < 1e-4: return pose
	var way := motion.normalized()
	# As near as it gets.
	var least := 0.0
	var most := 1.0
	for i in 5:
		var mid := (least + most) * 0.5
		if ground.body_clear(Transform3D(pose.basis, pose.origin + motion * mid), _half): least = mid
		else: most = mid
	var at := Transform3D(pose.basis, pose.origin + motion * least)
	# How square it stands to the wall: the least turn from its way that is open for a good step.
	var bend := PI * 0.5
	var line := Vector3.ZERO
	for turn: float in [0.12, 0.27, 0.46, 0.69, 0.92, 1.2, 1.4]:
		for side in [1.0, -1.0]:
			var off := way.rotated(Vector3.UP, side * turn)
			if line == Vector3.ZERO and ground.body_clear(Transform3D(at.basis, at.origin + off * STRIDE), _half):
				bend = turn
				line = off
		if line != Vector3.ZERO: break
	var into := came * sin(bend)
	if into < 1.0: return pose
	var normal := -way
	if bend < 1.2: normal = -(way - line * way.dot(line)).normalized()
	# Which half of its front it met.
	var further := Transform3D(pose.basis, pose.origin + motion * minf(least + 0.35 / maxf(motion.length(), 0.01), 1.0 + 0.35 / maxf(motion.length(), 0.01)))
	var side := at.basis.x * _half.x * 0.5
	var half := Vector2(_half.x * 0.5, _half.y)
	var left: bool = not ground.body_clear(Transform3D(at.basis, further.origin - side), half)
	var right: bool = not ground.body_clear(Transform3D(at.basis, further.origin + side), half)
	var off := Vector3.ZERO if left == right else side if right else -side
	var place := at.origin + way * _half.y + off
	if normal.dot(way) > -0.94:
		# Askew it is the corner that goes in, whichever is nearest to the wall.
		var ahead := signf(way.dot(-at.basis.z))
		place = at.origin - at.basis.z * _half.y * ahead + at.basis.x * _half.x * (1.0 if at.basis.x.dot(normal) < 0.0 else -1.0)
	if _struck < APART: return pose
	_struck = 0.0
	var what := {"from": at, "at": place + Vector3.UP * 0.5, "mass": drive.car.mass, "half": _half.x, "normal": normal, "way": way, "closing": into, "energy": 0.5 * drive.car.mass * _bears(at, place, normal) * into * into * (1.0 - BACK * BACK), "wide": INF if left == right else half.x}
	var keeps: float = wall_gives.call(what) if wall_gives.is_valid() else -1.0
	if keeps >= 0.0:
		# What the wall takes the metal does not.
		what.energy *= OF_WALL
		what.broke = true
	crashed.emit(what)
	if keeps >= 0.0:
		drive.speed *= keeps
		_bounced = true
		return at
	if not hard: return pose
	_bounced = bend >= 1.2
	drive.speed = (-BACK * into if _bounced else came * cos(bend)) * signf(drive.speed)
	return at if _bounced else pose


# Share of a car's mass that stands behind a blow which does not go through its middle: the rest turns it. Its weight lies about 1.3 m from its middle. From memory, for cars of 1.5 to 2 t.
static func _bears(car: Transform3D, at: Vector3, normal: Vector3) -> float:
	var arm := at - car.origin
	var off := arm.x * normal.z - arm.z * normal.x
	return 1.69 / (1.69 + off * off)


# The middle of where two cars touch and half the width of it, from this one.
static func _touching(a: Transform3D, half: Vector2, b: Transform3D, other: Vector2) -> Dictionary:
	var to := a.affine_inverse()
	var least := Vector2.ONE * INF
	var most := -least
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var p := to * (b * Vector3(x * other.x, 0, z * other.y))
			least = least.min(Vector2(p.x, p.z))
			most = most.max(Vector2(p.x, p.z))
	least = least.clamp(-half, half)
	most = most.clamp(-half, half)
	var middle := (least + most) * 0.5
	return {"at": a * Vector3(middle.x, 0.5, middle.y), "wide": maxf(minf(most.x - least.x, most.y - least.y) if absf(middle.x) > half.x * 0.98 else most.x - least.x, 0.3) * 0.5}


func _calm() -> void:
	_dead = 0.0
	_still = 0.0
	_anchor = Vector3.INF
	_told = false


func _watch(dt: float, wants: bool, patience: float) -> void:
	if _anchor.distance_to(pose.origin) > 1.2 or not wants:
		_anchor = pose.origin
		_still = 0.0
		_told = false
		return
	_still += dt
	if _still > patience and not _told:
		_told = true
		stuck.emit()


func _lost(v: Dictionary) -> void:
	if me and is_same(v, me) and not _told:
		_told = true
		stuck.emit()


## Onto the nearest free place in a lane that goes its way. Do it while nobody sees, for others may have to vanish. With `to` onto one that
## leads there, and off: for when go() said that no lane near it does.
func rescue(to := Vector3.INF) -> void:
	var live := not me.is_empty() and not me.has("gone")
	var was_parking := not _park_state.is_empty()
	var requested := to.is_finite()
	if not requested and was_parking:
		to = _park_next_goal if _park_next_goal.is_finite() else (goal if live and goal.is_finite() else Vector3.INF)
	elif not requested and live:
		to = goal
	var asks := {"kind": kind}
	if requested:
		var ends := _ends(to)
		if ends: asks.merge({"to": ends[0].lane, "to_s": ends[0].s})
	elif live and me.has("to") and me.has("to_s"):
		asks.merge({"to": me.to, "to_s": me.to_s})
	var tries := _rescues + 1
	if was_parking:
		_clear_parking()
	release()
	var net := traffic.net
	var at := pose.origin
	# Twice it may try again from where it stands. After that it is set down where it wanted to go, or it could go on for ever.
	if to != Vector3.INF and tries > 2: at = to
	else: at = Underfoot.set_down(ground, at)
	var places := []
	for id in net.lanes.size():
		if net.is_turn(id) or not traffic.fits(id, kind): continue
		var s := _half.y + 0.5
		while s < net.length(id) - _half.y and traffic._leads(asks, id, s):
			var p := net.point(id, s)
			places.append([p.distance_to(at) + 8.0 * (1.0 + pose.basis.z.dot(net.way(id, s))), id, s])
			s += 7.0
	places.sort()
	for pass_ in 3:
		for place_ in places:
			var there := Traffic.flat(Transform3D(Basis.looking_at(net.way(place_[1], place_[2])), net.point(place_[1], place_[2])))
			if not ground.body_clear(there, _half): continue
			var room := _half + (Vector2(0, 5) if pass_ == 0 else Vector2.ZERO)
			var others := traffic.touched(there, room)
			if pass_ < 2 and others: continue
			for v in others: traffic.send_off(v)
			place(there.origin, there.basis.get_euler().y)
			if to != Vector3.INF:
				go(to)
				_rescues = tries
			return


## The pose to draw: on the ground, tilted by slopes, and eased over kerbs.
func stand(dt: float) -> Transform3D:
	# Left behind where nobody knows the ground now, it stands as it stood.
	if not Underfoot.knows(ground, pose.origin.x, pose.origin.z):
		var high := Underfoot.elsewhere(ground, pose.origin.x, pose.origin.z)
		_drawn = Transform3D(_drawn.basis, Vector3(pose.origin.x, _drawn.origin.y if is_nan(high) else high, pose.origin.z))
		return _drawn
	var now: Transform3D = Underfoot.stand(ground, pose, kind)
	var share := 1.0 if _fresh else 1.0 - exp(-18.0 * dt)
	_fresh = false
	var up := _drawn.basis.y.lerp(now.basis.y, share).normalized()
	var y := lerpf(_drawn.origin.y, now.origin.y, share)
	var right := (-now.basis.z).cross(up).normalized()
	_drawn = Transform3D(Basis(right, up, right.cross(up)), Vector3(now.origin.x, y, now.origin.z))
	return _drawn
