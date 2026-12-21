extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var scenery=preload("res://scenery.gd").new()
	var g=preload("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	root.add_child(scenery)
	scenery.world=JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var body=scenery.model("vehicle")
	g.car.add_child(body)
	assert(scenery.contact_patches.size()==5)
	var paths:={}
	var count:=0
	for speed in [4.,-2.,0.,25.]:
		g.speed=speed
		for angle in [.49,-.49,0.,.028]:
			g.wheel_angle=angle
			g.steer=signf(angle)
			g.chassis.roll=angle*.12
			g.chassis.pitch=-absf(angle)*.04
			body.transform=g.chassis.body()
			scenery.animate(g,.025)
			for patch in scenery.contact_patches:
				assert((body.transform*patch.transform).is_equal_approx(Transform3D.IDENTITY))
			var wheels:=0
			for key in scenery.motion:
				var spec=scenery.world.rig[key]
				if spec.role!="wheel": continue
				wheels+=1
				var pivot:Vector3=scenery.vector(spec.pivot)
				var length:float=speed*.025
				if absf(speed)<=4.2 and angle!=0:
					var radius:float=g.route.vehicle.axle/tan(angle)
					var centre:=Vector3(-radius,0,g.route.vehicle.axle*.5)
					length*=Vector3(pivot.x,0,pivot.z).distance_to(centre)/absf(radius)
				var distance:float=paths.get(key,0.)+length
				paths[key]=distance
				for mesh in scenery.motion[key]:
					var local:Transform3D=body.transform*mesh.transform
					assert((local*pivot).distance_to(pivot)<.00001)
					var axle:=local.basis.x
					# Front axle extensions must meet on the rear axle line.
					if pivot.z<0 and angle!=0:
						var centre:float=pivot.x+g.route.vehicle.axle*axle.x/axle.z
						assert(absf(centre+g.route.vehicle.axle/tan(angle))<.001)
					else: assert(axle.is_equal_approx(Vector3.RIGHT))
					assert(absf(local.basis.y.y-cos(distance/spec.radius))<.00001)
					assert(absf(local.basis.z.y-sin(distance/spec.radius))<.00001)
					count+=1
			assert(wheels==4)
	print("Wheel transforms ",count,". Both locks, straight, shallow, forward, reverse, stopped and five suspension-independent patches passed")
	# Simulate residual assist yaw on abrupt stops. Both front wheels must
	# remain at their own lock, without crossing the turn-centre singularity.
	g.speed=0
	for side in [-1.,1.]:
		var locked:={}
		for angle in [g.route.vehicle.turn,1.28,1.55]:
			g.wheel_angle=side*angle
			scenery.animate(g,.025)
			for key in scenery.motion:
				var spec=scenery.world.rig[key]
				if spec.role!="wheel" or spec.pivot[2]>=0: continue
				var axle:Vector3=(body.transform*scenery.motion[key][0].transform).basis.x
				if not locked.has(key): locked[key]=axle
				assert(axle.z*side<0 and axle.is_equal_approx(locked[key]))
		assert(locked.size()==2)
	print("Assisted stop lock held in both directions")
	# A moving manual turn must yaw toward the rendered tread on both sides.
	for side in [-1.,1.]:
		g.preset(3)
		g.flow.density=0
		g.flow.place(g)
		for i in 75: g.advance(1./60.,1.)
		var start:float=g.car.rotation.y
		for i in 15:
			g.advance(1./60.,0.,side)
			body.transform=g.chassis.body()
			scenery.animate(g,1./60.)
			var yaw:=angle_difference(start,g.car.rotation.y)
			assert(absf(yaw)>.00001)
			for key in scenery.motion:
				var spec=scenery.world.rig[key]
				if spec.role!="wheel" or spec.pivot[2]>=0: continue
				var axle:Vector3=(body.transform*scenery.motion[key][0].transform).basis.x
				assert(axle.z*yaw<0)
		print("Manual turn input ",side," yaw ",angle_difference(start,g.car.rotation.y))
	g.free()
	scenery.free()
	quit()
