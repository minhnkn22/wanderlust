extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial":
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g=scene.game
	assert(g.capture)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.fov=40
	for site in [1,4]:
		g.preset(site)
		g.view=0
		g.driving=true
		g.flow.density=0
		g.flow.place(g)
		g.hour=14 if site==1 else 17
		g.rain=0 if site==1 else .6
		g.speed=0
		var side:=1 if site==1 else -1
		cam.global_position=g.car.transform*Vector3(-side*2.7,.69,-3.7)
		cam.look_at(g.car.transform*Vector3(-side*.79,.43,-1.42))
		for angle in [0.,.49,-.49]:
			g.steer=angle/.49
			g.wheel_angle=angle
			g.chassis.roll=angle*.12
			g.chassis.pitch=-absf(angle)*.04
			for i in 12:
				scene.sync_world(0.,i==0)
				await RenderingServer.frame_post_draw
			var label:="%d_%d"%[site,signi(roundi(angle*100))]
			print(label," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			if root.get_texture().get_image().save_png(args[1].path_join(label+".png"))!=OK:
				quit(1)
				return
	scene.queue_free()
	cam.queue_free()
	await process_frame
	await process_frame
	quit()
