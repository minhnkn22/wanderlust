extends RefCounted
## One per run. Use the existing Seated driver, "assets/people/rocketbox/m08".
## Call attach after take(), tick before update_world(). A restraint pose,
## no forces on the vehicle and no prediction of injury.
const Body := preload("res://addons/anka_world/reacting/body.gd")
const Restraint := preload("res://addons/anka_world/reacting/restraint.gd")
# Estimated joint centres measured on the right sleeve of seated m08.
# Grip follows recipes/people/rocketbox/m08/recipe.json. X mirrors the arm.
const SHOULDER := Vector3(.19,-.236,.045)
const ELBOW := Vector3(.22,-.30,-.215)
const WRIST := Vector3(.158,-.235,-.402)
const HIP := Vector3(0.,-.535,-.045)
const NECK := Vector3(0.,-.17,.09) # people/seated.gd
const DELAY := .22 # seconds, estimate after reacting/README.md
const Curtain:=preload("side_curtain.gd")
const Bag:=preload("frontal_bag.gd")
const Seated:=preload("res://addons/anka_world/people/seated.gd")
const Simple:=preload("res://addons/anka_world/display/simple.gd")
var advanced:=false
var lateral:=false
var curtain:Curtain
var peak_lateral:=0.
var peak_brace:=0.
var peak_side_load:=0.
var deployed:=false
var travel:=0.
var max_belt:=0.
var bag:Bag
var passenger
var other
var _car
var _centre:=Vector3.ZERO
var deform_cabin:=false
var column:=Vector3.ZERO
var _rider:=false
var restraint: Restraint
var torso := Vector2.ZERO
var head := Vector2.ZERO
var peak := 0.
var avoided := 0
var _body_speed := Vector2.ZERO
var _head_speed := Vector2.ZERO
var _previous := Vector3.ZERO
var _pending := {}
var sight := false
var hidden := 0
var _pose: Skeleton3D
var _shirt: ShaderMaterial
var _eyes := Vector3.ZERO

# Skin the baked driving pose once. The image atlas's last 16 rows
# carry the steering wheel. The baked green channel is the neck mask.
# Blend the elbows out toward the wrists so both hands hold the rim.
static func _weight(source: Mesh, arms := false, rider:=false, lift:=false, collapsible:=false) -> ArrayMesh:
	var key := &"_steering" if arms else &"_belted"
	if rider: key=&"_lift" if lift else &"_rider"
	if collapsible: key=&"_collapsible"
	if source.has_meta(key): return source.get_meta(key)
	var arrays := source.surface_get_arrays(0)
	if rider:
		# Drop the triangles of the steering ring, baked into the driver
		# atlas. The existing second chair remains in the cabin.
		var faces:=PackedInt32Array()
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for j in range(0,indices.size(),3):
			if arrays[Mesh.ARRAY_TEX_UV][indices[j]].y>.97: continue
			for k in 3: faces.append(indices[j+k])
		arrays[Mesh.ARRAY_INDEX]=faces
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var v:Vector3=arrays[Mesh.ARRAY_VERTEX][i]
		var neck:float=arrays[Mesh.ARRAY_COLOR][i].g
		var back:=smoothstep(-.57,-.31,v.y)*smoothstep(-.39,-.13,v.z)
		if arrays[Mesh.ARRAY_TEX_UV][i].y>.97:
			if collapsible:
				bones.append_array(PackedInt32Array([7,0,0,0]))
				weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
				continue
			back=0.
		elif arms:
			# The baked mesh has no joint labels. Follow the sleeve from
			# the shoulder to the cuff and leave the fingers on the rim.
			var side:=smoothstep(.125,.185,absf(v.x))
			if rider: side=maxf(side,smoothstep(.215,.32,-v.z))
			var sleeve:=side*(1.-smoothstep(-.105,.065,v.z))*smoothstep(-.43,-.36,v.y)
			sleeve*=1.-smoothstep(-.215,-.14,v.y)
			if (rider and lift) or collapsible:
				# On f05 the tips extend above the sleeve. Bind the whole
				# hand to the same moving wrist as the cuff when bracing.
				sleeve=maxf(sleeve,smoothstep(.218,.31,-v.z)*smoothstep(-.49,-.386,v.y))
			if sleeve>0. and neck==0.:
				var arm:=3 if v.x<0. else 5
				var fore:=smoothstep(.17,.27,-v.z)
				var moving:=sleeve if rider or collapsible else sleeve*smoothstep(-.402,-.34,v.z)
				var trunk:=back*(1.-sleeve)
				bones.append_array(PackedInt32Array([0,1,arm,arm+1]))
				weights.append_array(PackedFloat32Array([1.-trunk-moving,trunk,moving*(1.-fore),moving*fore]))
				continue
		bones.append_array(PackedInt32Array([0,1,2,0]))
		weights.append_array(PackedFloat32Array([(1.-back)*(1.-neck),back*(1.-neck),neck,0.]))
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	var rigged:=ArrayMesh.new()
	rigged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	source.set_meta(key,rigged)
	return rigged

