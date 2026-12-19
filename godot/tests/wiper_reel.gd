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
	g.preset(1)
	g.press(KEY_G)
	for i in 300:
		match i:
			30:
				g.press(KEY_V)
				g.press(KEY_SLASH) # Off
			78: g.press(KEY_SLASH) # I
			162:
				g.press(KEY_SLASH)
				g.press(KEY_SLASH) # III
			218: g.press(KEY_SLASH) # IV
			253:
				g.press(KEY_SLASH) # Auto
				g.press(KEY_V)
		for k in 2: g.step(DT)
		g.refresh()
		scene.sync_world(2*DT,i==0)
		await RenderingServer.frame_post_draw
		var path = args[1].path_join("%04d.jpg" % i)
		if root.get_texture().get_image().save_jpg(path,.96)!=OK:
			quit(1)
			return
	print("End speed ",g.speed," angle ",g.wipers.angle)
	quit(0 if g.speed>0 and g.wipers.angle==g.Wipers.PARK else 1)
