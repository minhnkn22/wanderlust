extends RefCounted
## Rest both tyres of a leaning scooter on the road, including the turn of its
## slanted fork. Each tread is an ellipse revolved about the axle. See
## tools/vehicles/special_scooters.py for the dimensions of that ellipse.
## Fit once per model. The correction leaves the traffic route unchanged.

var _front: Vector3
var _rear: Vector3
var _front_tread: Vector3
var _rear_tread: Vector3
var _pivot: Vector3
var _axis: Vector3
var _lock: float


static func _point(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


# Two crown semiaxes and the radius at which the ellipse turns.
static func _tread(part: Dictionary) -> Vector3:
	return Vector3(part.crown[0], part.crown[1], part.radius - part.crown[1])


func fit(sheet: Dictionary) -> bool:
	var wheels := 0
	_front_tread = Vector3.ZERO
	_rear_tread = Vector3.ZERO
	_axis = Vector3.ZERO
	for part: Dictionary in sheet.get("parts", {}).values():
		if part.role == "fork" and _axis == Vector3.ZERO:
			_pivot = _point(part.pivot)
			_axis = _point(part.axis).normalized()
			_lock = part.get("lock", .70)
		if part.role != "wheel": continue
		if not part.has("crown") or not part.crown is Array or part.crown.size() != 2: return false
		var shape := _tread(part)
		if not shape.is_finite() or shape[shape.min_axis_index()] <= 0: return false
		if part.has("on"):
			_front = _point(part.pivot)
			_front_tread = shape
		else:
			_rear = _point(part.pivot)
			_rear_tread = shape
		wheels += 1
	return wheels == 2 and _axis.y > .5 and _rear.z - _front.z > .5 and _front_tread.z > 0 and _rear_tread.z > 0


# First component is how far to lift the hub, second the station of the
# contact patch. The ellipse's support in a given direction is the length
# of that direction times its radii. Its derivative gives the offset of
# the contact patch along a steered wheel.
static func _contact(tread: Vector3, hub: Vector3, axle: Vector3, up: Vector3) -> Vector2:
	var k := up.dot(axle)
	var radial := sqrt(maxf(0.0001, 1.0 - k*k))
	var a := tread.x * tread.x
	var b := tread.y * tread.y
	var reach := sqrt(b + (a - b) * k*k)
	var offset := k * ((a - b) / reach - tread.z / radial)
	return Vector2(tread.z * radial + reach - up.dot(hub), hub.z - axle.z * offset)


# With no steering the contact stays at the axle station. The plane of
# the wheel contributes cos(lean) and the crown its elliptical support.
static func _rise(tread: Vector3, hub: Vector3, up: Vector3) -> float:
	return Vector2(tread.x * up.x, tread.y * up.y).length() + tread.z * up.y - up.dot(hub)


## Lean and settle a moving, distant copy with a straight fork in one
## operation. Pitch is about the road's transverse axis before the lean.
func straight_fork(lean: float) -> Transform3D:
	if lean == 0.: return Transform3D.IDENTITY
	var up := Vector3(sin(lean), cos(lean), 0.)
	var front := _rise(_front_tread, _front, up)
	var rear := _rise(_rear_tread, _rear, up)
	var pitch := (front - rear) / (_rear.z - _front.z)
	return Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, lean), Vector3(0., rear + pitch * _rear.z, 0.))


## A small rigid correction after leaning, before applying the suspension.
## Both axles, the stand and the rider share it. Moving light copies use a straight
## fork. Parked copies retain the same pose at every distance.
func settle(lean: float, bend: float) -> Transform3D:
	if lean == 0.0 and bend == 0.0: return Transform3D.IDENTITY
	var up := Vector3(sin(lean), cos(lean), 0)
	# Match Car.bar_angle, with the local road as the reference plane.
	var hub := _front
	var axle := Vector3.RIGHT
	if bend != 0.0:
		var turn := clampf(atan(tan(bend) * maxf(sqrt(.1), up.y) / _axis.y), -_lock, _lock)
		var fork := Basis(_axis, turn)
		hub = _pivot + fork * (_front - _pivot)
		axle = fork.x
	var front := _contact(_front_tread, hub, axle, up)
	var rear := _contact(_rear_tread, _rear, Vector3.RIGHT, up)
	# First-order pitch through the two contact patches. The correction
	# is under one degree even when the steering opposes full lean.
	var pitch := (front.x - rear.x) / (rear.y - front.y)
	return Transform3D(Basis(Vector3(up.y, -up.x, 0), pitch), up * (rear.x + pitch * rear.y))
