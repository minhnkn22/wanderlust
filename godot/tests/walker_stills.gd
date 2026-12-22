extends SceneTree
# Walker stills: --spots "s,x,dir,name[,facing_offset[,pitch]];..." --out DIR [--hour H] [--preset N] [--pitch P]
func _initialize():
	run.call_deferred()

func arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	return args[args.find(name)+1] if args.has(name) else fallback

func run():
	var out := arg("--out","")
	DirAccess.make_dir_recursive_absolute(out)
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var game=scene.game
	game.autosave=false
	game.set_process_unhandled_input(false)
	game.set_process(false)
	game.capture=false
	game.hud.hidden=arg("--hud","1")=="0"
	var preset := int(arg("--preset","3"))
	for item in arg("--spots","").split(";"):
		var f := item.split(",")
		var s := float(f[0])
		var x := float(f[1])
		var dir := int(f[2])
		game.preset(preset)
		game.driving=false
		game.view=0
		game.hour=float(arg("--hour","8.22"))
		var t: Transform3D = game.road.pose(s,x,dir)
		if preset == 3:
			game.car.transform = game.road.pose(s-30.*dir,4.37*dir,dir)
			game.station = s-30.*dir
		game.feet=t.origin
		game.foot_s=s
		game.feet.y=game.road.floor_y(game.feet,game.foot_s)
		game.yaw=t.basis.get_euler().y + (float(f[4]) if f.size()>4 else 0.)
		game.facing=game.yaw+(PI/2*dir if f.size()<=4 else 0.)
		game.pitch=float(f[5]) if f.size()>5 else float(arg("--pitch","-.134"))
		if "foot" in game: game.foot.reset()
		game.flow.reset(game)
		game.refresh()
		scene.sync_world(.016,true)
		for i in 14:
			scene.sync_world(.016,false)
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(f[3]+".png"))
		print(item," feet=",game.feet," eye=",game.camera.global_position)
	quit()
