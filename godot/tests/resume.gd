extends SceneTree
const Game = preload("../malibu/game.gd")
# Use this script only in the disposable staged project. The two runs
# compare exact native snapshots on disk, before any new simulation step.
const BASE = "user://test-malibu-restart"
const DT = 1.0 / 60


func _initialize():
	call_deferred("test")


func test():
	var g := Game.new()
	g.save_base = BASE
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var args := OS.get_cmdline_user_args()
	if args.has("write"):
		g.preset(5)
		g.look(0.12, 0.09)
		g.press(KEY_F5)
		var manual := g.snapshot()
		g.preset(3)
		g.rain = 0.35
		g.press(KEY_G)
		for i in 730:
			g._physics_process(DT)
			if g.save_timer == 0:
				break
		if g.save_timer != 0:
			quit(1)
			return
		var expected := FileAccess.open(BASE + ".expected", FileAccess.WRITE)
		expected.store_var([manual, g.snapshot()])
		expected.close()
		print("Saved bench and moving assist")
		quit(0)
	elif args.has("read"):
		var expected := FileAccess.open(BASE + ".expected", FileAccess.READ)
		if not expected:
			quit(1)
			return
		var states: Array = expected.get_var(false)
		expected.close()
		var auto_ok: bool = g.assist and g.speed > 0 and g.snapshot() == states[1]
		g.press(KEY_F9)
		var manual_ok: bool = g.seated and g.snapshot() == states[0]
		print("Cross-process auto ", auto_ok, " · manual ", manual_ok)
		g.autosave = false
		for suffix in [".auto", ".manual", ".expected"]:
			DirAccess.remove_absolute(BASE + suffix)
		quit(0 if auto_ok and manual_ok else 1)
	else:
		quit(1)
