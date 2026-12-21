extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	quit(1)
	var g=load("res://game.gd").new()
	root.add_child(g)
	g.capture=true
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var people=load("res://people.gd").new()
	root.add_child(people)
	people.setup(g)
	var phases:={}
	var worst:=0.
	for actor in people.crew:
		var node: Node3D=actor.root
		var face=actor.face
		phases[face.phase]=true
		var rig: Skeleton3D=face.rig
		var ids: Dictionary=face.ids
		var target:=node.global_position+node.global_basis.z.normalized()*1.65+node.global_basis.x.normalized()*.25+Vector3.UP*1.62
		for i in 65:
			people._play(actor,"Idle",1./60.)
			face.sample(node,i/60.,1./60.,true,target,true,true)
		assert(face.attention>.99)
		for eye in [ids.LEye,ids.REye]:
			var t:=rig.global_transform*rig.get_bone_global_pose(eye)
			var error:=rad_to_deg(t.basis.x.angle_to(t.origin.direction_to(target)))
			worst=maxf(worst,error)
			assert(error<2.,str(node.name," ",error))
		var head:=rig.get_bone_pose_rotation(ids.Head)
		for i in 100:
			people._play(actor,"Idle",0.)
			face.sample(node,1.,0.,true,target,true,true)
		assert(head.angle_to(rig.get_bone_pose_rotation(ids.Head))<.01,str(node.name," head drift"))
		var blink:float=1.03-face.phase+7.1+.15*face.phase
		face.sample(node,blink,0.,true,target,false,false)
		assert(face.closure>.999)
		for lid in [ids.LEyeBlinkTop,ids.REyeBlinkTop]:
			assert(rig.get_bone_pose_position(lid).x<rig.get_bone_rest(lid).origin.x-.013)
		face.sample(node,blink,.016,false,target,false,false)
		for id in ids.values():
			assert(rig.get_bone_pose_position(id).is_equal_approx(rig.get_bone_rest(id).origin))
	assert(phases.size()==people.crew.size())
	print("Crew ",phases.size()," blink, gaze, head drift, reset passed. Largest eye error degrees ",worst)
	people.free()
	g.free()
	quit(0)
