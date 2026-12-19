extends SceneTree
# Same approach as boarding_reel.gd, without loading a player's save.
const DT = 1.0 / 60

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	var g = scene.game
	assert(g.capture)
	var n := 0
	for who in ["pf","pm"]:
		g.character = who
		g.preset(1 if who=="pf" else 4)
		g.driving = true
		g.view = 0
		g.yaw = 0.
		g.pitch = 0.
		g.hour = 11
		g.sips = 2
		for i in 216:
			match i:
				15: g.press(KEY_J)
				46: g.press(KEY_K)
				86: g.press(KEY_L,true)
				137: g.press(KEY_J)
			for k in 2: g.step(DT)
			# Inspect from the exterior camera, with the normal pose visible.
			g.view = 0
			g.refresh()
			g.camera.position = g.car.transform * Vector3(-2.63,1.6,-0.95)
			g.camera.look_at(g.car.transform * Vector3(-0.75,1.2,-0.02))
			g.camera.fov = 31
			scene.sync_world(2*DT,i==0)
			await RenderingServer.frame_post_draw
			if i in [43,83,134,215]:
				print(who," frame ",i," glass ",g.aperture," reach ",g.reach)
				if g.aperture != (0. if i==215 else 1.) or g.reach != {43:0.,83:1.,134:2.,215:0.}[i]:
					quit(1)
					return
			var path = args[1].path_join("%04d.jpg" % n)
			if root.get_texture().get_image().save_jpg(path,.94)!=OK:
				quit(1)
				return
			n+=1
		assert(g.sips == 2)
	quit()
