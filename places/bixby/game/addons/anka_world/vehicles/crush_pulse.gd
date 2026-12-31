extends RefCounted
## Compliant contact for the front of a nearby chassis against a stationary
## support. Only the struck pair leaves the rigid solver during compression.
## Other contacts, suspension and angular momentum stay live in Jolt.
const Car := preload("car.gd")
const REBOUND := .22 # approximate rebound fraction from NCAP 11288
const INTERVALS := 12
const SUBSTEP := .0008 # numerical estimate, seconds
const MIN_SPEED := 4.0
var wall: StaticBody3D
var normal := Vector3.ZERO
var local_point := Vector3.ZERO
var half_width := 0.
var incoming := 0.
var elapsed := 0.
var stroke := 0.
var dissipated := 0.
var peak := 0.
var applied := 0.
var _delay := 0.
var _stiffness := 0.
var _yield_force := 0.
var _unload := 0.
var _returned := 0.
var _done := false
var _contact := Vector3.ZERO

func _sample(shell, x:float, z:float, dt:float) -> Dictionary:
	var p := Vector3(x,.5,z)
	if shell.skin.active: p = shell.skin.point(p)
	var front:Vector3 = shell.global_transform * p
	var velocity:Vector3 = shell.linear_velocity + shell.angular_velocity.cross(front-shell.to_global(shell.center_of_mass))
	var query := PhysicsRayQueryParameters3D.create(front+shell.global_basis.z*.09,
		front+velocity*dt-shell.global_basis.z*.02,shell.yield_mask & shell.collision_mask,[shell.get_rid()])
	var hit:Dictionary = shell.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit or not hit.collider is StaticBody3D or hit.collider.has_meta("breakable"): return {}
	if hit.normal.dot(shell.global_basis.z)<.925 or absf(hit.normal.y)>.21: return {}
	if hit.collider.constant_linear_velocity.length_squared()>.001 or hit.collider.constant_angular_velocity.length_squared()>.001: return {}
	hit.gap = (front-hit.position).dot(hit.normal)
	return hit

# Narrow the edges of the patch at the sampled plane. For a curved nose or
# rounded barrier only the currently exposed face carries the initial load.
func _edge(shell, hit:Dictionary, inside:float, outside:float, z:float, dt:float) -> float:
	for i in 5:
		var mid := (inside+outside)*.5
		var found := _sample(shell,mid,z,dt)
		if found and found.rid==hit.rid and found.shape==hit.shape and found.normal.dot(hit.normal)>.94:
			inside=mid
		else:
			outside=mid
	return inside

func _start(shell, dt:float) -> bool:
	var size:Array = shell.car.sheet.size
	var half:float = size[1]*.4825
	var ends:=Car.ends(shell.car.sheet)
	var z:float = (ends.y-ends.x)*.5-size[0]*.49
	var pitch:=2.*half/INTERVALS
	var hits:=[]
	var first:Dictionary={}
	var index:=0
	for i in INTERVALS+1:
		var hit:=_sample(shell,i*pitch-half,z,dt)
		hits.append(hit)
		if hit and (not first or hit.gap<first.gap):
			first=hit
			index=i
	if not first or shell._recent.has(first.collider.get_instance_id()): return false
	# Pair exceptions apply to every shape on a body. On a compound
	# building leave the entire contact to Jolt to keep side walls solid.
	if PhysicsServer3D.body_get_shape_count(first.rid)!=1: return false
	var borders:=[]
	for side in [-1,1]:
		var i:=index
		while i+side>=0 and i+side<=INTERVALS:
			var sample:Dictionary=hits[i+side]
			if not sample or sample.rid!=first.rid or sample.shape!=first.shape or first.normal.dot(sample.normal)<.94: break
			i+=side
		var x:=pitch*i-half
		if i+side>=0 and i+side<=INTERVALS: x=_edge(shell,first,x,x+side*pitch,z,dt)
		borders.append(x)
	normal=first.normal
	half_width=maxf(.09,(borders[1]-borders[0])*.5)
	local_point=Vector3((borders[0]+borders[1])*.5,.50,z)
	if shell.skin.active: local_point=shell.skin.point(local_point)
	var arm:Vector3=shell.global_basis*(local_point-shell.center_of_mass)
	incoming=-normal.dot(shell.linear_velocity+shell.angular_velocity.cross(arm))
	if incoming<MIN_SPEED: return false
	_delay=maxf(first.gap/incoming,0.)
	_contact=shell.to_global(local_point)-normal*first.gap
	wall=first.collider
	shell.add_collision_exception_with(wall)
	shell._recent[wall.get_instance_id()]=shell.REBOUND
	elapsed=0.
	stroke=0.
	peak=0.
	dissipated=0.
	applied=0.
	_unload=0.
	_returned=0.
	_done=false
	var wreck=shell.car.wreck
	var law:Array=wreck.form.crush.get("front",Car.Wreck.CRUSH.front)
	# An offset strike recruits the nearest longitudinal rail. The elastic
	# share and the extra engaged width are estimates for passenger cars.
	var loaded:=minf(2.*half,2.*half_width+.38)
	_stiffness=law[1]*loaded
	_yield_force=law[0]*loaded
	return true

