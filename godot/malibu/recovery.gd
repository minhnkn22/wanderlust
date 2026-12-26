extends RefCounted
# Nothing leaves the player stuck. The self-driving car shuffles back into its
# lane, and whatever cannot be driven out of ends in a short fade and a clear
# stretch of road. src/recovery.js is the browser's version.
const Flow := preload("res://flow.gd")
const Road := preload("res://road.gd")
const Boarding := preload("res://boarding.gd")
const WayBack := preload("res://addons/anka_world/vehicles/way_back.gd")
const FADE_OUT := 0.35
const FADE_IN := 0.45
const PAUSE := 0.3
# Seconds without getting anywhere: with the pedal down, steering itself, and
# behind a car that
# does not move, and while it lets others by before pulling out.
const HELD := 2.6
const STALLED := 3.2
const QUEUED := 8.0
const YIELDED := 20.0
const GIVE_UP := 13.0
const SEARCH_USEC := 2500
# Metres the self-driving car needs before its stop to come out of the lane.
const APPROACH := 75.0

var veil := 0.0
var closing := false
var active := false
var back := WayBack.new()
var tries := 0
var clock := 0.0
var pause := 0.0
var held := 0.0
var around := false
var still := 0.0
var anchor := Vector3.INF
var clear_run := 0.0
# How long the self-driving car has been rubbing along something.
var rub := 0.0


func reset():
	veil = 0.0
	closing = false
	calm()


func calm():
	active = false
	tries = 0
	clock = 0.0
	still = 0.0
	rub = 0.0
	clear_run = 0.0
	anchor = Vector3.INF


# Fade out, put the player somewhere clear, fade in.
func rescue(g, note := "Back on the road"):
	if closing: return
	calm()
	closing = true
	g.notify(note)


# Back into the lane, or out round a car that stands in it.
func begin(g, pass_by := false):
	if closing: return
	tries += 1
	if tries > 3 or clock > GIVE_UP:
		rescue(g)
		return
	active = true
	held = 0.0
	rub = 0.0
	around = pass_by
	pause = PAUSE * tries
	g.speed = 0.0
	g.slide_reset()
	var lane: Transform3D = g.road.pose(g.station, g.direction * (g.route.passingLane if around else g.route.mainLane), g.direction)
	# Flow holds two cars apart from 2.39 m between them, and the lanes lie 3.8 m apart. Any further off, and it waits beside the car that it wanted to pass.
	back.start(g.car.transform, lane, 0.4 if around else 1.3,
		func(p): return g.road.body_clear(p, g.station, g.car.transform),
		func(p): return Flow.taken(g, p))


# One step of the way back. Traffic yields to it as to any car pulling out.
func drive(g, dt: float):
	clock += dt
	if pause > 0.0:
		pause -= dt
		return
	if not back.ready:
		var until := Time.get_ticks_usec() + SEARCH_USEC
		while not back.think(1) and Time.get_ticks_usec() < until: pass
		return
	if back.plan.is_empty() or held > 1.2 or clock > GIVE_UP:
		begin(g, around)
		return
	var now := back.drive(g.car.transform, g.speed, dt)
	if not g.road.body_clear(now.pose, g.station, g.car.transform) or Flow.taken(g, now.pose) or g.lights.hits(now.pose, g.car.transform):
		g.speed = 0.0
		held += dt
		return
	held = 0.0
	g.car.transform = now.pose
	g.car.position.y = g.road.car_y(g.car.position, g.station)
	g.station = g.road.project(g.car.position, g.station)
	g.speed = now.speed
	g.heading = g.car.rotation.y
	g.yaw_rate = now.curve * now.speed
	g.wheel_angle = atan(now.curve * g.route.vehicle.axle)
	g.steer = clampf(g.wheel_angle / g.route.vehicle.turn, -1, 1)
	if back.plan.is_empty():
		active = false
		g.rejoining = not around
		g.turn_side = 0
		g.flow.driver.clear()


