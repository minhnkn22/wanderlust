extends RefCounted
const Contact := preload("res://addons/anka_world/vehicles/contact.gd")
const WayBack := preload("res://addons/anka_world/vehicles/way_back.gd")
const HALF := Vector2(1.02, 2.4)
# Seconds a shoved car stands before it drives on, and how far off a car that
# has stood for long may go round by the end of the road.
const REST := 2.2
const LOST := 25.0
const OUT_OF_SIGHT := 150.0
# A knocked car with a wall ahead waits this long, then backs out of it.
const PINNED := 1.5
const SEARCH_USEC := 1500
# Stable slots and signed route offsets, including in v1 saves. "target" is
# still desired speed. "goal" reserves a lane through the whole manoeuvre.
var actors := []
var driver := {}
var density := 2
# slot -> the manoeuvre of a knocked car that is backing out. Never saved.
var ways := {}


func reset(g):
	actors.clear()
	driver.clear()
	var length: float = g.route.end - g.route.start
	for i in g.traffic.size():
		var dir := 1 if i % 2 == 0 else -1
		var s: float = (
			g.route.start
			+ fposmod(g.station - g.route.start + length * (i + 0.5) / g.traffic.size(), length)
		)
		var lane: float = g.route.mainLane * dir
		var target := wanted(i)
		actors.append({"s": s, "lane": lane, "dir": dir, "target": target, "v": target})
	place(g)


# How fast the driver of that car likes to go: 52 to 64 miles an hour, on a road without lights.
static func wanted(slot: int) -> float:
	return 23.2 + ((slot * 7) % 11) * 0.54


static func pose(g, a: Dictionary) -> Transform3D:
	var t: Transform3D = g.road.pose(a.s, a.lane, a.dir)
	t.basis = t.basis.rotated(Vector3.UP, a.steering + a.get("twist", 0.0))
	t.origin.y = g.road.car_y(t.origin, a.s)
	return t


func place(g):
	ways.clear()
	for i in actors.size():
		var a: Dictionary = actors[i]
		a.slot = i
		# Older saves have speed and lane only.
		a.merge({"goal": a.lane, "delay": 0.0, "blink": 0, "steering": 0.0, "twist": 0.0})
		a.still = 0.0
		g.traffic[i].visible = density > 0 and (density > 1 or i % 4 < 2)
		g.traffic[i].transform = pose(g, a)
		a.waiting = false
		# A hidden car can be frozen where the player has since parked.
		# Also guard against two hidden cars returning to the same entrance.
		if g.traffic[i].visible and blocked(g, g.traffic[i].transform, i, i):
			a.s = g.route.start if a.dir > 0 else g.route.end
			g.traffic[i].transform = pose(g, a)
			a.waiting = blocked(g, g.traffic[i].transform, i, i)
			g.traffic[i].visible = not a.waiting


# Anything that may drive off standing where the player's car would be.
static func taken(g, t: Transform3D) -> bool:
	return g.traffic.any(func(body): return body.visible and overlaps(t, body.transform))


# Send a car round by the entrance of its lane, out of sight.
func dismiss(g, a: Dictionary):
	a.erase("shove")
	a.erase("loose")
	a.erase("pinned")
	ways.erase(a.slot)
	a.merge({"s": g.route.start if a.dir > 0 else g.route.end, "lane": g.route.mainLane * a.dir,
		"v": 0.0, "twist": 0.0, "steering": 0.0, "blink": 0, "delay": 0.0, "still": 0.0}, true)
	a.goal = a.lane
	g.traffic[a.slot].transform = pose(g, a)
	a.waiting = true
	g.traffic[a.slot].visible = false


# The player's car wants this place. The car in it goes to the side or on
# ahead, with whatever stands in its own way. False when it is pinned.
func shove(g, slot: int, car: Transform3D, way: Vector3, pace: float, blow := {}, depth := 0, by := Transform3D()) -> bool:
	var a: Dictionary = actors[slot]
	var body = g.traffic[slot]
	if depth == 0: by = car
	var room := Contact.push_aside(car, way, pace, body.transform, HALF, func(p):
		return (g.road.body_clear(p, a.s, body.transform) and (depth == 0 or not overlaps(p, by))
			and not (g.pedestrian and contains(p, g.contact)) and not g.lights.hits(p, body.transform)))
	if room.is_empty(): return false
	for other in actors.size():
		if other == slot or not g.traffic[other].visible or not overlaps(room.pose, g.traffic[other].transform): continue
		if depth == 3 or not shove(g, other, room.pose, room.velocity.normalized(), pace * 0.6, {}, depth + 1, by): return false
	body.transform = room.pose
	a.shove = {"velocity": room.velocity, "spin": room.spin, "rest": 0.0}
	a.loose = true
	ways.erase(slot)
	if blow:
		a.shove.velocity = room.velocity * 0.4 + blow.velocity
		a.shove.spin = blow.spin if absf(blow.spin) > absf(room.spin) else room.spin
	settle(g, a)
	return true


