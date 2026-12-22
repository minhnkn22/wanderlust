extends SceneTree
# Matched time samples and optional fixed-step film. Never load player data.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g=scene.game
	assert(g.capture)
	scene.capture=true
	scene.pacific.set_muted(true)
	var film:=args.has("--film")
	var output:=0
	for id in ["brush","palm","carbon","pier"]:
		var sand: bool=id=="carbon" or id=="pier"
		g.preset(2 if id!="pier" else 4)
		g.hour=16.8 if id!="pier" else 14.
		var t: Transform3D=g.road.pose(15360 if id=="carbon" else 17830,-36)
		if sand:
			g.feet=t.origin
			g.foot_s=g.road.project(g.feet)
			g.feet.y=g.road.floor_y(g.feet,g.foot_s)
			g.yaw=t.basis.get_euler().y
			g.facing=g.yaw
			g.refresh()
		for i in (120 if film else 3):
			var tick: int=i if film else [0,60,119][i]
			if sand:
				for j in (2 if film else [2,120,118][i]):
					g.walk(1./60.,1.,0.,false)
					scene.tracks.update(g,scene.scenery.terrain,1./60.)
				g.refresh()
				var closer:=smoothstep(0.,1.,tick/119.) if film else 1.
				g.camera.global_position=g.feet+t.basis*Vector3(-1.45,1.64,lerpf(4.2,2.95,closer))
				g.camera.look_at(g.feet+t.basis*Vector3(0,lerpf(.75,.08,closer),1.65))
			elif id=="brush":
				g.camera.global_position=Vector3(-204,1.12,-171)
				g.camera.look_at(Vector3(-198,.84,-167))
			else:
				g.camera.global_position=Vector3(-202.5674,2.91,-189.8139)
				g.camera.look_at(Vector3(-229,10,-177))
			g.camera.fov=59.
			scene.pacific.clock=5.+tick/30.-scene.pacific.get_process_delta_time()
			scene.sync_world(1./30.,i==0)
			for draw in (5 if i==0 else 1): await RenderingServer.frame_post_draw
			var frame:=root.get_texture().get_image()
			var result:=frame.save_jpg(args[1].path_join("%04d.jpg"%output),.96) if film else frame.save_png(args[1].path_join("%s-%d.png"%[id,i]))
			if result!=OK:
				quit(1)
				return
			output+=1
			if sand and i==2 and not film:
				scene.scenery.terrain.set_shader_parameter("step_count",0)
				for j in 3: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(args[1].path_join(id+"-off.png"))
				scene.scenery.terrain.set_shader_parameter("step_count",scene.tracks.count)
		print(id," steps ",scene.tracks.count," feet ",g.feet," materials ",scene.scenery.wind_materials.size())
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
