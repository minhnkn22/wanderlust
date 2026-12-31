extends "pair_crush.gd"
## The first participating body batches all eligible contacts in its world.
## The two material ends keep independent work laws. Only the velocities
## are shared, so a middle vehicle can load both ends in the same tick.
const End:=preload("pair_crush.gd")
const SUBSTEP:=.0008 # seconds
const SLIDE_WORK:=.25 # estimated fraction of rubbing loss left in the panels
const STRIP:=.16 # estimated loaded depth near an edge in metres
var _links:={}
var _v:Vector3
var _w:Vector3
var _cm:Vector3
var _inv:Basis

class Contact:
	var a:RigidBody3D
	var b:RigidBody3D
	var first:=End.new(null)
	var second:=End.new(null)
	var delay:=0.
	var finished:=false
	var change:=Vector3.ZERO
	var energy:=0.
	var n_mass:=0.
	var t_mass:=0.
	var arm_a:Vector3
	var arm_b:Vector3
	var tangent:Vector3

# A clipped support strip finds the corner of an oblique car. The full
# box projection would put the strike close to the centre of its flank.
func _span(t:Basis,outward:Vector3,along:Vector3) -> Vector2:
	var span:=Vector2.ZERO
	for axis in [0,2]:
		var radius:=_half[axis]
		var depth:=outward.dot(t[axis])
		var a:=radius if depth>=0. else -radius
		var b:=a-signf(a)*minf(2.*radius,STRIP/maxf(absf(depth),.00001))
		var projection:=along.dot(t[axis])
		span+=Vector2(minf(a*projection,b*projection),maxf(a*projection,b*projection))
	return span

func _foot(a,b,n:Vector3,dt:float) -> Vector4:
	var q=b.pair
	var ca:Vector3=a.to_global(_mid)
	var cb:Vector3=b.to_global(q._mid)
	ca+=_velocity(a,ca)*dt
	cb+=_velocity(b,cb)*dt
	var t:=n.cross(Vector3.UP)
	var left:=_span(a.global_basis,-n,t)+Vector2.ONE*ca.dot(t)
	var right:Vector2=q._span(b.global_basis,n,t)+Vector2.ONE*cb.dot(t)
	var lo:=maxf(left.x,right.x)
	var hi:=minf(left.y,right.y)
	var origin:Vector3=(ca-n*_radius(a.global_basis,n)+cb+n*q._radius(b.global_basis,n))*.5
	var p:=origin+t*((lo+hi)*.5-origin.dot(t))
	return Vector4(p.x,p.y,p.z,hi-lo)

func _open(a,b,dt:float) -> void:
	var hit:=_sweep(a,b)
	if hit.is_empty() or hit[1]>dt or hit[1]<-.003: return
	var n:Vector3=hit[0]
	var start:float=maxf(0.,hit[1])
	var foot:=_foot(a,b,n,start)
	if foot.w<.015: return
	var p:=Vector3(foot.x,foot.y,foot.z)
	var relative:=_velocity(b,p)-_velocity(a,p)
	var speed:=relative.dot(n)
	if speed<.65 or (speed<MIN_SPEED and absf(relative.dot(n.cross(Vector3.UP)))<4.): return
	if b in a.get_collision_exceptions() or a in b.get_collision_exceptions(): return
	var c:=Contact.new()
	c.a=a
	c.b=b
	c.delay=start
	var half:=clampf(foot.w*.5,.22,1.16)
	_attach(c,a,b,c.first,n,p,speed,half)
	b.pair._attach(c,b,a,c.second,-n,p,speed,half)
	a.add_collision_exception_with(b)

func _attach(c:Contact,a,b,e:End,n:Vector3,p:Vector3,speed:float,half:float) -> void:
	e._half=_half
	e._mid=_mid
	var local:Vector3=a.to_local(p-_velocity(a,p)*c.delay)
	e._begin(a,b,n,p,local,speed,half)
	_links[e.peer_id]=c
	count=_links.size()
	peak=maxi(peak,count)
	hits+=1
	active=true
	_read(e)

func _read(e:End) -> void:
	point=e.point
	local_point=e.local_point
	normal=e.normal
	peer_id=e.peer_id
	face=e.face
	incoming=e.incoming
	work=e.work
	other_work=e.other_work
	impulse=e.impulse
	elapsed=e.elapsed
	applied=e.applied
	ticks=e.ticks

func _detach(e:End) -> void:
	_links.erase(e.peer_id)
	count=_links.size()
	active=count>0
	_read(e)

func _drop(c:Contact) -> void:
	if is_instance_valid(c.a):
		if is_instance_valid(c.b): c.a.remove_collision_exception_with(c.b)
		if c.a.pair: c.a.pair._detach(c.first)
	if is_instance_valid(c.b) and c.b.pair: c.b.pair._detach(c.second)

func release(_a) -> void:
	for c in _links.values(): _drop(c)

func _ready_body(a) -> bool:
	return is_instance_valid(a) and is_instance_valid(a.car) and a.car.wreck and a.pair and a.multi_crush and not a.freeze and a.is_inside_tree() and not a.is_queued_for_deletion()

func _compatible(a,b) -> bool:
	return (a.collision_mask & b.collision_layer)!=0 and (b.collision_mask & a.collision_layer)!=0 and a.get_world_3d()==b.get_world_3d()

func _collect(a,list:Array,dt:float) -> void:
	if not _ready_body(a):
		release(a)
		return
	_v=a.linear_velocity
	_w=a.angular_velocity
	_cm=a.to_global(a.center_of_mass)
	_inv=a.get_inverse_inertia_tensor()
	for c in _links.values():
		if not _ready_body(c.a) or not _ready_body(c.b) or not _compatible(c.a,c.b): _drop(c)
	if a.pulse and is_instance_valid(a.pulse.wall): return
	for b in list:
		if a.global_position.distance_squared_to(b.global_position)>64.: continue
		if _links.has(b.get_instance_id()): continue
		if a._recent.has(b.get_instance_id()) or b._recent.has(a.get_instance_id()): continue
		if _compatible(a,b): _open(a,b,dt)
	list.append(a)

