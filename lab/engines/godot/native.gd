extends "res://block.gd"
const Driver = preload("res://driver.gd")
var suite
var motion
var hud = Control.new()
var quality = false
var height = 720
var extras = 24
var stage = -1
var started = 0
var last = 0
var frames = []
var report = {}
var status = ""
var elapsed = 0.
var last_path = ""
var intro = true
var show_hud = true
var loaded = false
var timing = false
var opened = 0
# A repeat at the end separates sustained performance from a cold start.
const SWEEP = [
	[720, 24, false],
	[720, 24, true],
	[1080, 24, true],
	[1080, 48, true],
	[1440, 48, true],
	[720, 24, false]
]
var sweep = -1
var passes = []
var waiting = false


func _ready():
	super()
	add_child(hud)
	hud.draw.connect(draw_hud)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	set_height(720)
	configure(false)
	status = "Loading Bush Street…"
	opened = Time.get_ticks_usec()
	load_assets.call_deferred()


func load_assets():
	suite = JSON.parse_string(FileAccess.get_file_as_string("res://fixture/course.json"))
	if suite == null or suite.version != 2:
		status = "Missing course. Build the native fixture first."
		return
	lights = suite.lights
	motion = Driver.new(suite.layout)
	if not import_scene(
		bytes("street"), bytes("vehicle"), bytes("walker"), bytes("guest"), bytes("local")
	):
		status = "Scene import failed"
		return
	apply_pose(motion.frame())
	loaded = true
	status = ""
	opened = (Time.get_ticks_usec() - opened) / 1e6
	print("Engine Lab ready ", suite.hash, " ", RenderingServer.get_current_rendering_method())
	if "--run" in OS.get_cmdline_user_args():
		begin()


func bytes(id):
	return FileAccess.get_file_as_bytes("res://fixture/" + id + ".bin")


func set_height(h):
	height = h
	var window = get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = Vector2i(h * 16 / 9, h)
	hud.scale = Vector2.ONE * (height / 720.)


func configure(high):
	quality = high
	env.ssao_enabled = high
	env.ssao_radius = 1.35
	env.ssao_intensity = 2.
	env.ssil_enabled = high
	env.ssil_intensity = .65
	env.ssr_enabled = high
	env.glow_enabled = high
	env.glow_bloom = .045
	env.glow_intensity = .5
	env.fog_enabled = high
	env.fog_density = .003
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if high else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.14 if high else 1.
	sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		if high
		else DirectionalLight3D.SHADOW_ORTHOGONAL
	)
	sun.directional_shadow_max_distance = 100 if high else 52
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	get_viewport().msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X


func profile():
	return "Cinematic" if quality else "Forward+"


func size_now():
	return get_viewport().get_texture().get_size()


func next_pass():
	sweep += 1
	var preset = SWEEP[sweep]
	extras = preset[1]
	set_height(preset[0])
	configure(preset[2])
	stage = 0
	timing = false
	elapsed = 0.
	waiting = true
	intro = false
	show_hud = true
	status = ""


func begin():
	waiting = false
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		stop("Run the benchmark with Forward+ enabled.")
		return
	if size_now() != Vector2(height * 16. / 9., height):
		stop("Waiting for target size. Press B again.")
		return
	intro = false
	show_hud = true
	stage = 0
	started = 0
	report = {
		"version": 2,
		"engine": profile(),
		"course": suite.hash,
		"at": Time.get_datetime_string_from_system(true) + "Z",
		"height": height,
		"width": height * 16 / 9,
		"extras": extras,
		"stages": [],
		"device": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"system": OS.get_name(),
		"godot": Engine.get_version_info().string,
		"load_seconds": opened,
		"vsync": DisplayServer.window_get_vsync_mode()
	}
	status = ""


func stop(reason):
	sweep = -1
	waiting = false
	stage = -1
	started = 0
	status = reason
	timing = false


func _notification(what):
	if (
		stage >= 0
		and (
			what
			in [
				NOTIFICATION_APPLICATION_FOCUS_OUT,
				NOTIFICATION_WM_WINDOW_FOCUS_OUT,
				NOTIFICATION_WM_SIZE_CHANGED
			]
		)
	):
		stop("Interrupted. Keep the window visible and unchanged.")


func _input(event):
	if not loaded:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and stage < 0:
		motion.yaw -= event.relative.x * .004
		motion.pitch = clampf(motion.pitch - event.relative.y * .004, -1.14, 1.14)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key = event.keycode
	if stage >= 0:
		if key == KEY_ESCAPE:
			stop("Canceled")
		return
	status = ""
	intro = false
	match key:
		KEY_B:
			begin()
		KEY_M:
			passes = []
			next_pass()
		KEY_Q:
			configure(not quality)
		KEY_P:
			set_height({720: 1080, 1080: 1440, 1440: 720}[height])
		KEY_C:
			extras = {8: 24, 24: 48, 48: 8}[extras]
		KEY_F:
			status = motion.board()
		KEY_L:
			motion.light = (motion.light + 1) % 3
		KEY_R:
			motion.start(motion.view)
		KEY_H:
			show_hud = not show_hud
		KEY_O:
			if last_path != "":
				OS.shell_show_in_file_manager(last_path)
			else:
				status = "Run a test first with B"
		KEY_ESCAPE:
			get_tree().quit()
		_:
			if key >= KEY_1 and key <= KEY_5:
				motion.start(key - KEY_1)


