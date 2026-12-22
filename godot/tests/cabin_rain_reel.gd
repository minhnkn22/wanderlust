extends SceneTree
# Fixed-step camera demonstration. Use a new frame directory and Dummy audio.
const DT := 1.0 / 60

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
	scene.pacific.set_muted(true)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	for i in 360:
		if i in [0, 180, 240]:
			g.preset(1 if i == 0 else 4)
			g.driving = true
			g.view = 1
			g.hour = 21 if i == 240 else 11
			g.press(KEY_V)
			for j in 36: g.step(DT)
		if i in [30, 83]: g.press(KEY_J)
		for j in 2: g.step(DT)
		if i < 180:
			var rise := smoothstep(120.0, 165.0, float(i))
			g.yaw = lerpf(1.52, 0.0, rise)
			g.pitch = lerpf(0.08, 1.25, rise)
		elif i < 240:
			g.yaw = PI
			g.pitch = 0.15
		else:
			g.yaw = lerpf(-1.52, 0.0, smoothstep(269.0, 321.0, float(i)))
			g.pitch = 0.08
		g.refresh()
		var cut := i in [0, 180, 240]
		scene.sync_world(2 * DT, cut)
		for draw in (5 if cut else 1): await RenderingServer.frame_post_draw
		if (i == 60 and g.aperture != 1) or (i == 115 and g.aperture != 0):
			quit(1)
			return
		var image := root.get_texture().get_image()
		if image.save_jpg(args[1].path_join("%04d.jpg" % i), 0.96) != OK:
			quit(1)
			return
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
