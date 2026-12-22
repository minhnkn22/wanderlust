extends SceneTree
var g := preload("res://game.gd").new()
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


# Open the input gate just for these synchronous viewport events. Setup,
# teardown and the rest of the simulation stay in isolated capture mode.
func tap(code: Key, physical_only := false):
	var key := InputEventKey.new()
	key.physical_keycode = code
	if not physical_only:
		key.keycode = code
	g.capture = false
	key.pressed = true
	root.push_input(key)
	key.echo = true
	root.push_input(key)
	key.echo = false
	key.pressed = false
	root.push_input(key)
	g.capture = true


func board(enter: bool):
	tap(KEY_F)
	check(g.boarding != null and g.driving == enter, "Door transition")
	for i in 300:
		if not g.boarding: break
		g.step(1.0 / 60)
	check(g.boarding == null and g.driving == enter, "Complete boarding")


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	g.autosave = false
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	check(g.capture and g.music_track == 0 and g.music_volume == 0.72, "Off by default")
	var original := g.snapshot()
	tap(KEY_U)
	for i in 20: tap(KEY_BRACKETLEFT)
	check(g.music_track == 0 and g.music_volume == 0 and not g.music_paused, "Silent floor")
	for i in 26: tap(KEY_BRACKETRIGHT)
	check(g.music_track == 0 and g.music_volume == 1, "Silent ceiling")
	tap(KEY_BRACKETLEFT)
	tap(KEY_Y, true)
	check(g.music_track == 1 and "Sunset Keys" in g.hud.trip.text and "96%" in g.hud.trip.text, "Selection")
	tap(KEY_U)
	tap(KEY_M)
	tap(KEY_ESCAPE)
	check(g.paused and g.music_paused and g.muted, "Independent pause and mute")
	for label in ["Y Next", "U Pause", "[ ] Music volume", "N Traffic", "/ Wipers"]:
		check(label in g.hud.sheet.text, label)
	check("Paused" in g.hud.trip.text and "muted" in g.hud.trip.text, "Text feedback")
	tap(KEY_M)
	tap(KEY_ESCAPE)
	check(not g.paused and not g.muted and g.music_paused, "Keep transport paused")
	tap(KEY_U)
	check(not g.music_paused and g.music_track == 1, "Resume same track")
	check(g.snapshot() == original, "Unchanged trip")
	for field in ["music_track", "music_volume", "music_paused", "muted"]:
		check(not original.has(field), "Session only " + field)
	for site in [1, 4]:
		g.preset(site)
		g.driving = true
		g.view = 1
		g.hour = 11.0 if site == 1 else 22.0
		var target := g.destination
		tap(KEY_T)
		check(g.destination != target, "Navigation")
		tap(KEY_SLASH)
		tap(KEY_X)
		var before := g.snapshot()
		tap(KEY_U)
		tap(KEY_Y)
		check(g.music_track == 2 and not g.music_paused, "Night Drive")
		tap(KEY_U)
		check(g.gear == "R" and g.wiper_mode == 1 and g.snapshot() == before, "Reverse instruments")
		check("Back up" in g.hud.hint.text, "Keep reverse prompt")
		board(false)
		check(g.music_paused and g.music_track == 2 and g.music_volume == 0.96, "On foot")
		tap(KEY_U)
		board(true)
		check(not g.music_paused and g.music_track == 2 and g.music_volume == 0.96, "Return")
		tap(KEY_Y)
		check(g.music_track == 0 and "Music off" in g.hud.trip.text, "Off")
		tap(KEY_Y)
		check(g.music_track == 1, "Cycle")
		print("Site ", site, " · reverse, exit and return checked")
	if not failed: print("Music key events, echo, bounds, pause, mute, HUD and trip isolation passed")
	quit(1 if failed else 0)
