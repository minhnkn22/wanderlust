extends SceneTree
# Observe the game in real time from the unmodified main camera. No custom
# frame clock. Keep this separate from player profiles.
var process_us := 0
var pre_draw_us := 0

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
	game.set_process_unhandled_input(false) # Keep manual save/load keys out of the drive.
	game.capture=false
	game.preset(1)
	var wet = OS.get_cmdline_user_args().has("--rain-test")
	if wet: game.press(KEY_V)
	var strokes = 0
	var phase = 0.
	for i in 30: await RenderingServer.frame_post_draw
	# Wall-clock markers only. The rendering signals do not measure GPU execution.
	process_frame.connect(func(): process_us = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): pre_draw_us = Time.get_ticks_usec())
	var previous_station = game.station
	var previous_tiles = scene.scenery.loaded.size()
	var draw_counter = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW
	var initial_compiles = RenderingServer.get_rendering_info(draw_counter)
	var previous_compiles = initial_compiles
	var longest_us := 0
	var longest := ""
	var gaps: Array[String] = []
	print("Drive rain=", game.rain, " viewport=", root.size, " start_m=", game.station)
	game.press(KEY_G)
	var start=Time.get_ticks_usec()
	var last=start
	var intervals=[]
	var window = OS.get_cmdline_user_args().has("--window-test")
	var stage = 0
	while game.assist:
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		var gap_us = now-last
		var tiles = scene.scenery.loaded.size()
		var compiles = RenderingServer.get_rendering_info(draw_counter)
		if gap_us > longest_us or gap_us > 50000:
			var sample = "frame=%d elapsed_s=%.3f station_m=%.2f->%.2f gap_ms=%.3f to_process_ms=%.3f to_pre_draw_ms=%.3f to_post_draw_ms=%.3f tiles=%d->%d draw_compiles_delta=%d phase_rad=%.3f" % [
				intervals.size()+1, (now-start)/1e6, previous_station, game.station, gap_us/1e3,
				(process_us-last)/1e3, (pre_draw_us-process_us)/1e3, (now-pre_draw_us)/1e3,
				previous_tiles, tiles, compiles-previous_compiles, game.wipers.phase]
			if gap_us > longest_us:
				longest_us = gap_us
				longest = sample
			if gap_us > 50000: gaps.append(sample)
		previous_station = game.station
		previous_tiles = tiles
		previous_compiles = compiles
		if wet:
			if not scene.windshield.visible or not scene.cabin.visible:
				push_error("Rain lost during approach")
				quit(1)
				return
			if game.wipers.phase < phase: strokes += 1
			phase = game.wipers.phase
		if window:
			var seconds = (now-start)/1000000.
			if stage==0 and seconds>2:
				game.press(KEY_K)
				stage=1
			elif stage==1 and seconds>6 and game.reach==1:
				game.press(KEY_L,true)
				stage=2
			elif stage==2 and seconds>12 and game.lean==1:
				game.press(KEY_J)
				stage=3
			elif stage==3 and seconds>16 and game.aperture==0 and game.reach==0:
				stage=4
			if game.aperture < 1 and game.reach > 0:
				push_error("Driver remained on the sill as the glass rose")
				quit(1)
				return
		intervals.append((now-last)/1000.)
		last=now
		if now-start>260000000:
			push_error("Timeout on approach")
			quit(1)
			return
	print("Draw pipeline compilations during drive: ", previous_compiles-initial_compiles)
	if gaps.is_empty(): print("Longest ", longest)
	for gap in gaps: print("Over 50 ms ", gap)
	if wet:
		print("Auto completed ", strokes, " wet cycles")
		if strokes == 0:
			quit(1)
			return
	intervals.sort()
	if window and stage != 4:
		push_error("Incomplete window sequence at stage " + str(stage))
		quit(1)
		return
	if window: print("Sill, lean and close passed in motion")
	print("Real time Moonbucks to pier: frames ",intervals.size()," elapsed ",(last-start)/1000000.," p95 ",intervals[floori(intervals.size()*.95)]," worst ",intervals.back()," over 100ms ",intervals.filter(func(t):return t>100.).size()," end ",game.station)
	quit(0 if abs(game.station-game.road.pier_s)<1 else 1)
