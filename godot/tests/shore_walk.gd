extends SceneTree
# Two actual controller walks and an identical-camera, zero-print control.
const Capture = preload("res://addons/anka_world/lab/capture.gd")
func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var stage:=Capture.attach(root)
	var scene=load("res://main.tscn").instantiate()
	stage.add_child(scene)
	scene.set_process(false)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	for v in [["carbon",15360.,"pf"],["pier",17830.,"pm"]]:
		g.preset(2)
		g.character=v[2]
		g.hour=14.
		g.freeze_clock=true
		var t:Transform3D=g.road.pose(v[1],-36.)
		g.feet=t.origin
		g.foot_s=v[1]
		g.feet.y=g.road.floor_y(g.feet,g.foot_s)
		g.facing=t.basis.get_euler().y
		g.yaw=g.facing
		g.refresh()
		scene.sync_world(0.,true)
		for i in 100:
			await Capture.draw(self)
			scene.scenery.environment_sync(g.camera,scene.pacific.rig)
			if not scene.scenery.environment_settling(): break
		assert(not scene.scenery.environment_settling())
		for i in 120:
			g.advance(1./30.,1.)
			g.camera.global_position=g.feet+t.basis*Vector3(-1.45,1.64,2.95)
			g.camera.look_at(g.feet+t.basis*Vector3(0,.08,1.65))
			scene.sync_world(1./30.,false)
			await Capture.draw(self)
		assert(scene.tracks.count>=6)
		for suffix in ["on","off","repeat"]:
			scene.scenery.terrain.set_shader_parameter("step_count",0 if suffix=="off" else scene.tracks.count)
			for i in 3: await Capture.draw(self)
			var path:=args[1].path_join(v[0]+"-"+suffix+".png")
			if stage.get_texture().get_image().save_png(path)!=OK:
				quit(1)
				return
		print(v[0]," ",v[2]," marks ",scene.tracks.count)
	stage.queue_free()
	await process_frame
	await process_frame
	print("Shore walk passed")
	quit()
