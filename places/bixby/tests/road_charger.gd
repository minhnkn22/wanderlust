extends SceneTree
## Headless integration test (part 2 of 2) for uninterrupted cross-stretch G autopilot + service lookahead:
## Starts before the partington -> nepenthe join with 18% battery, engages G ONCE, and drives continuously
## across the join straight to the real OSM charger nepenthe_charge_1 (NO teleport, NO autopilot restart),
## pulls onto the shoulder, charges to 100%, and rejoins northbound Highway 1.
## Passes cleanly in a 3-stretch checkout (skips when the extra 12 stretches are absent).

const STEP_DT := 1.0 / 30.0

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("ROAD CHARGER TEST FAIL: " + what)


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
	if FileAccess.file_exists("res://data/stretches/nepenthe/town/town.json"):
		return "res://data/stretches"
	var home := OS.get_environment("HOME")
	var main_dir := home.path_join("wanderlust/places/bixby/game/data/stretches")
	if FileAccess.file_exists(main_dir.path_join("nepenthe/town/town.json")):
		return main_dir
	return ""


func run() -> void:
	var sdir := _find_stretches_dir()
	if sdir.is_empty():
		print("ROAD CHARGER SKIPPED (only 3 local stretches present; pass --stretches DIR for full 15-stretch test)")
		quit(0)
		return

	var save_dir := OS.get_cache_dir().path_join("wanderlust-charger-test-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_dir.path_join("story")
	root.add_child(scene)
	await process_frame

	scene.journey.data.scenes.big_sur["stretches"] = sdir
	while scene.journey.card_open():
		_press(scene, "skip")
	scene.journey.pay_order("sm/bubueys")
	# Mount Big Sur road directly at partington (200 m before the join into nepenthe).
	scene._mount_scene("big_sur", "partington", Vector3(-1680.0, 165.0, -1575.0))
	scene.journey.active_scene = "big_sur"
	check(scene.road != null and scene.road.here != null and scene.road.here.id == "partington", "Mounted Highway 1 at partington (got %s)" % (scene.road.here.id if (scene.road and scene.road.here) else "none"))

	scene._place_on_road(Vector3(-1680.0, 165.0, -1575.0))
	scene.ride.enter(scene.camera)
	scene.journey.battery = 18.0
	scene.journey.food = 90.0
	scene.journey.water = 90.0
	scene.journey.comfort = 90.0
	scene.journey.energy = 90.0
	_press(scene, "auto")
	check(scene.ride.driver.driving_itself(), "G autopilot engaged once in partington")

	# ONE uninterrupted drive: no teleport, no autopilot restart across the join into nepenthe and straight to nepenthe_charge_1.
	var saw_ahead_notice := false
	var crossed_to_nepenthe := false
	var started_charging := false
	var finished_charging := false
	var rejoined := false
	var sim_s := 0.0
	while sim_s < 700.0: # up to 700 s simulated (~4.6 km highway + driveway + charge + rejoin)
		var pstate: String = scene.ride.driver.parking_state()
		var dt := 0.08 if pstate in ["", "approach"] else STEP_DT
		scene._process(dt)
		sim_s += dt
		if scene._auto_ahead_id == "nepenthe_charge_1":
			saw_ahead_notice = true
		if scene.road.here.id == "nepenthe":
			crossed_to_nepenthe = true
		if scene.journey.trip.is_charging() and str(scene._auto_stop.get("id", "")) == "nepenthe_charge_1":
			started_charging = true
		if started_charging and not scene.journey.trip.is_charging() and scene.journey.battery >= 99.5:
			finished_charging = true
		if finished_charging and pstate == "" and scene.ride.driver.driving_itself() and scene.ride.driver.speed() > 4.0:
			rejoined = true
			break

	check(saw_ahead_notice, "Autopilot looked ahead from partington to nepenthe_charge_1")
	check(crossed_to_nepenthe, "Autopilot crossed the join from partington into nepenthe uninterrupted")
	check(started_charging, "Autopilot drove straight to and started charging at nepenthe_charge_1 without teleport/restart (stretch=%s pos=%s pstate=%s notice=%s)" % [
		scene.road.here.id, scene.ride.car.position, scene.ride.driver.parking_state(), scene.hud._notice
	])
	check(finished_charging, "Charger brought battery to 100%% (got %.1f%%)" % scene.journey.battery)
	check(rejoined, "Autopilot rejoined northbound Highway 1 after charging")
	print("UNINTERRUPTED CROSS-STRETCH CHARGER: ahead=%s crossed=%s charged=%s batt=%.0f%% rejoined=%s stretch=%s" % [
		saw_ahead_notice, crossed_to_nepenthe, started_charging, scene.journey.battery, rejoined, scene.road.here.id
	])

	scene.free()
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)

	if ok:
		print("ROAD CHARGER OK, %d checks" % checks)
	quit(0 if ok else 1)
