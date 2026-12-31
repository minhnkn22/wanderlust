extends RefCounted
## Short-range guard for the standing walker capsule. The ragdoll handles
## a fall. A flying object can prompt a duck without ever touching anyone.
const Pieces:=preload("res://addons/anka_world/breaking/chunk.gd")
const Body:=preload("res://addons/anka_world/reacting/body.gd")
const HORIZON:=.18
var _flinched:={}
var _struck:={}
var _clean:=0.
var reactions:=0
var blows:=0

func tick(run,dt:float) -> void:
	# Detached wheels and large loose props always take priority. The global
	# loose-body cap bounds the remaining scan. A fast fragment can cross
	# a walker in one tick, so do not rotate the sample between updates.
	for car in run.cars:
		for rim in car.mechanics.loose.values():
			watch(run,rim,.34,dt)
	for item in run.fixtures:
		if not item.broken: continue
		watch(run,item.body,.30,dt)
		for part in item.pieces: watch(run,part,.17,dt)
	for piece in Pieces.loose:
		if is_instance_valid(piece) and piece.mass>=.15 and run.is_ancestor_of(piece):
			watch(run,piece,.16,dt)
	_clean+=dt
	if _clean>.5:
		_clean=0.
		for table in [_flinched,_struck]:
			for key in table.keys():
				if table[key]<run.clock: table.erase(key)

func watch(run,piece:RigidBody3D,radius:float,dt:float) -> void:
	if not is_instance_valid(piece) or piece.freeze or piece.sleeping or piece.is_queued_for_deletion(): return
	var velocity:=piece.linear_velocity
	if velocity.length_squared()<9.: return
	var origin:Vector3=piece.middle() if piece is Pieces else piece.global_position
	var reach:=radius+.24
	for person in run.crowd:
		if person.state!=Body.STANDS: continue
		var feet:Vector3=person.who.global_position
		var relative:Vector3=velocity-person.who.velocity
		var from:=feet-origin
		if from.length_squared()>pow(2.1+relative.length()*HORIZON,2.): continue
		var along:=relative.slide(Vector3.UP)
		if along.length_squared()<4.: continue
		var eta:=clampf(from.dot(along)/along.length_squared(),0.,HORIZON)
		var offset:=from-relative*eta
		offset.y+=clampf(-offset.y,.24,1.51)
		if offset.length_squared()>reach*reach: continue
		var at:=feet+Vector3.UP*clampf(origin.y-feet.y,.24,1.51)
		if relative.dot(at-origin)<0.: continue
		var ray:=PhysicsRayQueryParameters3D.create(origin,at,8|64)
		ray.hit_from_inside=true
		if not run.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		if eta>dt:
			if run.clock<_flinched.get(person,-1.): continue
			_flinched[person]=run.clock+.63
			person.pain("Hips",.44)
			reactions+=1
			run.record("duck",feet)
			continue
		# Use the full instance ID for siblings of different parents.
		var tag:="%d/%d"%[run.crowd.find(person),piece.get_instance_id()]
		if run.clock<_struck.get(tag,-1.): continue
		var normal:=origin.direction_to(at)
		var speed:=maxf(0.,relative.dot(normal))
		var impulse:=minf(150.,speed/(1./piece.mass+1./person.mass()))
		if impulse<2.: continue
		_struck[tag]=run.clock+.45
		person.hit(at,normal,impulse)
		piece.apply_central_impulse(-normal*impulse)
		blows+=1
		run.record("debris",at,impulse/150.)
