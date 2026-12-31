extends RefCounted
## Four passive spring/damper contacts on a free Jolt chassis. Units in SI.
## Wheel speed is signed tread speed in m/s. Coefficients and contact patch
## deflection are estimates for street tyres, not measured pack parameters.
const INERTIA := 15. # wheel moment of inertia / rolling radius squared, kg
const SQUASH := .015 # m at static corner load
const CORNERING := 10.5 # lateral stiffness divided by static load, per radian
const LONGITUDINAL := 13. # longitudinal stiffness divided by static load
const LIMIT := .22 # approximate ABS/traction controller slip target
var _rubber := {}

func setup(shell, start: float) -> void:
	var car = shell.car
	for key in shell.wheels:
		var w: Dictionary = shell.wheels[key]
		w.load = 0.
		w.compression = 0.
		w.previous = 0.
		w.opposite = ""
		w.squash = 0.
		w.tread = start
		w.slip = 0.
		w.normal = Vector3.UP
		w.force = Vector2.ZERO
		w.radius = car.sheet.parts[key].radius
		for other in shell.wheels:
			var a: Vector3 = shell.wheels[other].at
			if a.x*w.at.x < 0. and a.z*w.at.z > 0.: w.opposite = other
		_rubber[key] = []
		for finish in ["rubber", "whitewall"]:
			var face: MeshInstance3D = car.body.node(key, finish)
			if not face or not face.material_override is ShaderMaterial: continue
			# A pack can share a material across the four corners.
			if face.material_override in car.body.finishes.values():
				face.material_override = face.material_override.duplicate()
			_rubber[key].append(face)


func clear() -> void:
	for row in _rubber.values():
		for face in row:
			if is_instance_valid(face): face.material_override.set_shader_parameter("tyre_plane", Vector4.ZERO)


func begin(wheels: Dictionary) -> void:
	# Read both sides from the same tick for the anti-roll bar.
	for w in wheels.values():
		w.previous = w.compression if w.load > 0. else null
		w.load = 0.
		w.squash = 0.
		w.force = Vector2.ZERO
		w.slip = 0.


func normal_load(w: Dictionary, wheels: Dictionary, quarter: float, x: float, rising: float, wear: float) -> float:
	w.compression = x
	var bar := 0.
	if w.previous != null and w.opposite != "":
		var opposite = wheels[w.opposite].previous
		if opposite != null: bar = 31. * (w.previous - opposite)
	var damping := (14.6 if rising > 0. else 10.3) * (1. - .58 * wear)
	if w.failed: damping *= .36
	var stop := 8. * smoothstep(.082, .125, x)
	w.load = quarter * clampf(9.81 + 100. * x + bar + stop - damping * rising, 0., 48.)
	return w.load


func contact(w: Dictionary, v: Vector2, drive: float, brake: float, drag: float,
		grip: float, quarter: float, dt: float) -> Vector2:
	# Implicit slip solve. A spinning tread driving the road forward
	# loses that same angular impulse. At rolling speed this avoids the
	# low-speed chatter of an explicit stiff spring at 60 Hz.
	var load: float = w.load
	var ratio := load / (quarter * 9.81)
	w.squash = SQUASH * minf(2.25, ratio)
	grip *= clampf(1. - .11 * (ratio - 1.), .78, 1.07)
	var rolling := maxf(absf(v.x), 3.)
	var resistance := (drag + brake) * clampf(v.x * quarter / dt, -load, load)
	var free: float = w.tread + (drive - resistance)*dt/INERTIA
	var longitudinal := (free - v.x) / (dt/INERTIA + rolling / (LONGITUDINAL * load))
	var lateral := -CORNERING * load * atan2(v.y, rolling)
	# Never reverse the contact velocity in a single step at walking pace.
	var bound := .70 * quarter * absf(v.y) / dt
	lateral = clampf(lateral, -bound, bound)
	w.force = Vector2(longitudinal, lateral).limit_length(grip)
	var tread: float = free - w.force.x*dt/INERTIA
	var cap := rolling * LIMIT
	w.tread = clampf(tread, v.x-cap, v.x+cap)
	w.slip = (w.tread - v.x) / rolling
	return w.force


func place(car, wheels: Dictionary, dt: float) -> void:
	# Car._place normally advances spin from centre speed and steering.
	# Substitute the integrated tread angle while preserving its pivots.
	var tangent := tan(float(car.wheel_angle))
	for key in wheels:
		var w: Dictionary = wheels[key]
		var at: Vector3 = w.at
		var arc := Vector2(1. + at.x * tangent / car.axle, tangent if at.z < 0. else 0.).length()
		car._spin[key] = car._spin.get(key, 0.) + (car.speed*arc - w.tread)*dt/w.radius


func footprint(key: String, w: Dictionary, flat: bool) -> void:
	for face in _rubber[key]:
		var down: Vector3 = face.basis.transposed() * -w.normal
		var radius: float = w.at.y - w.squash
		if flat: radius = w.at.y - .075
		var plane := Vector4(down.x, down.y, down.z, down.dot(w.at) + radius)
		face.material_override.set_shader_parameter("tyre_plane", plane if w.load > 0. else Vector4.ZERO)
