extends SceneTree

var music := preload("res://music.gd").new()
var capture := AudioEffectCapture.new()
var failed := false
var rate := AudioServer.get_mix_rate()


func _initialize():
	run.call_deferred()


func check(ok: bool, detail: String):
	if not ok:
		failed = true
		push_error(detail)


func take(seconds: float) -> PackedVector2Array:
	var count := roundi(seconds * rate)
	while capture.get_frames_available() < count:
		await process_frame
	return capture.get_buffer(count)


func silence(label: String):
	# Drain the previous mixer block, including Godot's built-in gain ramp.
	capture.clear_buffer()
	await take(0.12)
	var samples := await take(0.08)
	for frame in samples:
		if frame != Vector2.ZERO:
			check(false, label + " leaked " + str(frame))
			return


func measure(frames: PackedVector2Array, track: int, step: float):
	var power := Vector2.ZERO
	var side := 0.0
	var onset := -1
	for i in frames.size():
		var v := frames[i]
		power += v * v
		side += (v.x - v.y) ** 2
		if onset == -1 and v != Vector2.ZERO:
			onset = i
	var rms := Vector2(sqrt(power.x), sqrt(power.y)) / sqrt(frames.size())
	side = sqrt(side / frames.size())
	check(rms.x > 0.01 and rms.y > 0.01 and side > 0.001, "stereo output")
	check(onset >= roundi(rate * 0.04) - 2, "pickup")
	# In sound.js, j = 1, 3 and 4 start high-pass percussion on the
	# eighth-note grid. Detect each transient in the actual mixer signal.
	var errors := []
	for j in [1, 3, 4]:
		var expected := onset + roundi(rate * step * j)
		var found := -1
		for i in range(expected - 64, mini(expected + 64, frames.size())):
			if absf(frames[i].x - 2 * frames[i - 1].x + frames[i - 2].x) > 0.008:
				found = i
				break
		errors.append(found - expected)
		check(absi(found - expected) < 8, "transient timing " + str(errors))
	print("track ", track, " RMS ", rms, " L-R ", side, " transient errors (frames) ", errors)


func run():
	if AudioServer.get_driver_name() != "Dummy":
		quit(1)
		return
	# Only this isolated headless test process taps the mixer.
	capture.buffer_length = 4.0
	var effect_index := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	var load_start := Time.get_ticks_usec()
	root.add_child(music)
	print("load both clips us ", Time.get_ticks_usec() - load_start)
	await silence("startup")
	check(not music.players[0].playing and not music.players[1].playing, "no autoplay")
	print("Dummy mix rate ", rate)
	for track in [1, 2]:
		var player := music.players[track - 1]
		var step := 30.0 / (82 if track == 1 else 118)
		var start := Time.get_ticks_usec()
		capture.clear_buffer()
		music.sync(track)
		print("track ", track, " first sync us ", Time.get_ticks_usec() - start)
		var clip := player.stream as AudioStreamWAV
		if not clip:
			check(false, "Missing baked song")
			break
		check(clip.stereo and clip.mix_rate == 44100, "format")
		check(clip.loop_end - clip.loop_begin == roundi(128 * step * clip.mix_rate), "phrase")
		for i in 15:
			await process_frame
			music.sync(track)
		measure(await take(4 * step + 0.3), track, step)
		music.sync(track, 0.72, true, false)
		await silence("pause")
		var paused_at := player.get_playback_position()
		await take(0.15)
		check(paused_at > 0 and paused_at == player.get_playback_position(), "pause clock")
		music.sync(track, 0.72, false, true)
		await silence("mute")
		check(player.get_playback_position() > paused_at, "mute advances")
		music.sync(track, 0.36, false, false)
		await take(0.55)
		check(absf(player.volume_linear - 0.36 * 1.85 * 0.43) < 0.002, "slider")
		var peak := 0.0
		for sample in await take(0.1):
			peak = maxf(peak, sample.length())
		check(peak > 0.001, "resume")
		capture.clear_buffer()
		player.seek(clip.get_length() - 0.12)
		await take(0.4)
		check(absf(player.get_playback_position() - 16 * step - 0.28) < 0.18, "wrap")
		music.sync(0)
		await silence("off")
	music.sync(2, 0.72, false, true)
	await silence("muted selection")
	music.sync(2, 0.0)
	await silence("zero volume")
	music.sync(1, 0.72, true, false)
	await silence("paused selection")
	music.sync(1)
	await take(0.25)
	check(music.players[0].playing, "unpause")
	music.sync(2)
	check(music.outgoing == music.players[0] and music.players[1].playing, "transition")
	await take(0.18)
	check(music.players[0].volume_linear < 0.1, "fade")
	await take(0.5)
	check(not music.players[0].playing and music.players[1].playing, "disconnect")
	music.sync(1)
	music.sync(2)
	music.sync(0)
	await silence("rapid stop")
	check(capture.get_discarded_frames() == 0, "capture overrun")
	AudioServer.remove_bus_effect(0, effect_index)
	if not failed:
		print("PASS stereo, timing, pause, mute, resume, volume, wrap, switch, stop")
	quit(1 if failed else 0)
