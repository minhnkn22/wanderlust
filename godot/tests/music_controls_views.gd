extends SceneTree
# Serial Metal trial on an isolated full project. Run with --audio-driver Dummy.
var scene
var g
var output: String
var failed := false
var report := {}


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func tap(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	g.capture = false
	root.push_input(event)
	event.pressed = false
	root.push_input(event)
	g.capture = true


func shot(id: String) -> Image:
	g.hud.display(g)
	for i in 3: await RenderingServer.frame_post_draw
	var panel: Image = scene.panel.get_viewport().get_texture().get_image()
	var seat: Image = root.get_texture().get_image()
	check(panel.save_png(output.path_join(id + "-panel.png")) == OK, "Panel " + id)
	check(seat.save_jpg(output.path_join(id + ".jpg"), .89) == OK, "Seat " + id)
	check(g.hud.hint.position.x >= 0 and g.hud.hint.position.y > 0, "Hint fits")
	check(g.hud.trip.position.x + g.hud.trip.size.x < g.hud.stats.position.x, "HUD fits")
	check(scene.pacific.sound.muted == (g.paused or g.muted), "World audio")
	report[id] = {
		"gear": g.gear, "track": g.music_track, "volume": g.music_volume,
		"paused": g.paused, "transport": g.music_paused, "muted": g.muted,
		"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	}
	print(id, " ", report[id])
	return panel


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	output = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	g = scene.game
	if not g.capture or not scene.panel:
		quit(1)
		return
	g.autosave = false
	var density: int = g.flow.density
	for i in 3:
		tap(KEY_N)
		check(g.flow.density == (density + i + 1) % 3 and g.music_track == 0, "Traffic cycle")
	for site in [1, 4]:
		g.preset(site)
		g.driving = true
		g.view = 1
		g.yaw = 0
		g.hour = 11.0 if site == 1 else 22.0
		if site == 4: tap(KEY_V)
		g.refresh()
		scene.sync_world(0, true)
		for i in 4: await RenderingServer.frame_post_draw
		if site == 1:
			var off := await shot("shop-off")
			tap(KEY_Y)
			var playing := await shot("shop-sunset")
			var top := Rect2i(0, 0, 768, 409)
			check(off.get_region(top).get_data() == playing.get_region(top).get_data(), "Instruments and map")
			check(off.get_data() != playing.get_data(), "Media redraw")
			tap(KEY_ESCAPE)
			tap(KEY_BRACKETLEFT)
			await shot("shop-pause")
			tap(KEY_ESCAPE)
		else:
			tap(KEY_Y)
			await shot("pier-night")
			tap(KEY_X)
			tap(KEY_U)
			await shot("pier-reverse")
			check(g.gear == "R" and scene.panel.parking.visible, "Rear camera")
			tap(KEY_M)
			tap(KEY_U)
			await shot("pier-muted")
			check(g.muted and not g.music_paused and g.music_track == 2, "Muted")
			tap(KEY_Y)
			await RenderingServer.frame_post_draw
	FileAccess.open(output.path_join("metrics.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit(1 if failed else 0)