func _prepare(c:Contact) -> void:
	c.change=Vector3.ZERO
	var a=c.a
	var b=c.b
	var e:=c.first
	var q:=c.second
	var foot:=_foot(a,b,e.normal,c.delay)
	if foot.w<=0.:
		c.finished=true
		return
	var p:=Vector3(foot.x,foot.y,foot.z)
	e.point=p
	q.point=p
	e.local_point=a.to_local(p-_velocity(a,p)*c.delay)
	q.local_point=b.to_local(p-_velocity(b,p)*c.delay)
	e.ticks+=1
	q.ticks=e.ticks
	c.tangent=e.normal.cross(Vector3.UP)
	c.n_mass=1./(_inverse(a,p,e.normal)+_inverse(b,p,e.normal))
	c.t_mass=1./(_inverse(a,p,c.tangent)+_inverse(b,p,c.tangent))
	c.arm_a=p-a.pair._cm
	c.arm_b=p-b.pair._cm

func _push(c:Contact,j:Vector3) -> void:
	var pa=c.a.pair
	var pb=c.b.pair
	pa._v+=j/c.a.mass
	pb._v-=j/c.b.mass
	pa._w+=pa._inv*c.arm_a.cross(j)
	pb._w-=pb._inv*c.arm_b.cross(j)
	c.change+=j

func _relative(c:Contact) -> Vector3:
	var pa=c.a.pair
	var pb=c.b.pair
	return pb._v+pb._w.cross(c.arm_b)-pa._v-pa._w.cross(c.arm_a)

# Project each normal and then its friction impulse onto the updated
# velocities. Work is debited once from the energy at this contact.
func _advance(c:Contact,h:float) -> void:
	if c.finished: return
	if c.delay>0.:
		var skip:=minf(c.delay,h)
		h-=skip
		c.delay-=skip
		if h<.000001: return
	var e:=c.first
	var q:=c.second
	var speed:=_relative(c).dot(e.normal)
	var force:=sqrt(e._force2(c.energy,q))
	if speed<=.00001 or force>=minf(e._end_load,q._end_load) or e.elapsed>=MAX_TIME:
		c.finished=true
		return
	var dv:=minf(speed,h*force/c.n_mass)
	var reserve:=1.-RETURN*RETURN
	c.energy+=reserve*c.n_mass*dv*(speed-.5*dv)
	e.elapsed+=h
	if dv>=speed:
		dv+=RETURN*sqrt(2.*c.energy/(c.n_mass*reserve))
		c.finished=true
	var amount:=dv*c.n_mass
	e.applied+=amount
	_push(c,e.normal*amount)
	var slip:=_relative(c).dot(c.tangent)
	var drag:=clampf(slip*c.t_mass,-RUB*amount,RUB*amount)
	c.energy+=SLIDE_WORK*drag*(slip-.5*drag/c.t_mass)
	_push(c,c.tangent*drag)

func _apply(c:Contact) -> void:
	var e:=c.first
	var q:=c.second
	var a=c.a
	var b=c.b
	if not _ready_body(a) or not _ready_body(b) or not _compatible(a,b):
		_drop(c)
		return
	if c.change!=Vector3.ZERO:
		a.apply_impulse(c.change,e.point-a.global_position)
		b.apply_impulse(-c.change,e.point-b.global_position)
		e.impulse+=c.change
		q.impulse=-e.impulse
		q.elapsed=e.elapsed
		q.applied=e.applied
		var force2:=e._force2(c.energy,q)
		var mine:=clampf((force2-e._yield*e._yield)/(2.*e._rate),0.,c.energy)
		var first:=maxf(0.,mine-e.work)
		var second:=maxf(0.,c.energy-mine-q.work)
		e._press(a,first,true)
		q._press(b,second,true)
		a.pair.total_work+=first
		b.pair.total_work+=second
		e.other_work=q.work
		q.other_work=e.work
		a.pair._read(e)
		b.pair._read(q)

func _finish(c:Contact) -> void:
	# Either report can retire a body participating in another link.
	if not _ready_body(c.a) or not _ready_body(c.b): return
	_drop(c)
	c.first._report(c.a)
	if _ready_body(c.b): c.second._report(c.b)

func step(a,dt:float) -> void:
	var frame:=Engine.get_physics_frames()
	if _frame==frame: return
	var list:=[]
	var contacts:=[]
	var bodies:=[]
	for body in a.get_tree().get_nodes_in_group(a.CARS):
		if not body.pair or body.pair._frame==frame: continue
		if body.pair.get_script()!=get_script() or body.get_world_3d()!=a.get_world_3d(): continue
		body.pair._frame=frame
		body.pair._collect(body,list,dt)
		bodies.append(body)
	for body in bodies:
		for link in body.pair._links.values():
			if link.a!=body: continue
			body.pair._prepare(link)
			contacts.append(link)
	if contacts.is_empty(): return
	var steps:=ceili(dt/SUBSTEP)
	for i in steps:
		for j in contacts.size():
			_advance(contacts[j if i%2==0 else -1-j],dt/steps)
	# Apply every update to the work grids before rebuilding the shape.
	# A body crushed by two cars needs just one bend and fracture pass.
	for link in contacts: _apply(link)
	for body in bodies:
		if _ready_body(body) and body.pair.count>1: body.car.wreck.flush_batch()
	for link in contacts:
		if link.finished: _finish(link)
