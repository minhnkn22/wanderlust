extends SceneTree
# Full-scene test. Silence only the environment in this disposable process
# so wind and motor audio cannot produce a false positive for music.
var scene
var game
var meter := AudioEffectCapture.new()
var failed := false

func _initialize():
	run.call_deferred()

func tap(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	game.capture = false
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)
	game.capture = true

func measure(label: String, audible: bool):
	# Allow tails to finish and collect a fresh window after each control.
	await create_timer(0.65).timeout
	meter.clear_buffer()
	await create_timer(0.55).timeout
	var frames := meter.get_frames_available()
	var samples := meter.get_buffer(frames)
	var power := Vector2.ZERO
	for sample in samples:
		power += sample * sample
	power /= maxi(1, frames)
	var rms := Vector2(sqrt(power.x), sqrt(power.y))
	print(label, " frames=", frames, " rms=", rms)
	if frames < AudioServer.get_mix_rate() * 0.2 or not rms.is_finite() or (
		minf(rms.x, rms.y) < 0.0001 if audible else maxf(rms.x, rms.y) > 0.00001
	):
		push_error("Unexpected music output: " + label)
		failed = true

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial") or AudioServer.get_driver_name() != "Dummy":
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	game = scene.game
	if not game.capture or not "music" in scene:
		quit(1)
		return
	game.autosave = false
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "Trial ambience")
	AudioServer.set_bus_mute(bus, true)
	for player in scene.pacific.sound.find_children("*", "", true, false) + scene.foley.find_children("*", "", true, false):
		if "bus" in player: player.bus = AudioServer.get_bus_name(bus)
	meter.buffer_length = 2.0
	AudioServer.add_bus_effect(0, meter)
	await measure("Default off", false)
	tap(KEY_Y)
	await measure("Sunset Keys", true)
	tap(KEY_U)
	await measure("Transport pause", false)
	tap(KEY_U)
	await measure("Resume", true)
	tap(KEY_Y)
	await measure("Night Drive", true)
	tap(KEY_M)
	await measure("Mute", false)
	tap(KEY_M)
	tap(KEY_ESCAPE)
	await measure("Paused game", false)
	tap(KEY_ESCAPE)
	await measure("Game resumed", true)
	tap(KEY_Y)
	await measure("Off", false)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
