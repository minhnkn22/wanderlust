extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=preload("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var people=preload("res://people.gd").new()
	root.add_child(people)
	people.setup(g)
	var mat=ShaderMaterial.new()
	var total:=0
	for who in ["pf","pm"]:
		people.select_avatar(who)
		var rig:Skeleton3D=people.player.face.rig
		for station in [15360.,17830.]:
			for fast in [false,true]:
				for hz in [30,60]:
					g.preset(2)
					var frame:Transform3D=g.road.pose(station,-36.)
					g.feet=frame.origin
					g.foot_s=station
					g.feet.y=g.road.floor_y(g.feet,station)
					g.yaw=frame.basis.get_euler().y
					g.facing=g.yaw
					var history=preload("res://sand_tracks.gd").new()
					var last_side:=0.
					for i in hz*4:
						var dt:float=1./hz
						g.advance(dt,1.,0.,fast)
						people.update_people(g,dt)
						var n:int=history.next
						history.update(g,mat,dt,people)
						if n==history.next: continue
						var mark:Vector4=history.marks[n]
						var side:=signf(mark.w)
						assert(side!=last_side)
						last_side=side
						var shoe:="Bip01_L_" if side<0 else "Bip01_R_"
						var heel:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(shoe+"Foot")).origin)
						var toe:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(shoe+"Toe0")).origin)
						var centre:=Vector3(mark.x,g.feet.y,mark.y)
						var nearest:=Geometry3D.get_closest_point_to_segment(centre,heel,toe)
						assert(centre.distance_to(nearest)<.09)
						assert(Vector2(mark.x,mark.y).distance_to(Vector2(heel.x,heel.z))<.12)
						total+=1
					var expected:float=g.feet.distance_to(frame.origin+Vector3.UP*g.feet.y)*2./float(people.player.info.stride["Run" if fast else "Walk"])
					print(who," ",station," run=",fast," hz=",hz," prints=",history.count," expected=",snappedf(expected,.1))
					assert(absf(history.count-expected)<2.)
	people.free()
	g.free()
	print("Shoe contacts passed ",total)
	quit()