# Read the slot back from where the body has ended up.
func settle(g, a: Dictionary):
	g.traffic[a.slot].position.y = g.road.car_y(g.traffic[a.slot].position, a.s)
	var at: Transform3D = g.traffic[a.slot].transform
	a.s = clampf(g.road.project(at.origin, a.s), g.route.start, g.route.end)
	var frame: Transform3D = g.road.frame(a.s)
	a.lane = (at.origin * frame).x
	a.goal = a.lane
	a.twist = angle_difference(g.road.pose(a.s, 0.0, a.dir).basis.get_euler().y, at.basis.get_euler().y)
	a.v = 0.0
	a.steering = 0.0
	a.delay = 0.0


func roll(g, a: Dictionary, dt: float):
	var body = g.traffic[a.slot]
	if absf(a.twist) > 1.1 and a.twist * a.shove.spin > 0: a.shove.spin = 0.0
	var going: Vector3 = a.shove.velocity
	if going.length() > 0.5:
		# What it rolls into is pushed along in turn.
		var next := Transform3D(body.transform.basis, body.transform.origin + going * dt)
		for other in actors.size():
			if other == a.slot or not g.traffic[other].visible or not overlaps(next, g.traffic[other].transform): continue
			shove(g, other, next, going.normalized(), going.length() * 0.8, {}, 1, g.car.transform)
	body.transform = Contact.coast(body.transform, a.shove, dt, func(p):
		return g.road.body_clear(p, a.s, body.transform) and not blocked(g, p, a.slot, actors.size()) and not g.lights.hits(p, body.transform))
	settle(g, a)
	a.blink = 2
	a.shove.rest = a.shove.rest + dt if a.shove.velocity.length() < 0.05 else 0.0
	if a.shove.rest > REST:
		a.erase("shove")
		a.blink = 0


# Plan the way from beside a post or wall back into the lane.
func back_out(g, a: Dictionary):
	var body = g.traffic[a.slot]
	var way := WayBack.new()
	way.start(body.transform, g.road.pose(a.s, g.route.mainLane * a.dir, a.dir), 0.8,
		func(p): return g.road.body_clear(p, a.s, body.transform),
		func(p): return blocked(g, p, a.slot, actors.size()))
	ways[a.slot] = {"way": way, "speed": 0.0, "held": 0.0}
	a.pinned = 0.0


func shuffle(g, a: Dictionary, dt: float):
	var now: Dictionary = ways[a.slot]
	var way: WayBack = now.way
	var body = g.traffic[a.slot]
	a.blink = 2
	a.still += dt
	if not way.ready:
		var until := Time.get_ticks_usec() + SEARCH_USEC
		while not way.think(1) and Time.get_ticks_usec() < until: pass
		if way.ready and way.plan.is_empty():
			# No room to turn. It goes once nobody is looking, or tries again.
			if body.global_position.distance_to(g.car.position) > 60 or not g.camera.is_position_in_frustum(body.global_position): dismiss(g, a)
			else: a.pinned = -5.0
			ways.erase(a.slot)
		return
	var next := way.drive(body.transform, now.speed, dt)
	if not g.road.body_clear(next.pose, a.s, body.transform) or blocked(g, next.pose, a.slot, actors.size()) or g.lights.hits(next.pose, body.transform):
		now.speed = 0.0
		now.held += dt
		if now.held > 2.0: back_out(g, a)
		return
	now.held = 0.0
	now.speed = next.speed
	body.transform = next.pose
	settle(g, a)
	if way.plan.is_empty():
		ways.erase(a.slot)
		a.blink = 0


static func blocked(g, t: Transform3D, slot: int, count: int) -> bool:
	if overlaps(t, g.car.transform) or (g.pedestrian and contains(t, g.contact)):
		return true
	for j in count:
		if j != slot and g.traffic[j].visible and overlaps(t, g.traffic[j].transform):
			return true
	return false


# src/traffic.js checks both the reserved lane and where the body still is.
static func occupies(a: Dictionary, b: Dictionary, lane: float) -> bool:
	return (
		((a.narrow or b.narrow) and absf(b.s - a.s) < 85)
		or absf(b.lane - lane) < 2.24
		or absf(b.get("physical", b.lane) - lane) < 2.39
		or absf(b.goal - lane) < 2.24
	)


