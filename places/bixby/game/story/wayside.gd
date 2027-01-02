extends Node3D
## Where to go next and how: the next thing to do out of the journey's own steps, a way there on foot with arrows on the ground, and the way of the car
## for the map. It is made from the conditions in journey.json ("near sm/bubueys bay 28", "paid sm/bubueys"), so a new stop needs no lines here.
##
##   wayside.setup(game)
##   wayside.step(dt)           # once a frame, after everybody has moved
##   wayside.task               # {kind, at, label, act, ...}, see find()
##   wayside.drive()            # the way of the car on the map, as x and z

const Footpath := preload("res://addons/anka_world/walking/footpath.gd")
const Arrows := preload("res://addons/anka_world/walking/arrows.gd")
const Words := preload("res://story/words.gd")
## Farther than this nobody walks: the car takes them.
const WALKS := 130.0
## How much of the road ahead is drawn on the map.
const DRAWN := 6000.0
const AGAIN := 0.6
const NEAR := 0.75                  # of what stands in something, such as a chair, or is behind a counter
const ROOMS := [0.3, 0.184]

var path := Footpath.new()
var arrows := Arrows.new()
## What is to be done now. `kind`: "walk" to `at`, "car" to go to it on foot or to drive on in it, "here" to do it on the spot, "" for nothing.
var task := {}
## Somewhere else to walk to for a while, such as a restroom: {at, label}. It goes before the task.
var errand := {}
## No way was found on foot, for the last place asked for.
var lost := false
## The way to walk. Its doors stand open for whoever looks for a way, so that one is led to a door that is still shut.
var way := PackedVector3Array()
var _game
var _ground := Through.new()
var _to := Vector3.INF
var _asked := Vector3.INF
var _since := 9.0
var _look := 0.0
var _drive := PackedVector2Array()
var _drive_for := ""
var _drive_age := 9.0
var along := 0.0
var _on := 0.0
var _gone := 0.0
var _drive_long := 0.0
var _drive_whole := true
var _off := 0


## The ground as it is, but for its doors.
class Through extends RefCounted:
	var ground
	var blocks := {}
	var doors := []

	func take(on) -> void:
		ground = on
		blocks = on.blocks
		doors = on.blocks.keys().filter(func(id): return on.blocks[id].get("kind", "") == "door")

	func floor_height_at(p: Vector3) -> float: return ground.floor_height_at(p)

	func opens(from: Vector3, to: Vector3, radius: float, step: float) -> bool: return ground.opens(from, to, radius, step, doors)


func setup(game) -> void:
	_game = game
	add_child(arrows)
	arrows.setup(Color("ffe2a0"))
	path.near = NEAR


## The stop that is followed: the one that the player picked, or else the next one.
func tracked() -> Dictionary:
	var line = _game.journey.line
	var picked: Dictionary = line.stop_by_id(_game.tracked) if _game.tracked != "" else {}
	if not picked.is_empty() and not line.is_stop_done(str(picked.id)): return picked
	return line.current_stop()


## The first thing that the present step still lacks, and where that is.
func find() -> Dictionary:
	var line = _game.journey.line
	var stop := tracked()
	var car := {"kind": "car", "label": Words.line("way.car")}
	if stop.is_empty() or _game.card_open(): return {"kind": ""}
	var now: Dictionary = line.current_stop()
	if str(stop.id) != str(now.get("id", "")) or not bool(stop.get("playable", true)): return car.merged({"stop": stop.id})
	var step: Dictionary = line.current_step(str(stop.id))
	if step.is_empty(): return car.merged({"stop": stop.id})
	var lines: Array = []
	if step.get("any") is Array and not step.any.is_empty(): lines = step.any[0]
	elif step.get("done") is Array: lines = step.done
	for raw in lines:
		var said := str(raw)
		if said.begins_with("!") or line.holds([said]): continue
		var found := _for_line(said.split(" ", false), car)
		if not found.is_empty(): return found.merged({"stop": stop.id, "step": step.id, "text": step.get("text", "")})
	return car.merged({"stop": stop.id, "step": step.id})