# Estimated centre line fitted to the m08 seated mesh in eye coordinates,
# sampled from the left shoulder across to the right hip. 47 mm webbing.
static func _sash(reverse:=false,rider:=false) -> MeshInstance3D:
	var points:=[Vector3(-.26,-.065,.14),Vector3(-.161,-.14,.084),
		Vector3(-.118,-.18,-.01),Vector3(-.066,-.236,-.078),
		Vector3(-.018,-.295,-.126),Vector3(.053,-.373,-.157),
		Vector3(.095,-.426,-.16),Vector3(.177,-.527,-.124),Vector3(.205,-.56,-.045)]
	# f05's jacket projects 25–45 mm farther than the m08 shirt along
	# this path, measured with rays at both edges of the webbing.
	if rider:
		points=[Vector3(-.26,-.095,.19),Vector3(-.163,-.167,.081),
			Vector3(-.119,-.181,-.014),Vector3(-.09,-.21,-.084),
			Vector3(-.066,-.236,-.122),Vector3(-.018,-.295,-.171),
			Vector3(.053,-.373,-.194),Vector3(.095,-.426,-.20),
			Vector3(.177,-.527,-.149),Vector3(.205,-.56,-.045)]
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var back:=smoothstep(-.57,-.31,points[i].y) if i>0 else 0.
		for k in [-1.,1.]:
			surface.set_bones(PackedInt32Array([0,1,0,0]))
			surface.set_weights(PackedFloat32Array([1.-back,back,0.,0.]))
			var p:Vector3=points[i]+Vector3(.018,.015,0.)*k
			if reverse: p.x=-p.x
			surface.add_vertex(p)
		if i==0: continue
		for j in [-2,-1,0,0,-1,1]: surface.add_index(i*2+j)
	surface.generate_normals()
	var mesh:=MeshInstance3D.new()
	mesh.mesh=surface.commit()
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("292d32")
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.85
	mesh.material_override=material
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func attach(shell) -> void:
	var driver:MeshInstance3D=shell.car.driver
	if not driver or is_instance_valid(_pose): return
	_bind(shell,driver,false)
	if advanced:
		var seat:=Seated.new()
		seat.open("res://assets/people/rocketbox/f05")
		seat.position=driver.position*Vector3(-1.,1.,1.)
		seat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seat.visibility_range_end=80.
		Simple.tell(seat,"shade",.5)
		driver.get_parent().add_child(seat)
		passenger=get_script().new()
		passenger.advanced=true
		passenger.lateral=lateral
		passenger._bind(shell,seat,true)

func attach_other(shell) -> void:
	if other or not shell.car.driver: return
	other=get_script().new()
	other.advanced=advanced
	other.lateral=lateral
	other._bind(shell,shell.car.driver,false)

