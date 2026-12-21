extends SceneTree
# Render the actual static sections without creating a game or opening a save.
# Time moving surf without readbacks, then sample two instants at each pose.
class Coast extends Node3D:
	var scenery = preload("res://scenery.gd").new()

const PATCHES := {
	"carbon": {"edge":Rect2i(230,200,305,230), "water":Rect2i(225,162,135,73), "sand":Rect2i(570,200,210,220)},
	"pier": {"edge":Rect2i(246,160,236,192), "water":Rect2i(500,195,224,155), "sand":Rect2i(42,153,174,192)},
}

func error_rgb(a: Image, b: Image, region: Rect2i) -> float:
	if not a or not b or a.get_size() != Vector2i(800,450) or b.get_size() != a.get_size():
		push_error("Expected a pair of 800 × 450 comparison frames")
		return 255.
	var total := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var c := a.get_pixel(x,y)
			var d := b.get_pixel(x,y)
			total += absi(c.r8-d.r8) + absi(c.g8-d.g8) + absi(c.b8-d.b8)
	return snappedf(float(total)/(3*region.get_area()),.01)

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	if args.size() != 3 or args[0] != "--capture" or not DirAccess.dir_exists_absolute(args[1]):
		push_error("Use -- --capture <existing output directory> <native reference directory>")
		quit(1)
		return
	var coast = Coast.new()
	root.add_child(coast)
	var scenery = coast.scenery
	coast.add_child(scenery)
	scenery.setup()
	var sea = preload("res://pacific.gd").new()
	coast.add_child(sea)
	sea.set_muted(true)
	sea.setup()
	for channel in sea.sound.get_children():
		if channel.playing:
			push_error("Muted test started an audio stream")
			quit(1)
			return
	var camera = Camera3D.new()
	coast.add_child(camera)
	camera.near = .035
	camera.far = 2200.
	var views = JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json"))
	var report = {}
	var passed = true
	for v in views:
		if v.id not in PATCHES: continue
		camera.global_position = scenery.vector(v.eye)
		camera.look_at(scenery.vector(v.aim))
		camera.fov = v.fov
		scenery.stream(camera.position, true)
		scenery.update_rock_light(v.hour, 0.0)
		var times = []
		var start = Time.get_ticks_usec()
		for frame in range(-12, 120):
			# update_world adds the current delta once.
			sea.clock = v.time + max(frame, 0)/60.0 - sea.get_process_delta_time()
			sea.update_world(camera, v.hour, 0.)
			await RenderingServer.frame_post_draw
			if frame >= 0: times.append((Time.get_ticks_usec()-start)/1000.)
			start = Time.get_ticks_usec()
		times.sort()
		report[v.id] = {
			"frames":times.size(), "median_ms":times[59], "p95_ms":times[113],
			"max_ms":times.back(), "tiles":scenery.loaded.size(),
			"calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		}
		var frames = []
		for offset in [0., 2.6]:
			sea.clock = v.time + offset - sea.get_process_delta_time()
			sea.update_world(camera, v.hour, 0.)
			for i in 5: await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			var filename = v.id + ("-later" if offset else "") + ".png"
			if image.save_png(args[1].path_join(filename)) != OK:
				quit(1)
				return
			image.resize(800,450,Image.INTERPOLATE_LANCZOS)
			frames.append(image)
		var ref = Image.load_from_file(args[2].path_join(v.id+".webp"))
		var patches = PATCHES[v.id]
		var metrics = report[v.id]
		for key in patches:
			metrics[key] = error_rgb(frames[0],ref,patches[key])
			passed = passed and metrics[key] < 12.
		metrics.motion = error_rgb(frames[0],frames[1],patches.edge)
		passed = passed and metrics.motion > 15. and metrics.motion < 50.
		var second = "return.webp" if v.id == "carbon" else "pier-return.webp"
		var later = Image.load_from_file(args[2].path_join(second))
		metrics.reference_motion = error_rgb(ref,later,patches.edge)
		metrics.return_edge = error_rgb(frames[1],later,patches.edge)
		passed = passed and metrics.return_edge < 12. and absf(metrics.reference_motion-metrics.motion) < 8.
		print(v.id, " ", report[v.id])
	FileAccess.open(args[1].path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if not passed:
		printerr("Shore colour or motion fell outside the reference tolerances.")
	coast.queue_free()
	await process_frame
	quit(0 if report.size() == 2 and passed else 1)