# After every step: the veil, and whether the car is getting anywhere.
func update(g, dt: float, pushing: bool):
	if closing:
		veil = minf(1.0, veil + dt / FADE_OUT)
		if veil == 1.0:
			closing = false
			if g.driving: relocate(g)
			else: stand(g)
		return
	veil = maxf(0.0, veil - dt / FADE_IN)
	active = active and g.assist and g.driving
	# Whoever is still getting in is not stuck.
	if not g.driving or g.boarding or active or not (g.assist or pushing):
		if not active: calm()
		return
	rub = maxf(0.0, rub - dt)
	if g.assist and rub > 0.6:
		begin(g)
		return
	var moved: float = anchor.distance_to(g.car.position)
	if moved > 1.2:
		# Twenty metres on, the last trouble is over.
		if is_finite(moved): clear_run += moved
		if clear_run > 20.0: calm()
		anchor = g.car.position
		still = 0.0
		return
	# Nobody is stuck at a red light, or in the queue before one.
	still = 0.0 if g.assist and g.lights.queues(g) else still + dt
	if not g.assist:
		if still > HELD: rescue(g)
		return
	var yields: bool = g.flow.driver.get("hold", false)
	var queued: bool = g.flow.driver.get("cap", INF) < 1.0
	if still > (YIELDED if yields else (QUEUED if queued else STALLED)):
		still = 0.0
		if yields: rescue(g)
		else: begin(g, queued)


static func gap_clear(g, pose: Transform3D, s: float, dir: int) -> bool:
	for a in g.flow.actors:
		if not g.traffic[a.slot].visible: continue
		var ahead: float = (a.s - s) * dir
		if a.dir == dir and ahead < 16.0 and -ahead < 10.0 + a.v * 1.8: return false
		if Flow.overlaps(pose, g.traffic[a.slot].transform): return false
	return true


# The nearest stretch of the car's own lane that is free. First with room for
# the traffic, then with room for the car, and in the end the traffic goes.
func relocate(g):
	var dir := 1 if cos(g.car.rotation.y - g.road.frame(g.station).basis.get_euler().y) > 0 else -1
	if g.assist:
		var stop: float = g.route.destinations[g.destination].s
		dir = 1 if stop > g.station else -1
		# Close to an end of the road there is room for a run-up on one side only.
		var from: float = stop - (APPROACH + 7.0) * dir
		if from < g.route.start + 5 or from > g.route.end - 5: dir = -dir
	var found := []
	for crowd in (6 if g.assist else 3):
		for i in 121:
			# The self-driving car goes on past whatever held it up.
			var hop := i if g.assist and i < 12 else ceili(i * 0.5) * (1 if i % 2 else -1)
			var s: float = g.station + 7.0 * dir * hop
			if s < g.route.start + 5 or s > g.route.end - 5: continue
			if g.assist and (g.route.destinations[g.destination].s - s) * dir < (APPROACH if crowd < 3 else 3.0): continue
			var pose: Transform3D = g.road.pose(s, dir * g.route.mainLane, dir)
			if not g.road.body_clear(pose, s): continue
			if crowd % 3 == 0 and not gap_clear(g, pose, s, dir): continue
			if crowd % 3 == 1 and Flow.taken(g, pose): continue
			found = [s, pose]
			break
		if found: break
	if not found:
		var s: float = clampf(g.station, g.route.start + 5, g.route.end - 5)
		found = [s, g.road.pose(s, dir * g.route.mainLane, dir)]
	g.station = found[0]
	g.car.transform = found[1]
	for a in g.flow.actors:
		if Flow.overlaps(g.traffic[a.slot].transform, g.car.transform): g.flow.dismiss(g, a)
		elif g.assist and (a.has("shove") or a.get("loose", false)): g.flow.dismiss(g, a)
	g.speed = 0.0
	g.slide_reset()
	g.steer = 0.0
	g.wheel_angle = 0.0
	g.yaw_rate = 0.0
	g.turn_side = 0
	g.rejoining = false
	g.direction = dir
	g.heading = g.car.rotation.y
	g.flow.driver.clear()
	g.gear = "D" if g.assist else "P"
	g.chassis.reset()
	g.trail = 0.0
	g.yaw = 0.0
	g.boom.reset()
	if g.battery <= 0:
		g.battery = 8
		g.hour = fposmod(g.hour + 0.5, 24)


