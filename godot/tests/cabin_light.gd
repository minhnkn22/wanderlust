extends SceneTree
# Compare interior fill levels against a fixed night camera without changing time.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	var views = JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json"))
	for v in views:
		if v.id != "15444-21-normal-driver": continue
		g.preset(v.preset)
		g.hour = v.hour
		g.car.position = scene.scenery.vector(v.car)
		g.car.rotation.y = v.heading
		g.camera.global_position = scene.scenery.vector(v.eye)
		g.camera.rotation = scene.scenery.vector(v.angle)
		g.camera.fov = v.fov
		scene.sync_world(0.016, true)
		var lamp = scene.vehicle_lights.bounce
		lamp.light_color = Color("ffcfaa")
		lamp.omni_attenuation = 1.0
		lamp.omni_range = 3.2
		lamp.light_cull_mask = 2
		for level in [0.09, 0.25, 0.5, 1.0, 2.0, 4.0]:
			lamp.light_energy = level
			for i in 5: await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if shot.save_png(args[1].path_join("bounce-%03d.png" % roundi(level*100))) != OK:
				quit(1)
				return
		scene.queue_free()
		await process_frame
		await process_frame
		quit()
		return
	quit(1)
