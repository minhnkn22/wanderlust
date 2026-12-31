extends "pileup.gd"
## Column tests on the existing motorway. Only initial velocities, signs,
## approach poses and driver controls are inputs. No scripted rollover.
const CHAIN:=0
const CABIN:=1
const DIESEL:=2
const Views:=preload("living_camera.gd")
var enabled:=true
var trial:=CHAIN
var post_x:=10.32
var post_z:= -9.5
var post:StaticBody3D
var _last_burst:={}
var post_time:= -1.
var post_car:= -1
var post_tilt:=0.
var launch_speed:=100.
var pier_offset:=.44

func _has_column()->bool:
	return trial in [CHAIN, CABIN]

func _ready()->void:
	store_z= -22.
	store_x=11.8
	latest=true
	destruction=enabled
	reactions.deform_cabin=enabled and _has_column()
	super._ready()
	mode="wreck"
	_pier()

func _flow()->void:
	if trial==CHAIN:
		super._flow()
		return
	player=vehicle("de652a",Vector3(pier_offset,0.,31.),0.,launch_speed/3.6,
		MODEL if trial==CABIN else ROVER,2163.5 if trial==CABIN else 2350.)
	traffic=vehicle("2c657f",Vector3(4.9,0.,-18.),0.,0.,VOLVO,2040.)
	traffic.brake=1.

func _pier()->void:
	post=StaticBody3D.new()
	post.position=Vector3(post_x,0.,post_z) if trial==CHAIN else Vector3(0.,0.,7.)
	post.collision_layer=8
	post.set_meta("surface","concrete")
	add_child(post)
	# Same dimensions as the parking structure uprights in trial_set.gd.
	var box:=CollisionShape3D.new()
	box.shape=BoxShape3D.new()
	box.shape.size=Vector3(.86,6.30,1.04)
	box.position.y=3.15
	post.add_child(box)
	var origin:=post.position
	street.block(origin+box.position,box.shape.size,"a5a298",true)
	for k in 6:
		street.block(origin+Vector3(0.,.15+.27*k,0.),Vector3(.866,.27,1.046),"edac35" if k%2==0 else "292c2e")
	for k in 4:
		street.block(origin+Vector3(0.,2.6+.84*k,0.),Vector3(.864,.018,1.044),"898376")
	street.block(origin+Vector3.UP*5.92,Vector3(2.52,.94,1.78),"918c81",true)
	street.block(origin+Vector3.UP*6.49,Vector3(61.,.3,2.8),"b7b6ac")
	street.block(origin+Vector3.UP*6.82,Vector3(61.,.39,3.),"d8d6be")
	for sign_z in [-.524,.524]:
		street.block(origin+Vector3(0.,2.2,sign_z),Vector3(.56,.58,.015),"273944")
		var lab:=Label3D.new()
		lab.text="P  10"
		lab.pixel_size=.0072
		lab.font_size=27
		lab.outline_size=0
		lab.position=Vector3(0.,2.2,sign_z*1.024)
		if sign_z<0.: lab.rotation.y=PI
		post.add_child(lab)

func respond(dt:float)->void:
	super.respond(dt)
	if trial!=CHAIN: traffic.brake=1.
	if intrusion: reactions.column=intrusion.column
	if enabled:
		for shell:Chassis in cars:
			var bursts:=shell.car.glazing.bursts
			if bursts>_last_burst.get(shell,0):
				# Group simultaneous pane failures into one sound per body.
				var loud:=minf(.84,.37+.095*(bursts-_last_burst.get(shell,0)))
				record("glass",shell.position,loud)
				sounds.sound("glass",shell.position,loud,1.16)
			_last_burst[shell]=bursts
			var loop:=shell.mechanics.cooling
			var active:=loop.failed.is_empty()
			loop.step(dt,shell.linear_velocity.length(),shell.drive_force/13200.)
			if active and loop.failed: record("shutdown",shell.position)
	if post_time<0. and not aftermath:
		for i in cars.size():
			var shell:Chassis=cars[i]
			if shell.position.distance_squared_to(post.position)>22.: continue
			var state:=PhysicsServer3D.body_get_direct_state(shell.get_rid())
			if not state: continue
			for k in state.get_contact_count():
				if state.get_contact_collider(k)!=post.get_rid(): continue
				post_time=clock
				post_car=i
				post_tilt=rad_to_deg(acos(clampf(shell.basis.y.y,-1.,1.)))
				record("column",state.get_contact_local_position(k))
				return

func incident_state()->Dictionary:
	var data:=super.incident_state()
	data.merge({"wreck_run":true,"enabled":enabled,"trial":trial})
	return data

func camera_at(camera:Camera3D,view:int)->void:
	if view in [Views.DASH,Views.BELT]:
		super.camera_at(camera,view)
		return
	var a:=player.position
	var b:=traffic.position
	var centre:=a+Vector3.UP*.91
	var pivot:=post.position+Vector3.UP*1.06
	if view==Views.CABIN:
		var eye:Vector3=player.car.driver.position
		camera.position=player.to_global(Vector3(.115,eye.y+.049,eye.z+.048))
		camera.look_at(player.to_global(eye+Vector3(.04,-.227,-.394)),player.basis.y)
		camera.fov=84.
		return
	if view==Views.GLASS:
		# Left windscreen corner. Approach from the side, clear of the pier.
		var zoom:=smoothstep(1.05,2.8,clock)
		var glass_at:=Vector3(-.52,1.23,-.87)
		camera.position=player.to_global(glass_at+Vector3(-1.82+.97*zoom,.81-.33*zoom,-.58))
		camera.look_at(player.to_global(glass_at),player.basis.y)
		camera.fov=45.
		return
	if view==Views.NOSE:
		var target:=traffic if trial==CHAIN else player
		var nose:=target.to_global(Vector3(0.,.85,-.69))
		var sweep:=smoothstep(.65,3.65,clock)
		# Use yaw only for the operator, leaving the roof free to turn.
		var arm:=Vector3(-3.1+sweep*1.28,1.17+sweep*.78,-3.52)
		if trial==CHAIN:
			arm=Vector3(-4.25,1.65,1.83)
		else:
			arm=arm.rotated(Vector3.UP,clampf(target.rotation.y,-.85,.85))
		camera.position=nose+arm
		camera.look_at(nose)
		camera.fov=48.
		return
	if view==Views.SHOP:
		var follow:=traffic if trial==CHAIN else player
		var roof:=follow.to_global(Vector3.UP*.92)
		centre=roof.lerp(pivot,.27)
		camera.position=pivot+Vector3(-2.65,2.54,-6.89)
		camera.fov=48.
	elif trial!=CHAIN:
		centre=centre.lerp(pivot,.12)
		camera.position=centre+Vector3(0.,13.,2.1) if view==Views.HIGH else Vector3(-6.37,2.33,centre.z-2.72)
		camera.fov=49.
	else:
		var swing:=smoothstep(.70,1.55,clock)
		centre=a.lerp(b,.45+.55*swing)
		centre.y=1.12
		if view==Views.HIGH:
			camera.position=centre+Vector3(-1.,17.+(1.-swing)*5.,6.5)
			camera.fov=57.
		else:
			camera.position=Vector3(-7.7+11.65*swing,4.34-1.92*swing,centre.z-4.4+8.5*swing)
			camera.fov=55.-6.*swing
	camera.look_at(centre)
