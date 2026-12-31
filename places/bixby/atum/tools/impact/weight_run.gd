extends "wreck_run.gd"
## In each pair of runs inputs and surroundings match. Only vehicle settings
## change. Height and orientation are specified once, at release.
const DROP:=3
const ROOF:=4
const FLOOR:=5
var modern:=true
var drop_height:=1.12
var bank:=6.
var roof_gap:=1.62
var release_speed:=5.
var air_time:=0.
var airborne_since:=-1.
var apex:=0.
var peak_spin:=0.
var first_touch:=-1.
var touch_speed:=0.
var _vy:=0.
var _started:=false

func _ready()->void:
	enabled=true
	weighted=modern
	loose_hits.heavy=modern
	super._ready()
	mode="weight"

func _flow()->void:
	if trial<DROP:
		super._flow()
		return
	var inverted:=trial==ROOF
	var start:=Vector3(-1.9,0.,23.)
	player=vehicle("257fa9",start,0.,release_speed,ROVER,2350.)
	var lean:=deg_to_rad(bank)
	player.rotation.z=(PI if inverted else 0.)+lean
	# Offset the origin so the lowest side starts clear of the road.
	var size:Array=player.car.sheet.size
	var clearance:=absf(sin(lean))*.5*float(size[1])
	player.position.y=clearance+(roof_gap+cos(lean)*size[2] if inverted else drop_height)
	player.car.global_transform=player.global_transform
	traffic=vehicle("c4995a",Vector3(4.6,0.,-18.),0.,0.,VOLVO,2040.)
	traffic.brake=1.
	if trial==FLOOR:
		# Locate the block between the tracks at the expected touchdown.
		var block:=StaticBody3D.new()
		block.collision_layer=8
		block.set_meta("surface","concrete")
		var shape:=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(.58,.56,.76)
		block.position=start+Vector3(-.22,.28,-.68-release_speed*sqrt(2.*(drop_height-.28)/9.81))
		block.add_child(shape)
		add_child(block)
		street.block(block.position,shape.shape.size,"a7a69b",true)
		street.block(block.position+Vector3.UP*.16,Vector3(.585,.13,.765),"e49c32")

func focus_car()->Chassis:
	return traffic if trial==CHAIN else player

func respond(dt:float)->void:
	super.respond(dt)
	var shell:=focus_car()
	var centre:=shell.to_global(shell.center_of_mass)
	apex=maxf(apex,centre.y)
	peak_spin=maxf(peak_spin,shell.angular_velocity.length())
	var state:=PhysicsServer3D.body_get_direct_state(shell.get_rid())
	if not state: return
	var supported:=shell.grounded>0
	for i in state.get_contact_count():
		var obj:=state.get_contact_collider_object(i)
		if obj is StaticBody3D and state.get_contact_local_normal(i).y>.4:
			supported=true
			break
	if not supported and (_started or trial>=DROP):
		if airborne_since<0.: airborne_since=clock
		air_time=maxf(air_time,clock-airborne_since)
	else:
		if airborne_since>0. and clock-airborne_since>.08 and first_touch<0.:
			first_touch=clock
			touch_speed=maxf(0.,-_vy)
		airborne_since= -1.
		if supported: _started=true
	_vy=shell.linear_velocity.y

func incident_state()->Dictionary:
	var data:=super.incident_state()
	data.merge({"weight_run":true,"modern":modern})
	return data

func camera_at(camera:Camera3D,view:int)->void:
	if view in [Views.BELT,Views.DASH,Views.CABIN,Views.GLASS] or (trial in [CABIN,DIESEL] and view!=Views.NOSE):
		super.camera_at(camera,view)
		return
	var focus:=focus_car()
	var centre:=focus.to_global(focus.center_of_mass)
	var target:=centre+Vector3.UP*.12
	if trial==CHAIN:
		var swing:=smoothstep(.70,1.65,clock)
		target=(player.position+Vector3.UP*.98).lerp(target,.48+.52*swing)
		if view==Views.HIGH:
			camera.position=target+Vector3(-1.,18.,7.)
			camera.fov=59.
		elif view==Views.SHOP:
			camera.position=post.position+Vector3(-2.65,3.74,-7.89)
			target=target.lerp(post.position+Vector3.UP*1.5,.2)
			camera.fov=51.
		elif view==Views.NOSE:
			camera.position=target+Vector3(-5.3,1.44,2.42)
			camera.fov=48.
		else:
			camera.position=Vector3(-8.2+10.5*swing,4.42-.85*swing,target.z-4.9+9.3*swing)
			camera.fov=55.
	elif trial>=DROP:
		target.y=1.28
		if view==Views.HIGH:
			camera.position=target+Vector3(-3.,8.,3.)
		elif view==Views.NOSE:
			target.y=.74
			camera.position=target+Vector3(-4.7,-.04,-2.38)
		else:
			# Stay inside the row of lamp posts during the drop.
			target.y=lerpf(1.96 if trial==ROOF else 1.46,1.14,smoothstep(.08,.92,clock))
			camera.position=target+Vector3(-4.95,.56,-3.14)
		camera.fov=40. if view in [Views.HIGH,Views.NOSE] else (49. if trial==ROOF else 46.)
	else:
		var zoom:=smoothstep(.95,3.4,clock)
		target=player.to_global(Vector3(-.08,.82,-1.39))
		var arm:=Vector3(-3.54+1.76*zoom,1.28+zoom*.75,-1.28+.62*zoom)
		camera.position=target+arm.rotated(Vector3.UP,player.rotation.y)
		camera.fov=50.
	camera.look_at(target)
