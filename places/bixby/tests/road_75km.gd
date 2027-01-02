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
	var row: Dictionary = scene.hud.keys._find_row(id)
	if row.is_empty():
		scene.act(id)
		return
	var e := InputEventKey.new()
	e.physical_keycode = row["keys"][0]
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

	# 2. Point F real food-stop run: hungry (food=15%) with healthy battery (90%) on molera,
	#    G drives to a shipped food stop from services.json, food rises, cash drops ONCE (even if E pressed while parked), and car rejoins.
	check(scene.road.start("molera", Vector3(1958.6, 53.4, 1218.2), 1200.0) and scene.road.here.id == "molera", "Point F: started in molera for real food stop test")
	scene._on_road_moved(Vector3.ZERO)
	scene._place_on_road(Vector3(1958.6, 53.4, 1218.2))
	scene.ride.enter(scene.camera)
	scene.journey.battery = 90.0
	scene.journey.food = 15.0
	scene.journey.water = 90.0
	scene.journey.comfort = 90.0
	scene.journey.energy = 90.0
	scene.journey.cash_cents = 5000
	scene._refused_stops.clear()
	_press(scene, "auto")
	check(scene.ride.driver.driving_itself(), "Point F: G autopilot engaged on molera while hungry")
	var food_stop_id := ""
	var pulled_food := false
	var tried_e_while_parked := false
	var rejoined_food := false
	var cash_after_eat := -1
	var sim_t := 0.0
	while sim_t < 120.0:
		var ps: String = scene.ride.driver.parking_state()
		var dt := 0.05 if ps in ["", "approach"] else (1.0 / 30.0)
		scene._process(dt)
		sim_t += dt
		if not scene._auto_stop.is_empty() and food_stop_id == "":
			food_stop_id = str(scene._auto_stop.get("id", ""))
		if ps == "parked" and scene.journey.food > 40.0:
			pulled_food = true
			if not tried_e_while_parked:
				tried_e_while_parked = true
				cash_after_eat = scene.journey.cash_cents
				scene.act("use") # Point E guard during real food stop: must NOT double-charge!
		if pulled_food and ps == "" and scene.ride.driver.driving_itself() and scene.ride.driver.speed() > 3.0:
			rejoined_food = true
			break
	check(pulled_food and food_stop_id != "", "Point F: G pulled into real shipped food stop (stop=%s food=%.1f cash=%d pstate=%s notice=%s)" % [food_stop_id, scene.journey.food, scene.journey.cash_cents, scene.ride.driver.parking_state(), scene.hud._notice])
	check(scene.journey.food > 40.0, "Point F: food gauge rose at shipped food stop (got %.1f)" % scene.journey.food)
	check(scene.journey.cash_cents == cash_after_eat and cash_after_eat < 5000 and cash_after_eat >= 4000, "Point F+E: money went down ONCE (%d -> %d, after E=%d)" % [5000, cash_after_eat, scene.journey.cash_cents])
	check(rejoined_food, "Point F: car rejoined Highway 1 after food stop")
	print("REAL FOOD STOP: stop=%s food=%.1f cash=%d->%d rejoined=%s" % [food_stop_id, scene.journey.food, 5000, scene.journey.cash_cents, rejoined_food])

	# 3. N jumps to bixby via road.start.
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
