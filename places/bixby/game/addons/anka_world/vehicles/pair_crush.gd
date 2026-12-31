extends RefCounted
## Compliant bumper contact between two opted-in upright free chassis.
## One owner solves the pair. Each side keeps its own last-strike readings.
const Wreck := preload("wreck.gd")
const MIN_SPEED := 4.
const MAX_TIME := .125 # s, estimate. Jolt takes over at the end stop.
const RETURN := .14 # normal rebound speed fraction, estimated
const RUB := .28 # estimated tangential friction coefficient
var active := false
var hits := 0
var count := 0
var peak := 0
var total_work := 0.
var work := 0.
var other_work := 0.
var applied := 0.
var elapsed := 0.
var incoming := 0.
var point := Vector3.ZERO
var normal := Vector3.ZERO
var peer_id := 0
var ticks := 0
var impulse := Vector3.ZERO
var local_point := Vector3.ZERO
var face := 0
var _half: Vector3
var _mid: Vector3
var _yield := 0.
var _rate := 0.
var _wide := 0.
var _end_load := 0.
var _direction := Vector3.ZERO
var _owner := false
var _delay := 0.
var _frame := -1

func _init(lower:CollisionShape3D) -> void:
	if lower==null: return # a per-contact end copies its parent's dimensions
	_half=lower.shape.size*.5
	_mid=lower.position

func _radius(t:Basis,axis:Vector3) -> float:
	return absf(t.x.dot(axis))*_half.x+absf(t.z.dot(axis))*_half.z

static func _velocity(body:RigidBody3D,at:Vector3) -> Vector3:
	return body.linear_velocity+body.angular_velocity.cross(at-body.to_global(body.center_of_mass))

static func _inverse(body:RigidBody3D,at:Vector3,axis:Vector3) -> float:
	var torque:=(at-body.to_global(body.center_of_mass)).cross(axis)
	return 1./body.mass+torque.dot(body.get_inverse_inertia_tensor()*torque)

# Sweep the lower boxes on the four horizontal separating axes. The
# result packs the inward contact normal and the time of first overlap.
func _sweep(a,b) -> Array:
	var q=b.pair
	var ua:Basis=a.global_basis
	var ub:Basis=b.global_basis
	var ca:Vector3=a.to_global(_mid)
	var cb:Vector3=b.to_global(q._mid)
	var delta:=ca-cb
	if absf(delta.y)>.38 or minf(ua.y.y,ub.y.y)<.95: return []
	var va:=_velocity(a,ca)
	var vb:=_velocity(b,cb)
	var start:=-INF
	var stop:=INF
	var n:=Vector3.ZERO
	for axis:Vector3 in [ua.x,ua.z,ub.x,ub.z]:
		var u:=axis.slide(Vector3.UP).normalized()
		var d:=delta.dot(u)
		var r:float=_radius(ua,u)+q._radius(ub,u)
		var rate:float=(va-vb).dot(u)
		if absf(rate)<.0001:
			if absf(d)>r: return []
			continue
		var near:=(-signf(rate)*r-d)/rate
		if near>start:
			start=near
			n=-signf(rate)*u
		stop=minf(stop,(signf(rate)*r-d)/rate)
		if start>stop: return []
	if stop<0.: return []
	return [n,start]

