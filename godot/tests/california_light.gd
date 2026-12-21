extends SceneTree
# Keep waves and vegetation at real speed while advancing solar time.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var poses := {}
	for v in JSON.parse_string(FileAccess.get_file_as_string(args[2])):
		poses[v.id]=v
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	var index:=0
	for shot in [["dawn",6.12,7.13,150],["front",16.93,17.69,120],["gold",17.39,18.57,270]]:
		var v=poses[shot[0]]
		g.preset(v.preset)
		if v.has("car"):
			g.car.position=scene.scenery.vector(v.car)
			g.car.rotation.y=v.heading
		var start: Vector3=scene.scenery.vector(v.eye)
		var target: Vector3=scene.scenery.vector(v.aim)
		for i in shot[3]:
			var fraction: float=float(i)/(shot[3]-1.)
			g.hour=lerpf(shot[1],shot[2],fraction)
			g.camera.global_position=start.lerp(target,.045*fraction)
			g.camera.look_at(target)
			g.camera.fov=v.fov
			scene.pacific.clock=4.+index/30.-scene.pacific.get_process_delta_time()
			scene.sync_world(1./30.,i==0)
			for draw in (6 if i==0 else 1): await RenderingServer.frame_post_draw
			var frame:=root.get_texture().get_image()
			if frame.save_jpg(args[1].path_join("%04d.jpg"%index),.96)!=OK:
				quit(1)
				return
			index+=1
		print(shot[0]," through ",index)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if index==540 else 1)
