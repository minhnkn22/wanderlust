extends RefCounted


# Native translation of the Model Y path in powertrain, tireForces, handling
# and journey. The controller proposes a continuous pose. Game checks contact.
static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


# Below parking speed the rear tyres roll along the car's centreline.
# Fade to the existing dynamic slip model between 15 and 27 km/h.
static func parking_weight(speed: float) -> float:
	return 1.0 - smoothstep(4.2, 7.5, absf(speed))


# Hungry, thirsty or in need of a stop: one drives no faster than this, and the car by itself neither.
const SPENT := 15.0


static func spent(g) -> bool: return minf(g.food, minf(g.water, g.comfort)) <= 0


static func manual(g, dt: float, pedal: float, key: float, hand: bool) -> Transform3D:
	var car: Dictionary = g.route.vehicle
	var rate := 20 if not key else (14 if g.steer * key < 0 else 8)
	g.steer = key + (g.steer - key) * exp(-rate * dt)
	if g.battery <= 0:
		pedal = 0
	var v := absf(g.speed)
	var grip: float = 1.0 - 0.24 * g.rain
	var limit: float = SPENT if spent(g) else car.top
	var brake := 0.127 + 0.000162 * v * v + (8 if v > limit else 0)
	var drive := 0.0
	if hand:
		brake += 11.2 * grip
	elif pedal * g.speed < 0:
		brake += 10.1 * grip
	elif pedal == 0:
		brake += minf(v * 2, 1.88)
	else:
		drive = pedal * (minf(7.76 * grip, 177 / maxf(v, 1)) if pedal > 0 else 4.4)
	var speed := clampf(move_toward(g.speed, 0, dt * brake) + dt * drive, -10, car.top)
	var acceleration: float = (speed - g.speed) / dt
	var carry: bool = g.slide * g.steer > 0 and pedal > 0
	var target := 0.0
	if hand or carry:
		target = (
			signf(g.steer)
			* clampf((absf(g.steer) - 0.16) / 0.42, 0, 1)
			* clampf((g.speed - 4) / 5, 0, 1)
		)
	rate = 12 if hand else (5 if carry else (16 if g.slide * g.steer < 0 else 8))
	g.slide = target + (g.slide - target) * exp(-rate * dt)
	if absf(g.slide) < 0.012:
		g.slide = 0.0
	var slide := absf(g.slide)
	v = absf(speed)
	var lock := tan(car.turn)
	var ratio: float = v * v * lock / (car.authority * car.axle)
	g.wheel_angle = g.steer * atan(lock / sqrt(1 + ratio * ratio))
	var capacity: float = car.authority * (1.0 - 0.21 * g.rain)
	var front: float = (
		capacity * (0.5 - clampf(acceleration * car.chassis.lever / (9.81 * car.axle), -0.27, 0.27))
	)
	var rear := capacity - front
	var share: float = 0.37 if hand else (0.68 if acceleration * speed < 0 else car.frontDrive)
	var a := minf(front, absf(acceleration) * share)
	var b := minf(rear, absf(acceleration) * (1 - share))
	var lateral := (
		sqrt(maxf(0, front * front - a * a))
		+ sqrt(maxf(0, rear * rear - b * b)) * (0.12 if hand else 1 - 0.82 * slide)
	)
	var available := maxf(capacity * 0.48, lateral)
	var cap := (capacity * 1.55 if hand else available + capacity * 0.76 * slide) / maxf(5, v)
	var omega: float = speed * tan(g.wheel_angle) / car.axle
	var yaw: float = (
		g.car.rotation.y + clampf(omega * (1.65 if hand else 1 + 0.48 * slide), -cap, cap) * dt
	)
	var slip := angle_difference(g.heading, yaw)
	# Once stopped, relax the slip heading without rotating the parked car.
	if not hand and speed != 0.0 and absf(slip) > 0.045:
		var correction := (
			(slip - clampf(slip, -0.045, 0.045)) * (1 - exp(-4.5 * (1 - absf(g.steer)) * dt))
		)
		yaw -= correction
		slip -= correction
	var response: float = 3.0 if hand else (10 + car.grip) * (1 - 0.22 * g.rain)
	var follow: float = (slip - (0.0 if hand else g.slide * 0.265)) * (1 - exp(-response * dt))
	var step := (capacity * 0.43 if hand else available * 1.55) * dt / maxf(3, v)
	g.heading += slip - clampf(slip - clampf(follow, -step, step), -0.38, 0.38)
	speed += (signf(acceleration) * (a + b) - acceleration) * dt
	g.speed = speed * exp(-absf(sin(slip)) * dt * (1.2 if hand else 0.38 - 0.17 * slide))
	var travel: float = g.speed * dt
	var motion := forward(g.heading) * travel
	var weight := parking_weight(g.speed) * (1.0 - slide)
	if weight > 0.0 and not hand:
		# Integrate at the rear axle, then return to the centre used by
		# body collision, camera and saves. Midpoint avoids radius division.
		var start: float = g.car.rotation.y
		var half_turn := (yaw - start) * .5
		var chord := sin(half_turn) / half_turn if absf(half_turn) > .00001 else 1.0
		var axle_motion := forward(start + half_turn) * travel * chord
		var shift: Vector3 = (forward(yaw) - forward(start)) * (car.axle * .5)
		motion = motion.lerp(axle_motion + shift, weight)
	return Transform3D(Basis(Vector3.UP, yaw), g.car.position + motion)


