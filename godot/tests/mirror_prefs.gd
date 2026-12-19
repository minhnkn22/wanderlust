extends SceneTree
# Run in three processes under the isolated check.mjs project only.
const Game = preload("res://game.gd")


func _initialize():
	run.call_deferred()


func run():
	if not OS.get_user_data_dir().get_file().begins_with("Malibu test "):
		quit(1)
		return
	var g := Game.new()
	g.autosave = false
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var args := OS.get_cmdline_user_args()
	var before := g.snapshot()
	var ok := false
	if args.has("write"):
		ok = g.mirror_dip and not g.capture
		g.press(KEY_I)
		ok = ok and not g.mirror_dip and FileAccess.file_exists(Game.MIRROR_PREFS)
	elif args.has("--capture-trial"):
		ok = g.capture and g.mirror_dip
		g.press(KEY_I)
		g.press(KEY_I)
		ok = ok and g.mirror_dip
	elif args.has("read"):
		ok = not g.capture and not g.mirror_dip
		g.press(KEY_I)
		var prefs := ConfigFile.new()
		ok = ok and prefs.load(Game.MIRROR_PREFS) == OK and prefs.get_value("mirrors", "dip") == true
		DirAccess.remove_absolute(Game.MIRROR_PREFS)
	ok = ok and g.snapshot() == before
	print("Independent mirror preference and trip snapshot ", ok)
	quit(0 if ok else 1)
