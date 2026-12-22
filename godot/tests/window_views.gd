extends SceneTree
# One deterministic Metal pass. Match the car-relative camera, light and
# steering across all five poses. Also record the actual lean-out camera.
const DT := 1.0 / 60
var report := {}
var scene
var g
var out: String


func _initialize():
	run.call_deferred()


func shot(label: String, view: String):
	g.view = 0 if view == "door" else 1
	g.hour = 11
	g.yaw = 1.22 if view == "seat" else 0.0
	g.pitch = -0.23 if view == "seat" else 0.0
	g.refresh()
	if view == "door":
		g.camera.position = g.car.transform * Vector3(-2.63, 1.6, -0.95)
		g.camera.look_at(g.car.transform * Vector3(-0.75, 1.2, -0.02))
		g.camera.fov = 31
	scene.pacific.clock = 4
	scene.sync_world(0, true)
	assert(scene.pacific.sound.aperture == g.aperture)
	for i in 3: await RenderingServer.frame_post_draw
	var id: String = g.character + "-" + view + "-" + label
	var frame := root.get_texture().get_image()
	if frame.save_jpg(out.path_join(id + ".jpg"), 0.94) != OK:
		quit(1)
		return
	report[id] = {
		"camera": str(g.camera.transform), "fov": g.camera.fov,
		"aperture": g.aperture, "reach": g.reach,
		"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
	}
	print(id, " ", report[id])


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	out = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	g = scene.game
	assert(g.capture)
	for key in ["pf", "pm"]:
		g.character = key
		g.preset(1 if key == "pf" else 4)
		g.driving = true
		g.sips = 2
		for label in ["up", "half", "down", "sill", "lean"]:
			match label:
				"half": g.press(KEY_J)
				"sill": g.press(KEY_K)
				"lean": g.press(KEY_L, true)
			for i in {"up": 0, "half": 19, "down": 20, "sill": 36, "lean": 36}[label]:
				g.step(DT)
			await shot(label, "door")
			await shot(label, "seat")
		await shot("lean", "play")
	FileAccess.open(out.path_join("window.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit()
