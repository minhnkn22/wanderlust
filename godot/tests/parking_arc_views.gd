extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial":
		quit(1)
		return
	var stage: Viewport=root
	var lab
	if args.has("--offscreen"):
		lab=load("res://addons/anka_world/lab/capture.gd")
		stage=lab.attach(root)
	var scene=load("res://main.tscn").instantiate()
	stage.add_child(scene)
	var g=scene.game
	assert(g.capture)
	var cam:=Camera3D.new()
	stage.add_child(cam)
	cam.current=true
	cam.fov=53
	for site in [1,4]:
		g.preset(site)
		g.view=0
		g.driving=true
		g.flow.density=0
		g.flow.place(g)
		g.hour=14 if site==1 else 17
		var dir:=1. if site==1 else -1.
		var start:Transform3D=g.car.transform
		g.heading=g.car.rotation.y
		g.speed=dir*2.4
		g.steer=dir
		cam.global_position=start*Vector3(-6.9,3.3,-dir*4.1)
		cam.look_at(start*Vector3(-.7,.62,-dir*1.5),Vector3.UP)
		for i in 71:
			if i>=11: g.drive(1./60.,dir*.24,dir,false,100.)
			scene.sync_world(1./60.,i==0)
			if scene.scenery.has_method("environment_settling") and i==0:
				for j in 90:
					scene.scenery.environment_sync(cam,scene.pacific.rig)
					if not scene.scenery.environment_settling(): break
					if lab: await lab.draw(self)
					else: await RenderingServer.frame_post_draw
			if lab: await lab.draw(self)
			else: await RenderingServer.frame_post_draw
			if i in [10,40,70]:
				var label:="%d_%d"%[site,i]
				print(label," car ",g.car.position*start," speed ",g.speed)
				if stage.get_texture().get_image().save_png(args[1].path_join(label+".png"))!=OK:
					quit(1)
					return
		if site==4 and not g.road.posts.is_empty():
			assert(g.speed==0 and g.car.position.distance_to(start.origin)>1.)
			assert(not g.road.hits_post(g.car.transform))
		else:
			assert(absf(g.speed)>1.)
	scene.queue_free()
	cam.queue_free()
	await process_frame
	await process_frame
	quit()
