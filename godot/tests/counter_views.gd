extends SceneTree
# Matched full-scene captures. --capture-trial isolates both native save slots.
const DT = 1.0 / 60.0
const SAMPLES = [33, 51, 68, 82, 104]

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	var report = {}
	for key in ["pf","pm"]:
		for side in [true,false]:
			g.character = key
			g.preset(2)
			for i in 205:
				g.step(DT,1.)
			g.refresh()
			scene.sync_world(DT,true)
			if g.interaction() != "order":
				quit(1)
				return
			for i in 3: g.press(KEY_E)
			var intervals = []
			for step in range(1,106):
				g.step(DT)
				g.refresh()
				if side:
					g.camera.position = g.road.shop*Vector3(17.22,1.78,1.46)
					g.camera.look_at(g.road.shop*Vector3(18.895,1.406,-.02))
					g.camera.fov = 48
				var start = Time.get_ticks_usec()
				scene.sync_world(DT,false)
				await RenderingServer.frame_post_draw
				if step > 10 and step-1 not in SAMPLES:
					intervals.append((Time.get_ticks_usec()-start)/1000.)
				if step in SAMPLES:
					var shot = "%s-%s-%03d" % [key, "side" if side else "player", step]
					if root.get_texture().get_image().save_png(args[1].path_join(shot+".png")) != OK:
						quit(1)
						return
					report[shot] = {"calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
			intervals.sort()
			print(key," side=",side," p95 sampled ms ",intervals[floori(intervals.size()*.95)]," remaining sips ",g.sips)
			if g.sips != 3 or g.cash != 4650 or g.pickup_time > 0:
				quit(1)
				return
	FileAccess.open(args[1].path_join("counter.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	quit()
