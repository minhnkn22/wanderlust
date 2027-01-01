extends SceneTree
## Headless assisted run over real Highway 1 stretches (`point_sur` -> `little_sur`):
## - Tests last-reachable stop selection from a low battery.
## - Drives under G from a low battery (14%) with live traffic on real Highway 1:
##   1. Refuses the first charger with G -> drives past without asking again until the next stop.
##   2. Pulls smoothly off real Highway 1 onto a clear shoulder at the next charger, announces why,
##      charges to 100%, signals, waits for a traffic gap, rejoins smoothly, and continues north.
## - Reports: number of stops, largest sideways acceleration, largest lateral jerk, time from lane to bay, contacts (0).

const Contact := preload("res://addons/anka_world/vehicles/contact.gd")
const Network := preload("res://addons/anka_world/streets/network.gd")
const Parking := preload("res://addons/anka_world/streets/parking.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")

const DT := 1.0 / 60.0

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("PULL-IN TEST FAIL: " + what)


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


func _find_clear_highway_stops(scene, lane_id: int, min_s: float, count: int, spacing: float) -> Array:
	var net: Network = scene.road.here.net
	var ground = scene.road.here.town.footing
	var traffic: Traffic = scene.ride.traffic
	var half: Vector2 = scene.ride.driver._half
	var found := []
	var s := min_s
	var max_s := net.length(lane_id) - 45.0
	while s < max_s and found.size() < count:
		var pt := net.point(lane_id, s)
		var turn := Parking.turnout(net, ground, traffic, scene.ride.driver.kind, half, pt, {
			"from_lane": lane_id,
			"from_s": maxf(0.0, s - 120.0),
			"allow_kerb_fallback": false,
			"search_radius": 35.0,
		})
		if turn.get("ok", false) and turn.clear_of_lane:
			found.append({"s": float(turn.bay_s), "pos": turn.bay.origin})
			s = float(turn.bay_s) + spacing
		else:
			s += 15.0
	return found


## What the engine itself complains of: things asked where they stand after their place has gone.
class Heard extends Logger:
	var lost := 0
	func _log_error(_function, _file, _line, code, _why, _editor, _type, _traces) -> void:
		if "is_inside_tree" in code: lost += 1


