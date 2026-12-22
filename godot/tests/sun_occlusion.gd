extends SceneTree
# Measure the contribution of real shadow maps without changing exposure.
func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	var sun=scene.pacific.sun
	var camera=g.camera
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json")):
		if v.id not in ["bench","front"]: continue
		g.preset(v.preset)
		g.hour=v.hour
		g.rain=0.
		scene.pacific.clock=v.get("time",4.)
		if v.has("car"):
			g.car.position=scene.scenery.vector(v.car)
			g.car.rotation.y=v.heading
		if v.has("eye"):
			camera.global_position=scene.scenery.vector(v.eye)
			if v.has("aim"): camera.look_at(scene.scenery.vector(v.aim))
			else: camera.rotation=scene.scenery.vector(v.angle)
			camera.fov=v.fov
		scene.sync_world(.016,true)
		print(v.id," shadows=",sun.shadow_enabled," direction=",sun.global_basis.z," energy=",sun.light_energy)
		assert(sun.shadow_enabled)
		for mode in ["on","off","repeat"]:
			sun.shadow_enabled=mode!="off"
			for i in 10: await RenderingServer.frame_post_draw
			var image=root.get_texture().get_image()
			assert(image.save_png(args[1].path_join(v.id+"-"+mode+".png"))==OK)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
