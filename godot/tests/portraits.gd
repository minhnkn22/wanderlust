extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	var game=scene.game
	assert(game.capture)
	var crowd=scene.people
	for index in [0,1,3,9]:
		var actor=crowd.crew[index]
		var node: Node3D=actor.root
		game.preset(2 if index==9 else 4)
		game.hour=14.
		var ahead:=node.global_basis.z.normalized()
		var right:=node.global_basis.x.normalized()
		game.feet=node.global_position+ahead*1.45+right*.28
		game.view=1
		if actor.spec.has("tip"): actor.chat=crowd.elapsed+4.5
		game.camera.global_position=node.global_position+ahead*1.15+Vector3.UP*1.63+right*.22
		game.camera.look_at(node.global_position+Vector3.UP*(1.5 if index in [0,3] else 1.65))
		game.camera.fov=34.
		# The light around a new place is prepared over several drawn frames.
		for i in 45:
			scene.sync_world(1./60.,i==0)
			await RenderingServer.frame_post_draw
		for j in 6: await RenderingServer.frame_post_draw
		var path:=args[1].path_join(str(index)+".png")
		assert(root.get_texture().get_image().save_png(path)==OK)
		print(node.name," ",path)
		if actor.has("face"):
			var prior: float=crowd.elapsed
			crowd.elapsed=1.03-actor.face.phase+7.1+.15*actor.face.phase
			scene.sync_world(0.,false)
			crowd.elapsed=prior
			for j in 4: await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(args[1].path_join(str(index)+"-blink.png"))==OK)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