func release(shell) -> void:
	if is_instance_valid(wall): shell.remove_collision_exception_with(wall)
	wall=null

func step(shell,dt:float) -> void:
	if not is_instance_valid(wall):
		wall=null
		if -shell.linear_velocity.dot(shell.global_basis.z)<MIN_SPEED: return
		if not _start(shell,dt): return
	if _done or elapsed>.135 or normal.dot(shell.global_basis.z)<.67:
		release(shell)
		return
	var time:=dt-_delay
	_delay=maxf(0.,-time)
	if time<=0.: return
	var arm:Vector3=shell.global_basis*(local_point-shell.center_of_mass)
	var axis:=arm.cross(normal)
	var inertia:Basis=shell.get_inverse_inertia_tensor()
	var effective:float=1./(1./shell.mass+axis.dot(inertia*axis))
	var closing:float=-normal.dot(shell.linear_velocity+shell.angular_velocity.cross(arm))
	var v:=closing
	var before:=dissipated
	var was_loading:=_unload==0.
	while time>.000001:
		var h:=minf(time,SUBSTEP)
		if _unload==0.:
			# Integrate F = A + B x. Bound each slice by the remaining
			# approach speed. Another contact can stop compression early.
			var force:=_yield_force+_stiffness*stroke
			var dv:=minf(maxf(v,0.),h*force/effective)
			var work:=effective*dv*(v-.5*dv)
			stroke+=work/force
			dissipated+=work*(1.-REBOUND*REBOUND)
			v-=dv
			if v<=.00001 or stroke>=.85:
				# Reached the end stop with closing speed left. Jolt takes
				# the residual on the new skin, with no elastic launch.
				if v>.00001: _done=true
				peak=stroke
				_unload=elapsed+h
		else:
			# Release only the elastic reserve. Stop if another object
			# has already accelerated this point away from the support.
			var budget:=dissipated*(REBOUND*REBOUND)/(1.-REBOUND*REBOUND)
			var t:=minf(1.,(elapsed+h-_unload)/.016)
			var target:=budget*pow(sin(t*PI*.5),2.)
			var outgoing:=sqrt(2.*target/effective)
			var next:=maxf(0.,outgoing-maxf(0.,-v))
			var left:=maxf(0.,budget-_returned)
			next=minf(next,sqrt(v*v+2.*left/effective)+v)
			_returned+=maxf(0.,effective*next*(.5*next-v))
			v-=next
			if t>=1.: _done=true
		time-=h
		elapsed+=h
		if _done: break
	var impulse:=maxf(0.,effective*(closing-v))
	if impulse>0.:
		shell.apply_impulse(normal*impulse,shell.global_basis*local_point)
		applied+=impulse
	var local_normal:Vector3=shell.global_basis.inverse()*normal
	if dissipated>before:
		# A narrow impact transfers work inward through the crossmember
		# as the stroke develops. The extra reach is a gameplay estimate.
		var spread:=.205*smoothstep(.05,.55,stroke)*(1.-smoothstep(.28,.8,half_width))
		shell.car.wreck.press(local_point,local_normal,dissipated-before,{"wide":half_width+spread,"plastic":true})
	if was_loading and _unload>0. and dissipated>0.:
		shell.mechanics.impact(shell,local_point,local_normal,dissipated)
		shell.load_panels(_contact,normal*applied)
		shell.collision.emit(_contact,incoming,dissipated)
	if _done and v>0.: release(shell)
