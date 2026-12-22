extends SceneTree
# Controlled portrait camera. Keep the ordinary manual animation clock.
func _initialize():
	run.call_deferred()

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
	var crowd=scene.people
	var frame:=0
	for index in [0,1,9,3]:
		var actor=crowd.crew[index]
		var node: Node3D=actor.root
		g.preset(2 if index==9 else 4)
		g.hour=16.6 if index==3 else 14.
		var ahead:=node.global_basis.z.normalized()
		var right:=node.global_basis.x.normalized()
		var center:=node.global_position
		g.view=1
		actor.wait=0.
		for i in 120:
			var t:=float(i)/119.
			var side:=lerpf(-.34,.35,smoothstep(.12,.91,t))
			g.feet=center+ahead*1.55+right*side
			if i==7 and actor.spec.has("tip"):
				actor.chat=crowd.elapsed+4.5
			g.camera.global_position=center+ahead*1.37+Vector3.UP*1.64+right*side
			g.camera.look_at(center+Vector3.UP*(1.49 if index in [0,3] else 1.62))
			g.camera.fov=36.
			scene.sync_world(1./30.,i==0)
			for j in (5 if i==0 else 1): await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(args[1].path_join("%04d.jpg"%frame),.96)!=OK:
				quit(1)
				return
			frame+=1
		print(node.name," through ",frame)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if frame==480 else 1)