func _bind(shell,driver:MeshInstance3D,rider:bool) -> void:
	_car=shell
	_rider=rider
	_centre=shell.linear_velocity
	_eyes=driver.position
	_previous=_velocity(shell)
	_pose=Skeleton3D.new()
	driver.add_child(_pose)
	var skin:=Skin.new()
	for bone in ["Seat","Chest","Neck"]:
		skin.add_bind(_pose.add_bone(bone),Transform3D.IDENTITY)
	if shell.dynamics6 or advanced:
		restraint = Restraint.new(NECK.y-HIP.y,-NECK.y)
		for bone in ["UpperL","LowerL","UpperR","LowerR"]:
			skin.add_bind(_pose.add_bone(bone),Transform3D.IDENTITY)
	if advanced:
		bag=Bag.new(rider)
		driver.add_child(bag)
		restraint.frontal=true
		restraint.passenger=rider
		if rider: restraint.slack=.032
		if lateral:
			restraint.window=-signf(_eyes.x)
			curtain=Curtain.new(_eyes,shell.car.sheet.size)
			driver.add_child(curtain)
	if deform_cabin: skin.add_bind(_pose.add_bone("Column"),Transform3D.IDENTITY)
	driver.mesh=_weight(driver.mesh,restraint!=null,rider,lateral,deform_cabin)
	# The original look() turns the head about this shader's neck pivot.
	# Give this driver its own pivot as the torso moves.
	# In Compatibility Simple.tell already made a private material for
	# shade. Replacing it would separate the neck and turn updates.
	_shirt=driver.material_override
	if not Simple.needed():
		_shirt=_shirt.duplicate()
		driver.material_override=_shirt
	var belt:=_sash(driver.position.x>0.,rider)
	driver.add_child(belt)
	for part in [driver,belt]:
		part.skin=skin
		part.skeleton=part.get_path_to(_pose)
	if rider: _occupant(shell,1./60.)

func _velocity(shell) -> Vector3:
	var lever:Vector3=shell.global_basis*(_eyes+HIP-shell.center_of_mass)
	return shell.linear_velocity+shell.angular_velocity.cross(lever)

static func _tilt(angle:Vector2,at:Vector3) -> Transform3D:
	var turn:=Basis(Vector3.BACK,angle.y)*Basis(Vector3.RIGHT,-angle.x)
	return Transform3D(turn,at-turn*at)

func _occupant(shell,dt:float) -> void:
	var velocity:=_velocity(shell)
	var delta:Vector3=shell.global_basis.inverse()*(velocity-_previous)
	_previous=velocity
	if restraint:
		if advanced:
			var central:Vector3=shell.global_basis.inverse()*(shell.linear_velocity-_centre)
			_centre=shell.linear_velocity
			restraint.advance(delta,dt,central)
			bag.inflate(restraint)
			if deform_cabin and restraint.deployed: bag.position+=column
			if lateral:
				curtain.inflate(restraint)
				peak_lateral=maxf(peak_lateral,absf(restraint.skull.y))
				peak_side_load=maxf(peak_side_load,restraint.side_load)
				peak_brace=maxf(peak_brace,restraint.brace)
			deployed=restraint.deployed
		else: restraint.advance(delta,dt)
		travel=maxf(travel,restraint.skull.length())
		max_belt=maxf(max_belt,restraint.tension)
		torso=restraint.torso
		head=restraint.head
	else:
		_legacy(delta,dt)
	peak=maxf(peak,head.length())
	var chest:=_tilt(torso,HIP)
	_pose.set_bone_pose(1,chest)
	_pose.set_bone_pose(2,chest*_tilt(head,NECK))
	_shirt.set_shader_parameter("neck",chest*NECK)
	if restraint:
		if deform_cabin: _pose.set_bone_pose_position(7,column)
		var left:=_arm(chest,3,-1.)
		var right:=_arm(chest,5,1.)
		if advanced and deployed and not _rider: bag.fit(left,right,WRIST+column)

# Intersect the two spheres about the shoulder and fixed wrist. The pole
# keeps the bend on the same side of the arm as in the baked driving pose.
func _arm(chest:Transform3D, index:int, side:float) -> Vector3:
	var mirror:=Vector3(side,1.,1.)
	var start:=SHOULDER*mirror
	var hinge:=ELBOW*mirror
	var wrist:=WRIST*mirror
	var goal:=Vector3(side*.105,-.505,-.242) if _rider else wrist+column
	if lateral and _rider:
		# Passenger lifts forearms from the lap while the driver braces
		# on the wheel. A filling frontal bag pushes the hands back down.
		var ready:=restraint.brace*(1.-restraint.pressure)
		goal=goal.lerp(Vector3(side*.129,-.255,-.289),ready)
	var root:=chest*start
	var upper:=hinge-start
	var lower:=hinge-wrist
	var line:=goal-root
	var d:=line.length()
	var axis:=line/d
	var along:=(upper.length_squared()-lower.length_squared()+d*d)/(2.*d)
	var height:=sqrt(maxf(0.,upper.length_squared()-along*along))
	var pole:=upper.slide((wrist-start).normalized()).slide(axis).normalized()
	if _rider: pole=Vector3(side*.31,-1.,.35).slide(axis).normalized()
	elif advanced and restraint.pressure>0.:
		# The expanding cushion pushes the forearms apart. Keep both
		# segment lengths and the baked wheel grip during the deflection.
		pole=(pole+Vector3(side*.98,0.,0.).slide(axis)*restraint.pressure).normalized()
	if lateral and not _rider:
		pole=(pole+Vector3(side*.46,.24,0.).slide(axis)*restraint.brace).normalized()
	var joint:=root+axis*along+pole*height
	var a:=Basis(Quaternion(upper.normalized(),(joint-root).normalized()))
	var b:=Basis(Quaternion(lower.normalized(),(joint-goal).normalized()))
	_pose.set_bone_pose(index,Transform3D(a,root-a*start))
	_pose.set_bone_pose(index+1,Transform3D(b,goal-b*wrist))
	return joint

