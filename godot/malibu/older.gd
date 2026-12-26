extends RefCounted
# A trip saved on another road. Trips from before the highway had its true width say nothing about it, and everything in them stands
# where that road, its pavements and its forecourt were: `before` in route.json. It moves the way godot/highway.mjs has moved the things around it.
const Road := preload("res://road.gd")


static func is_other(state: Dictionary, road) -> bool:
	return absf(float(state.get("kerb", road.data.before.kerb)) - road.kerb) > 0.01


## Before any of it is used.
static func widen(state: Dictionary, road) -> void:
	var was: Transform3D = state.car
	state.car = _car(was, road)
	var on: Vector3 = state.feet * was
	# Whoever stands on the car's roof goes with it.
	if not state.driving and Vector2(on.x, on.z).length() < 1.3 and on.y > 1.0: state.feet = state.car * on
	else: state.feet = _walker(state.feet, road)
	state.stand_at = _walker(state.stand_at, road)
	state.foot_s = road.project(state.feet)
	state.station = road.project(state.car.origin, state.station)
	# Everybody else keeps to the lane that has taken the place of theirs.
	for a in state.actors:
		var side := signf(float(a.dir))
		if absf(a.lane) > road.data.before.kerb - 1.0: a.lane = road.data.before.main * side
		a.lane = _lane(a.lane, road)
		a.goal = _lane(a.get("goal", a.lane), road) if a.has("goal") else a.lane
		a.erase("physical")
	state.driver = {}


# From the middle of the road: the lines and lanes lie elsewhere, and what is between them in between.
static func _lane(u: float, road) -> float:
	var data: Dictionary = road.data
	var old := [0.0, data.before.passing, data.before.main, data.before.kerb]
	var new := [0.0, data.passingLane, data.mainLane, data.kerb]
	for i in range(1, 4):
		if absf(u) <= old[i]: return signf(u) * remap(absf(u), old[i - 1], old[i], new[i - 1], new[i])
	return u


# On the forecourt, which has moved as one.
static func _yard(p: Vector3, road) -> bool:
	var q: Vector3 = p * road.shop + Vector3(road.frontage, 0, 0)
	return absf(q.z) < 18.0 and q.x > 5.5 and q.x < 23.0


static func _beside(p: Vector3, s: float, u: float, road) -> Vector3:
	var x: Vector3 = road.frame(s).basis.x
	return p + x * (u - (p * road.frame(s)).x)


static func _car(pose: Transform3D, road) -> Transform3D:
	var p := pose.origin
	if _yard(p, road): return Transform3D(pose.basis, p + road.shop.basis.x * road.frontage)
	if road.lots.any(func(one): return one.drives(p.x, p.z)) and road.body_clear(pose, road.project(p)): return pose
	var s: float = road.project(p)
	var u: float = (p * road.frame(s)).x
	# Beside the old road is where one parks now.
	return Transform3D(pose.basis, _beside(p, s, _lane(u, road) if absf(u) < road.data.before.kerb else signf(u) * road.data.destinations.point.x, road))


static func _walker(p: Vector3, road) -> Vector3:
	if _yard(p, road): return p + road.shop.basis.x * road.frontage
	if road.on_deck(p) or road.home.close_camera(p) or road.lots.any(func(one): return one.walks(p.x, p.z)): return p
	var s: float = road.project(p)
	var u: float = (p * road.frame(s)).x
	var far := absf(u)
	var before: Dictionary = road.data.before
	if far <= before.kerb: return _beside(p, s, _lane(u, road), road)
	if far >= before.deep: return p
	# The pavement has moved as it was, and there is less room behind it.
	var out: float = road.kerb - before.kerb
	far = far + out if far <= before.walk else remap(far, before.walk, before.deep, before.walk + out, before.deep)
	var there := _beside(p, s, signf(u) * far, road)
	# Our own house has stayed where it was. Whoever stood before it does so still.
	while road.home.close_camera(there) and far > before.walk:
		far -= 0.1
		there = _beside(p, s, signf(u) * far, road)
	return there
