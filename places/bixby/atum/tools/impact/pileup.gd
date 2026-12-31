extends "junction.gd"
## Five drivers on a three-lane road with a service area. Only the initial
## poses and speeds are prescribed. Braking and avoidance use live gaps.
var latest:=true
var squeeze:=false
## Estimated test inputs in metres, radians, m/s and seconds.
var passing:= -2.95
var line:= -1.7
var yaw:= -.154
var other_x:=3.1
var other_yaw:= -.18
var other_speed:=13.
var other_z:=19.
var store_x:=10.6
var store_z:= -9.
var store_angle:= -1.39
var loose_hits:=preload("debris_contact.gd").new()
var rear_lane:=-2.36
var react:=.54
var slipped:=.19
var max_tilt:=0.
var tilt_id:= -1
var near:={}
var swerves:=0

func _ready() -> void:
	express=true
	revised=true
	multi_response=latest
	reactions.lateral=latest
	super._ready()
	mode="pileup"

func frontage()->Transform3D:
	return Transform3D(Basis(Vector3.UP,store_angle),Vector3(store_x,0.,store_z))

func _fuel_scene()->void:
	drum.free()
	if squeeze:
		_double_hit()
	else:
		_flow()
	for s in [-1.,1.]:
		prop("bin",shop.to_global(Vector3(s*3.64,0.,1.05)),store_angle)
		prop("fence",shop.to_global(Vector3(s*5.32,0.,2.41)),store_angle)
		prop("sign",Vector3(6.5,.25,-5.+s*7.6),PI*.5)
	for item in fixtures: heat.register(item,item.kind)

func _flow()->void:
	player=vehicle("e05820",Vector3(line,0.,38.),yaw,120./3.6,MODEL,2163.5)
	traffic=vehicle("216b9b",Vector3(other_x,0.,other_z),other_yaw,other_speed,ROVER,2350.)
	if slipped: traffic.linear_velocity=Basis(Vector3.UP,slipped)*traffic.linear_velocity
	lead=vehicle("ebd481",Vector3(passing,0.,26.),0.,16.,VOLVO,2040.)
	commuters.append(lead)
	commuters.append(vehicle("b72932",Vector3(rear_lane,0.,47.),0.,31.8,VOLVO,2040.))
	commuters.append(vehicle("e7e3d9",Vector3(3.64,0.,43.),0.,31.,MODEL,1980.))

# Counter-running Volvos aimed at opposite corners. Prescribe their
# initial poses before the first physics step, then leave all three free.
func _double_hit()->void:
	player=vehicle("e05820",Vector3(.15,0.,12.),0.,0.,ROVER,2350.)
	for side in [1.,-1.]:
		var angle:= -deg_to_rad(32.)+(PI if side<0. else 0.)
		var striker:=vehicle("216b9b" if side>0. else "b72932",Vector3.ZERO,angle,13.,VOLVO,2040.)
		var half:Vector3=striker.pair._half
		var corner:Vector3=striker.pair._mid+Vector3(half.x,0.,-half.z)
		var at:Vector3=player.position+player.pair._mid+Vector3(-side*player.pair._half.x,0.,-.65*side)
		striker.position=at-striker.basis*corner-striker.linear_velocity*.145
		striker.position.y=0.
		striker.car.global_transform=striker.global_transform
		if side>0.: traffic=striker
		else: lead=striker

func detach(key:String,panel:RigidBody3D)->void:
	if latest and (loose_hits.heavy or key.begins_with("wheel-")): loose_hits.track(panel)
	super.detach(key,panel)

func pilot(dt:float) -> void:
	apply_controls(dt,0.,0.,1. if (impacted.has(player) and clock-impacted[player]>.15) or clock>1.36 else 0.)

func respond(dt:float) -> void:
	var pane:EdgePane=shop.panes[0]
	for i in cars.size():
		var car:Chassis=cars[i]
		var tilt:=acos(clampf(car.global_basis.y.y,-1.,1.))
		if tilt>max_tilt:
			max_tilt=tilt
			tilt_id=i
		if pane.shattered and car.position.distance_squared_to(shop.position)<36.:
			pane.press(car,dt)
		if car==player: continue
		if aftermath or impacted.has(car) or car.position.z< -45.:
			car.brake=1.
			car.steering=move_toward(car.steering,0.,dt)
			continue
		if not squeeze: _avoid(car,dt)
	if latest: loose_hits.tick(self,dt)
	debris_watch.tick(self,dt)