func _for_line(words: PackedStringArray, car: Dictionary) -> Dictionary:
	match words[0]:
		"looked": return {"kind": "here", "act": "look"}
		"on_foot": return {"kind": "here", "act": "leave"}
		"in_car", "drove", "at_stretch", "stamped", "at_scene": return car
		"window_down": return car.merged({"act": "window"})
		"arm_out": return car.merged({"act": "arm"})
		"lights_on": return car.merged({"act": "lights"})
		"photo_at": return {"kind": "here", "act": "photo"} if words[1] in _game._photo_stop_ids() else car
		"near_stop": return car
		"at_sunset":
			var pspot: Vector3 = _game._spot_world("pismo_surf")
			if pspot.is_finite() and _far(pspot) <= WALKS:
				return {"kind": "here", "act": "look"} if _far(pspot) < 10.0 else {"kind": "walk", "at": pspot, "act": "", "near": 3.0}
			return car
		"charging", "charged":
			if _game.journey.trip.is_charging(): return {"kind": "here", "act": "charge"}
			var ch_at: Vector3 = _game._nearest_attraction_charger_world()
			if ch_at.is_finite() and _far(ch_at) <= WALKS:
				return {"kind": "walk", "at": ch_at, "act": "use", "near": 3.5}
			return car
		"rested":
			if not _game.hands.chair.is_empty(): return {"kind": "here", "act": "rest"}
			var rkey := words[1] if words.size() >= 2 else str(tracked().get("venue", tracked().get("id", "")))
			var rseats: Dictionary = _game._seats(rkey)
			if rseats.is_empty(): rseats = _game._seats(str(tracked().get("id", "")))
			if not rseats.is_empty():
				var k0: String = rseats.keys()[0]
				return _or_car({"kind": "walk", "at": rseats[k0].seat.origin, "act": "sit", "seat": k0, "venue": rkey, "near": 1.4}, car)
			return {"kind": "here", "act": "rest"}
		# Whoever ordered no drink, or nothing to eat, has nothing left to do for that.
		"ate":
			if _game.journey.trip.serving("eat"): return {"kind": "here", "act": "eat"}
			var v_eat := words[1] if words.size() >= 2 else str(tracked().get("venue", ""))
			if v_eat != "" and not _game.journey.paid_venues.has(v_eat):
				return _or_car(_spot(v_eat, ["order", "counter"], "order", 1.1), car)
			return {}
		"sipped":
			if _game.journey.trip.serving("sip"): return {"kind": "here", "act": "sip"}
			var v_sip := words[1] if words.size() >= 2 else str(tracked().get("venue", ""))
			if v_sip != "" and not _game.journey.paid_venues.has(v_sip):
				return _or_car(_spot(v_sip, ["order", "counter"], "order", 1.1), car)
			return {}
	if words.size() < 2: return {}
	var venue: String = words[1]
	match words[0]:
		"near_spot":
			var sp_at: Vector3 = _game._spot_world(words[1])
			var rad := float(words[2]) if words.size() >= 3 else 12.0
			return car if not sp_at.is_finite() or _far(sp_at) > WALKS else {"kind": "walk", "at": sp_at, "act": "", "near": clampf(rad * 0.4, 1.5, 4.0)}
		"talked":
			var npc_at: Vector3 = _game._npc_world(words[1])
			return car if not npc_at.is_finite() or _far(npc_at) > WALKS else {"kind": "walk", "at": npc_at, "act": "use", "near": 2.0, "npc": words[1]}
		"outside":
			# Out of the house is on the way to whatever comes after it.
			return _spot(venue, ["street", "porch"], "", 1.2) if _game.venue_anchor(venue, "street").is_finite() else car
		"near":
			var found := _spot(venue, [words[2]], "", maxf(0.6, minf(float(words[3]) * 0.5, 1.2)))
			if words[2] == "window" and not found.is_empty(): found = _before_window(found, float(words[3]))
			return car if words[2] == "bay" or found.is_empty() or _far(found.at) > WALKS else found
		"paid", "ordered", "serviced": return _or_car(_spot(venue, ["order", "counter"], "order", 1.1), car)
		"checked_in": return _or_car(_spot(venue, ["checkin", "desk"], "use", 1.1), car)
		"slept": return _or_car(_spot(venue, ["bedside", "bed", "checkin"], "use", 1.1), car)
		"sat":
			var seats: Dictionary = _game._seats(venue)
			# A seat that was chosen once is kept, or the arrows turn with every step.
			var best := str(task.get("seat", "")) if task.get("act", "") == "sit" and seats.has(task.get("seat", "")) else ""
			if best == "":
				# The quickest to get to, as the step says: out on the patio.
				var out: Vector3 = _game.venue_anchor(venue, "yard")
				var from: Vector3 = out if out.is_finite() else _game.walker.body
				for key in seats:
					if best == "" or seats[key].seat.origin.distance_to(from) < seats[best].seat.origin.distance_to(from): best = key
			if best == "": return _or_car(_spot(venue, ["seat", "yard"], "sit", 1.0), car)
			return _or_car({"kind": "walk", "at": seats[best].seat.origin, "act": "sit", "seat": best, "venue": venue, "near": 1.2}, car)
	return {}