# On foot: beside the car's door, or the nearest open floor around it.
func stand(g):
	if not door_open(g, g.car.transform): park(g)
	var landing := Road.local_point(g.car.transform, g.route.vehicle.landing)
	var handle: Array = g.board_clip.enter.from
	g.foot_s = g.station
	var last := Vector3.INF
	for i in range(-2, 1200):
		var spot := landing if i == -2 else Road.local_point(g.car.transform, handle)
		if i >= 0: spot = landing + Vector3(0.35 * (1 + i / 24), 0, 0).rotated(Vector3.UP, i * TAU / 24)
		spot.y = g.road.floor_y(spot, g.station)
		if not open(g, spot): continue
		g.place_feet(spot)
		if boards(g): return
		if not last.is_finite(): last = spot
		# Nobody gets in from anywhere near. Open ground will do.
		if i > 240: break
	g.place_feet(last if last.is_finite() else landing)


# A trip from another road: the car where it can stand and be got into, and the player on open ground.
func settle(g):
	var body: Transform3D = g.car.transform
	if not g.road.body_clear(body, g.station) or Flow.taken(g, body) or not (g.driving or door_open(g, body)): park(g)
	if g.driving or g.seated: return
	if g.traversal.roof:
		g.feet = g.car.transform * (body.affine_inverse() * g.feet)
		g.foot_s = g.station
		return
	var spot := beside(g, g.feet)
	if not spot.is_finite():
		stand(g)
		return
	g.feet = spot
	g.foot_s = g.road.project(spot, g.foot_s)
	g.feet.y = g.road.floor_y(spot, g.foot_s) + g.lift
	# Beside the car, but in a corner from which nobody gets to the door.
	if g.feet.distance_to(g.car.position) < 4.0 and not boards(g): stand(g)


# Whether nothing at all is where somebody would stand. `clear_foot` lets whoever is in something already go on out of it.
static func open(g, p: Vector3) -> bool:
	return not g.road.blocked(p, g.WALKER, g.road.project(p, g.foot_s)) and g.clear_foot(p)


# The nearest open ground within three metres, on the same side of the walls of our house and of the café. INF if there is none.
static func beside(g, p: Vector3) -> Vector3:
	if open(g, p): return p
	var home: bool = g.road.home.indoors(p)
	var shop: bool = (p * g.road.shop).x > 14.7
	for ring in range(1, 61):
		for i in 16:
			var spot := p + Vector3(ring * 0.05, 0, 0).rotated(Vector3.UP, i * TAU / 16)
			if g.road.home.indoors(spot) == home and ((spot * g.road.shop).x > 14.7) == shop and open(g, spot): return spot
	return Vector3.INF


# Whether F would bring the player from where they stand to the wheel.
static func boards(g) -> bool:
	return Boarding.new(g, g.board_clip).plan(g, Road.local_point(g.car.transform, g.route.vehicle.landing))


# Whether one comes to the driver's door from either end of the car, or straight at it.
static func door_open(g, body: Transform3D) -> bool:
	var free := func(p: Vector3) -> bool: return not g.road.blocked(p, g.WALKER, g.station)
	for at in [Vector2(g.board_clip.enter.from[0], g.board_clip.enter.from[1]), Vector2(g.route.vehicle.landing[0], g.route.vehicle.landing[1])]:
		for from in [Vector2(-1.54, 2.88), Vector2(-1.54, -2.88), Vector2(-3.0, at.y)]:
			if range(17).all(func(i):
				var p: Vector2 = at.lerp(from, i / 16.0)
				return free.call(body * Vector3(p.x, 0, p.y))): return true
	return false


# Somebody else stands so close that nobody gets in, or right there. The nearest place at a kerb where one does, or the lane.
func park(g):
	var line: Transform3D = g.road.frame(g.station)
	var out: float = (g.car.position * line).x
	var dir := 1 if (-g.car.basis.z).dot(-line.basis.z) > 0 else -1
	var places := []
	for along in range(-120, 121):
		var s: float = g.station + along
		if s < g.route.start + 5 or s > g.route.end - 5: continue
		for u in [-g.route.destinations.point.x, g.route.destinations.point.x]: places.append([Vector2(along, u - out).length(), s, u])
	places.sort()
	for place in places:
		var s: float = place[1]
		var body: Transform3D = g.road.pose(s, place[2], dir)
		if not g.road.body_clear(body, s) or Flow.taken(g, body) or not door_open(g, body): continue
		body.origin.y = g.road.car_y(body.origin, s)
		g.car.transform = body
		g.station = s
		g.heading = g.car.rotation.y
		g.speed = 0.0
		g.charging = false
		g.chassis.reset()
		return
	relocate(g)