func _process(dt):
	hud.queue_redraw()
	if not loaded:
		return
	if waiting:
		begin()
		return
	if stage >= 0:
		measure(Time.get_ticks_usec())
		return
	var left = float(Input.is_key_pressed(KEY_A)) - float(Input.is_key_pressed(KEY_D))
	var forward = float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	var remain = minf(dt, .2)
	motion.yaw += remain * 1.55 * Input.get_axis("ui_right", "ui_left")
	motion.pitch = clampf(motion.pitch + remain * Input.get_axis("ui_down", "ui_up"), -1.14, 1.14)
	while remain > 0.000001:
		var step = minf(1. / 90., remain)
		motion.update(
			step, forward, left, Input.is_key_pressed(KEY_SHIFT), Input.is_key_pressed(KEY_SPACE)
		)
		remain -= step
	apply_pose(motion.frame())


func render_sample(index, t):
	var item = suite.stages[index]
	var p = item.frames[mini(int(t * suite.hz), item.frames.size() - 1)].duplicate()
	if item.id == "crowd":
		for i in extras:
			var a = suite.extras[i]
			var z = a[1] + a[2] * (t - suite.seconds * .5)
			p.append_array(
				[
					a[0],
					z * suite.grade + .113,
					z,
					PI if a[2] < 0 else 0.,
					fposmod(a[3] + abs(a[2]) * t / 1.52, 1.)
				]
			)
	apply_pose(p)


func measure(now):
	if size_now() != Vector2(report.width, height):
		stop("Render size changed. Retry.")
		return
	if not started:
		started = now
		timing = false
		frames = []
	var age = (now - started) / 1e6
	elapsed = maxf(0., age - suite.warmup)
	render_sample(stage, minf(elapsed, suite.seconds))
	if age < suite.warmup:
		return
	if not timing:
		timing = true
		last = now
		started = now - int(suite.warmup * 1e6)
		return
	if now > last:
		frames.append((now - last) / 1000.)
	last = now
	if elapsed < suite.seconds:
		return
	if frames.size() < 12:
		stop("Too few frames. Check graphics acceleration.")
		return
	var sorted = frames.duplicate()
	sorted.sort()
	var row = {
		"id": suite.stages[stage].id,
		"frames": frames.size(),
		"ms": elapsed * 1000.,
		"fps": frames.size() / elapsed,
		"p95": sorted[ceili(frames.size() * .95) - 1],
		"p99": sorted[ceili(frames.size() * .99) - 1],
		"worst": sorted.back(),
		"over50": frames.filter(func(n): return n > 50).size(),
		"intervals": frames,
		"last_draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	}
	report.stages.append(row)
	stage += 1
	started = 0
	if stage == suite.stages.size():
		save_report()


func save_report():
	var data = report
	if sweep >= 0:
		report["pass"] = sweep + 1
		passes.append(report)
		if passes.size() < SWEEP.size():
			next_pass()
			return
		data = {"reports": passes}
	var path = "user://Bush-Street-" + str(int(Time.get_unix_time_from_system() * 1000)) + ".json"
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		stop("Could not save results")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	last_path = ProjectSettings.globalize_path(path)
	print("Report saved ", last_path)
	stop(
		(
			"Report saved   /   O   Show in Finder"
			if sweep < 0
			else "Report saved   /   6 passes   /   O   Show in Finder"
		)
	)
	if "--run" in OS.get_cmdline_user_args():
		get_tree().quit()


func caption(words, x, y, size = 16, color = Color.WHITE):
	hud.draw_string(
		ThemeDB.fallback_font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color
	)


func draw_hud():
	if not show_hud:
		return
	var gold = Color("ffda79")
	var dark = Color("0b111dee")
	var muted = Color("b7c8dc")
	hud.draw_rect(Rect2(24, 22, 470, 72), dark)
	caption("WANDERLUST    /    ENGINE LAB", 42, 49, 15, gold)
	caption(
		(
			"Bush Street    ·    "
			+ profile()
			+ "    ·    "
			+ str(height)
			+ "p    ·    "
			+ str(extras)
			+ " extras"
		),
		42,
		77,
		17
	)
	if not loaded:
		caption(status, 30, 144, 21)
		return
	hud.draw_rect(Rect2(1118, 22, 138, 50), dark)
	caption("%d FPS" % Engine.get_frames_per_second(), 1142, 55, 21)
	hud.draw_rect(Rect2(24, 616, 1232, 82), dark)
	if stage >= 0:
		var prefix = "Pass %d / 6     ·     " % [sweep + 1] if sweep >= 0 else ""
		caption(
			prefix + "%d / 4     %s" % [stage + 1, suite.stages[stage].label], 46, 649, 20, gold
		)
		caption(
			(
				(
					"Warm-up"
					if not timing
					else "%.1f seconds left" % maxf(0, suite.seconds - elapsed)
				)
				+ "     ·     Esc   Stop"
			),
			46,
			678
		)
		hud.draw_rect(
			Rect2(24, 695, 1232. * (stage + minf(1, elapsed / suite.seconds)) / 4., 3), gold
		)
	else:
		caption(
			"B   Single test      M   M2 sweep (6 min)      Q   Quality      P   Resolution      C   Crowd      O   Show report      H   Hide controls",
			43,
			647,
			18,
			gold
		)
		caption(
			"1–5   Views       WASD   Move       Shift   Run       Arrows / drag   Look       F   Car       Space   Jump / brake       L   Light       R   Reset       Esc   Quit",
			43,
			678,
			16,
			muted
		)
		if status or intro:
			var results = status.begins_with("Report saved")
			hud.draw_rect(Rect2(24, 110, 500, 202 if results else 50), dark)
			caption(
				status if status else "Golden Gate Hotel    /    San Francisco", 42, 142, 18, gold
			)
			if results:
				for i in report.stages.size():
					var row = report.stages[i]
					caption("%s" % suite.stages[i].label, 42, 180 + 34 * i)
					caption(
						"%.1f FPS     p95  %.1f ms" % [row.fps, row.p95],
						256,
						180 + 34 * i,
						16,
						muted
					)
