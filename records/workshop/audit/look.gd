extends SceneTree
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
# Eye, aim, hour and rain.
var target: SubViewport


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	target = CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	g.flow.density = 0
	g.flow.place(g)
	g.hour = 14.0
	g.rain = float(OS.get_environment("RAIN")) if OS.get_environment("RAIN") else 0.0
	g.flow.density = 1
	g.flow.place(g)
	# s, off, up, s, off, up: eye and aim
	var looks := []
	for word in OS.get_environment("VIEWS").split(";"): looks.append(Array(word.split_floats(",")))
	if OS.get_environment("HOUR"): g.hour = float(OS.get_environment("HOUR"))
	for k in looks.size():
		var L: Array = looks[k]
		var s: float = L[0]
		var eye: Vector3 = g.road.pose(L[0], L[1], 1).origin + Vector3.UP * L[2]
		var ahead: Vector3 = g.road.pose(L[3], L[4], 1).origin + Vector3.UP * L[5]
		g.camera.fov = 58
		for pass_ in 2:
			g.camera.global_position = eye
			g.camera.look_at(ahead)
			scene.sync_world(0.016, pass_ == 0)
			for i in 60:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		var picture := target.get_texture().get_image()
		picture.resize(800, 450, Image.INTERPOLATE_LANCZOS)
		picture.save_png(out.path_join("%02d-%d.png" % [k, s]))
	print('VIEWS OK')
	quit(0)