func _avoid(car:Chassis,dt:float) -> void:
	var forward:=-car.basis.z
	var closest:=1.18
	var threat:Chassis
	var side:=0.
	for other in cars:
		if other==car: continue
		var delta:=other.position-car.position
		var gap:=delta.dot(forward)
		if gap<1. or gap>48.: continue
		var closing:=car.linear_velocity-other.linear_velocity
		var v:=closing.dot(forward)
		if v<1.: continue
		var eta:=maxf(0.,(gap-4.65)/v)
		if eta>=closest: continue
		var lateral:=car.basis.x.dot(delta-eta*closing)
		if absf(lateral)>2.22: continue
		threat=other
		side=1. if lateral>=0. else -1.
		closest=eta
	# Re-evaluate through the reaction interval. Once a manoeuvre starts
	# allow a short countersteer, then give control back if the lane clears.
	if not threat and (not evasive.has(car) or clock-evasive[car]>1.15):
		near.erase(car)
		evasive.erase(car)
		if car.has_meta("swerving"): car.remove_meta("swerving")
		car.brake=0.
		car.steering=move_toward(car.steering,0.,dt)
		return
	if not near.has(car):
		near[car]=[clock,side,threat]
	elif not evasive.has(car) and threat!=near[car][2]:
		near[car][1]=side
		near[car][2]=threat
	var t:float=clock-near[car][0]-react
	if t<0.: return
	if not evasive.has(car):
		evasive[car]=clock
		blocked+=1
		record("brake",car.position)
	var turn:float=near[car][1]
	# Preserve a shoulder margin and check the adjacent lane.
	if absf(car.position.x-turn*1.9)>5.15: turn=0.
	for other in cars:
		if other==car: continue
		var local:=car.to_local(other.position)
		if absf(local.z)<5. and absf(local.x)<3.85 and local.x*turn< -1.6: turn=0.
	if turn and not car.has_meta("swerving") and t<.48:
		car.set_meta("swerving",true)
		record("swerve",car.position)
		swerves+=1
	car.steering=move_toward(car.steering,turn*(.145 if t<.48 else -.075 if t<.87 else 0.),dt*.87)
	car.brake=clampf(.42+t*2.,.42,.98)

func incident_state()->Dictionary:
	var data:=super.incident_state()
	data.merge({"pileup":true,"latest":latest,"squeeze":squeeze})
	return data

func broken_panes()->int:
	var broken:=0
	for pane in shop.panes:
		if pane.shattered: broken+=1
	return broken

func camera_at(camera:Camera3D,view:int)->void:
	if view==4:
		var eyes:=player.to_global(player.car.driver.position)
		camera.global_position=eyes+player.global_basis*Vector3(.60,-.09,-.34)
		camera.fov=73.
		camera.look_at(eyes+player.global_basis*Vector3(0.,-.158,-.19),player.global_basis.y)
		return
	if view==6:
		var seat:Vector3=player.car.driver.position
		var middle:=player.to_global(Vector3(0.,seat.y,seat.z))
		camera.position=middle+player.global_basis*Vector3(0.,.02,-.66)
		camera.fov=92.
		camera.look_at(middle-player.global_basis.y*.15,player.global_basis.y)
		return
	if squeeze and view!=3:
		var centre:=player.position+Vector3.UP*.81
		camera.position=centre+(Vector3(.05,10.8,.7) if view==2 else Vector3(-2.9,5.25,9.45))
		camera.fov=49.
		camera.look_at(centre)
		return
	if view==3:
		camera.position=shop.to_global(Vector3(4.67,1.51,-2.72))
		camera.fov=64.
		camera.look_at(shop.to_global(Vector3(3.48,1.34,.03)))
		return
	# Keep a world horizon even when the lead car turns over.
	var a:=player.position
	var b:=traffic.position
	var centre:Vector3=a.lerp(b,.38+.54*smoothstep(1.2,2.63,clock))
	centre.y=1.05
	var reach:=minf(20.,a.distance_to(b))
	if view==2:
		centre=a.lerp(b,.44).lerp(commuters[1].position,.25)
		centre.x=clampf(centre.x,-1.,3.5)
		camera.position=centre+Vector3(-1.8,22.+maxf(0.,reach-6.)*.91,6.8)
		camera.fov=57.
	else:
		var k:=smoothstep(.78,2.6,clock)
		centre.x=clampf(centre.x,-.5,8.)
		camera.position=Vector3(-8.35+4.9*k,4.82-k*1.22,centre.z-5.35+9.5*k)
		camera.fov=48.+.65*reach-10.*k
	camera.look_at(centre)
