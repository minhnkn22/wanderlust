extends "trial_camera.gd"
## 0 follows the car. The other views never move a body or change the inputs.
const CHASE := 0
const ROAD := 1
const HIGH := 2
const SHOP := 3
const BELT := 4
const INSPECT := 5
const DASH := 6
const NOSE := 7
const CABIN := 8
const GLASS := 9
var _shot := -1
var _heading := 0.
var _boom := 6.9

func track(run,dt:float) -> void:
	if run.mode in ["junction","pileup","wreck","weight","frame"] and view in [ROAD,HIGH,SHOP,BELT,DASH,NOSE,CABIN,GLASS]:
		run.camera_at(self,view)
		_shot=view
		fresh=false
		return
	var car=run.player
	var p:Vector3=car.position
	var v:Vector3=car.linear_velocity
	var speed:=v.length()
	var t:float=run.clock
	var cut:=view
	var focus:=p+Vector3.UP*.96
	var eye:=Vector3.ZERO
	var lens:=48.
	if view==BELT:
		super.compose(run,false,0.)
		_shot=view
		return
	match view:
		CHASE:
			var yaw:float=car.rotation.y
			if fresh or _shot!=CHASE: _heading=yaw
			_heading=lerp_angle(_heading,yaw,1.-exp(-dt*7.))
			var local:=Basis(Vector3.UP,_heading)
			var k:=smoothstep(2.,32.,speed)
			var rise:=clampf((p.z+3.5)/9.,0.,1.)
			var center:=p+Vector3.UP*1.36
			var arm:=local*Vector3(.45,1.+.56*rise+.34*k,6.45+k*1.5)
			var ray:=PhysicsRayQueryParameters3D.create(center,center+arm,8)
			var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
			var want:=arm.length()
			if hit: want=maxf(.55,center.distance_to(hit.position)-.26)
			if fresh or _shot!=CHASE: _boom=want
			_boom=minf(want,_boom+dt*5.)
			eye=center+arm.normalized()*_boom
			focus=p+local*Vector3(0.,1.12,-3.16-1.6*k)
			lens=46.+k*6.
		ROAD:
			# The operator tracks the same world from the curb, stockroom
			# and cross street. The optional tour is an input replay.
			if run.barrier_mode:
				var side:=1. if run.barrier_mode!=run.Barrier.RIGHT else -1.
				var anchor:Vector3=run.barrier.position
				eye=anchor+Vector3(side*6.2,2.03,-.64)
				focus=p.lerp(anchor,.23)+Vector3.UP*.83
				lens=37.
			elif t<1.58:
				cut=10
				eye=Vector3(-5.11,1.14,10.93+maxf(0.,p.z-16.)*.76)
				focus=p.lerp(run.lead.position,.19)+Vector3.UP*.83
				lens=41.
			elif t<3.62:
				cut=11
				eye=Vector3(2.88,2.44,-5.57)
				focus=Vector3(-1.15,1.28,-2.93)
				lens=62.
			elif t<6.8:
				cut=12
				eye=Vector3(3.46,1.23,3.65+maxf(0.,p.z-2.)*.37)
				focus=Vector3(-1.2,.87,clampf(p.z-1.2,-.5,7.4))
				lens=48.
			elif t<9.5:
				cut=13
				eye=p+Vector3(-3.14,1.02,-4.05)
				focus=p+Vector3(0.,.60,-1.14)
				lens=40.
			elif t<13.7:
				cut=14
				eye=Vector3(-5.44,2.06,11.91).lerp(Vector3(-3.87,1.70,10.31),smoothstep(9.5,13.7,t))
				focus=Vector3(-1.37,2.,.0)
				lens=47.
			else:
				cut=15
				eye=Vector3(4.,3.76,10.84).lerp(Vector3(4.7,4.9,17.92),smoothstep(13.7,18.,t))
				focus=Vector3(-1.17,1.07,6.)
				lens=54.
		HIGH:
			eye=p+Vector3(6.,13.8,7.)
			focus=p+Vector3.FORWARD*2.
			lens=55.
		SHOP:
			eye=Vector3(2.88,2.44,-5.57)
			focus=Vector3(-1.15,1.28,-2.93)
			lens=62.
		INSPECT:
			var local:=Basis(Vector3.UP,car.rotation.y)
			eye=p+local*Vector3(-3.38,1.31,-4.27)
			focus=p+local*Vector3(0.,.67,-1.26)
			lens=38.
	# A wall or the upper floor can hide an indoor wreck. Pick a clear
	# angle inside the shop before falling back to a shortened camera arm.
	if view in [HIGH,INSPECT]:
		var anchor:=p+Vector3.UP*1.14
		var line:=PhysicsRayQueryParameters3D.create(anchor,eye,8|4)
		var space:=get_world_3d().direct_space_state
		var block:=space.intersect_ray(line)
		if block and p.z<0. and p.z> -7. and absf(p.x)<5.6:
			var side:=1. if p.x<0. else -1.
			eye=Vector3(2.88*side,2.44,-5.57) if view==INSPECT else Vector3(1.6*side,2.92,-1.)
			focus=p+Vector3.UP*.83
			lens=53. if view==INSPECT else 72.
			line.to=eye
			block=space.intersect_ray(line)
		if block:
			eye=anchor.move_toward(eye,maxf(.5,anchor.distance_to(block.position)-.24))
			lens=maxf(lens,64.)
	var snap:=fresh or _shot!=cut
	_shot=cut
	position=eye
	aim=aim.lerp(focus,1. if snap or view==ROAD else 1.-exp(-dt*24.))
	fov=lens
	look_at(aim)
	var punch:float=run.shake
	if punch>.001:
		rotate_object_local(Vector3.RIGHT,punch*.127*sin(t*57.))
		rotate_object_local(Vector3.BACK,punch*.095*sin(t*37.))
	fresh=false
