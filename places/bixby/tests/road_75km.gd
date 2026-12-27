extends SceneTree
## Headless integration test for the full 75 km Highway 1 story flow:
## 1. With all 15 stretches available (from --stretches or ~/wanderlust/places/bixby/game/data/stretches):
##    - N jumps from ragged-point onto plaskett (gorda), then via road.start to mcway (julia-pfeiffer) and bixby (bixby)
##      without double-counting driven distance + N leg distance.
##    - G autopilot drives north from partington across the join into nepenthe with low battery (18%),
##      looks ahead to the real OSM charger nepenthe_charge_1 ("Ventana Ridge · Coastline Charge"),
##      pulls smoothly onto the shoulder, charges to 100%, and rejoins northbound Highway 1.
## 2. Also passes cleanly in a 3-stretch checkout (skipping the 15-stretch section when the extra 12 stretches are absent).

const DT := 1.0 / 60.0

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

	# 2. Cross-stretch G autopilot + service lookahead: start 200 m before the partington -> nepenthe join with 18% battery,
	#    verify lookahead announces nepenthe_charge_1 and crosses the join into nepenthe autonomously,
	#    then approach nepenthe_charge_1 along Cabrillo Highway, pull in smoothly, charge to 100%, and rejoin.
	var ok_part: bool = scene.road.start("partington", Vector3(-1680.0, 165.0, -1575.0), 1200.0)
	check(ok_part and scene.road.here.id == "partington", "Started in partington for cross-stretch charger test")
	scene._on_road_moved(Vector3.ZERO)
	scene._place_on_road(Vector3(-1680.0, 165.0, -1575.0))
	scene.ride.enter(scene.camera)
	scene.journey.battery = 18.0
	scene.journey.food = 90.0
	scene.journey.water = 90.0
	scene.journey.comfort = 90.0
	scene.journey.energy = 90.0
	_press(scene, "auto")
	check(scene.ride.driver.driving_itself(), "G autopilot engaged in partington")

	var saw_ahead_notice := false
	var crossed_to_nepenthe := false
	for _step in 2400: # up to 40 s simulated to cross partington -> nepenthe join
		scene._process(DT)
		if scene._auto_ahead_id == "nepenthe_charge_1":
			saw_ahead_notice = true
		if scene.road.here.id == "nepenthe":
			crossed_to_nepenthe = true
			break
	check(saw_ahead_notice, "Autopilot looked ahead from partington to nepenthe_charge_1")
	check(crossed_to_nepenthe, "Autopilot crossed the join from partington into nepenthe")

	# Place the car on northbound Cabrillo Highway (lane 19 start) inside nepenthe and let G drive into Ventana Ridge,
	# pull into the real OSM charger nepenthe_charge_1, charge to 100%, and rejoin northbound Highway 1.
	scene._place_on_road(Vector3(-1041.0, 246.1, -1405.9))
	scene.ride.go(scene._road_target())
	scene._road_on = true
	var started_charging := false
	var finished_charging := false
	var rejoined := false
	var step_dt := 1.0 / 30.0
	for _step in 9000: # up to 300 s simulated (Ventana driveway climb + charge + rejoin)
		scene._process(step_dt)
		if scene.journey.trip.is_charging() and str(scene._auto_stop.get("id", "")) == "nepenthe_charge_1":
			started_charging = true
		if started_charging and not scene.journey.trip.is_charging() and scene.journey.battery >= 99.5:
			finished_charging = true
		if finished_charging and scene.ride.driver.parking_state() == "" and scene.ride.driver.driving_itself() and scene.ride.driver.speed() > 4.0:
			rejoined = true
			break
	check(started_charging, "Autopilot pulled in and started charging at real OSM charger nepenthe_charge_1 (pstate=%s, notice=%s)" % [scene.ride.driver.parking_state(), scene.hud._notice])
	check(finished_charging, "Charger brought battery to 100%% (got %.1f%%)" % scene.journey.battery)
	check(rejoined, "Autopilot rejoined northbound Highway 1 after charging")
	print("CROSS-STRETCH CHARGER: ahead=%s crossed=%s charged=%s batt=%.0f%% rejoined=%s stretch=%s" % [
		saw_ahead_notice, crossed_to_nepenthe, started_charging, scene.journey.battery, rejoined, scene.road.here.id
	])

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
