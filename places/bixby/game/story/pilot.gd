extends RefCounted
## The whole trip by itself: walks, opens doors, orders, sits, eats, gets in, drives, parks, looks round, takes the pictures, checks in and goes up to the
## room. It does nothing that a player could not do, through the same act() and the same feet, and whoever moves gets everything back at once.
##
##   pilot.toggle()                                # G
##   var go := pilot.step(dt, wish != Vector2.ZERO)     # once a frame; {} or {"way": direction, "pace": metres a second} for the feet

const Footpath := preload("res://addons/anka_world/walking/footpath.gd")
const Words := preload("res://story/words.gd")
const PACE := 1.45
## How long it takes in a view before it drives on, in seconds.
const LINGERS := 9.0
## It begins to look for a place to park this far from a stop, along the road. Earlier than any stop is stamped.
const PARKS_FROM := 330.0

var on := false
## The window arm is wanted, as if its key were held.
var arm := false
var _game
var _wait := 0.0
var _told := ""
var _tries := 0
var _still := 0.0
var _busy_with := ""
var _last := Vector3.INF
var _lingered := {}
var _parked_for := ""
var _errand := {}
var _arm_for := 0.0
var _ate := ""
var _turn := 0.0
var _drove := 0.0
var _stood := 0.0
## The stop that it drives past on its own side without a bay there, and how near it has come.
var _passes := ""
var _nearest := INF


func setup(game) -> void: _game = game


func toggle() -> void:
	if on: stop()
	else: start()


func start() -> void:
	if on: return
	on = true
	_wait = 0.4
	_told = ""
	_tries = 0
	_still = 0.0
	_game.journey.line.did("autopilot")
	_say("on", {}, 3.5)


## `quietly` where the game says something itself.
func stop(quietly := false) -> void:
	if not on: return
	on = false
	arm = false
	_errand = {}
	_game.wayside.errand = {}
	if _game.state() == "car" and _game.ride.driver.driving_itself():
		_game._resume_at = Vector3.INF
		_game._road_on = false
		_game._clear_auto_service()
		_game.ride.driver.release()
	if not quietly: _say("off", {}, 2.5)


func _say(id: String, with := {}, secs := 4.0) -> void:
	_told = id
	_game.hud.say(Words.line("auto." + id, with), secs)


# Once for each thing, not in every frame.
func _tell(id: String, with := {}) -> void:
	if _told != id: _say(id, with)


func step(dt: float, touched: bool) -> Dictionary:
	if not on: return {}
	if touched:
		stop()
		return {}
	if _game.card_open():
		if _game.journey.end_card_open: stop(true)
		return {}
	if _game.hud.curtain.busy or _game._travelling or _game._crossing != "" or _game.hud.stops_open() or _game.counter.open(): return {}
	_arm_for = maxf(0.0, _arm_for - dt)
	arm = _arm_for > 0.0
	_wait -= dt
	if _game.state() == "car":
		if _wait <= 0.0: _in_car(dt)
		return {}
	return _on_foot(dt)


func _do(id: String, rest := 1.0) -> void:
	_wait = rest
	_game.act(id)


# ------------------------------------------------------------ in the car

func _in_car(dt: float) -> void:
	_wait = 0.25
	_still = 0.0
	# The car stands where the road has not come yet. The game drives it on when it has.
	if _game._resume_at.is_finite(): return
	var driver = _game.ride.driver
	var task: Dictionary = _game.wayside.find()
	var moves := absf(driver.speed()) > 0.3
	# A stop for charging or for a need is looked after by the game. Only a restroom is a walk.
	if not _game._auto_stop.is_empty() or driver.parking_state() in ["approach", "pull_off", "wait_gap", "rejoin"]: return
	if not _errand.is_empty(): _errand = {}
	_near_stop(task)
	match str(task.get("act", "")):
		"window":
			_do("window", 2.5)
			return
		"arm":
			if not _game.hands.window.wanted: _do("window", 2.0)
			_arm_for = 7.0
		"lights":
			_do("lights", 1.5)
			return
		"photo":
			if not _stops_here(task):
				_face_view()
				if _turn > 1.6: _do("photo", 2.5)
				return
			if _comes_nearer(task) or moves or _park(task): return
			_do("leave", 1.2)
			return
		"leave":
			if _comes_nearer(task) or moves or _park(task): return
			_do("leave", 1.2)
			return
	if _wants_out(task):
		if _comes_nearer(task) or moves or _park(task): return
		_do("leave", 1.2)
		return
	if driver.parking_state() == "parked":
		# It stands and nothing can be done from here: the place counts only from nearer by.
		_stood += 0.25
		if _stood > 6.0:
			_stood = 0.0
			var pin: Dictionary = _game.journey.pin_for_stop(_game.journey.line.stop_by_id(str(task.get("stop", ""))))
			driver.rejoin(pin.at if pin.get("at", Vector3.INF).is_finite() and not pin.get("elsewhere", false) else Vector3.INF)
		return
	_stood = 0.0
	if driver.driving_itself():
		_drove += 0.25
		return
	_drive()


