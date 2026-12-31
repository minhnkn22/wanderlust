extends RefCounted
## One unsprung vertical degree of freedom per hub on an existing free
## chassis. Retain the collision stops and the four tyre slip solves.
const Tyres := preload("tyres.gd")
const Mechanical := preload("mechanical.gd")
const BULGE := Tyres.SQUASH
const RIM := .048 # additional usable tyre travel at a hard landing
const SHOULDER := .50 # longitudinal sample distance / rolling radius
const GRAVITY := 9.81
const PROBES := [0., 1., -1.]
var stops := 0
var _droop: float
var _bump: float

func setup(wheels: Dictionary, droop: float, bump: float) -> void:
	_droop = droop
	_bump = bump
	for w in wheels.values():
		detach(w)


# A detached corner transmits no force. Clear its motion so a later
# workshop repair cannot use the hub velocity at the instant of release.
func detach(w: Dictionary) -> void:
	w.compression = 0.
	w.hub_speed = 0.
	w.deflection = 0.
	w.bottomed = false
	w.mount_rise = 0.
	w.transmitted = 0.
	w.shoulder = 0.


# Select a single support point on the rounded tread. Subtract the rise of
# the circular arc from each outer ray, so level ground wins at the centre.
func contact(w: Dictionary, space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D,
		centre: Vector3, up: Vector3, forward: Vector3, radius: float) -> Dictionary:
	var best := {}
	var height := -_droop - BULGE
	w.shoulder = 0.
	var arc := radius * sqrt(1. - SHOULDER * SHOULDER)
	for sign_ in PROBES:
		var reach := radius if sign_ == 0. else arc
		if reach <= height: continue
		ray.from = centre + forward * (radius * SHOULDER * sign_)
		ray.to = ray.from - up * (reach - height)
		var hit := space.intersect_ray(ray)
		if not hit or up.dot(hit.normal) < .55: continue
		var rise := reach - ray.from.distance_to(hit.position)
		if rise <= height: continue
		height = rise
		best = hit
		w.shoulder = sign_ * SHOULDER
	if best:
		best.stroke = height
		if w.shoulder != 0.:
			# The tyre climbing a step also spends forward momentum.
			best.normal = (best.normal * (arc / radius) - forward * w.shoulder).normalized()
	return best


# Quarter car in the moving chassis frame. q is suspension compression.
# The tyre presses up on the hub, the spring and damper oppose it. Use
# semi-implicit substeps with the local tyre and damper slopes to bound
# the stiff unsprung mode at the normal 60 Hz physics cadence.
func advance(w: Dictionary, wheels: Dictionary, quarter: float, dt: float, x: float,
		rising: float, wear: float, flat: bool, supported: bool) -> void:
	var q: float = w.compression
	var speed: float = w.hub_speed
	# The assembly is already in the rigid body mass. Normalise the
	# suspension force to total corner mass, preserving static ride height.
	var fraction := clampf((Mechanical.WHEEL_MASS + 12.) / quarter, .07, .16)
	var bar := 0.
	if w.previous != null and w.opposite != "":
		var opposite = wheels[w.opposite].previous
		if opposite != null: bar = 22. * (w.previous - opposite)
	var damage := (1. - .58 * wear) * (.36 if w.failed else 1.)
	var count := maxi(1, ceili(dt * 239.))
	var h := dt / count
	var tyre := 0.
	var body := 0.
	var penetration := 0.
	var road := clampf(-rising, -6., 6.)
	var at_stop := false
	for i in count:
		var depth := x + BULGE + road * (i + .5) * h
		penetration = maxf(0., depth - q) if supported else 0.
		var bump := smoothstep(.066, _bump, q)
		var damping := (18. if speed > 0. else 21.) * damage + 12. * bump
		var spring := GRAVITY + 92. * q + bar + 16. * bump * bump
		var vertical := spring + damping * speed
		var normal := 0.
		var slope := damping + h * 92.
		if penetration > 0.:
			var rate := GRAVITY / BULGE
			var rim := 1850. if flat else 1250.
			var soft := .017 if flat else .030
			normal = rate * penetration + rim * maxf(0., penetration - soft) + 6. * (road - speed)
			normal = clampf(normal, 0., 102.)
			slope += 6. + h * (rate + (rim if penetration > soft else 0.))
		var delta := (normal - vertical) * h / (fraction + h * slope)
		speed += delta
		q += h * speed
		var force := normal - fraction * delta / h
		if q >= _bump:
			q = _bump
			force += fraction * maxf(0., speed) / h
			speed = minf(0., speed)
			at_stop = true
		elif q <= -_droop:
			q = -_droop
			speed = maxf(0., speed)
		if normal > 0.:
			tyre += normal
			body += clampf(force, 0., 92.)
	if at_stop and not w.bottomed: stops += 1
	w.bottomed = at_stop
	w.compression = q
	w.hub_speed = speed
	w.deflection = minf(BULGE + RIM, penetration)
	w.load = tyre * quarter / count
	w.transmitted = body * quarter / count