func _find(a,b,dt:float) -> bool:
	var hit:=_sweep(a,b)
	if hit.is_empty() or hit[1]>dt or hit[1]<-.003: return false
	var start:float=hit[1]
	var n:Vector3=hit[0]
	var q=b.pair
	var ua:Basis=a.global_basis
	var ub:Basis=b.global_basis
	var ca:Vector3=a.to_global(_mid)
	var cb:Vector3=b.to_global(q._mid)
	var va:=_velocity(a,ca)
	var vb:=_velocity(b,cb)
	var forward_a:=absf(ua.z.dot(n))
	var forward_b:=absf(ub.z.dot(n))
	if maxf(forward_a,forward_b)<.94: return false
	if minf(maxf(absf(ua.x.dot(n)),forward_a),maxf(absf(ub.x.dot(n)),forward_b))<.93: return false
	var tangent:=n.cross(Vector3.UP)
	var at_a:=ca+va*start
	var at_b:=cb+vb*start
	var ra:=_radius(ua,tangent)
	var rb:float=q._radius(ub,tangent)
	var along:=at_a.dot(tangent)
	var across:=at_b.dot(tangent)
	var left:=maxf(along-ra,across-rb)
	var right:=minf(along+ra,across+rb)
	if right-left<.13: return false
	var p:=at_a-n*_radius(ua,n)+tangent*((left+right)*.5-along)
	p.y=(at_a.y+at_b.y)*.5
	var la:Vector3=a.to_local(p-va*start)
	var lb:Vector3=b.to_local(p-vb*start)
	var speed:float=(_velocity(b,p)-_velocity(a,p)).dot(n)
	if speed<MIN_SPEED: return false
	if b in a.get_collision_exceptions() or a in b.get_collision_exceptions(): return false
	_owner=true
	q._owner=false
	var half:=clampf((right-left)*.5,.22,1.16)
	_begin(a,b,n,p,la,speed,half)
	q._begin(b,a,-n,p,lb,speed,half)
	_delay=maxf(start,0.)
	a.add_collision_exception_with(b)
	return true

func _begin(a,b,n:Vector3,p:Vector3,lp:Vector3,speed:float,wide:float) -> void:
	hits+=1
	active=true
	count=1
	peak=1
	peer_id=b.get_instance_id()
	a._recent[peer_id]=a.REBOUND
	elapsed=0.
	applied=0.
	work=0.
	other_work=0.
	ticks=0
	incoming=speed
	impulse=Vector3.ZERO
	point=p
	normal=n
	local_point=lp
	_direction=a.global_basis.inverse()*n
	# Singular diagonal corners must choose the same material on a
	# mirrored launch. Float roundoff can otherwise flip front to side.
	if a.multi_crush and absf(absf(_direction.z)-absf(_direction.x))<.00001:
		_direction.z=signf(_direction.z)*absf(_direction.x)
	face=Wreck.face_of(_direction)
	_wide=wide
	var name:String=Wreck.NAMES[face]
	var law:Array=a.car.wreck.form.crush.get(name,Wreck.CRUSH[name])
	# Permanent displacement at this station raises the next yield load.
	var prior:=maxf(0.,a.car.wreck.at(lp).dot(_direction))
	var width:=2.*wide
	_yield=width*(law[0]+law[1]*prior)
	_rate=width*law[1]
	# End-stop estimates keep the two opposing faces from passing
	# through the cabin at excessive speeds. Leave residual work to Jolt.
	var travel:=_half.z*.5 if face<=Wreck.REAR else _half.x*.80
	_end_load=_yield+_rate*maxf(.08,travel-prior)

func release(a) -> void:
	if not active: return
	active=false
	count=0
	var b=instance_from_id(peer_id)
	if not is_instance_valid(b): return
	if _owner: a.remove_collision_exception_with(b)
	else: b.remove_collision_exception_with(a)
	if b.pair:
		b.pair.active=false
		b.pair.count=0

func _press(a,part:float,batch:=false) -> void:
	if part<=0.: return
	work+=part
	total_work+=part
	a.car.wreck.press(local_point,_direction,part,{"wide":_wide,"low":.19,"high":.87,
		"plastic":true,"batch":batch and a.pair.count>1})
	if not batch: a.skin.update()

func _report(a) -> void:
	if applied<=0.: return
	if a.mechanics: a.mechanics.impact(a,local_point,_direction,work)
	a.load_panels(point,impulse)
	a.collision.emit(point,incoming,work)

# Springs in series. Both faces carry the same force F. Work at face i
# is max(0,(F^2-A_i^2)/(2 B_i)). Invert their sum with one or both yielding.
func _force2(total:float,q) -> float:
	var u:=_yield*_yield
	var v:float=q._yield*q._yield
	var both:float=(2.*total+u/_rate+v/q._rate)/(1./_rate+1./q._rate)
	return minf(both,minf(u+2.*_rate*total,v+2.*q._rate*total))