## A thing to do on foot within a few steps of the car.
func _wants_out(task: Dictionary) -> bool:
	return task.get("kind", "") == "walk" and _game.wayside._far(task.at) < 75.0


# Stops with a view of their own are seen on foot; the others through the window.
func _stops_here(task: Dictionary) -> bool:
	var stop: Dictionary = _game.journey.line.stop_by_id(str(task.get("stop", "")))
	return _game.road != null and not stop.is_empty() and not stop.get("approach", false) and not str(stop.get("stretch", "")).is_empty()


# On the way to a stop it turns into a bay or onto the shoulder rather than stand in the lane.
func _near_stop(task: Dictionary) -> void:
	var id := str(task.get("stop", ""))
	if id == "" or _parked_for == id or not _game.ride.driver.driving_itself(): return
	var stop: Dictionary = _game.journey.line.stop_by_id(id)
	if stop.is_empty() or _game.journey.line.current_stop().get("id", "") != id or str(stop.get("venue", "")) == "" and not _stops_here(task): return
	var pin: Dictionary = _game.journey.pin_for_stop(stop)
	if pin.elsewhere or not pin.at.is_finite() or str(pin.stretch) != "" and (_game.road == null or _game.road.here == null or str(pin.stretch) != _game.road.here.id): return
	var at: Vector3 = _game.journey.town_goal(pin) if str(pin.stretch) == "" else pin.at
	if _game.wayside._far(at) > PARKS_FROM: return
	var opts := {"continue_to": _game.ride.driver.goal}
	var way: Dictionary = _game.ride.driver.route_to(at)
	if way.is_empty() or _along(way) > PARKS_FROM:
		# On the highway a viewpoint may lie across the other lane, and the nearest lane leads there only after a turn miles away. It parks on its own side then.
		if _game.road == null: return
		opts.continue_to = _game._road_gate()
		opts.on_route = _game.ride.driver.route_to(opts.continue_to)
		if opts.on_route.is_empty(): return
	_parked_for = id
	# Near enough to have arrived there.
	var counts := maxf(float(pin.get("radius", 90.0)) * 0.85, 15.0)
	for within: float in [18.0, 45.0, 90.0]:
		if within > counts and opts.get("search_radius", 0.0) >= counts: break
		opts.search_radius = minf(within, counts)
		var found: Dictionary = _game.ride.pull_in(at, opts)
		if not found.get("ok", false): continue
		# A bay may lie farther along the lane than the lane itself is from there.
		if _flat(found.stop.bay, at) <= counts + 4.0: return
		_game.ride.driver.cancel_pull_in(opts.continue_to)
	if opts.has("on_route"):
		_passes = id
		_nearest = INF
		return
	# No shoulder is free. It stops in its lane, as near as it gets.
	_game.ride.go(at)


static func _flat(bay, at: Vector3) -> float:
	var is_at: Vector3 = bay.origin if bay is Transform3D else bay
	return Vector2(is_at.x - at.x, is_at.z - at.z).length()


# Metres to the end of a way that driver.route_to() gave.
func _along(way: Dictionary) -> float:
	var net = _game.ride.traffic.net
	var long: float = -net.project(way.path[0], _game.ride.car.position).s
	for i in way.path.size(): long += float(way.stop) if i == way.path.size() - 1 else net.length(way.path[i])
	return long