static func clear_lane(a: Dictionary, stream: Array, lane: float) -> bool:
	for b in stream:
		if is_same(a, b) or not occupies(a, b, lane):
			continue
		var gap: float = (b.s - a.s) * a.dir
		if gap > 0:
			if gap <= maxf(14, a.v * 1.45 + (a.v - b.v) * 2):
				return false
		elif -gap <= maxf(13, b.v * 1.5 + (b.v - a.v) * 2):
			return false
	return true


static func change_lane(a: Dictionary, stream: Array, route: Dictionary, dt: float, no_pass: bool):
	var main: float = route.mainLane * a.dir
	var passing: float = route.passingLane * a.dir
	if a.lane == a.goal:
		var nearest := INF
		var wants := false
		for b in stream:
			var gap: float = (b.s - a.s) * a.dir
			if gap > 0 and gap < nearest and occupies(a, b, main):
				nearest = gap
				wants = (
					b.v < a.target - 1.2
					and gap < maxf(38, a.v * 2.8 + maxf(0, a.v - b.v) * 4)
				)
		if a.get("exit", false) or no_pass or not wants:
			if a.lane != main and clear_lane(a, stream, main):
				a.goal = main
		elif a.lane == main and clear_lane(a, stream, passing):
			a.goal = passing
		if a.lane != a.goal:
			a.delay = 0.78
			a.blink = 1 if a.goal == main else -1
	var before: float = a.lane
	if a.lane != a.goal:
		if a.delay > 0:
			a.delay -= dt
		else:
			var fraction: float = (a.lane - passing) / (main - passing)
			var rate := minf(1, a.v / 7) * (0.51 + 1.26 * maxf(0, sin(PI * fraction)))
			a.lane = move_toward(a.lane, a.goal, rate * dt)
			if absf(a.lane - a.goal) < 0.001:
				a.lane = a.goal
				a.blink = 0
	a.steering = -atan2((a.lane - before) * a.dir, maxf(5, a.v) * dt)


static func headway(a: Dictionary, other: float, gap: float, wet: float) -> float:
	var room := gap - (11 if a.narrow else 8)
	var reaction := (1.67 if a.get("player", false) else 2.12) + wet * 0.8
	var closing := maxf(0, a.v - other)
	var safe := maxf(0, other + (room - reaction * other) / (reaction + closing / 7))
	var left := maxf(0, room - 0.36 * closing)
	if a.get("player", false) and closing * closing > 2 * (6.1 - wet) * left:
		a.urgent = true
	return minf(safe, other + sqrt(2 * (5.1 - wet) * left))


# Too close to stop for a car that is waiting to pull out. It goes by instead,
# unless the waiting car's body is already in its lane.
static func passes(a: Dictionary, waiting: Dictionary, gap: float) -> bool:
	return (
		waiting.get("hold", false)
		and gap < 6.5 + a.v * a.v / 9.0
		and absf(waiting.physical - a.lane) >= 2.39
		and absf(waiting.physical - a.goal) >= 2.39
	)


# Before leaving a bay or turning across the road, wait until every car that
# could reach the player has gone by or has room to stop. Two cars that start
# together end up side by side, each stopped for the other.
func must_wait(g, x: float, yaw: float) -> bool:
	if not g.assist or g.turn_side: return false
	# Still moving over to the lane it will turn from.
	if driver.preparing and absf(x + g.direction * g.route.mainLane) > 0.35: return false
	var turning := absf(angle_difference(yaw, PI if g.direction < 0 else 0.0)) > 1.18
	var leaving: bool = g.rejoining and absf(x) > g.route.mainLane + 1.6 and absf(g.speed) < 0.3
	if not (turning or leaving) or absf(g.speed) > 4.6: return false
	for a in actors:
		if density == 0 or not g.traffic[a.slot].visible or not (turning or a.dir * x > 0): continue
		var gap: float = (g.station - a.s) * a.dir
		# A car already standing behind the player's own is no threat.
		if a.v < 0.1 and gap > 5.2 and absf(x - a.lane) < 2.39: continue
		if gap > -8.0 and gap < 6.5 + a.v * a.v / 9.0: return true
	return false


