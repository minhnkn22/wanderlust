extends RefCounted
## Passive vertical response of one free car. Inertia stays independent of
## the moving contact patches. No pose, time scale or velocity corrections.
const FT := .3048
const LB := .45359237
const SLUG_FT2 := 1.3558179483
var _reference: Vector3
var _mass: float
var _last: float

# Allen et al., SAE 2003-01-0966, eq. 17 and Tables 2–4. Wheelbase,
# average track and roof height in ft, weight in lb. X pitch, Y yaw,
# Z roll in Godot. These are fleet regressions, not measurements of a pack.
static func tensor(kg: float, base: float, track: float, height: float) -> Vector3:
	var dims := Vector4(log(base/FT), log(track/FT), log(height/FT), log(kg/LB))
	var pitch := exp(dims.dot(Vector4(1.5315, .2526, .1009, 1.0206)) - 2.0024*log(10.))
	var yaw := exp(dims.dot(Vector4(1.4316, .3811, .0188, .98)) - 1.7797*log(10.))
	var roll := exp(dims.dot(Vector4(-.1596, 1.9404, .3629, .9421)) - 2.1363*log(10.))
	return Vector3(pitch, yaw, roll)*SLUG_FT2

func setup(shell: RigidBody3D, wheels: Dictionary, base: float, height: float) -> void:
	var track := 0.
	for w in wheels.values(): track += absf(w.at.x) * 2. / wheels.size()
	_mass = shell.mass
	if track < .7 or base < 1. or height < .7: return
	_reference = tensor(_mass, base, track, height)
	refresh(shell)

func refresh(shell: RigidBody3D) -> void:
	if shell.mass == _last or _reference == Vector3.ZERO: return
	# Preserve radii of gyration when a wheel or panel is lost or repaired.
	_last = shell.mass
	shell.inertia = _reference * (_last / _mass)

# Vertical spring, asymmetric damper and bump rubber. Units here are
# acceleration per corner mass. The dynamic tyre model receives newtons.
# The onset near full extension unloads the damper as well as the spring.
static func support(w: Dictionary, wheels: Dictionary, quarter: float, travel: float, rising: float, wear: float) -> float:
	w.compression = travel
	var bar := 0.
	if w.previous != null and w.opposite != "":
		var opposite = wheels[w.opposite].previous
		if opposite != null: bar = 25. * (w.previous - opposite)
	var seat := smoothstep(-.135, -.045, travel)
	var damping := (18.8 if rising > 0. else 12.8) * (1. - .58 * wear)
	if w.failed: damping *= .36
	var bump := smoothstep(.069, .125, travel)
	var compression := maxf(0., -rising)
	var absorber := (damping + 9. * bump) * rising
	var spring := 9.81 + 92. * travel + bar + 16. * bump * bump
	# Extra compression capacity at full stroke limits impact on the hard
	# stop. On rebound the damper can remove support but cannot pull down.
	var limit := 52. + minf(44., 12. * compression) * bump
	w.load = quarter * seat * clampf(spring - absorber, 0., limit)
	return w.load
