extends SceneTree
# A controlled morning walk followed by two staged evening views.
func _initialize(): run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	g.preset(6)
	var h=g.road.home
	for i in 540:
		var cut:bool=i in [0,120,240,390,465]
		if i<120:
			g.hour=8.
			g.camera.global_position=h.frame*Vector3(1.55,1.49,-3.55+i*.004)
			g.camera.look_at(h.frame*Vector3(3.55-i*.009,1.12,.22))
		elif i<240:
			g.camera.global_position=h.frame*Vector3(.25,1.59,.95)
			g.camera.look_at(h.frame*Vector3(-3.75+1.7*smoothstep(120.,239.,i),1.2,3.51))
		elif i<390:
			if cut:
				g.feet=h.frame*Vector3(0,0,3.25)
				g.foot_s=g.road.project(g.feet)
				g.yaw=h.angle
			for j in 2:g.walk(1./60.,1.,0.,false)
			g.camera.global_position=g.feet+Vector3.UP*1.6
			g.camera.look_at(h.frame*Vector3(-2.3+2.5*smoothstep(240.,389.,i),.86,-4.65))
		elif i<465:
			g.hour=17.65
			g.camera.global_position=h.frame*Vector3(-3,1.37,-5.43)
			g.camera.look_at(h.frame*Vector3(1.-2.*smoothstep(390.,464.,i),1.1,-10.))
		else:
			h.lit=true
			g.hour=18.46
			g.camera.global_position=h.frame*Vector3(-5.+.021*(i-465),1.7,-13.)
			g.camera.look_at(h.frame*Vector3(.0,1.5,-3.))
		g.camera.fov=65
		scene.pacific.clock=6.+i/30.-scene.pacific.get_process_delta_time()
		scene.sync_world(1./30.,cut)
		scene.people.player.root.visible=false
		for draw in (5 if cut else 1):await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(args[1].path_join("%04d.jpg"%i),.96)!=OK:
			quit(1)
			return
	print("540 studio frames, terrace approach ",g.feet*h.frame)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