static func follow(a: Dictionary, stream: Array, main: float, wet: float, dt: float):
	a.urgent = false
	var hard := INF
	for b in stream:
		var gap: float = (b.s - a.s) * a.dir
		if gap <= 0 or passes(a, b, gap):
			continue
		if a.get("off", false) and absf(a.physical - b.get("physical", b.lane)) >= 2.39 and absf(a.physical - b.goal) >= 2.39:
			continue
		# Start opening a gap before an exit lane is available. Apply the
		# hard spacing limit only once the lanes actually intersect.
		var same := occupies(a, b, a.lane)
		var merging: bool = (
			(a.get("exit", false) and occupies(a, b, main))
			or (b.get("exit", false) and (a.lane == main or a.goal == main))
		)
		if same or merging or occupies(a, b, a.goal) or occupies(a, b, a.get("physical", a.lane)):
			a.cap = minf(a.cap, headway(a, b.v, gap, wet))
		if same:
			hard = minf(hard, maxf(0, (gap - 7.3) / dt))
	if not a.get("player", false):
		a.v = minf(hard, move_toward(a.v, a.cap, dt * (6.4 if a.v > a.cap else 2.2)))


func yield_cap(g, a: Dictionary, foot_x: float) -> float:
	var cap: float = a.cap
	var gap: float = (g.station - a.s) * a.dir
	var across := minf(absf(driver.physical - a.lane), absf(driver.physical - a.goal))
	if gap > 0 and not passes(a, driver, gap) and (driver.crossing or (driver.dir != a.dir and across < driver.width)):
		var speed: float = maxf(0, driver.along * a.dir)
		# The turn swings out along the road and back again. Leave room for it.
		var swing: float = 4.5 if g.turn_side or driver.hold else 0.0
		cap = minf(cap, headway(a, speed, gap - swing, g.rain))
	if driver.bay and a.dir != driver.dir:
		var distance: float = (g.route.destinations[g.destination].s - a.s) * a.dir
		if distance > 0:
			cap = minf(cap, sqrt(8 * maxf(0, distance - 15)))
	if g.pedestrian and (g.foot_s - a.s) * a.dir > 0:
		# Whoever stands in one of the two lanes is on the way across both.
		var out: float = foot_x * a.dir
		var crossing: bool = out > g.route.passingLane - 1.79 and out < g.route.mainLane + 1.79
		if crossing or minf(absf(foot_x - a.lane), absf(foot_x - a.goal)) <= 1.79:
			cap = minf(cap, headway(a, 0, absf(g.foot_s - a.s), g.rain))
	return minf(a.target, cap)


func update_driver(g):
	var frame: Transform3D = g.road.frame(g.station)
	var yaw: float = g.car.rotation.y - frame.basis.get_euler().y
	var dir: int = g.direction if g.assist else (1 if cos(yaw) >= 0 else -1)
	var x: float = (g.car.position * frame).x
	# A reversed destination during a pass still needs space to return in
	# the current stream. Switch streams only when the turn actually begins.
	var preparing: bool = (
		g.assist and g.rejoining and not g.turn_side and cos(yaw) * dir < -0.6
		and -x * dir > 0 and -x * dir < g.route.mainLane + 1.23
	)
	if preparing:
		dir = -dir
	var dest: Dictionary = g.route.destinations[g.destination]
	var remain := absf(dest.s - g.station)
	if not g.assist or driver.get("dir", 0) != dir or driver.get("manual", false):
		var lane: float = dir * g.route.mainLane if g.assist else x
		# Engaging alongside another car must still wait for a safe return.
		var inside: bool = x * dir < (g.route.mainLane + g.route.passingLane) / 2
		if g.assist and (not g.rejoining or preparing) and inside:
			lane = dir * g.route.passingLane
		driver = {"lane": lane, "goal": lane, "blink": 0, "delay": 0.0, "steering": 0.0}
	driver.player = true
	driver.manual = not g.assist
	driver.s = g.station
	driver.dir = dir
	driver.along = g.speed * cos(yaw)
	driver.v = absf(g.speed) if g.assist else maxf(0, driver.along * dir)
	driver.physical = x
	driver.width = 2.2 + 1.6 * absf(sin(yaw))
	driver.target = g.cruise_mph * g.route.mph
	driver.cap = driver.target
	driver.preparing = preparing
	driver.exit = preparing or (g.assist and remain < 210)
	driver.crossing = g.assist and (g.rejoining or remain < 48)
	# Across the road or on the shoulder at its stop: out of its lane's queue.
	driver.off = g.assist and not preparing and not g.rejoining and remain < 48 and (x * dir > g.route.mainLane + 1.6 or x * dir < 0)
	driver.bay = g.assist and not preparing and g.road.bay(dest, dir) * dir < -g.route.mainLane and remain < 105
	driver.narrow = g.road.limit(g.station, dir, g.rain) < 17
	driver.hold = must_wait(g, x, yaw)


