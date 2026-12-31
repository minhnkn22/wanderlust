extends "weight_run.gd"
## Six inherited trials and five structural tests on the same stretch of road.
## A and B share all launch conditions. The camera never touches either body.
const HEAD_ON:=6
const OFFSET:=7
const REAR_END:=8
const KERB:=9
const RAMP:=10
const NAMES:=["MOTORWAY","EV PILLAR","DIESEL PILLAR","WHEEL DROP","ROOF DROP","FLOOR STRIKE","HEAD-ON","OFFSET","REAR IMPACT","LEFT KERB","TRIP RAMP"]
var gap:=21.
var overlap_offset:=1.08
var kerb_height:=.12
var obstacle:StaticBody3D
var kerb_time:=-1.
var _centre_z:=14.

func _has_column()->bool:
	return trial in [HEAD_ON,OFFSET] or super._has_column()

func _ready()->void:
	modern=true
	super._ready()
	mode="frame"

func _pier()->void:
	if trial<HEAD_ON:
		super._pier()
		return
	# The other vehicle or kerb replaces the pier on the new tests.
	post=StaticBody3D.new()
	post.position=Vector3(0.,0.,-200.)
	add_child(post)

func _flow()->void:
	if trial<HEAD_ON:
		super._flow()
		# The motorway launch rotates the velocity after fitting the engine.
		if trial==CHAIN and traffic.power_mounts: traffic.power_mounts.reset()
		return
	if trial==RAMP:
		player=vehicle("187ca8",Vector3(-2.35,0.,30.),0.,21.,ROVER,2350.)
		traffic=vehicle("e69429",Vector3(-4.3,0.,-42.),0.,0.,VOLVO,2040.)
		traffic.brake=1.
		# Lift only the left track. The right wheels remain on the road.
		obstacle=StaticBody3D.new()
		obstacle.collision_layer=8
		obstacle.set_meta("surface","concrete")
		var incline:=deg_to_rad(25.)
		var size:=Vector3(.74,.20,3.6)
		var body:=CollisionShape3D.new()
		body.shape=BoxShape3D.new()
		body.shape.size=size
		obstacle.add_child(body)
		obstacle.rotation.x=incline
		obstacle.position=Vector3(-3.29,0.,20.)-obstacle.basis*Vector3(0.,size.y*.5,size.z*.5)
		add_child(obstacle)
		street.block(obstacle.position,size,"585b63",true).rotation.x=incline
		for i in 6:
			var bar:=Vector3(0.,.101,1.56-.59*i)
			street.block(obstacle.to_global(bar),Vector3(.728,.009,.15),"ecaf30").rotation.x=incline
			var foot:=obstacle.to_global(bar-Vector3.UP*.19)
			if foot.y>.12: street.block(Vector3(foot.x,foot.y*.5,foot.z),Vector3(.61,foot.y,.13),"343f45",true)
		return
	if trial==KERB:
		player=vehicle("e69429",Vector3(-.87,0.,26.),0.,11.,ROVER,2350.)
		traffic=vehicle("327a9c",Vector3(4.2,0.,-21.),0.,0.,VOLVO,2040.)
		traffic.brake=1.
		obstacle=StaticBody3D.new()
		obstacle.collision_layer=8
		obstacle.set_meta("surface","concrete")
		var slab:=CollisionShape3D.new()
		slab.shape=BoxShape3D.new()
		var size:=Vector3(.65,kerb_height,1.4)
		slab.shape.size=size
		obstacle.add_child(slab)
		obstacle.position=Vector3(player.position.x+player.wheels["wheel-fl"].at.x,kerb_height*.5,17.)
		add_child(obstacle)
		street.block(obstacle.position,size,"a7a597",true)
		for z in [-.51,0.,.51]:
			street.block(obstacle.position+Vector3(0.,.001,z),Vector3(.651,kerb_height,.19),"edb241")
		return
	if trial==REAR_END:
		player=vehicle("1b7f9b",Vector3(-.55,0.,18.),0.,4.,VOLVO,2040.)
		traffic=vehicle("df5b1e",Vector3(-1.04,0.,33.),0.,21.,ROVER,2350.)
		return
	var dx:=overlap_offset*.5 if trial==OFFSET else 0.
	player=vehicle("dd521e",Vector3(-.55-dx,0.,_centre_z+gap*.5),0.,16.,MODEL,2163.5)
	traffic=vehicle("1b7f9b",Vector3(-.55+dx,0.,_centre_z-gap*.5),PI,14.,VOLVO,2040.)

func _avoid(car:Chassis,dt:float)->void:
	if trial<HEAD_ON: super._avoid(car,dt)

func respond(dt:float)->void:
	super.respond(dt)
	if trial in [HEAD_ON,OFFSET,REAR_END] and not aftermath:
		traffic.brake=1. if impacted.has(traffic) or clock>1.6 else 0.
	if trial==KERB and kerb_time<0.:
		var front:Vector3=player.to_global(player.wheels["wheel-fl"].at)
		if front.z<=obstacle.position.z+.7: kerb_time=clock

func incident_state()->Dictionary:
	var data:=super.incident_state()
	data.merge({"frame_run":true,"structural":structural})
	return data

func camera_at(camera:Camera3D,view:int)->void:
	if trial<HEAD_ON or view in [Views.BELT,Views.DASH,Views.CABIN,Views.GLASS]:
		super.camera_at(camera,view)
		return
	var a:=player.to_global(player.center_of_mass)
	var b:=traffic.to_global(traffic.center_of_mass)
	var focus:=(a+b)*.5
	var span:=a.distance_to(b)
	var rear:=trial==REAR_END
	if trial==RAMP:
		focus=a+Vector3.UP*.08
		camera.fov=51.
		camera.position=focus+Vector3(5.8,1.60,5.36)
		if view==Views.HIGH: camera.position=focus+Vector3(-3.,13.,4.)
		elif view==Views.NOSE: camera.position=focus+Vector3(5.29,.58,-1.46)
		elif view==Views.SHOP: camera.position=focus+Vector3(-5.55,1.16,-5.22)
	elif trial==KERB:
		focus=a+Vector3.UP*.16
		camera.position=focus+Vector3(-5.42,.49,-2.2)
		camera.fov=42.
		if view==Views.HIGH:
			camera.position=focus+Vector3(-.5,10.,4.)
		elif view==Views.NOSE:
			focus=player.to_global(player.wheels["wheel-fl"].at)
			focus.y=.52
			camera.position=focus+Vector3(-2.21,.21,-.74)
			camera.fov=38.
	else:
		var side:=clampf(5.35+span*.16,5.7,7.45)
		var lift:=maxf(0.,span-6.)
		focus.y+=.26
		if view==Views.HIGH:
			camera.position=focus+Vector3(-1.5,8.+.69*span,2.1)
			camera.fov=65.
		elif view==Views.NOSE:
			focus=(player.to_global(Vector3(0.,.86,2.1 if rear else -2.1))+traffic.to_global(Vector3(0.,.86,-2.1)))*.5
			camera.position=focus+Vector3(-3.97,1.28,1.07 if rear else -1.07)
			camera.fov=49.
		elif view==Views.SHOP:
			camera.position=focus+Vector3(5.9,2.5+lift*.6,-2.7 if rear else 2.7)
			camera.fov=55.+minf(lift*1.3,12.)
		else:
			camera.position=focus+Vector3(-side,1.58+lift*.57,2.67 if rear else -2.67)
			camera.fov=52.+minf(lift*1.7,16.)
	camera.look_at(focus)
