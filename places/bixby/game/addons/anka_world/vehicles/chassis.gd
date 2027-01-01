extends RefCounted
# Sprung body over planted wheels. Default tuning for a passenger vehicle.
# Vehicle frame: -Z forward, +X right, +Y up. Angles in radians.
# The road controller still owns position and yaw.
var pitch := 0.0
var roll := 0.0
var heave := 0.0
var bump := 0.
var bump_speed := 0.
# Occupant offsets in car metres, applied to the seated eye only.
var sway := 0.0
var surge := 0.0
var pitch_rate := 0.0
var roll_rate := 0.0
var last_speed := 0.0
var last_yaw := 0.0
var travel := 0.0
var fresh := true
var _centre := 0.0
var _arms := Vector2.ZERO
var _limit := 0.0


# Estimate the tilt centre from the axle heights. A rotation about the road
# pulls the arches across the tyres. Single-track vehicles lean separately.
func mount(sheet: Dictionary) -> void:
	var height := INF
	var wheels := 0
	_centre = 0.0
	_arms = Vector2.ZERO
	_limit = 0.0
	for part in sheet.parts.values():
		if part.role != "wheel": continue
		var at: Array = part.pivot
		height = minf(height, at[1])
		_arms = _arms.max(Vector2(absf(at[2]), absf(at[0])))
		wheels += 1
	if wheels >= 4 and height > 0.0:
		_centre = height
		# Estimated working travel at an axle end in metres, before road grain.
		_limit = sheet.get("bump_travel", .025)
	elif wheels == 2:
		# Some scooters carry luggage or trim close to the back wheel. Retain
		# the road-level pivot. Only a fitted sheet limits pitch.
		_limit = sheet.get("bump_travel", 0.0)


func reset():
	pitch = 0.0
	roll = 0.0
	heave = 0.0
	bump = 0.
	bump_speed = 0.
	sway = 0.0
	surge = 0.0
	pitch_rate = 0.0
	roll_rate = 0.0
	fresh = true


# `lever` is the height of the centre of mass above the axles in metres.
func update(dt: float, speed: float, yaw: float, lever: float, parked := false):
	if dt <= 0:
		return
	if fresh:
		last_speed = speed
		last_yaw = yaw
		fresh = false
	var longitudinal := clampf((speed - last_speed) / dt, -12.0, 12.0)
	var lateral := clampf(sin(angle_difference(last_yaw, yaw)) * speed / dt, -10.0, 10.0)
	last_speed = speed
	last_yaw = yaw
	if parked:
		longitudinal = 0.0
		lateral = 0.0
	var count := ceili(dt * 90)
	var h := dt / count
	for i in count:
		pitch_rate += h * (118 * (longitudinal * 0.0027 - pitch) - 14.6 * pitch_rate)
		roll_rate += h * (93 * (-lateral * lever * 0.009 - roll) - 12.8 * roll_rate)
		# The road wheels remain planted while the sprung mass compresses
		# and rebounds. Estimated 1.9 Hz ride frequency with 0.44 damping.
		bump_speed -= h * (144. * bump + 10.5 * bump_speed)
		bump = clampf(bump + h * bump_speed, -.065, .052)
		pitch += pitch_rate * h
		roll += roll_rate * h
	pitch = clampf(pitch, -0.074, 0.074)
	roll = clampf(roll, -0.095, 0.095)
	# Coarse aggregate reaches the body as a few millimetres of travel.
	# Distance, not time, drives it, so a parked car is still.
	travel += absf(speed) * dt
	var grain := sin(travel * 1.9) * 0.6 + sin(travel * 4.7 + 1.3) * 0.4
	var target := 0.0028 * grain * smoothstep(1.0, 14.0, absf(speed))
	heave = lerpf(heave, target, 1.0 - exp(-17 * dt))
	var settle := 0.0 if parked else 1.0
	sway = lerpf(sway, settle * clampf(lateral * 0.0048, -0.036, 0.036), 1.0 - exp(-6.7 * dt))
	surge = lerpf(surge, settle * clampf(longitudinal * 0.0049, -0.048, 0.026), 1.0 - exp(-7.6 * dt))


# Brake dive and cornering can compress the same corner. Ease through the
# last quarter of its travel with a continuous slope. Leave the oscillator
# alone so the body comes off the stop smoothly. Wheels use the inverse.
func body() -> Transform3D:
	var load := absf(bump) + absf(pitch) * _arms.x + absf(roll) * _arms.y
	var scale := 1.0
	if _limit > 0 and load > .75 * _limit:
		var room := .25 * _limit
		var excess := load - .75 * _limit
		scale = (_limit - room + room * excess / (room + excess)) / load
	var tilt := Basis(Vector3.RIGHT, pitch * scale + heave * .15) * Basis(Vector3.BACK, roll * scale)
	return Transform3D(tilt, Vector3.UP * (_centre + heave + bump * scale) - tilt.y * _centre)


## A short hit below the sprung mass. Delta-v in car axes, m/s. The normal
## acceleration filter only sees one limited tick of this impulse. Estimated
## low bumper moment arm and rates, with stops at the existing travel limits.
func shock(delta_v: Vector3) -> void:
	bump_speed = clampf(bump_speed + delta_v.y - .058 * Vector2(delta_v.x,delta_v.z).length(), -1.1, .92)
	pitch_rate = clampf(pitch_rate - delta_v.z * 0.095, -1.35, 1.35)
	roll_rate = clampf(roll_rate + delta_v.x * 0.17, -1.8, 1.8)
