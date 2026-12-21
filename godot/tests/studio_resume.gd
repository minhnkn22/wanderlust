extends SceneTree
# Use a disposable project and the test-only base for both processes.
const BASE := "user://studio-continuity-test"
func _initialize(): run.call_deferred()

func run():
	quit(1)
	var g=load("res://game.gd").new()
	g.save_base=BASE
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var h=g.road.home
	if OS.get_cmdline_user_args().has("write"):
		g.press(KEY_6)
		g.feet=h.frame*Vector3(-2.4,0,2.72)
		g.press(KEY_E)
		assert(g.sips==3)
		g.feet=h.frame*Vector3(-.79,0,3.06)
		g.press(KEY_E)
		assert(h.lit)
		g.press(KEY_F5)
		var manual=g.snapshot()
		g.feet=h.frame*Vector3(1.63,0,-3.48)
		g.press(KEY_E)
		assert(h.shades)
		g.feet=h.frame*Vector3(-2.75,0,-5.13)
		g.press(KEY_E)
		assert(g.seated)
		g.save_timer=11.999
		g._physics_process(.016)
		assert(g.save_timer==0)
		var file:=FileAccess.open(BASE+".reference",FileAccess.WRITE)
		file.store_var([manual,g.snapshot()])
		file.close()
		print("Manual kitchen and timed terrace autosave written")
	else:
		var file:=FileAccess.open(BASE+".reference",FileAccess.READ)
		var expected=file.get_var(false)
		file.close()
		assert(g.snapshot()==expected[1] and g.seated and h.lit and h.shades and g.sips==3)
		g.press(KEY_F9)
		assert(g.snapshot()==expected[0] and not g.seated and h.lit and not h.shades)
		print("Kitchen and terrace restored exactly across two processes")
		for suffix in [".manual",".auto",".reference"]:
			DirAccess.remove_absolute(BASE+suffix)
	g.autosave=false
	g.free()
	quit(0)