func _step(a,b,dt:float) -> void:
	var q=b.pair
	var time:=dt-_delay
	_delay=0.
	if time<=0.: return
	ticks+=1
	q.ticks=ticks
	# Apply at ONE point in space so neither net force nor net torque
	# can appear. Follow the two moving stations as the bodies turn.
	point=(a.to_global(local_point)+b.to_global(q.local_point))*.5
	q.point=point
	var relative:=_velocity(b,point)-_velocity(a,point)
	var closing:=maxf(0.,relative.dot(normal))
	var effective:=1./(_inverse(a,point,normal)+_inverse(b,point,normal))
	var v:=closing
	var total:=work+other_work
	var reserve:=1.-RETURN*RETURN
	var limit:=minf(_end_load,q._end_load)
	while time>.000001 and v>.00001 and elapsed<MAX_TIME:
		var h:=minf(time,.0008)
		var force:=sqrt(_force2(total,q))
		if force>=limit: break
		var dv:=minf(v,h*force/effective)
		total+=reserve*effective*dv*(v-.5*dv)
		v-=dv
		elapsed+=h
		time-=h
	q.elapsed=elapsed
	var force2:=_force2(total,q)
	var mine:=clampf((force2-_yield*_yield)/(2.*_rate),0.,total)
	var done:=v<=.00001 or elapsed>=MAX_TIME or force2>=limit*limit
	if v<=.00001 and closing>0.:
		v=-RETURN*sqrt(2.*total/(effective*reserve))
	var amount:=effective*(closing-v)
	var change:=normal*amount
	var tangent:=normal.cross(Vector3.UP)
	# Account for spin induced by the normal impulse before limiting
	# friction to the amount required to stop sliding at the contact.
	var slip:=relative.dot(tangent)
	for body:RigidBody3D in [a,b]:
		var arm:=point-body.to_global(body.center_of_mass)
		slip-=tangent.dot((body.get_inverse_inertia_tensor()*arm.cross(change)).cross(arm))
	var drag:=slip/(_inverse(a,point,tangent)+_inverse(b,point,tangent))
	change+=tangent*clampf(drag,-RUB*amount,RUB*amount)
	a.apply_impulse(change,point-a.global_position)
	b.apply_impulse(-change,point-b.global_position)
	applied+=amount
	q.applied=applied
	impulse+=change
	q.impulse=-impulse
	_press(a,mine-work)
	q._press(b,total-mine-other_work)
	other_work=q.work
	q.other_work=work
	if done:
		release(a)
		_report(a)
		if is_instance_valid(b): q._report(b)

func step(a,dt:float) -> void:
	var frame:=Engine.get_physics_frames()
	if _frame==frame: return
	_frame=frame
	if not active:
		if a.freeze or not a.car.wreck or (a.pulse and is_instance_valid(a.pulse.wall)): return
		for b in a.get_tree().get_nodes_in_group(a.CARS):
			if a==b or b.freeze or not b.pair or b.multi_crush or b.pair.active: continue
			if not is_instance_valid(b.car) or not b.car.wreck: continue
			if not (a.collision_mask & b.collision_layer) or not (b.collision_mask & a.collision_layer): continue
			if b.get_world_3d()!=a.get_world_3d() or b.pair._frame==frame: continue
			if a._recent.has(b.get_instance_id()) or b._recent.has(a.get_instance_id()): continue
			if b.pulse and is_instance_valid(b.pulse.wall): continue
			if a.global_position.distance_squared_to(b.global_position)>64.: continue
			if _find(a,b,dt): break
	if not active or not _owner: return
	var peer=instance_from_id(peer_id)
	if not is_instance_valid(peer) or peer.freeze or a.freeze or not peer.pair:
		release(a)
		return
	if not is_instance_valid(peer.car) or not peer.car.wreck or not a.car.wreck:
		release(a)
		return
	if not (a.collision_mask & peer.collision_layer) or not (peer.collision_mask & a.collision_layer):
		release(a)
		return
	peer.pair._frame=frame
	_step(a,peer,dt)
