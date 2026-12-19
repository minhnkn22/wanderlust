extends RefCounted
# Deterministic two-way stream. Keep stable node slots across resets and loads.
var actors := []
var density := 2


func reset(g):
	actors.clear()
	var length: float = g.route.end - g.route.start
	for i in g.traffic.size():
		var dir := 1 if i % 2 == 0 else -1
		var s: float = (
			g.route.start
			+ fposmod(g.station - g.route.start + length * (i + 0.5) / g.traffic.size(), length)
		)
		var lane: float = g.route.mainLane if i % 4 < 2 else g.route.passingLane
		var target: float = 18.0 + (i * 7) % 11
		actors.append({"s": s, "lane": lane * dir, "dir": dir, "target": target, "v": target})
	place(g)


func place(g):
	for i in actors.size():
		var a: Dictionary = actors[i]
		g.traffic[i].visible = density > 0 and (density > 1 or i % 4 < 2)
		g.traffic[i].transform = g.road.pose(a.s, a.lane, a.dir)
		# A hidden car can be frozen where the player has since parked.
		# Bring it back at the route entrance instead of trapping the player.
		if g.traffic[i].visible and obstructed(g, g.traffic[i].transform):
			a.s = g.route.start if a.dir > 0 else g.route.end
			g.traffic[i].transform = g.road.pose(a.s, a.lane, a.dir)
			g.traffic[i].visible = not obstructed(g, g.traffic[i].transform)


static func obstructed(g, pose: Transform3D) -> bool:
	return overlaps(pose, g.car.transform) or (not g.driving and contains(pose, g.feet))


static func headway(v: float, other: float, gap: float, wet: float, player: bool) -> float:
	var space := maxf(0, gap - 8)
	var reaction := (1.67 if player else 2.12) + wet * 0.8
	var closing := maxf(0, v - other)
	var safe := maxf(0, other + (space - reaction * other) / (reaction + closing / 7))
	return minf(safe, other + sqrt(2 * (5.1 - wet) * maxf(0, space - 0.36 * closing)))


func update(g, dt: float) -> float:
	if density == 0:
		return INF
	var lane: float = (g.car.position * g.road.frame(g.station)).x
	var player_v: float = (
		g.speed * cos(g.car.rotation.y - g.road.frame(g.station).basis.get_euler().y)
	)
	var foot_s: float = g.foot_s
	var foot_x: float = (g.feet * g.road.frame(foot_s)).x
	var player_cap := INF
	var turning: bool = g.assist and g.rejoining
	for i in actors.size():
		if not g.traffic[i].visible:
			continue
		var a: Dictionary = actors[i]
		var cap := minf(a.target, g.road.limit(a.s, a.dir, g.rain))
		var gap: float = (g.station - a.s) * a.dir
		var same := absf(lane - a.lane) < 2.3
		var merge: bool = (
			turning or (g.assist and absf(g.station - g.route.destinations[g.destination].s) < 48)
		)
		if gap > 0 and (same or merge):
			cap = minf(cap, headway(a.v, maxf(0, player_v * a.dir), gap, g.rain, false))
		if not g.driving and absf(foot_x - a.lane) < 1.7 and (foot_s - a.s) * a.dir > 0:
			cap = minf(cap, headway(a.v, 0, absf(foot_s - a.s), g.rain, false))
		if (
			g.assist
			and a.dir == g.direction
			and -gap > 0
			and (same or absf(a.lane) == g.route.mainLane)
		):
			player_cap = minf(player_cap, headway(g.speed, a.v, -gap, g.rain, true))
		for j in actors.size():
			if i == j or not g.traffic[j].visible:
				continue
			var b: Dictionary = actors[j]
			var d: float = (b.s - a.s) * a.dir
			if a.lane == b.lane and d > 0:
				cap = minf(cap, headway(a.v, b.v, d, g.rain, false))
		a.v = move_toward(a.v, cap, dt * (6.4 if a.v > cap else 2.2))
		var s: float = a.s + dt * a.v * a.dir
		if s > g.route.end or s < g.route.start:
			s = g.route.start if a.dir > 0 else g.route.end
		var next: Transform3D = g.road.pose(s, a.lane, a.dir)
		if obstructed(g, next):
			a.v = 0.0
			continue
		var busy := false
		for j in actors.size():
			if (
				i != j
				and g.traffic[j].visible
				and next.origin.distance_squared_to(g.traffic[j].position) < 48
				and actors[j].lane == a.lane
			):
				busy = true
				break
		if busy:
			a.v = 0.0
		else:
			a.s = s
			g.traffic[i].transform = next
	return player_cap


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
