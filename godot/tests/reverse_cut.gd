extends SceneTree
# Start in exterior view so X must switch cameras and create the feed together.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or args[1] not in ["shop", "pier"]:
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	var pier := args[1] == "pier"
	g.preset(4 if pier else 1)
	g.driving = true
	g.view = 0
	g.hour = 22.0 if pier else 11.0
	if pier: g.press(KEY_V)
	g.refresh()
	scene.sync_world(0, true)
	for i in 45: await RenderingServer.frame_post_draw
	if scene.cabin.visible or scene.panel.parking:
		quit(1)
		return
	var start := Time.get_ticks_usec()
	g.press(KEY_X)
	g.refresh()
	await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec()-start)/1000.
	if not scene.cabin.visible or not scene.panel.parking.visible or g.gear != "R" or not is_equal_approx(scene.mirrors._dip, 0.215):
		quit(1)
		return
	print(args[1], " exterior X to reverse draw ms=", ms, " dip=", scene.mirrors._dip)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