static func cruise(g, dt: float, traffic_cap: float) -> Transform3D:
	var dir: int = g.direction
	var road = g.road
	var here: Transform3D = road.frame(g.station)
	var dest: Dictionary = g.route.destinations[g.destination]
	var remain: float = (dest.s - g.station) * dir
	var cap := minf(g.cruise_mph * g.route.mph, road.limit(g.station, dir, g.rain))
	if spent(g): cap = minf(cap, SPENT)
	cap = minf(cap, minf(traffic_cap, sqrt(4.25 * maxf(0, remain - 0.42))))
	var yaw: float = g.car.rotation.y
	var error := angle_difference(yaw, here.basis.get_euler().y + (PI if dir < 0 else 0))
	var lateral: float = (g.car.position * here).x
	var driver: Dictionary = g.flow.driver
	var inner: float = g.route.passingLane + 0.19 * clampf((16 - cap) / 9, 0, 1)
	var lane: float = dir * (g.route.mainLane if driver.preparing else maxf(driver.lane * dir, inner))
	var bay: float = road.bay(dest, dir)
	var pullout: bool = absf(bay) > g.route.mainLane
	# The further across, the earlier it begins.
	var begin: float = 5.0 + maxf(26.0, absf(bay - lane) * 2.1)
	var goal := lerpf(lane, bay, 1 - smoothstep(5, begin, remain)) if pullout else lane
	if g.rejoining and (remain < begin or (absf(goal - lateral) < 0.35 and absf(error) < 0.12)):
		g.rejoining = false
	var turn := absf(error) > 1.18
	if not turn and g.turn_side:
		# Hold the arc while straightening now would carry past the lane.
		turn = absf(error) > 0.1 and absf(goal - lateral) < 4.4 * (1 - cos(error)) + 0.3
		if not turn:
			g.turn_side = 0.0
	if turn:
		cap = minf(cap, 4.4)
	elif g.rejoining:
		cap = minf(cap, 6.4)
	elif pullout and (bay * dir < 0 or absf(bay) > g.route.mainLane + 5.0) and remain < begin:
		cap = minf(cap, 5.8)
	var hold: bool = driver.get("hold", false)
	if hold: cap = 0.0
	var accel := minf(4.2, 140 / maxf(g.speed, 1))
	var urgent: bool = driver.urgent or (driver.has("stops") and driver.get("brakes", 0.0) > 4.0)
	var request := clampf((cap - g.speed) * 2, -9 if urgent else -6, accel)
	var jerk := 64 if urgent else (20 if cap < g.speed - 2 else 5)
	g.thrust = move_toward(g.thrust, request, dt * jerk)
	if remain < 3 and g.speed > 2:
		g.thrust = minf(g.thrust, -0.45 * g.speed)
	var before: float = g.speed
	g.speed += g.thrust * dt
	if (before - cap) * (g.speed - cap) <= 0:
		g.speed = cap
		g.thrust = 0.0
	var ds: float = (before + g.speed) * 0.5 * dt
	var speed := absf(g.speed)
	var lead := clampf(speed * 0.62, 7.5 if g.rejoining else 4.15, 32)
	var preview: float = driver.dir * tan(driver.steering) * minf(lead, speed * 0.32)
	var offset := goal - preview
	var aim: Vector3 = road.pose(g.station + dir * lead, offset).origin - g.car.position
	var curvature: float = -2 * aim.dot(g.car.basis.x) / maxf(1, aim.length_squared())
	var yaw_cap := minf(speed / 4.4, 7.4 / maxf(speed, 0.1))
	var angular := clampf(curvature * speed, -yaw_cap, yaw_cap)
	var returning: bool = driver.preparing and absf(lateral + lane) > 0.35
	if turn and not g.turn_side and (hold or absf(error) > PI / 2 and (speed > 4.45 or returning)):
		# Still travelling away from the stop. Brake along the present lane
		# first, since the turn only fits the road at its 4.4 m radius.
		var entry: float = driver.lane - preview if driver.preparing else -lane
		aim = road.pose(g.station - dir * lead, entry).origin - g.car.position
		curvature = -2 * aim.dot(g.car.basis.x) / maxf(1, aim.length_squared())
		angular = clampf(curvature * speed, -yaw_cap, yaw_cap)
	elif turn:
		# Choose the inward arc at an ambiguous 180-degree departure.
		if not g.turn_side:
			g.turn_side = signf(error) if absf(error) < 2.6 else signf(-dir * lateral)
			if not g.turn_side:
				g.turn_side = 1.0
		angular = g.turn_side * yaw_cap
	g.yaw_rate += (angular - g.yaw_rate) * (1 - exp(-17 * dt))
	var mid: float = yaw + g.yaw_rate * dt * 0.5
	g.heading = yaw + g.yaw_rate * dt
	g.wheel_angle = atan(g.yaw_rate * g.route.vehicle.axle / maxf(speed, 0.1))
	g.steer = clampf(g.wheel_angle / g.route.vehicle.turn, -1, 1)
	return Transform3D(Basis(Vector3.UP, g.heading), g.car.position + forward(mid) * ds)
