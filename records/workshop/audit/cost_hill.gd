extends SceneTree
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const VIEWS := {"driving, first": [15140, 3.65, 1.45, 1], "driving, dense": [15950, 7.3, 1.45, 1], "inn, from the pavement": [16160, -14.3, 1.7, 2], "highest": [16720, -14.3, 1.7, 2], "stepped flats": [17080, -14.3, 1.7, 2], "from above": [16500, 3.0, 9.0, 1]}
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
	for view in VIEWS:
		var row: Array = VIEWS[view]
		g.hour = 13.0
		g.rain = 0.0
		var eye: Vector3 = g.road.pose(row[0], row[1], 1).origin + Vector3.UP * row[2]
		var aim: Vector3 = g.road.pose(row[0] + 14.0, 12.0, 1).origin + Vector3.UP * 4.0 if row[3] == 2 else g.road.pose(row[0] + 40.0 * row[3], row[1] * (0.7 if row[2] < 1.6 else 0.6), 1).origin + Vector3.UP * 1.2
		for pass_ in 3:
			for k in 12: scene.kerbside.sync(eye)
			g.camera.global_position = eye
			g.camera.look_at(aim)
			g.camera.fov = 55
			scene.sync_world(0.016, pass_ == 0)
			for i in 60:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
		var rid := target.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var sums := {true: [], false: []}
		var steps := []
		for turn in 4:
			for on in [true]:
				for i in 14:
					scene.scenery.environment_sync(g.camera, scene.pacific.rig, false)
					var t := Time.get_ticks_usec()
					scene.kerbside.sync(eye + Vector3(i, 0, 0))
					if i > 3: steps.append((Time.get_ticks_usec() - t) / 1000.0)
					t = Time.get_ticks_usec()
					await CaptureLab.draw(self)
					target.get_texture().get_image()
					if i > 5: sums[on].append([(Time.get_ticks_usec() - t) / 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(rid)])
		var mid := func(list: Array, k: int) -> float:
			var v := list.map(func(x): return x[k])
			v.sort()
			return v[v.size() / 2]
		steps.sort()
		print("%s  whole frame %.2f ms, cpu %.2f ms, draws %d, triangles %d" % [view, mid.call(sums[true], 0), mid.call(sums[true], 1), RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	print('textures %.0f MB, buffers %.0f MB' % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	print('COST OK')
	quit(0)
