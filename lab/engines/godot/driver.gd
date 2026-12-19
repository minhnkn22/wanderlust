extends RefCounted
# A local gameplay probe. Measurements use the reference replay instead.
var road
var vehicle: Vector2
var feet: Vector2
var speed = 0.
var heading = 0.
var steer = 0.
var yaw = 0.
var pitch = 0.
var gait = 0.
var facing = 0.
var lift = 0.
var vertical = 0.
var driving = false
var view = 0
var light = 0
var walking = false


func _init(layout):
	road = layout
	start(0)


func start(index):
	view = index
	driving = view == 2
	heading = 0.
	pitch = 0.
	yaw = 0. if driving else -PI / 2
	facing = yaw
	speed = 0.
	steer = 0.
	gait = 0.
	walking = false
	lift = 0.
	vertical = 0.
	feet = Vector2(-9.2, 0)
	vehicle = Vector2(road.parking[0], road.parking[1])
	match view:
		1:
			feet = Vector2(-8, 0)
		2:
			vehicle = Vector2(-road.axis + 1.85, 32)
		3:
			feet = Vector2(1.2, 0)
		4:
			feet = Vector2(-9.7, -19)
			yaw = atan2(-3.7, -28.)


func height(at):
	if at.x >= -.42 and abs(at.y) < 1.2:
		return .13
	return (
		road.grade * at.y
		+ (.113 if at.x > -road.curb or at.x < road.curb - road.axis * 2 else -.018)
	)


func blocked(at, foot = true):
	var r = .24 if foot else .97
	if abs(at.y) > road.extent - r or at.x < -2. * road.axis + (1. if foot else road.curb) + r:
		return true
	if foot:
		if (
			(at.x > -1. - r and abs(at.y) > .92 - r and at.x < .5 + r)
			or at.x > 7.56 - r
			or (at.x > 0 and abs(at.y) > 2.58 - r)
		):
			return true
		var local = (at - vehicle).rotated(heading)
		if abs(local.x) < 1.02 + r and abs(local.y) < 2.39 + r:
			return true
		for z in road.trees:
			if at.distance_to(Vector2(-road.curb + .68, z)) < r + .23:
				return true
	elif at.x > -road.curb - r:
		return true
	for z in road.bays:
		if abs(at.x - road.parking[0]) < 1.02 + r and abs(at.y - z) < 2.39 + r:
			return true
	return false


func board():
	if driving:
		if abs(speed) > .8:
			return "Stop the car first"
		for offset in [-1.65, 1.65, -2.4, 2.4]:
			var at = vehicle + Vector2(offset, 0).rotated(-heading)
			if not blocked(at):
				feet = at
				driving = false
				view = 1
				speed = 0.
				pitch = 0.
				yaw = heading
				facing = yaw
				return "On foot"
		return "Pull away from the curb"
	if feet.distance_to(vehicle) >= 4.:
		return "Approach the white Model Y or press 3"
	driving = true
	view = 2
	yaw = 0.
	pitch = 0.
	lift = 0.
	vertical = 0.
	return "Driving"


func update(dt, f, side, fast, brake):
	var axis = Vector2(-sin(yaw), -cos(yaw))
	if driving:
		steer = move_toward(steer, side, dt * 3.)
		speed = move_toward(speed, 0., dt * (10. if brake else (1.7 if f == 0 else 0.)))
		if not brake:
			speed = clampf(
				speed + dt * f * (8. if speed * f < 0. else (5. if f > 0 else 3.2)), -7., 18.
			)
		var angle = (
			heading
			+ (
				dt
				* speed
				* tan(steer * road.model.turn / (1. + .029 * speed * speed))
				/ road.model.axle
			)
		)
		var direction = Vector2(-sin(angle), -cos(angle))
		var to = vehicle + direction * speed * dt
		for shift in [-1.49, 0., 1.49]:
			if blocked(to + shift * direction, false):
				speed = 0.
				return
		vehicle = to
		heading = angle
		return
	if view == 0 and (f or side):
		view = 1
	if brake and lift <= 0:
		vertical = 3.8
	vertical -= dt * 9.81
	lift = maxf(0, lift + vertical * dt)
	var d = (f * axis + side * axis.rotated(-PI / 2)).normalized() * dt * (3.8 if fast else 1.78)
	if blocked(feet + Vector2(d.x, 0)):
		d.x = 0
	if blocked(feet + d):
		d.y = 0
	walking = d.length() > .00001
	if walking:
		feet += d
		gait = fposmod(gait + d.length() / 1.52, 1.)
		facing = atan2(-d.x, -d.y)


func frame():
	var aim = yaw + (heading if driving else 0.)
	var d = Vector3(-sin(aim) * cos(pitch), sin(pitch), -cos(aim) * cos(pitch))
	var first = view in [3, 4] or (not driving and feet.x > -2.4)
	var h = height(feet) + lift
	var pos = Vector3(feet.x, h + 1.63, feet.y)
	var target = pos + d
	var fov = 66.
	if view == 0:
		pos = Vector3(-16.65, 4.45, -5.8)
		target = (
			pos
			+ Vector3(
				-sin(aim - .415) * cos(pitch), sin(pitch + .131), -cos(aim - .415) * cos(pitch)
			)
		)
		fov = 62.
	elif not first:
		var p = vehicle if driving else feet
		var y = road.grade * p.y + 1.02 if driving else h + 1.12
		var offset = 6.88 if driving else 3.45
		var eye = p - Vector2(d.x, d.z) * offset
		eye.x = clampf(eye.x, -road.axis * 2 + 1.15, -1.05)
		pos = Vector3(
			eye.x, maxf(height(eye) + .46, y + (1.86 if driving else .86) - d.y * offset), eye.y
		)
		target = Vector3(p.x + d.x * 1.35, y + d.y, p.y + d.z * 1.35)
		fov = 61. if driving else 59.
	return [
		pos.x,
		pos.y,
		pos.z,
		target.x,
		target.y,
		target.z,
		fov,
		vehicle.x,
		vehicle.y * road.grade - .018,
		vehicle.y,
		-atan(road.grade * cos(heading)),
		heading,
		-atan(road.grade * sin(heading)),
		light,
		feet.x,
		h,
		feet.y,
		facing + PI,
		int(view != 0 and not first and not driving),
		gait if walking else -1.
	]