func _or_car(found: Dictionary, car: Dictionary) -> Dictionary:
	return car if found.is_empty() or _far(found.at) > WALKS else found


# A window is marked at eye height outside the glass, where no feet get to, and looking for a way there takes in the whole house first. So it leads to a place
# in the room from which the window is as near as the step asks. Between the bed and the wardrobe there is only room for the narrowest way.
func _before_window(found: Dictionary, reach: float) -> Dictionary:
	var room: Vector3 = _game.venue_anchor(found.venue, "room")
	if not room.is_finite(): return found
	var flat := sqrt(maxf(reach * reach - pow(found.at.y - room.y, 2.0), 0.25))
	return found.merged({"at": Vector3(found.at.x, room.y, found.at.z).move_toward(room, flat * 0.8), "near": 0.3, "within": flat * 0.18, "rooms": [0.184]}, true)


func _spot(venue: String, names: Array, act: String, near: float) -> Dictionary:
	for name: String in names:
		var at: Vector3 = _game.venue_anchor(venue, name)
		if at.is_finite(): return {"kind": "walk", "at": at, "act": act, "near": near, "venue": venue, "anchor": name}
	return {}


func _far(at: Vector3) -> float:
	return Vector2(at.x - _game.walker.body.x, at.z - _game.walker.body.z).length()


## Where one gets into the car.
func door() -> Vector3:
	if not _game.ride: return Vector3.INF
	if _game.you: return _game.you.beside(_game.ride.car.global_transform)
	return _game.ride.car.global_transform * Vector3(-1.4, 0, 0)


## Where the feet have to go now, or INF.
func target() -> Vector3:
	if _game.state() != "foot" or not _game.hands.chair.is_empty(): return Vector3.INF
	if not errand.is_empty(): return errand.at
	if task.get("kind", "") == "walk": return task.at
	if task.get("kind", "") == "car" and _game.ride: return door()
	return Vector3.INF


