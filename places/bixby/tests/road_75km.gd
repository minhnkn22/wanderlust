extends SceneTree
## Headless integration test (part 1 of 2) for the full 75 km Highway 1 story progression:
## With all 15 stretches available (from --stretches or ~/wanderlust/places/bixby/game/data/stretches):
## - N jumps from ragged-point onto plaskett (gorda), then via road.start to mcway (julia-pfeiffer) and bixby (bixby)
##   without double-counting driven distance + N leg distance.
## Cross-stretch autopilot lookahead & uninterrupted drive to the charger is tested in road_charger.gd.
## Passes cleanly in a 3-stretch checkout (skips the 15-stretch section when the extra 12 stretches are absent).

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("ROAD 75KM TEST FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func _press(scene, id: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = scene.hud.keys._row(id)["keys"][0]
	e.pressed = true
	scene.hud._unhandled_key_input(e)


func _curtain(scene) -> void:
	await process_frame
	while scene.hud.curtain.busy:
		await process_frame
	await process_frame


func _find_stretches_dir() -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--stretches" and i + 1 < args.size():
			return args[i + 1]
	if FileAccess.file_exists("res://data/stretches/plaskett/town/town.json"):
		return "res://data/stretches"
	var home := OS.get_environment("HOME")
	var main_dir := home.path_join("wanderlust/places/bixby/game/data/stretches")
	if FileAccess.file_exists(main_dir.path_join("plaskett/town/town.json")):
		return main_dir
	return ""


func run() -> void:
	var sdir := _find_stretches_dir()
	if sdir.is_empty():
		print("ROAD 75KM SKIPPED (only 3 local stretches present; pass --stretches DIR for full 15-stretch test)")
		quit(0)
		return

	var save_dir := OS.get_cache_dir().path_join("wanderlust-75km-test-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_dir.path_join("story")
	root.add_child(scene)
	await process_frame

	# Point big_sur scene at all 15 stretches.
	scene.journey.data.scenes.big_sur["stretches"] = sdir
	while scene.journey.card_open():
		_press(scene, "skip")
	scene.journey.pay_order("sm/bubueys")

	# Advance unbuilt legs incline .. ragged-point (7 cuts), leaving gorda next.
	for _i in 7:
		_press(scene, "advance")
		await _curtain(scene)
	check(scene.journey.active_pin().id == "gorda" and scene.journey.active_pin().stretch == "plaskett", "Before road entry, next stop is gorda on plaskett")

	# 1. N jumps onto plaskett (start of the 75 km road).
	_press(scene, "advance")
	await _curtain(scene)
	check(scene.road != null and scene.road.list.size() == 15, "All 15 stretches opened on road (got %d)" % (scene.road.list.size() if scene.road else 0))
	check(scene.road.here.id == "plaskett", "N enters Highway 1 at plaskett (got %s)" % (scene.road.here.id if (scene.road and scene.road.here) else "none"))
	check(scene.journey.active_pin().id == "julia-pfeiffer" and scene.journey.active_pin().stretch == "mcway", "Next stop after plaskett is julia-pfeiffer on mcway")

	# Drive 12 km simulated + press N -> mcway; verify exact 43,229 m total (no double-count).
	var dist_at_plaskett: float = scene.journey.driven_metres
	scene.journey.add_driven_metres(12000.0)
	_press(scene, "advance")
	await _curtain(scene)
	check(scene.road.here.id == "mcway", "N jumps on the road to mcway via road.start (got %s)" % scene.road.here.id)
	check(absf((scene.journey.driven_metres - dist_at_plaskett) - 43229.0) < 1.0, "Driving 12 km + N to julia-pfeiffer adds exact 43,229 m (got %.1f)" % (scene.journey.driven_metres - dist_at_plaskett))
	check(scene.journey.preview_stamps.get("julia-pfeiffer", false), "julia-pfeiffer stamped")
	check(scene.journey.active_pin().id == "bixby" and scene.journey.active_pin().stretch == "bixby", "Next stop is bixby on bixby")

	# 2. N jumps to bixby via road.start.
	_press(scene, "advance")
	await _curtain(scene)
	check(scene.road.here.id == "bixby" and scene.journey.preview_stamps.get("bixby", false), "N jumps to bixby and stamps it")

	scene.free()
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)

	if ok:
		print("ROAD 75KM OK, %d checks" % checks)
	quit(0 if ok else 1)
