extends SceneTree
# Two drivers, two locations. Each return starts from a different approach
# angle. The cut between shots is deliberate, not part of the transition.
const DT := 1.0 / 60.0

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
	var game = scene.game
	if not game.capture:
		quit(1)
		return
	var n := 0
	for who in ["pf", "pm"]:
		game.character = who
		game.preset(1 if who == "pf" else 4)
		game.driving = true
		game.view = 1
		game.yaw = 0.0
		game.pitch = 0.0
		game.sips = 2
		game.hour = 11 if who == "pf" else 16
		for enter in [false, true]:
			if enter:
				game.feet = game.car.transform * Vector3(-2.65, 0, 1.73)
				game.feet.y = game.road.floor_y(game.feet, game.station)
				game.facing = game.car.rotation.y - 0.55
				game.yaw = game.facing
			game.refresh()
			scene.sync_world(DT, true)
			var settled := 0
			for i in 220:
				if i == 12:
					game.press(KEY_F)
					if not game.boarding:
						push_error(game.toast)
						quit(1)
						return
				for k in 2:
					game.step(DT)
				game.refresh()
				scene.sync_world(2 * DT, false)
				await RenderingServer.frame_post_draw
				var file := args[1].path_join("%04d.jpg" % n)
				if root.get_texture().get_image().save_jpg(file, .94) != OK:
					quit(1)
					return
				n += 1
				if i >= 12 and not game.boarding:
					settled += 1
					if settled == 12: break
			if game.driving != enter or game.sips != 2 or settled != 12:
				quit(1)
				return
			print(who, " ", "enter" if enter else "exit", " frame ", n)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