## It is on its way to a place to stand: nobody gives it another goal now.
func parking() -> bool:
	return on and _parked_for != "" and _parked_for == str(_game.journey.line.current_stop().get("id", "")) and _game.state() == "car"


# True while it is busy with parking or still rolls.
func _park(task: Dictionary) -> bool:
	if _game.ride.driver.parking_state() == "parked": return false
	if not _game.ride.driver.driving_itself(): return absf(_game.ride.driver.speed()) > 0.3
	# Not on its way to stand here, as after a G in the middle of things: then it stops where it is.
	if not parking(): _game.ride.driver.release()
	return true


# Without a bay it stops in its own lane, where that comes nearest to the stop. True until it has.
func _comes_nearer(task: Dictionary) -> bool:
	if _passes == "" or _passes != str(task.get("stop", "")) or not _game.ride.driver.driving_itself(): return false
	var pin: Dictionary = _game.journey.pin_for_stop(_game.journey.line.stop_by_id(_passes))
	var far := _flat(pin.at, _game.ride.car.position) if pin.at.is_finite() else 0.0
	if far < _nearest and far > 12.0:
		_nearest = far
		return true
	_passes = ""
	_game.ride.driver.release()
	return true


func _drive() -> void:
	if _drove > 0.0 and _wants_out(_game.wayside.task): return
	_drove = 0.0
	if _game._drive_on():
		_tries = 0
		_tell("drive")
		_wait = 1.0
		return
	# The road goes on and has not come yet.
	if _game.waits_for_road():
		_game._say_waiting()
		_tries = 0
		_wait = 1.0
		return
	# The road ends here and the trip goes on somewhere else. Where a road leads out it is driven, never jumped over.
	if _game.journey.can_advance_cut() and not _game.route.exits.has(_game._mounted_scene):
		_do("advance", 2.0)
		return
	if _game.journey.line.current_stop().is_empty():
		_say("arrived")
		stop(true)
		return
	_tries += 1
	_wait = 2.0
	if _tries > 4:
		_game.hud.say("No road leads there yet", 3.0)
		stop(true)


# ------------------------------------------------------------ on foot

func _on_foot(dt: float) -> Dictionary:
	var side = _game.wayside
	if not _game.hands.chair.is_empty():
		if _wait <= 0.0: _at_table()
		return {}
	var task: Dictionary = side.task
	if not _errand.is_empty():
		return _run_errand(dt)
	if task.is_empty() or task.get("kind", "") == "": 
		if _wait <= -6.0:
			_say("arrived")
			stop(true)
		return {}
	# What went wrong on the way to the last thing does not count for this one.
	var now := "%s %s %s %s" % [task.get("stop", ""), task.get("step", ""), task.kind, task.get("act", "")]
	if now != _busy_with:
		_busy_with = now
		_tries = 0
	match str(task.kind):
		"here":
			if _wait <= 0.0: _here(task, dt)
			else: _look_round(dt)
			return {}
		"walk":
			if side._far(task.at) < float(task.get("near", 0.9)) and absf(task.at.y - _game.walker.body.y) < 1.2:
				if _wait <= 0.0: _there(task)
				return {}
			_tell_way(task)
			return _walk(dt, PACE)
		"car":
			if not _lingers(task, dt): return {}
			if _game._to_door: return {}
			if _game.ride.near(_game.walker.body) and (_wait <= 0.0):
				_do("enter", 1.5)
				return {}
			_tell("to_car")
			return _walk(dt, PACE)
	return {}


func _tell_way(task: Dictionary) -> void:
	if task.get("act", "") == "order": _tell("to_cafe")
	elif task.get("act", "") == "sit": _tell("sit")
	elif task.get("anchor", "") in ["street", "porch"]: _tell("to_door")
	elif task.get("anchor", "") in ["room", "window"]: _tell("to_room")


