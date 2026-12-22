extends SceneTree
# Hold the simulation still. Keep regular rendering, mirrors and the real display clock.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	for index in [1, 4]:
		g.preset(index)
		g.driving = true
		g.view = 1
		g.yaw = 0
		g.pitch = 0
		g.hour = 11.0 if index == 1 else 22.0
		if index == 4: g.press(KEY_V)
		g.refresh()
		scene.sync_world(0, true)
		var site := "shop" if index == 1 else "pier-night-rain"
		for reverse in [false, true, false]:
			if (g.gear == "R") != reverse: g.press(KEY_X)
			g.refresh()
			for i in 45: await RenderingServer.frame_post_draw
			var samples := []
			var last := Time.get_ticks_usec()
			for i in 240:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				samples.append((now-last)/1000.)
				last = now
			samples.sort()
			var live: bool = scene.panel.parking != null and scene.panel.parking.visible
			if live != reverse or not scene.cabin.visible or (index == 4 and g.rain <= 0):
				push_error("Unexpected display state")
				quit(1)
				return
			print(site, " gear=", g.gear, " frames=240 median_ms=", samples[119], " p95_ms=", samples[227], " max_ms=", samples.back())
			if reverse:
				var panel: Image = scene.panel.get_viewport().get_texture().get_image()
				if panel.save_jpg(args[1].path_join(site+"-reverse.jpg"), .95) != OK:
					quit(1)
					return
	quit()