func advance(g, a: Dictionary, before: float, dt: float):
	var old_s: float = a.s
	a.s += dt * a.v * a.dir
	if a.s > g.route.end or a.s < g.route.start:
		a.s = g.route.start if a.dir > 0 else g.route.end
		a.loose = false
	var next := pose(g, a)
	# Only a car knocked out of its lane can have a post or a wall ahead.
	var walled: bool = a.get("loose", false) and not g.road.body_clear(next, a.s, g.traffic[a.slot].transform)
	a.pinned = a.get("pinned", 0.0) + dt if walled else 0.0
	if walled: a.blink = 2
	if a.pinned > PINNED: back_out(g, a)
	if walled or blocked(g, next, a.slot, actors.size()) or g.lights.hits(next, g.traffic[a.slot].transform):
		a.s = old_s
		a.lane = before
		a.v = 0.0
		a.steering = 0.0
	else:
		a.twist *= exp(-a.v * dt * 0.35)
		g.traffic[a.slot].transform = next
		if absf(a.lane - g.route.mainLane * a.dir) < 0.3 and absf(a.twist) < 0.03: a.loose = false


func update(g, dt: float) -> float:
	if density == 0 and not g.assist:
		driver.clear()
		return INF
	update_driver(g)
	# Coming back from the shoulder too, once the car points along the road.
	if g.assist and not driver.preparing and not g.turn_side and (not g.rejoining or cos(g.car.rotation.y - g.road.frame(g.station).basis.get_euler().y) * driver.dir > 0.6): driver.cap = minf(driver.cap, g.lights.cap(driver, g.rain))
	var foot_x: float = (g.contact * g.road.frame(g.foot_s)).x if g.pedestrian else INF
	var streams := {1: [], -1: []}
	streams[driver.dir].append(driver)
	for a in actors:
		if density and a.waiting:
			a.waiting = blocked(g, g.traffic[a.slot].transform, a.slot, actors.size())
			g.traffic[a.slot].visible = not a.waiting
		if density and g.traffic[a.slot].visible:
			a.cap = g.road.limit(a.s, a.dir, g.rain)
			a.narrow = a.cap < 17
			a.cap = minf(a.cap, g.lights.cap(a, g.rain))
			streams[a.dir].append(a)
			# Knocked across the line, it stands in the way over there too.
			if a.lane * a.dir < 1.6:
				streams[-a.dir].append({"s": a.s, "lane": a.lane, "goal": a.lane, "v": 0.0, "dir": -a.dir,
					"narrow": false, "thing": true})
	for sign_dir in streams:
		var stream: Array = streams[sign_dir]
		stream.sort_custom(func(a, b): return (a.s - b.s) * sign_dir > 0)
		for a in stream:
			var player := is_same(a, driver)
			if (player and driver.manual) or a.has("thing"):
				continue
			if a.has("shove"):
				roll(g, a, dt)
				continue
			if ways.has(a.get("slot", -1)):
				shuffle(g, a, dt)
				continue
			var before: float = a.lane
			var no_pass: bool = g.road.limit(a.s + 55 * a.dir, a.dir, g.rain) < 22
			change_lane(a, stream, g.route, dt, no_pass or (player and g.rejoining))
			if not player:
				a.cap = yield_cap(g, a, foot_x)
			follow(a, stream, g.route.mainLane * a.dir, g.rain, dt)
			if not player:
				advance(g, a, before, dt)
				a.still = a.still + dt if a.v < 0.1 else 0.0
				# Out of the sight of whoever plays, who may have left the car a long way behind.
				if a.still > LOST and absf(a.s - g.station) > OUT_OF_SIGHT and (g.driving or absf(a.s - g.foot_s) > OUT_OF_SIGHT): dismiss(g, a)
	return driver.cap if g.assist else INF


static func contains(t: Transform3D, p: Vector3) -> bool:
	var q := p * t
	return absf(q.x) < 1.265 and absf(q.z) < 2.645


static func overlaps(a: Transform3D, b: Transform3D) -> bool:
	if a.origin.distance_squared_to(b.origin) > 28:
		return false
	for axis in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		var width := (absf(axis.dot(a.basis.x)) + absf(axis.dot(b.basis.x))) * 1.02
		var length := (absf(axis.dot(a.basis.z)) + absf(axis.dot(b.basis.z))) * 2.4
		if absf(axis.dot(a.origin - b.origin)) >= width + length:
			return false
	return true
