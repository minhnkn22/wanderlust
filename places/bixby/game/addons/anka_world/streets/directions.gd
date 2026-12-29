extends RefCounted
## The way a driver would go, or the one the driver has taken. One per car.
const Driver := preload("driver.gd")
const Network := preload("network.gd")
const Underfoot := preload("../underfoot.gd")

## Lane and junction IDs in order. Read only.
var path := PackedInt32Array()
var _net: Network
var _goal := Vector3.INF
var _start := PackedFloat64Array()
var _turns := []
var _end := 0.0
var _index := 0
var _wait := 0.0
var _asked_at := Vector3.INF
var _facing := Vector3.ZERO


## Metres left to the stop, side ("left", "right", or ""), distance to that turn, and street if named.
## No path gives {}. A change of goal or network takes effect at once.
func follow(driver: Driver, goal: Vector3, dt: float) -> Dictionary:
	var net := driver.traffic.net
	if _goal != goal or _net != net:
		_net = net
		_goal = goal
		_asked_at = Vector3.INF
		_wait = 0.0
		path = PackedInt32Array()
	if not goal.is_finite(): return {}
	var car := driver.me
	var driving := not car.is_empty() and not car.has("gone") and driver.goal == goal
	var along := INF
	if driving and car.loose.is_empty() and not car.route.is_empty():
		# The traffic may have chosen a fresh lane after a collision.
		if car.route != path: _plan(car.route, car.to_s)
		_wait = 0.0
		_index = path.find(car.lane)
		if _index < 0: return {}
		along = _start[_index] + car.s
	else:
		_wait = maxf(0, _wait - dt)
		var p := driver.pose.origin
		if driver.ground: p = Underfoot.set_down(driver.ground, p)
		var here := _nearest(p)
		# Give a lane some room at crossings. A car pulling out of a bay may face across the street.
		var forward := -driver.pose.basis.z
		var moved := _asked_at.distance_to(p) > 2.0 or _facing.dot(forward) < 0.9
		var lost: bool = path.is_empty() or here.away > 4.0 or here.way.dot(forward) < -0.5
		if _wait <= 0 and moved and lost:
			_wait = 1.0
			_asked_at = p
			_facing = forward
			var route := driver.route_to(goal)
			if route.is_empty():
				path = PackedInt32Array()
				return {}
			_plan(route.path, route.stop)
			here = _nearest(p)
		if path.is_empty(): return {}
		_index = here.index
		along = _start[_index] + here.s
	var left := maxf(_end - along, 0.0)
	for turn in _turns:
		if turn.at > along:
			return {"left": left, "side": turn.side, "street": turn.street, "distance": turn.at - along}
	return {"left": left, "side": "", "street": "", "distance": INF}


func _nearest(p: Vector3) -> Dictionary:
	var best := {"away": INF}
	# Stay on this part of the route at a crossing, even if we come back to it later.
	for i in range(maxi(_index - 1, 0), mini(_index + 4, path.size())):
		var on := _net.project(path[i], p)
		if on.away >= best.away: continue
		best = on
		best.index = i
		best.way = _net.way(path[i], on.s)
	return best


func _plan(lanes: PackedInt32Array, stop: float) -> void:
	path = lanes.duplicate()
	_index = 0
	_turns.clear()
	_start.resize(path.size())
	var s := 0.0
	for i in path.size():
		_start[i] = s
		if i > 0 and i + 1 < path.size() and _net.is_turn(path[i]):
			var side := _side(path[i - 1], path[i], path[i + 1])
			if side:
				var street: String = _net.lanes[path[i + 1]].get("name", "")
				# A short slip leads into the same turn. Say it once, with the name of the street beyond.
				if _turns and _turns[-1].side == side and not _turns[-1].street and s - _turns[-1].at < 30.0:
					_turns[-1].street = street
				else:
					_turns.append({"at": s, "side": side, "street": street})
		s += _net.length(path[i])
	_end = _start[-1] + stop


func _side(before: int, via: int, after: int) -> String:
	var entry: Dictionary = _net.lanes[before]
	var name: String = entry.get("name", "")
	var exit_name: String = _net.lanes[after].get("name", "")
	var turn: String = _net.lanes[via].get("turn", "")
	var along := _net.way(before, _net.length(before))
	var angle := _angle(along, after)
	if turn in ["left", "right"] and (name != exit_name or (not name and entry.next.size() > 1)): return turn
	# town.py calls exits less than 35 degrees from straight ahead "straight".
	# A shallow branch either side of another way ahead is still a choice.
	if absf(angle) < 8 or absf(angle) >= 35: return ""
	for other in entry.next:
		if other == via or not _net.is_turn(other): continue
		for out in _net.lanes[other].next:
			var branch := _angle(along, out)
			if absf(branch) < 35 and (angle * branch < 0 or absf(branch) < 4.0):
				return "right" if angle > 0 else "left"
	return ""


func _angle(heading: Vector3, after: int) -> float:
	var way := _net.way(after, 0)
	return rad_to_deg(atan2(heading.x * way.z - heading.z * way.x, heading.x * way.x + heading.z * way.z))
