extends SceneTree
# Observe the game in real time from the unmodified main camera. No custom
# frame clock. Keep this separate from player profiles.
func _initialize():
	run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var game=scene.game
	assert(game.capture)
	game.autosave=false
	game.capture=false
	game.preset(1)
	for i in 30: await RenderingServer.frame_post_draw
	game.press(KEY_G)
	var start=Time.get_ticks_usec()
	var last=start
	var intervals=[]
	while game.assist:
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		intervals.append((now-last)/1000.)
		last=now
		if now-start>260000000:
			push_error("Timeout on approach")
			quit(1)
			return
	intervals.sort()
	print("Real time Moonbucks to pier: frames ",intervals.size()," elapsed ",(last-start)/1000000.," p95 ",intervals[floori(intervals.size()*.95)]," worst ",intervals.back()," over 100ms ",intervals.filter(func(t):return t>100.).size()," end ",game.station)
	quit(0 if abs(game.station-game.road.pier_s)<1 else 1)