func _there(task: Dictionary) -> void:
	match str(task.get("act", "")):
		"order":
			# The till says why it does not go on, such as too little cash. Then somebody else has to choose.
			_tries += 1
			if _tries > 4:
				stop(true)
				return
			_tell("order")
			_game.act("order")
			_wait = 2.5
		"sit":
			_game._sit(str(task.venue), str(task.get("seat", "")))
			_wait = 2.5
		"use":
			if task.get("anchor", "") in ["checkin", "desk"]: _tell("check_in")
			_do("use", 3.0)
		_:
			# A step that only asks to be there is done by itself. If it is not, say so and hand over rather than stand there for good.
			_tries += 1
			_wait = 1.0
			if _tries > 8:
				_say("lost", {}, 6.0)
				stop(true)


func _here(task: Dictionary, dt: float) -> void:
	match str(task.get("act", "")):
		"look": _look_round(dt)
		"photo":
			if _turn < 2.2:
				_face_view(dt)
				return
			_tell("photo")
			_turn = 0.0
			_do("photo", 3.0)
		"eat", "sip": _do(task.act, 3.5)
		"lights": _wait = 1.0
		_: _wait = 1.0


# A bite, a sip, a bite, until both are finished. What is left over comes along.
func _at_table() -> void:
	if _game.hands._active != "": return
	var trip = _game.journey.trip
	var next := "sip" if _ate == "eat" else "eat"
	if trip.serving(next).is_empty(): next = "eat" if next == "sip" else "sip"
	if not trip.serving(next).is_empty():
		if _ate == "": _tell("eat")
		_ate = next
		_do(next, 4.2)
		return
	_ate = ""
	_tell("to_go")
	_do("use", 1.0)


# It looks about, then walks back to the car.
func _lingers(task: Dictionary, dt: float) -> bool:
	var line = _game.journey.line
	for stop: Dictionary in line.stops:
		var id := str(stop.id)
		if _lingered.has(id) or not line.is_stop_done(id) or str(stop.get("stretch", "")) == "": continue
		if not id in _game._photo_stop_ids(): continue
		if not _lingered.has(id + "?"):
			_lingered[id + "?"] = LINGERS
			_say("take_in", {"place": stop.name}, 5.0)
		_lingered[id + "?"] -= dt
		_look_round(dt)
		if _lingered[id + "?"] > 0.0: return false
		_lingered[id] = true
	return true


func _look_round(dt: float) -> void:
	if _game._looked < 2.0: return
	_turn += dt
	_game.yaw += dt * 0.32 * sin(_turn * 0.55 + 0.8)
	_game.pitch = lerpf(_game.pitch, -0.02, dt)


## Turns to what the stop is known for, or to the sea.
func _face_view(dt := 0.25) -> void:
	_turn += dt
	if _game._looked < 1.0: return
	var to := Vector3.INF
	var stop: Dictionary = _game.journey.line.current_stop()
	for cp: Dictionary in _game.journey.checkpoints:
		if str(cp.id) == str(stop.get("checkpoint", stop.get("id", ""))) and cp.has("look"): to = _game._vec3(cp.look)
	# West of this whole road lies the Pacific.
	if not to.is_finite(): to = _game.walker.body + Vector3(-400, 0, 60)
	var want := atan2(_game.walker.body.x - to.x, _game.walker.body.z - to.z)
	if _game.state() == "car": want -= _game.ride.car.rotation.y
	_game.yaw = lerp_angle(_game.yaw, want, 1.0 - exp(-2.2 * dt))
	_game.pitch = lerpf(_game.pitch, 0.03, 1.0 - exp(-2.2 * dt))


# ------------------------------------------------------------ feet