func step(dt: float) -> void:
	if _game.hud.curtain.busy or _game.card_open() or _game._travelling:
		clear()
		return
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		var next := find()
		if next.get("step", "") != task.get("step", "") or next.get("kind", "") != task.get("kind", ""): _since = 9.0
		task = next
	_since += dt
	_drive_age += dt
	var to := target()
	if not to.is_finite():
		if not way.is_empty() or path.busy: clear()
		return
	var body: Vector3 = _game.walker.body
	if _far(to) > WALKS * 2.0:
		clear()
		lost = true
		return
	var on := Footpath.along(way, body) if way.size() > 1 else {}
	var stale: bool = on.is_empty() or on.off > 1.3 or to.distance_to(_to) > 0.8 or (not path.whole and on.left < 2.0)
	if not path.busy and stale and _since > AGAIN * (1.0 + mini(_off, 6)):
		_since = 0.0
		_asked = to
		_ground.take(_game.walker.ground)
		path.near = float(task.get("within", NEAR)) if errand.is_empty() else NEAR
		path.rooms = task.get("rooms", ROOMS) if errand.is_empty() else ROOMS
		path.seek(_ground, body, to)
	# Among walls one place takes longer to look at than a frame has for it. Whoever stands there and waits for it gets more of the frame.
	var waits: bool = on.is_empty() or on.left < 0.3
	if path.step((1500 if OS.has_feature("web") else 2500) * (4 if waits else 1)):
		way = path.way
		_to = _asked
		lost = not path.whole and (way.size() < 2 or way[-1].distance_to(body) < 1.0)
		_off = _off + 1 if lost else 0
	_show(to)


func _show(to: Vector3) -> void:
	# The last step to the car's door is its own, and nobody needs to be told of a thing at arm's length.
	if _game.hud.hidden or _game.album.film or _game._crossing != "" or way.size() < 2 or _game._viewer != Transform3D():
		arrows.clear()
		return
	arrows.lay(way, _game.walker.body, _game.walker.ground)
	arrows.mark(Vector3(to.x, to.y + (1.95 if task.get("kind", "") == "car" and errand.is_empty() else 1.55), to.z) if path.whole and _far(to) > 1.4 else Vector3.INF, 0.8)


func clear() -> void:
	path.stop()
	way = PackedVector3Array()
	arrows.clear()
	lost = false
	_off = 0
	_to = Vector3.INF


## Forget the way: somebody was set down somewhere else.
func reset() -> void:
	errand = {}
	task = {}
	_look = 0.0
	_drive_for = ""
	clear()


## The shut door that the way goes through within reach, as "venue_id|door_key", or "".
func shut_door() -> String:
	if way.size() < 2: return ""
	for id in _game.shells:
		var sh = _game.shells[id]
		if not sh.has_door(): continue
		var dpos: Dictionary = sh.door_positions()
		for dkey in dpos:
			if sh.door_open(dkey): continue
			var at: Vector3 = dpos[dkey]
			if at.is_finite() and _far(at) < 1.85 and absf(at.y - _game.walker.body.y) < 1.5 and Footpath.along(way, at).off < 1.2:
				return "%s|%s" % [id, dkey]
	return ""


## Where the car has to go: to the stop that the player picked or else the next one that is not stamped yet, or to the end of this map towards it.
func goal() -> Vector3:
	var pin: Dictionary = _game.journey.active_pin()
	if _game.tracked != "" and not tracked().is_empty(): pin = _game.journey.pin_for_stop(tracked())
	if _game.road != null:
		if _game.road.here == null: return Vector3.INF
		return _game._road_target()
	if not pin.is_empty() and not pin.elsewhere and pin.at.is_finite(): return _game.journey.town_goal(pin)
	return _game.route.goal(_game._mounted_scene, "", 1)


