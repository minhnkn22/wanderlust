extends RefCounted
## A seated passenger with their pelvis on the cushion. Two effective masses
## move in the horizontal plane relative to the seat. X forward, Y left,
## metres and seconds. The returned coordinates are angles for the rig.
## Masses, spring rates, belt take-up and stops are game estimates.
## A belt with a load limiter is recorded in NCAP 11288, p. 19.
const TRUNK_KG := 27.
const HEAD_KG := 4.5
const STOP := Vector2(.108,.088) # usable shoulder travel, forward and sideways
const BACK := -.019
const NECK_MIN := Vector2(-.034,-.055)
const NECK_MAX := Vector2(.070,.055)
const SUBSTEP := 1./240.
var slack := .024 # free webbing, m
var limit := 5200. # estimated maximum shoulder belt load, N
var tension := 0. # peak belt load of this tick, N
var chest := Vector2.ZERO
var skull := Vector2.ZERO
var chest_rate := Vector2.ZERO
var skull_rate := Vector2.ZERO
var torso := Vector2.ZERO # forward pitch and left roll in radians
var head := Vector2.ZERO # relative to torso
var _spine: float
var _neck: float
var _ratio: float
## Optional, single-use frontal restraint package. Values are estimates.
## Moderate frontal impact reference and deployment interval from NHTSA,
## https://www.nhtsa.gov/vehicle-safety/air-bags (see reacting README).
var frontal := false
var passenger := false
var pretensioned := false
var deployed := false
var age := 0.
var pressure := 0.
var bag_load := 0.
var take_up := 0.
var _pulse := Vector2.ZERO
## An optional curtain beside this shoulder. +1 left, -1 right, zero off.
## _pulse.y is positive when the car accelerates right under an occupant.
var window := 0.
var side_deployed := false
var side_age := 0.
var side_pressure := 0.
var side_load := 0.
var threat := false
var brace := 0.
var _notice := 0.
var _hold := 0.

func _side(h:float) -> void:
	# A conscious brace takes time and fades after the warning. The
	# curtain can still fire in a completely unexpected impact.
	if threat:
		_notice+=h
		if _notice>.145: _hold=.28
	else: _notice=0.
	_hold=maxf(0.,_hold-h)
	brace=move_toward(brace,1. if _hold>0. else 0.,h*(6.5 if _hold>0. else 2.4))
	var across:=_pulse.y*window
	if across>2.65 and across>absf(_pulse.x)*.47: side_deployed=true
	if not side_deployed: return
	side_age+=h
	# IIHS describes a typical 10–20 ms deployment. Holding and
	# deflation times are estimated for a roof-mounted curtain.
	side_pressure=smoothstep(0.,.014,side_age)*(1.-smoothstep(2.8,5.,side_age))


func _fire(body: Vector2, h: float) -> void:
	# A short velocity integral rejects braking and isolated vibration.
	_pulse = _pulse*exp(-h/.050)+body*h
	if _pulse.length()>1.8 and _pulse.x>-.8: pretensioned=true
	if pretensioned: take_up=minf(1.,take_up+h/.014)
	if window!=0.: _side(h)
	if not deployed and _pulse.x>3.4 and _pulse.x>absf(_pulse.y)*.6:
		deployed=true
	if not deployed: return
	age+=h
	pressure=smoothstep(0.,.031,age)*exp(-maxf(0.,age-.052)/.095)
	if age>.65: pressure=0.

func _init(spine_m := .365, neck_m := .17) -> void:
	assert(spine_m>0. and neck_m>0.)
	_spine = spine_m
	_neck = neck_m
	_ratio = (_spine+_neck)/_spine

## Input is the change in seat velocity in local car axes, including the
## rotational motion at the seat. Spread it across the observed interval.
func advance(delta_v: Vector3, dt: float, body_delta: Vector3 = Vector3.INF) -> void:
	if dt <= 0.: return
	tension = 0.
	bag_load = 0.
	side_load = 0.
	if body_delta==Vector3.INF: body_delta=delta_v
	var body:=Vector2(body_delta.z,body_delta.x)/dt
	var steps := maxi(1,ceili(dt/SUBSTEP-1e-6))
	var h := dt/steps
	var inertia := Vector2(delta_v.z,delta_v.x)/dt
	for i in steps:
		if frontal: _fire(body,h)
		var relative := skull-chest*_ratio
		var rate := skull_rate-chest_rate*_ratio
		var neck := -relative*2250.-rate*126.
		var support := -chest*Vector2(4250.,8000.)-chest_rate*Vector2(405.,480.)
		# Bracing adds muscular stiffness and damping, without changing
		# the crash sensor or applying a second impulse to the car.
		if brace>0.:
			support-=(chest*3800.+chest_rate*205.)*brace
			neck-=(relative*1250.+rate*46.)*brace
		# Webbing can pull but cannot push. Once paid out, the belt
		# progressively takes the load until the limiter starts slipping.
		var stretch := maxf(0.,chest.x-slack*(1.-take_up*.87))
		if stretch>0.:
			var belt := clampf(stretch*(36000.+360000.*stretch)+chest_rate.x*730.,0.,limit)
			tension = maxf(tension,belt)
			support.x -= belt
		# The seat takes rearward loads even with the belt slack.
		if chest.x<0.: support.x -= chest.x*90000.+minf(0.,chest_rate.x)*1250.
		# The neck reaction at shoulder height includes its lever arm.
		chest_rate += h*(inertia+(support-neck*_ratio)/TRUNK_KG)
		# Bag contact is unilateral. The vented cushion withdraws from
		# the occupant and cannot pull the head forward on recoil.
		var contact := 0.
		if pressure>.01:
			var depth:=skull.x-lerpf(.31,.123 if passenger else .112,pressure)
			if depth>0.:
				contact=clampf(42000.*depth+315.*skull_rate.x,0.,2950.)*pressure
				bag_load=maxf(bag_load,contact)
		var reaction:=0.
		if side_pressure>.01:
			# Estimated 85 mm from head centre to temple. Contact releases
			# as soon as the head rebounds away from the cushion.
			var press:=skull.y*window-lerpf(.254,.100,side_pressure)
			if press>0.:
				var load_n:=clampf(46500.*press+300.*skull_rate.y*window,0.,2650.)*side_pressure
				side_load=maxf(side_load,load_n)
				reaction=load_n*window
		skull_rate += h*(inertia+(neck-Vector2(contact,reaction))/HEAD_KG)
		var free := chest+chest_rate*h
		chest = free.clamp(Vector2(BACK,-STOP.y),STOP)
		for axis in 2:
			if chest[axis]!=free[axis]: chest_rate[axis]=0.
		# Cervical travel relative to the moving shoulders and clearance
		# to the head restraint, both in the same local frame.
		var want := skull+skull_rate*h
		skull = want.clamp(chest*_ratio+NECK_MIN,chest*_ratio+NECK_MAX)
		for axis in 2:
			if skull[axis]!=want[axis]: skull_rate[axis]=chest_rate[axis]*_ratio
		if skull.x<-.04:
			skull.x=-.04
			skull_rate.x=maxf(0.,skull_rate.x)
	torso = chest/_spine
	head = (skull-chest*_ratio)/_neck