func _walk(dt: float, pace: float) -> Dictionary:
	var side = _game.wayside
	var body: Vector3 = _game.walker.body
	var door: String = side.shut_door()
	if door != "":
		if _wait <= 0.0:
			var vid := door.get_slice("|", 0)
			var dkey := door.get_slice("|", 1) if door.contains("|") else ""
			_game.shells[vid].toggle_door(_game.walker.ground, dkey)
			_wait = 0.7
		return {}
	if side.way.size() < 2:
		if side.lost and not side.path.busy: _give_up(dt)
		return {}
	var on := Footpath.along(side.way, body, 0.8)
	var left: float = on.left
	if left < 0.12 and side.path.whole:
		# At the end of the way to the last thing, perhaps, while the next one is still looked for.
		if not side.path.busy and side._to.distance_to(side.target()) < 0.8: _give_up(dt)
		return {}
	# Somebody stands there, or a table was nudged into the way: try from another side.
	_still = _still + dt if _last.is_finite() and body.distance_to(_last) < 0.25 * dt else maxf(0.0, _still - dt * 2.0)
	_last = body
	if _still > 2.5:
		_still = 0.0
		side._to = Vector3.INF
		_tries += 1
		if _tries > 6:
			_say("lost", {}, 6.0)
			stop(true)
			return {}
	var to: Vector3 = on.to - body
	to.y = 0.0
	if to.length() < 0.01: return {}
	if _game._looked > 2.5:
		# The eye follows, more slowly than the feet.
		_game.yaw = lerp_angle(_game.yaw, atan2(-to.x, -to.z), 1.0 - exp(-2.0 * dt))
		_game.pitch = lerpf(_game.pitch, -0.06, 1.0 - exp(-1.5 * dt))
	return {"way": to.normalized(), "pace": pace * clampf(left / 0.6, 0.35, 1.0)}


func _give_up(dt: float) -> void:
	_still += dt
	if _still < 5.0: return
	_say("lost", {}, 6.0)
	stop(true)


# ------------------------------------------------------------ a walk to the restroom

## The car stands at a stop that has a restroom. True if the traveller gets out for it; otherwise the game does it as ever.
func visit(stop: Dictionary, need: String) -> bool:
	if not on or need == str(_game.journey.trip.rules.power.get("id", "battery")): return false
	if not stop.get("at") is Array or _game.ride == null: return false
	var at := Vector3(stop.at[0], _game.walker.body.y, stop.at[1])
	var y: float = _game.walker.ground.floor_height_at(at)
	if not is_nan(y): at.y = y
	# The point of a stop lies on its road. The building is beyond the car, away from the lane.
	var car: Transform3D = _game.ride.car.global_transform
	var away := 1.0 if (car.affine_inverse() * at).x < 0.0 else -1.0
	var goal := Vector3.INF
	# Where a cliff leaves no room beside the road, behind the car along the shoulder.
	for to: Vector2 in [Vector2(14, -2), Vector2(10, -2), Vector2(7, -2), Vector2(5, -2), Vector2(1.6, 13), Vector2(1.6, 9), Vector2(1.6, -10)]:
		var far := to.length()
		var p: Vector3 = car * Vector3(away * to.x, 0, to.y)
		var h: float = _game.walker.ground.floor_height_at(Vector3(p.x, car.origin.y, p.z))
		if is_nan(h) or absf(h - car.origin.y) > far * 0.25: continue
		if not _game.walker.opens(Vector3(p.x, h, p.z), Vector3(p.x, h, p.z)): continue
		goal = Vector3(p.x, h, p.z)
		break
	if not goal.is_finite(): return false
	_errand = {"stop": stop.duplicate(true), "need": need, "at": goal, "did": false, "since": 0.0}
	_say("restroom" if need == "comfort" else "stretch")
	_game.act("leave")
	return true


func _run_errand(dt: float) -> Dictionary:
	var side = _game.wayside
	_errand.since += dt
	if not _errand.did:
		side.errand = {"at": _errand.at}
		if side._far(_errand.at) < 0.9 or _errand.since > 25.0:
			if _wait > 0.0: return {}
			_errand.did = true
			side.errand = {}
			var res: Dictionary = _game.journey.use_service(_errand.stop, _errand.need)
			_game._sync_clock_light(true)
			if str(res.get("message", "")) != "": _game.hud.say(str(res.message), 4.0)
			_game._refused_stops[str(_errand.stop.id)] = true
			_wait = 3.0
			return {}
		return _walk(dt, PACE)
	if _wait > 0.0: return {}
	if _game._to_door: return {}
	if _game.ride.near(_game.walker.body):
		_errand = {}
		_do("enter", 1.5)
		return {}
	side.task = {"kind": "car"}
	return _walk(dt, PACE)
