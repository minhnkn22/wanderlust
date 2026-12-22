extends SceneTree
# A deterministic assisted run in the same process as the live renderer.
# Render every 0.5 simulated seconds. It is not an FPS benchmark.
func _initialize():
	run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		push_error("Use -- --capture-trial for save isolation")
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.pacific.set_muted(true)
	var g = scene.game
	assert(g.capture)
	g.preset(1)
	g.press(KEY_G)
	var samples = 0
	var high = 0
	var start = Time.get_ticks_msec()
	while g.assist and samples < 400:
		for step in 30:
			g.step(1./60.)
			if not g.assist: break
		g.refresh()
		scene.sync_world(.5,true)
		await RenderingServer.frame_post_draw
		high = maxi(high,scene.scenery.loaded.size())
		if samples%40==0:
			print("Drive ",samples," s=",g.station," speed=",g.speed," tiles=",scene.scenery.loaded.size())
		samples += 1
	if abs(g.station-g.road.pier_s)>1. or g.speed!=0 or g.assist or samples<40:
		push_error("No parked pier arrival")
		quit(1)
		return
	print("Rendered arrival ",samples," samples, ",g.mileage," m, peak ",high," tiles, ",Time.get_ticks_msec()-start," wall ms")
	g.press(KEY_F)
	scene.sync_world(.1,true)
	await RenderingServer.frame_post_draw
	assert(not g.driving and scene.people.player.root.visible and scene.car_model.visible)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