## The way of the car on the map. Worked out anew when the goal or the streets change, or the car has left it. `along` is where on it the car is.
func drive() -> PackedVector2Array:
	if not _game.ride or not _game.ride.traffic or not _game.ride.traffic.net: return PackedVector2Array()
	var to := goal()
	var net = _game.ride.traffic.net
	var key := "%d %s" % [net.get_instance_id(), to.snapped(Vector3.ONE)]
	var off := _follow(Vector2(_game.ride.car.position.x, _game.ride.car.position.z))
	var left := _drive_long - _gone
	if key == _drive_for and (_drive_age < 3.0 or off < 30.0 and (_drive_whole or left > DRAWN * 0.35)): return _drive
	_drive_for = key
	_drive_age = 0.0
	_drive = PackedVector2Array()
	along = 0.0
	_gone = 0.0
	_drive_long = 0.0
	_drive_whole = true
	if not to.is_finite(): return _drive
	var found: Dictionary = {}
	var me: Dictionary = _game.ride.driver.me
	# While it drives itself the way is known already.
	var at: int = me.route.find(me.lane) if not me.is_empty() and me.get("loose", {}).is_empty() and _game.ride.driver.goal.distance_to(to) < 2.0 else -1
	if at >= 0: found = {"path": me.route.slice(at), "stop": me.to_s}
	else: found = _game.ride.driver.route_to(to)
	if found.is_empty(): return _drive
	_drive = line_of(net, found.path, _game.ride.car.position, float(found.stop))
	for i in _drive.size() - 1: _drive_long += _drive[i].distance_to(_drive[i + 1])
	_drive_whole = _drive_long < DRAWN - 20.0
	return _drive


# Metres from the line, looking on from where the car was last.
func _follow(at: Vector2) -> float:
	var best := INF
	var gone := 0.0
	for i in _drive.size() - 1:
		var long := _drive[i].distance_to(_drive[i + 1])
		if i >= int(along) - 1:
			var on := Geometry2D.get_closest_point_to_segment(at, _drive[i], _drive[i + 1])
			var off := on.distance_to(at)
			if off < best - 0.01:
				best = off
				_on = i + _drive[i].distance_to(on) / maxf(long, 0.01)
				_gone = gone + _drive[i].distance_to(on)
			elif off > best + 400.0: break
		gone += long
	if is_finite(best): along = _on
	return best


## The middle of the lanes one after the other, from where the car is to `stop` on the last one, thinned out for a small map.
static func line_of(net, lanes, from: Vector3, stop: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(from.x, from.z)])
	var left := DRAWN
	for k in lanes.size():
		var id: int = lanes[k]
		var s := 0.0
		if k == 0:
			var on: Dictionary = net.project(id, from)
			s = float(on.s) + 4.0
		var end: float = minf(net.length(id), stop) if k == lanes.size() - 1 else net.length(id)
		while s < end and left > 0.0:
			var p: Vector3 = net.point(id, s)
			out.append(Vector2(p.x, p.z))
			s += 8.0
			left -= 8.0
		if end > 0.0 and left > 0.0:
			var p: Vector3 = net.point(id, end)
			out.append(Vector2(p.x, p.z))
		if left <= 0.0: break
	return _thin(out)


# What lies within 60 cm of a straight line between its neighbours is left out.
static func _thin(line: PackedVector2Array) -> PackedVector2Array:
	if line.size() < 3: return line
	var out := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		var on := Geometry2D.get_closest_point_to_segment(line[i], out[-1], line[i + 1])
		if on.distance_to(line[i]) > 0.6 or out[-1].distance_to(line[i]) > 120.0: out.append(line[i])
	out.append(line[-1])
	return out


## Metres to the stop that is followed: along the road where that is known, or the legs of the trip that lie between.
func metres() -> float:
	var stop := tracked()
	if stop.is_empty(): return -1.0
	var pin: Dictionary = _game.journey.pin_for_stop(stop)
	var here: bool = not bool(pin.elsewhere) and pin.at.is_finite() and (str(pin.stretch) == "" or (_game.road != null and _game.road.here != null and _game.road.here.id == str(pin.stretch)))
	if here and _far(pin.at) < 250.0: return _far(pin.at)
	if here and _drive.size() > 1 and _drive_whole: return maxf(_drive_long - _gone, _far(pin.at))
	if here: return _far(pin.at)
	var out := 0.0
	var wanted := str(stop.get("checkpoint", stop.id))
	for cp: Dictionary in _game.journey.checkpoints:
		if not bool(_game.journey.preview_stamps.get(str(cp.id), false)): out += float(cp.get("leg_metres", 0.0))
		if str(cp.id) == wanted: break
	return maxf(0.0, out - _game.journey.leg_driven_m)

