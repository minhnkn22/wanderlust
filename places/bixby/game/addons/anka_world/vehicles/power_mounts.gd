extends RefCounted
## Internal suspension of one drive unit. Jolt already carries its mass.
## All poses, rates and support displacements below are in chassis space.
const Bay := preload("bay.gd")
const Wreck := preload("wreck.gd")
const HZ := 240.
const G := Vector3.DOWN * 9.81
var failed := 0
var offset := Vector3.ZERO
var rotation := Vector3.ZERO
var power := 1.
var electric := false
var _shell: RigidBody3D
var _bay: Bay
var _wreck: Wreck
var _pivot: Vector3
var _mass: float
var _inertia: Vector3
var _rate: float
var _damping: float
var _arms := PackedVector3Array()
var _anchors := PackedVector3Array()
var _plastic := PackedVector3Array()
var _strain := PackedFloat32Array()
var _carrier := Vector3.ZERO
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _last := Vector3.ZERO
var _last_spin := Vector3.ZERO
var _dirty := true


func _init(shell: RigidBody3D, bay: Bay) -> void:
	_shell = shell
	_bay = bay
	if not is_instance_valid(bay) or bay.power_pivot == Vector3.ZERO: return
	_pivot = bay.power_pivot
	electric = bay.electric
	var car = shell.get("car")
	if car: _wreck = car.wreck
	if _wreck: _wreck.changed.connect(_dent)
	# Estimated supported mass, diagonal inertia and bushing properties.
	_mass = 96. if electric else 208.
	_inertia = Vector3(4., 9., 7.5) if electric else Vector3(13., 16., 12.)
	_rate = 195000. if electric else 295000.
	_damping = 915. if electric else 1870.
	for end in [-1., 1.]:
		for side in [-1., 1.]:
			_arms.append(Vector3(side*(.32 if electric else .265), -.038, end*(.166 if electric else .213)))
	_anchors.resize(4)
	_plastic.resize(4)
	_strain.resize(4)
	reset()


func _dent() -> void:
	_dirty = true
	if _wreck.whole(): reset()


func _supports() -> void:
	_dirty = false
	_carrier = Vector3.ZERO
	for i in 4:
		var shift := _wreck.at(_pivot+_arms[i]) if _wreck else Vector3.ZERO
		_anchors[i] = shift.clamp(Vector3(-.17,-.035,-.06), Vector3(.17,.13,.26))
		_carrier += _anchors[i]*.25


func _speed() -> Vector3:
	var arm := _shell.global_basis * (_pivot - _shell.center_of_mass)
	return _shell.linear_velocity + _shell.angular_velocity.cross(arm)


func reset() -> void:
	if _arms.is_empty(): return
	_last = _speed()
	_last_spin = _shell.angular_velocity
	_velocity = Vector3.ZERO
	_spin = Vector3.ZERO
	_plastic.fill(Vector3.ZERO)
	_strain.fill(0.)
	offset = Vector3.ZERO
	rotation = Vector3.ZERO
	_dirty = true
	_update()


func step(shell: RigidBody3D, dt: float) -> void:
	if _arms.is_empty() or dt <= 0.: return
	if _dirty: _supports()
	var inverse := shell.global_basis.transposed()
	var speed := _speed()
	# Inertial response to a change of chassis motion at the nominal unit
	# centre. Sample once per physics tick, independent of manifold count.
	_velocity -= inverse * (speed - _last)
	_spin -= inverse * (shell.angular_velocity - _last_spin)
	_last = speed
	_last_spin = shell.angular_velocity
	var gravity := inverse * G * shell.gravity_scale
	var count := clampi(ceili(dt*HZ-1e-5), 1, 12)
	var substep := minf(1./HZ, dt/count)
	for k in count: _integrate(substep, gravity)
	_update()


func _integrate(dt: float, gravity: Vector3) -> void:
	var turn := Basis.from_euler(rotation)
	var force := _mass * gravity
	var moment := Vector3.ZERO
	# Four rubber supports. Damping cannot tear one at zero extension.
	# Once the rubber yields, the excess displacement becomes permanent.
	var yield_at := .029 if electric else .035
	var tear := .035 if electric else .042
	for i in 4:
		if _strain[i] >= 1.: continue
		var arm := turn * _arms[i]
		var extension := offset + (arm - _arms[i]) - _anchors[i] - _plastic[i]
		var amount := extension.length()
		if amount > yield_at:
			var slip := extension * (1.-yield_at/amount)
			_plastic[i] += slip
			_strain[i] = minf(1., _strain[i] + slip.length()/tear)
			if _strain[i] >= 1.: continue
			extension -= slip
		var relative := _velocity + _spin.cross(arm)
		var stiffness := _rate * (1.+.42*pow(minf(amount/yield_at,1.),2))
		var load := -extension * stiffness - relative * _damping - G * (_mass*.25)
		load *= 1.-.65*_strain[i]
		force += load
		moment += arm.cross(load)
	# Once the mounts let go, the tray, hoses and bulkhead still contain
	# the unit. The restraint is weak near centre and damps relative motion.
	var free := offset - _carrier
	force -= _mass * (free * 114. + _velocity * 7.5)
	moment -= _inertia * (rotation * 39. + _spin * 7.)
	_velocity += force * (dt/_mass)
	_spin += moment / _inertia * dt
	var travel := Vector3(.132,.115,.175) if not electric else Vector3(.09,.06,.114)
	var bottom := Vector3(-travel.x,-travel.y,-.104)
	offset += _velocity * dt
	rotation += _spin * dt
	for axis in 3:
		var x := clampf(offset[axis], _carrier[axis]+bottom[axis], _carrier[axis]+travel[axis])
		if x != offset[axis]:
			offset[axis] = x
			_velocity[axis] = 0.
		if absf(rotation[axis]) > .39:
			rotation[axis] = signf(rotation[axis])*.39
			_spin[axis] = 0.


func _update() -> void:
	failed = 0
	for s in _strain:
		if s >= 1.: failed += 1
	var fraction := 1. if failed == 0 else .61 if failed == 1 else 0.
	power = .5 + .5*fraction if electric else fraction
	if is_instance_valid(_bay): _bay.power_pose(offset, rotation)


func state() -> Dictionary:
	if _arms.is_empty(): return {}
	return {"offset":offset, "rotation":rotation, "strain":_strain.duplicate(),
		"plastic":_plastic.duplicate(), "electric":electric}


func restore(data: Dictionary) -> void:
	# The street reloads a stationary aftermath, never an old impulse.
	reset()
	if _arms.is_empty() or data.get("electric") != electric: return
	if data.get("strain",[]).size()!=4 or data.get("plastic",[]).size()!=4: return
	offset = data.offset
	rotation = data.rotation
	_strain = data.strain.duplicate()
	_plastic = data.plastic.duplicate()
	_update()


func retire() -> void:
	if _wreck and _wreck.changed.is_connected(_dent): _wreck.changed.disconnect(_dent)
	if is_instance_valid(_bay) and _bay.material_override:
		_bay.material_override.set_shader_parameter("mounted", false)
	_arms.clear()