func _legacy(delta:Vector3,dt:float) -> void:
	# Delta-v drives two damped hinges in series. Gains, limits and
	# spring rates are estimates. The seat back limits negative pitch.
	var kick:=Vector2(delta.z,delta.x).limit_length(20.)
	_body_speed+=kick*.72
	_head_speed+=kick*.89
	_body_speed-=dt*(torso*298.+_body_speed*18.)
	_head_speed-=dt*(head*181.+_head_speed*13.)
	var free:=torso+_body_speed*dt
	var next:=head+_head_speed*dt
	torso=free.clamp(Vector2(-.055,-.19),Vector2(.265,.19))
	head=next.clamp(Vector2(-.14,-.24),Vector2(.34,.24))
	for axis in 2:
		if torso[axis]!=free[axis]: _body_speed[axis]*=-.1
		if head[axis]!=next[axis]: _head_speed[axis]*=-.18

# The camera fits between the two shoulders. Use the exact same socket
# for 7.0 and 8.0 captures. The passenger stays behind the lens.
func cabin(camera:Camera3D,shell) -> void:
	var eyes:Vector3=shell.car.driver.global_position
	camera.global_position=eyes+shell.global_basis*Vector3(.568,-.109,-.345)
	camera.fov=66.
	camera.look_at(eyes+shell.global_basis*Vector3(0.,-.158,-.19),shell.global_basis.y)

func occupants() -> Array:
	var out:=[]
	for seat in [self,passenger,other]:
		if not seat or not seat.restraint: continue
		out.append({"seat":"passenger" if seat._rider else ("other" if seat==other else "driver"),
			"deployed":seat.deployed,"pretensioned":seat.restraint.pretensioned,
			"travel":seat.travel,"pressure":seat.restraint.pressure,
			"belt":seat.restraint.tension,"peak_belt":seat.max_belt,"head":seat.restraint.skull.length()})
		if seat.lateral:
			out.back().merge({"side_deployed":seat.restraint.side_deployed,
				"side_pressure":seat.restraint.side_pressure,"peak_side_load":seat.peak_side_load,
				"lateral":seat.restraint.skull.y,"peak_lateral":seat.peak_lateral,
				"brace":seat.restraint.brace,"peak_brace":seat.peak_brace})
	return out

# Settled snapshots keep the spent cartridge and maximum values but no
# transient force. Rebase both velocity samples after placing the cars.
func restore_bags(saved:Array) -> void:
	if not advanced: return
	var seats:={"driver":self,"passenger":passenger,"other":other}
	for row in saved:
		if not row is Dictionary: continue
		var seat=seats.get(row.get("seat",""))
		if not seat or not is_instance_valid(seat._pose): continue
		var state:=Restraint.new(NECK.y-HIP.y,-NECK.y)
		state.frontal=true
		state.passenger=seat._rider
		if state.passenger: state.slack=.032
		state.deployed=row.get("deployed",false)
		state.pretensioned=row.get("pretensioned",state.deployed)
		state.take_up=float(state.pretensioned)
		if state.deployed: state.age=1.
		if seat.lateral:
			state.window=-signf(seat._eyes.x)
			state.side_deployed=row.get("side_deployed",false)
			if state.side_deployed: state.side_age=6.
			seat.peak_lateral=row.get("peak_lateral",0.)
			seat.peak_side_load=row.get("peak_side_load",0.)
			seat.peak_brace=row.get("peak_brace",0.)
		seat.restraint=state
		seat.max_belt=row.get("peak_belt",0.)
		seat.travel=row.get("travel",0.)
		seat._centre=seat._car.linear_velocity
		seat._previous=seat._velocity(seat._car)
		seat.bag.visible=state.deployed
		seat._occupant(seat._car,0.)

