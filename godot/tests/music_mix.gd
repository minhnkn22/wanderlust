extends SceneTree
# Preserve the complete cabin mix. Run in a separate Dummy process only.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]) or AudioServer.get_driver_name() != "Dummy":
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g = scene.game
	if not g.capture:
		quit(1)
		return
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 16.0
	AudioServer.add_bus_effect(0, capture)
	var rate := int(AudioServer.get_mix_rate())
	for site in [1, 4]:
		g.preset(site)
		g.driving = true
		g.view = 1
		g.yaw = 0
		g.hour = 11.0 if site == 1 else 22.0
		if site == 4: g.press(KEY_V)
		g.refresh()
		scene.sync_world(0, true)
		for track in [0, 1 if site == 1 else 2, 0]:
			for attempt in 3:
				if g.music_track == track: break
				g.press(KEY_Y)
			if g.music_track != track:
				quit(1)
				return
			for i in 45: await RenderingServer.frame_post_draw
			capture.clear_buffer()
			var times := []
			var last := Time.get_ticks_usec()
			var start := last
			while times.size() < 240 or (track and capture.get_frames_available() < 10 * rate):
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				if now - start > 20000000:
					quit(1)
					return
				if times.size() < 240: times.append((now - last) / 1000.)
				last = now
			times.sort()
			print("site=",site," track=",track," median_ms=",times[119]," p95_ms=",times[227]," max_ms=",times.back())
			if not track: continue
			var frames := capture.get_buffer(rate * 10)
			var peak := 0.0
			var pcm := PackedByteArray()
			pcm.resize(frames.size() * 4)
			for i in frames.size():
				for channel in 2:
					var v := frames[i][channel]
					peak = maxf(peak, absf(v))
					pcm.encode_s16(4*i+2*channel, roundi(clampf(v,-1,1)*32767))
			var clip := AudioStreamWAV.new()
			clip.format = AudioStreamWAV.FORMAT_16_BITS
			clip.mix_rate = rate
			clip.stereo = true
			clip.data = pcm
			print("track=",track," peak=",peak," frames=",frames.size())
			if peak <= 0.001 or peak >= 1 or clip.save_to_wav(args[1].path_join("mix%d.wav"%track)) != OK:
				quit(1)
				return
	scene.queue_free()
	await process_frame
	await process_frame
	quit()
