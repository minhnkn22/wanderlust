extends SceneTree
# Same time, lighting and car-relative eye for each direction and edition.
# Run against a disposable generated project with -- --capture-trial <dir>.
const DT := 1.0 / 60
const EVERY := 14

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
	var g = scene.game
	assert(g.capture)
	var report := {}
	for key in ["pf","pm"]:
		g.character = key
		g.preset(1 if key == "pf" else 4)
		g.driving = true
		g.view = 1
		g.hour = 11
		g.sips = 2
		g.refresh()
		scene.sync_world(DT,true)
		for direction in ["out","in"]:
			if direction == "in":
				g.feet = g.car.transform * Vector3(-2.65,0,1.73)
				g.feet.y = g.road.floor_y(g.feet,g.station)
				g.facing = g.car.rotation.y - 0.55
				g.yaw = g.facing
				g.refresh()
				scene.sync_world(DT,true)
			g.press(KEY_F)
			if g.driving != (direction == "in"):
				push_error(g.toast)
				quit(1)
				return
			var start := 0
			if direction == "in" and g.get("boarding"):
				start = roundi((g.boarding.span + g.Boarding.ALIGN)/DT)
			var last := roundi((g.boarding.clip.duration + (0.0 if direction == "in" else g.Boarding.ALIGN))/DT) + 1
			for i in range(-start,last+1):
				if i > -start: g.step(DT)
				g.refresh()
				scene.scenery.animate(g,DT if i > -start else 0)
				scene.people.update_people(g,DT if i > -start else 0)
				if (i < 0 or i % EVERY) and i != last and i != -start and i != -55:
					continue
				for view in ["play","side"]:
					if view == "side":
						g.camera.position = g.car.transform * Vector3(-4.3,1.62,2.5)
						g.camera.look_at(g.car.transform * Vector3(-1,0.92,0))
						g.camera.fov = 34
					scene.pacific.clock = 4
					scene.sync_world(0,true)
					for j in 2: await RenderingServer.frame_post_draw
					var shot := "%s-%s-%s-%03d" % [key,direction,view,i]
					if root.get_texture().get_image().save_png(args[1].path_join(shot+".png")) != OK:
						quit(1)
						return
					report[shot] = {"camera":str(g.camera.transform),"calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
				g.refresh()
			print(key," ",direction, " start ", start, " sips ",g.sips)
	FileAccess.open(args[1].path_join("boarding.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	quit()