# Approaching body in the front or side field of view. Predict the
# closest approach from actual velocities, never a known impact time.
static func _warning(shell,cars:Array) -> bool:
	if shell.brake>.52 and shell.linear_velocity.length()>7.: return true
	for car in cars:
		if car==shell: continue
		var offset:Vector3=car.global_position-shell.global_position
		if offset.dot(shell.global_basis.z)>1.6 or absf(offset.y)>1.7: continue
		var closing:Vector3=shell.linear_velocity-car.linear_velocity
		if closing.length_squared()<16.: continue
		var time:=offset.dot(closing)/closing.length_squared()
		if time<=0. or time>.72: continue
		var gap:=offset-closing*time
		if gap.length_squared()>=3.9*3.9: continue
		# An adjacent lane can be inside the detection sphere. Project
		# both half-widths and allow a 20 cm margin for near misses.
		if absf(shell.global_basis.z.dot(car.global_basis.z))>.98:
			var margin:float=(shell.car.sheet.size[1]+car.car.sheet.size[1])*.5+.20
			if absf(gap.dot(shell.global_basis.x))>margin: continue
		return true
	return false

func tick(run,dt:float) -> void:
	if dt<=0.: return
	if lateral and advanced and is_instance_valid(_pose):
		restraint.threat=_warning(run.player,run.cars)
		if passenger: passenger.restraint.threat=restraint.threat
		if other: other.restraint.threat=_warning(other._car,run.cars)
	if is_instance_valid(_pose): _occupant(run.player,dt)
	if passenger and is_instance_valid(passenger._pose): passenger._occupant(passenger._car,dt)
	if other and is_instance_valid(other._pose): other._occupant(other._car,dt)
	for walker in run.crowd:
		if sight and walker.state==Body.STANDS and run.alerted.has(walker):
			var remaining:Vector3=run.alerted[walker]-walker.who.position
			if remaining.slide(Vector3.UP).length()<.35: run.alerted.erase(walker)
		if walker.state!=Body.STANDS or run.alerted.has(walker):
			_pending.erase(walker)
			continue
		var origin:Vector3=walker.who.position
		var minimum:=1.2
		var flee:=Vector3.ZERO
		var clearance:=0.
		for car in run.cars:
			var velocity:Vector3=car.linear_velocity.slide(Vector3.UP)
			var speed:=velocity.length()
			if speed<5. or absf(car.position.y-origin.y)>2.: continue
			var offset:Vector3=(origin-car.position).slide(Vector3.UP)
			var heading:=velocity/speed
			var ahead:=heading.dot(offset)
			var time:=(ahead-2.2)/speed
			if ahead<0. or time>minimum: continue
			var side:=heading.cross(Vector3.UP)
			var gap:=side.dot(offset)
			if absf(gap)>1.45+minf(2.55,speed*.1): continue
			if sight:
				# Building shells occlude the driver. Traffic and loose glass
				# have their own layers and do not act as solid walls.
				var look:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*1.5,car.position+Vector3.UP,8)
				if not run.get_world_3d().direct_space_state.intersect_ray(look).is_empty():
					hidden+=1
					continue
			minimum=time
			clearance=absf(gap)
			flee=side*(-1. if gap<0. else 1.)
		if flee.is_zero_approx():
			_pending.erase(walker)
			continue
		if not _pending.has(walker):
			_pending[walker]=0.
			walker.pain("Hips",.30)
			run.record("startle",origin)
		_pending[walker]+=dt
		if _pending[walker]<DELAY: continue
		_pending.erase(walker)
		avoided+=1
		run.alerted[walker]=origin+flee*4.5
		if minimum<.35 and clearance<1.45:
			walker.fall((flee+Vector3.UP*.11)*99.,"Hips")
			run.record("dive",origin)
		else:
			run.record("evade",origin)