func run() -> void:
	var heard := Heard.new()
	OS.add_logger(heard)
	var save_dir := OS.get_cache_dir().path_join("wanderlust-pullin-test-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_dir.path_join("pullin")
	root.add_child(scene)
	await process_frame
	while scene.journey.card_open():
		_press(scene, "skip")

	# Enter real Highway 1 (`big_sur` -> `point_sur`).
	scene._travel("big_sur", "point_sur", Vector3(1490.0, 35.0, 876.0), false)
	await _curtain(scene)
	check(scene.road != null and scene.road.here != null and scene.road.here.id == "point_sur", "Loaded real Highway 1 point_sur stretch")
	check(heard.lost == 0, "Nothing of the town left at once is asked for its place any more (%d)" % heard.lost)

	# Pick a long northbound 3.66 m highway lane on point_sur (lane 117 or 121 or 125 or 127).
	var net: Network = scene.road.here.net
	var best_lane := -1
	var best_len := 0.0
	var hw_stops := []
	for id in net.lanes.size():
		if net.is_turn(id) or float(net.lanes[id].width) < 3.5:
			continue
		var l := net.length(id)
		if l < 500.0:
			continue
		# Northbound along Highway 1 in Big Sur heads roughly northwest (-X, -Z).
		var w := net.way(id, 40.0)
		if w.z >= -0.2:
			continue
		var cands := _find_clear_highway_stops(scene, id, 120.0, 2, 160.0)
		if cands.size() >= 2 and l > best_len:
			best_len = l
			best_lane = id
			hw_stops = cands
	check(best_lane >= 0 and hw_stops.size() >= 2, "Found real Highway 1 northbound lane (%d) with >= 2 clear shoulders (%d found)" % [best_lane, hw_stops.size()])
	if best_lane < 0 or hw_stops.size() < 2:
		scene.free()
		quit(1)
		return

	# Place the car on that real Highway 1 lane ahead of the two stops, seated, low battery (14%).
	var start_s := maxf(25.0, float(hw_stops[0].s) - 110.0)
	var start_p := net.point(best_lane, start_s)
	var start_w := net.way(best_lane, start_s)
	scene.ride.enter(scene.camera)
	scene.ride.set_down(Transform3D(Basis.looking_at(Vector3(start_w.x, 0.0, start_w.z).normalized()), start_p))
	scene.walker.body = scene.ride.car.position
	scene.journey.battery = 14.0

	# Register two test chargers along this real stretch (plus keep existing OSM services).
	var s1_pos: Vector3 = hw_stops[0].pos
	var s2_pos: Vector3 = hw_stops[1].pos
	var custom_stops: Array = scene.journey.service_stops.duplicate(true)
	custom_stops.append({
		"id": "ps_charge_1",
		"name": "Point Sur South · Coastline Charge",
		"stretch": "point_sur",
		"at": [s1_pos.x, s1_pos.z],
		"services": ["charge"],
		"radius": 28.0,
	})
	custom_stops.append({
		"id": "ps_charge_2",
		"name": "Point Sur North · Coastline Charge",
		"stretch": "point_sur",
		"at": [s2_pos.x, s2_pos.z],
		"services": ["charge"],
		"rest_after_charge_min": 25,
		"radius": 28.0,
	})
	scene.journey.set_service_stops(custom_stops)

	# 1. Verify "last stop that still reaches" logic:
	#    At 14% (~69 km range), both stops are well within range -> picks the FURTHER stop (ps_charge_2).
	var pick_far: Dictionary = scene.journey.pick_service_stop("point_sur", scene.ride.car.position, -scene.ride.car.basis.z, "battery", {})
	check(str(pick_far.get("id", "")) == "ps_charge_2", "At 14 pct battery, picks last reachable stop ps_charge_2 (got %s)" % str(pick_far.get("id", "")))
	#    At 0.85% (~4.19 km range -> safe_m = 186 m), only ps_charge_1 (~110 m) is inside safe_m -> picks ps_charge_1!
	scene.journey.battery = 0.85
	var pick_near: Dictionary = scene.journey.pick_service_stop("point_sur", scene.ride.car.position, -scene.ride.car.basis.z, "battery", {})
	check(str(pick_near.get("id", "")) == "ps_charge_1", "When only first charger is within reserve, picks ps_charge_1 (got %s)" % str(pick_near.get("id", "")))

	# 2. Engage G autopilot at 0.85% battery (picks ps_charge_1 first), with live traffic behind!
	var follower: Dictionary = scene.ride.traffic.add({}, best_lane, maxf(5.0, start_s - 25.0))
	check(not follower.is_empty(), "Spawned live traffic car behind player on real Highway 1")
	_press(scene, "auto")
	check(scene.ride.driver.driving_itself(), "G engaged autopilot on Highway 1")

	# Step a few frames so _step_auto_service triggers pull-in to ps_charge_1.
	for _i in 10:
		scene._process(DT)
	check(scene.ride.driver.parking_state() == "approach" and str(scene._auto_stop.get("id", "")) == "ps_charge_1", "G began pulling in to ps_charge_1 (state=%s, stop=%s)" % [scene.ride.driver.parking_state(), str(scene._auto_stop.get("id", ""))])
	check(scene.hud._notice.contains("low battery"), "One-line pull-in notice states reason: " + scene.hud._notice)

	# 3. Player presses G to REFUSE ps_charge_1 -> drives on, does not ask again for ps_charge_1, then stops at ps_charge_2!
	_press(scene, "auto")
	check(scene._refused_stops.get("ps_charge_1", false), "G refusal recorded ps_charge_1")
	check(not scene._auto_pending, "Refusing a stop cancels its pending service")
	check(scene.ride.driver.driving_itself(), "Autopilot continues driving on after refusing ps_charge_1")
	check(scene.hud._notice.contains("Passing"), "One-line refusal notice shown: " + scene.hud._notice)

	# Restore battery to 14% so it safely reaches ps_charge_2 (~270 m ahead), pull in, charge to 100%, and rejoin!
	scene.journey.battery = 14.0
	var m := {
		"stops": 0,
		"rejoined": false,
		"max_a_lat": 0.0,
		"max_j_lat": 0.0,
		"pull_time": 0.0,
		"join_time": 0.0,
	}
	var saw_pull_in_2 := false
	var saw_unplug_hint := false
	var decline := OS.get_cmdline_user_args().has("decline")
	var offered := false
	var rested := 0
	var charged_at := 0.
	var charged_cash := 0
	var contacts := 0
	scene.ride.pulled_in.connect(func(_s):
		# At this point the last moving frame has not reached Trip.step yet.
		check(not scene.journey.trip.is_charging(), "Count the last displacement before plugging in")
		m.stops += 1
		var st: Dictionary = scene.ride.driver.last_lateral_stats()
		m.max_a_lat = maxf(m.max_a_lat, float(st.max_lat_accel))
		m.max_j_lat = maxf(m.max_j_lat, float(st.max_lat_jerk))
		m.pull_time = float(st.pull_time))
	scene.ride.rejoined.connect(func():
		m.rejoined = true
		var st: Dictionary = scene.ride.driver.last_lateral_stats()
		m.max_a_lat = maxf(m.max_a_lat, float(st.max_lat_accel))
		m.max_j_lat = maxf(m.max_j_lat, float(st.max_lat_jerk))
		m.join_time = float(st.join_time))

	for _step in 9000: # up to 150 s simulated time (approach + pull-off + ~35 s charge + gap wait + rejoin)
		var actual_hour: float = scene.journey.hour
		scene._process(DT)
		if scene._auto_rest_min > 0 and not offered:
			offered = true
			charged_at = scene.journey.hour
			charged_cash = scene.journey.cash_cents
			check(scene.ride.driver.parking_state() == "parked" and scene.journey.battery == 100., "Offer only after a full charge")
			check(scene.hud._notice.contains("25 min") and scene.hud._notice.contains("G"), "Explain the optional break")
			if decline: _press(scene, "auto")
		if scene.journey.hour - actual_hour > .25: rested += 1
		if str(scene._auto_stop.get("id", "")) == "ps_charge_1":
			check(false, "Must NOT ask again for refused stop ps_charge_1")
			break
		if str(scene._auto_stop.get("id", "")) == "ps_charge_2":
			saw_pull_in_2 = true
			if scene.journey.trip.is_charging():
				var inter_chg: Dictionary = scene._nearest_interaction()
				if str(inter_chg.get("label", "")).begins_with("Unplug"):
					saw_unplug_hint = true
		for v in scene.ride.traffic.vehicles:
			if v.away or (scene.ride.driver.me and is_same(v, scene.ride.driver.me)):
				continue
			var vp := Traffic.flat(scene.ride.traffic.pose(v))
			if Contact.overlap(scene.ride.driver.pose, vp, scene.ride.driver._half, Traffic._half(v)).depth > 0.05:
				contacts += 1
		if m.rejoined:
			break

	check(saw_pull_in_2, "Autopilot pulled in at next stop ps_charge_2 without re-asking ps_charge_1")
	check(offered and scene._auto_rest_min == 0, "Finish the break decision before leaving")
	check(rested == (0 if decline else 1), "Take exactly one break unless G declines it")
	var waited := fposmod(float(scene.journey.hour) - charged_at, 24.)
	check(absf(waited - (0. if decline else 25./60.)) < .05, "Only the selected rest advances the clock")
	check(scene.journey.cash_cents == charged_cash, "A rest in the car has no lodging fee")
	check(saw_unplug_hint, "Point E: unplugging via E stays available while charging at active automatic stop")
	check(m.stops == 1, "Completed 1 charging stop on real Highway 1 (got %d)" % m.stops)
	check(scene.journey.battery >= 99.0, "Charged battery to 100 pct before rejoining (got %.1f)" % scene.journey.battery)
	check(m.rejoined and scene.ride.driver.driving_itself(), "Signalled, waited for gap, rejoined Highway 1, and resumed autopilot")
	check(contacts == 0, "Zero contacts with traffic over real Highway 1 run (contacts=%d)" % contacts)
	check(m.max_a_lat <= Network.LATERAL, "Peak sideways accel %.2f <= %.2f m/s^2" % [m.max_a_lat, Network.LATERAL])
	check(m.max_j_lat <= 2.8, "Peak sideways jerk %.2f <= 2.8 m/s^3" % m.max_j_lat)
	print("HIGHWAY 1 ASSISTED METRICS: stops=%d, max_a_lat=%.2f m/s^2, max_j_lat=%.2f m/s^3, pull_time=%.2f s, join_time=%.2f s, contacts=%d, battery=%.1f" % [
		m.stops, m.max_a_lat, m.max_j_lat, m.pull_time, m.join_time, contacts, scene.journey.battery,
	])

	# Point E: while parked at an active non-charging automatic stop (e.g. food stop), pressing E must NOT
	# offer or perform a second service (must not double-charge cash).
	var food_pos: Vector3 = scene.ride.car.position
	var food_stop := {
		"id": "ps_food_e_test",
		"name": "Point Sur · Coastline Kitchen",
		"stretch": "point_sur",
		"at": [food_pos.x, food_pos.z],
		"services": ["food", "water"],
		"radius": 28.0,
	}
	var stops_e: Array = scene.journey.service_stops.duplicate(true)
	stops_e.append(food_stop)
	scene.journey.set_service_stops(stops_e)
	scene.ride.driver.release()
	scene.ride.driver.drive.stop()
	scene.walker.body = food_pos
	scene._auto_stop = food_stop
	scene._auto_need = "food"
	scene._auto_wait = 1.0
	scene.journey.cash_cents = 5000
	scene.journey.food = 15.0
	# With the whole trip on autopilot one gets out for it instead: tests/take_time.gd, restroom.
	scene.pilot.stop(true)
	scene._serve_parked_car()
	var cash_after_auto: int = scene.journey.cash_cents
	var food_after_auto: float = scene.journey.food
	check(cash_after_auto < 5000 and food_after_auto > 15.0, "Point E setup: automatic food service ran once")
	var inter_e: Dictionary = scene._nearest_interaction()
	check(inter_e.is_empty(), "Point E: _nearest_interaction must NOT offer active automatic stop during service (got %s)" % [inter_e])
	scene.act("use")
	check(scene.journey.cash_cents == cash_after_auto, "Point E: pressing E during automatic service must NOT double-charge cash (%d vs %d)" % [scene.journey.cash_cents, cash_after_auto])
	scene._auto_stop = {}
	scene._auto_need = ""
	scene._auto_wait = 0.0

	scene.free()
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)

	if ok:
		print("PULL-IN OK, %d checks" % checks)
	quit(0 if ok else 1)
