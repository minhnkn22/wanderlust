extends SceneTree
# Compare only the map layer, with identical geometry, time and illumination.
class Site extends Node3D:
	var scenery = preload("res://scenery.gd").new()

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var site:=Site.new()
	root.add_child(site)
	var scene=site.scenery
	site.add_child(scene)
	scene.setup()
	var sea=load("res://pacific.gd").new()
	site.add_child(sea)
	sea.set_muted(true)
	sea.setup()
	var camera:=Camera3D.new()
	site.add_child(camera)
	camera.far=2200.
	camera.fov=58.
	var road=load("res://road.gd").new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var original: Vector2=scene.terrain.get_shader_parameter("surveyStrength")
	assert(original.y>0.)
	var poses=JSON.parse_string(FileAccess.get_file_as_string(args[1].path_join("poses.json")))
	for pose in poses:
		var t: Transform3D=road.frame(pose.station)
		camera.global_position=t*scene.vector(pose.eye)
		camera.look_at(t*scene.vector(pose.aim))
		scene.stream(camera.position,true)
		sea.clock=4.-sea.get_process_delta_time()
		sea.update_world(camera,pose.hour,0.)
		for enabled in [false,true]:
			scene.terrain.set_shader_parameter("surveyStrength",original if enabled else Vector2.ZERO)
			for i in 6: await RenderingServer.frame_post_draw
			var suffix: String="-survey.png" if enabled else "-plain.png"
			var frame:=root.get_texture().get_image()
			if frame.save_png(args[1].path_join(pose.id+suffix))!=OK:
				quit(1)
				return
			print(pose.id,suffix," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	site.queue_free()
	await process_frame
	await process_frame
	quit()
