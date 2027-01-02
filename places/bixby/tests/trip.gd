extends SceneTree
## Headless tests for live story Trip integration (Slice 2):
## - Live gauges move during driving and walking; road pay credits $6 per 10 miles.
## - Bubuey's breakfast (Mushroom Mocha + Small Fry) restores exact old-game food, water, comfort, and caffeine energy.
## - Hotel sleep at 775 Bush Street restores energy, comfort, and morning breakfast when waking 6-11 AM.
## - Low-need notices fire only when crossing below threshold, without spamming.
## - Owner's freedom principle: empty battery never gates movement or imposes a speed limit; roadside rescue gives +8% and +0.5 h free.
## - N (skip ahead) applies driving updates once and never double-applies across failed fetch or reload.

const Journey := preload("res://journey.gd")

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("TRIP STORY FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var j := Journey.new()
	check(j.open("res://data/journey.json"), "Opens California journey.json")
	while j.card_open():
		j.advance_opening()

	# 1. Driving moves all five gauges and credits $6.00 per 10 miles (16,093.44 m).
	var f0 := j.food
	var w0 := j.water
	var c0 := j.comfort
	var e0 := j.energy
	var b0 := j.battery
	var h0 := j.hour
	var cash0 := j.cash_cents
	var res := j.step_trip(900.0, 20.0, false, true, 18000.0)
	check(j.food < f0 and j.water < w0 and j.comfort < c0 and j.energy < e0 and j.battery < b0, "All five gauges move while driving")
	check(absf(j.hour - (h0 + 0.25)) < 1e-3, "Fifteen minutes on the open road advances the sun by fifteen minutes")
	check(res.road_pay == 600 and j.cash_cents == cash0 + 600 and j.road_pay_cents == 600, "18 km drive pays $6.00 road pay")
	check(res.notices.is_empty(), "No notice while all gauges are comfortable")
	# The nine-kilometre town approach took most of the daylight at the
	# former rate. A quarter of an hour of driving is now an hour in town.
	var town := Journey.new()
	check(town.open("res://data/journey.json"), "Open the town clock fixture")
	var morning := town.hour
	var water_before := town.water
	town.step_trip(900.0, 10.0, false, false, 9000.0)
	check(absf(town.hour - morning - 1.0) < .001, "Breakfast leaves the coast in morning light")
	check(absf((water_before - town.water) - 4.0 * (w0 - j.water)) < .001, "Same thirst per hour in town and at cruise")
	check(absf(town.driven_metres - 9000.0) < .01, "Local time never scales measured driving distance")

	# 2. Bubuey's order restores exact old-game amounts: meal (+72 food), coffee (+18 water, -13 comfort, +18 caffeine energy).
	j.food = 25.0
	j.water = 40.0
	j.comfort = 80.0
	j.energy = 70.0
	j.caffeine = 0.0
	var order := j.pay_order("sm/bubueys")
	check(order.ok, "Bubuey's order succeeds")
	check(j.food == 25.0 and j.water == 40.0, "Payment leaves breakfast to eat")
	check(j.trip.serving("sip").get("name") == "Chagaccino", "A labelled takeaway cup")
	for action in ["eat", "sip"]:
		for i in 3:
			check(j.trip.take_portion(action).get("remaining", -1) == 2 - i, "%s, one portion" % action)
		check(j.trip.take_portion(action).is_empty(), "No more %s" % action)
	check(absf(j.food - 97.0) < 1e-3, "Small Fry (meal) restores +72 food (got %.2f)" % j.food)
	check(absf(j.water - 58.0) < 1e-3, "Mushroom Mocha (coffee) restores +18 water (got %.2f)" % j.water)
	check(absf(j.comfort - 67.0) < 1e-2, "Coffee costs -13 comfort (got %.2f)" % j.comfort)
	check(absf(j.energy - 88.0) < 1e-3 and absf(j.caffeine - 18.0) < 1e-3, "Coffee grants +18 caffeine boost to energy")

	# 3. Hotel sleep at 775 Bush Street (morning breakfast included).
	j.hour = 23.0
	j.day = 1
	j.food = 35.0
	j.water = 30.0
	j.comfort = 45.0
	j.energy = 25.0
	j.caffeine = 8.0
	var slept := j.sleep_at_venue("sf/golden-gate", 8.0)
	check(slept.ok and slept.breakfast_served, "8 h overnight sleep at Golden Gate Hotel includes morning breakfast")
	check(j.day == 2 and absf(j.hour - 7.0) < 1e-3, "Woke at 7:00 AM next day")
	check(absf(j.energy - 100.0) < 1e-3 and absf(j.comfort - 100.0) < 1e-3 and absf(j.food - 100.0) < 1e-3 and absf(j.water - 100.0) < 1e-3, "Hotel sleep + breakfast restored all four body gauges")

	# 4. Low-need notices fire only on threshold crossing.
	j.food = 20.4
	var earlier := j.step_trip(10.0, 0.0, false, false, 0.0)
	check(j.food > 20.0 and earlier.notices.is_empty(), "No early notice after 40 in-game seconds")
	var low1 := j.step_trip(40.0, 0.0, false, false, 0.0)
	check(j.food < 20.0, "The same 200 in-game seconds still cross the food threshold")
	var low2 := j.step_trip(50.0, 0.0, false, false, 0.0)
	check(low1.notices.has("Time for a food stop"), "Low food notice fires when crossing below 20")
	check(low2.notices.is_empty(), "Low food notice does not repeat")

	# 5. Empty battery never strands anyone: rescue gives +8% and +0.5 h free.
	j.battery = 0.0
	var h_pre := j.hour
	var c_pre := j.cash_cents
	var resc := j.rescue_battery()
	check(resc.ok and absf(j.battery - 8.0) < 1e-3 and absf(j.hour - (h_pre + 0.5)) < 1e-3 and j.cash_cents == c_pre, "Roadside rescue gives +8 pct battery and +0.5 h free")

	# 6. N (advance_cut) runs driving updates once and never double-applies after reload.
	var j2 := Journey.new()
	j2.open("res://data/journey.json")
	while j2.card_open(): j2.advance_opening()
	j2.preview_stamps["berkeley"] = true
	var d_before := j2.driven_metres
	var cash_before := j2.cash_cents
	var cut1 := j2.advance_cut() # incline: 5246 m
	check(cut1.ok and cut1.id == "incline" and absf(j2.driven_metres - (d_before + 5246.0)) < 1.0, "N applied incline leg distance (5246 m)")
	var cut2 := j2.advance_cut() # pch: 627 m
	var cut3 := j2.advance_cut() # cross-creek: 15000 m -> total 21,000 m (> 10 miles) -> +$6.00 road pay!
	check(cut2.ok and cut3.ok and j2.cash_cents == cash_before + 600, "Three N cuts (21 km) earned $6.00 road pay")
	# Simulate snapshot/reload and verify applied_legs blocks any re-application even if stamp were cleared.
	var snap := j2.snapshot()
	var j3 := Journey.new()
	j3.open("res://data/journey.json")
	j3.restore(snap)
	var d_snap := j3.driven_metres
	var cash_snap := j3.cash_cents
	j3.preview_stamps["cross-creek"] = false
	var replay := j3.advance_cut()
	check(replay.ok and absf(j3.driven_metres - d_snap) < 1e-3 and j3.cash_cents == cash_snap, "Replaying an already-applied leg after reload never adds distance or road pay twice")

	# Return to an earlier stop with T after arriving in San Francisco, before reaching Fort Point.
	for cp in j3.checkpoints:
		j3.preview_stamps[cp.id] = cp.id not in ["fort-point", "bush"]
	j3.active_scene = "sm"
	j3.driven_metres = 13000.0
	j3.advance_cut()
	var once := j3.snapshot()
	j3.restore(once)
	j3.advance_cut()
	check(j3.preview_stamps["fort-point"] and j3.driven_metres == 15000.0 and j3.cash_cents == cash_snap and j3.hour == once.hour, "Returning to the city and cutting to Fort Point consume a single leg across reload")

	# 7. Service stops data (`data/services.json`): OSM provenance, invented names, charge & restroom interactions.
	var sv_raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/services.json"))
	check(sv_raw is Dictionary and str(sv_raw.get("credit", "")).contains("OpenStreetMap") and str(sv_raw.get("licence", "")).contains("Open Database License"), "services.json records OSM source and ODbL 1.0 licence")
	check(j.service_stops.size() >= 20, "Loaded service stops from data/services.json (%d stops)" % j.service_stops.size())
	var has_charge := false
	var has_fuel := false
	var has_restroom := false
	var has_food := false
	var has_water := false
	var has_lodging := false
	var real_brand_found := false
	for sv in j.service_stops:
		var nm := str(sv.get("name", "")).to_lower()
		for forbidden in ["tesla", "shell", "chevron", "valero", "nepenthe", "deetjen", "ventana", "post ranch", "fernwood", "river inn", "ripplewood", "maiden", "cafe kev"]:
			if nm.contains(forbidden) and not nm.begins_with("ventana ridge"):
				real_brand_found = true
		var kinds: Array = sv.get("services", [])
		if kinds.has("charge"): has_charge = true
		if kinds.has("fuel"): has_fuel = true
		if kinds.has("restroom"): has_restroom = true
		if kinds.has("food") or kinds.has("cafe") or kinds.has("market"): has_food = true
		if kinds.has("water"): has_water = true
		if kinds.has("lodging"): has_lodging = true
	check(has_charge and has_fuel and has_restroom, "services.json covers charging, fuel, and restrooms")
	check(has_food and has_water and has_lodging, "Point F: shipped services.json must cover food, water, and lodging stops along Highway 1")
	check(not real_brand_found, "services.json uses invented names (zero real commercial brands)")
	# Proximity match at Ventana Ridge EV charger (`nepenthe`) -> Charge here -> charges to 100%.
	var charger := j.nearest_service("nepenthe", Vector3(-1326.38, 0.0, -1644.05))
	check(not charger.is_empty() and j.service_label(charger).begins_with("Charge here"), "Charger stop offers 'Charge here'")
	j.battery = 35.0
	var plug := j.use_service(charger)
	check(plug.ok and j.trip.is_charging(), "Using charger begins timed charge")
	var dur := float(plug.duration)
	var done_res := j.step_trip(dur + 0.2, 0.0, false, false, 0.0)
	check(done_res.charge_done and absf(j.battery - 100.0) < 1e-3, "Charging reaches 100 pct")
	# Proximity match at Point Sur Restroom (`point_sur`) -> restores comfort to 100.
	var rr_stop := j.nearest_service("point_sur", Vector3(-1795.65, 0.0, -686.42))
	check(not rr_stop.is_empty() and j.service_label(rr_stop).begins_with("Use restroom"), "Restroom stop offers 'Use restroom'")
	j.comfort = 24.0
	var rr_res := j.use_service(rr_stop)
	check(rr_res.ok and absf(j.comfort - 100.0) < 1e-3, "Restroom restores comfort to 100")

	# 7b. Cross-stretch service lookahead: driving north in partington with low battery finds the real charger in nepenthe.
	j.battery = 18.0
	var nepenthe_offset := Vector2(14016.0 - 17856.0, 17664.0 - 20544.0)
	var picked_ahead := j.pick_service_stop("partington", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), "battery", {}, [{"id": "nepenthe", "offset": nepenthe_offset}])
	check(str(picked_ahead.get("id", "")) == "nepenthe_charge_1" and str(picked_ahead.get("stretch", "")) == "nepenthe", "Cross-stretch lookahead picks real Nepenthe charger from Partington (got %s)" % [picked_ahead.get("id", "")])

	# 7b2. Finding 6: autopilot food, water, and rest stops must match ONLY capable stops, use Trip consume/sleep,
	# charge cash, decline when out of money, and never accept charge/fuel for hunger/thirst/rest.
	check(not j.service_matches_need(charger, "food"), "Finding 6: charger must NOT match food")
	check(not j.service_matches_need(charger, "water"), "Finding 6: charger must NOT match water")
	check(not j.service_matches_need(charger, "energy"), "Finding 6: charger must NOT match energy")
	var fuel_stop := {"id": "f1", "name": "Gas", "stretch": "molera", "at": [0.0, -200.0], "services": ["fuel"]}
	check(not j.service_matches_need(fuel_stop, "food") and not j.service_matches_need(fuel_stop, "water") and not j.service_matches_need(fuel_stop, "energy"), "Finding 6: fuel stop must NOT match food/water/energy")
	var cafe_stop := {"id": "test_cafe", "name": "Coast Cafe", "stretch": "nepenthe", "at": [0.0, -200.0], "services": ["food", "cafe", "water"]}
	var inn_stop := {"id": "test_inn", "name": "Coast Inn", "stretch": "nepenthe", "at": [0.0, -400.0], "services": ["lodging"]}
	check(j.service_matches_need(cafe_stop, "food") and j.service_matches_need(cafe_stop, "water") and not j.service_matches_need(cafe_stop, "energy"), "Finding 6: cafe matches food/water, not lodging")
	check(j.service_matches_need(inn_stop, "energy") and not j.service_matches_need(inn_stop, "food"), "Finding 6: lodging matches energy, not food")
	# Eating at cafe uses Trip.consume, spends cash, and raises food.
	j.cash_cents = 2000
	j.food = 15.0
	var eat_res: Dictionary = j.use_service(cafe_stop, "food")
	check(eat_res.get("ok", false) and j.food > 40.0 and j.cash_cents < 2000, "Finding 6: food service uses Trip.consume, spends cash, and raises food (ok=%s food=%.1f cash=%d)" % [eat_res.get("ok", false), j.food, j.cash_cents])
	# Drinking at cafe uses Trip.consume, spends cash, and raises water.
	var cash_pre_water := j.cash_cents
	j.water = 15.0
	var drink_res: Dictionary = j.use_service(cafe_stop, "water")
	check(drink_res.get("ok", false) and j.water > 45.0 and j.cash_cents < cash_pre_water, "Finding 6: water service uses Trip.consume, spends cash, and raises water (ok=%s water=%.1f cash=%d)" % [drink_res.get("ok", false), j.water, j.cash_cents])
	# No cash -> declines cleanly without raising gauge or going negative.
	j.cash_cents = 0
	j.food = 15.0
	var broke_res: Dictionary = j.use_service(cafe_stop, "food")
	check(not broke_res.get("ok", false) and str(broke_res.get("reason", "")) == "no_cash" and absf(j.food - 15.0) < 0.01 and j.cash_cents == 0, "Finding 6: food service declines when out of cash (res=%s food=%.1f)" % [broke_res, j.food])
	# Resting at lodging uses Trip.sleep + room_rate, spends cash, and raises energy.
	j.cash_cents = 6000
	j.energy = 15.0
	var rest_res: Dictionary = j.use_service(inn_stop, "energy")
	check(rest_res.get("ok", false) and j.energy > 60.0 and j.cash_cents < 6000, "Finding 6: lodging service uses Trip.sleep, spends room_rate, and raises energy (ok=%s energy=%.1f cash=%d)" % [rest_res.get("ok", false), j.energy, j.cash_cents])
	# Lodging with insufficient cash declines.
	j.cash_cents = 500
	j.energy = 15.0
	var broke_rest: Dictionary = j.use_service(inn_stop, "energy")
	check(not broke_rest.get("ok", false) and str(broke_rest.get("reason", "")) == "no_cash" and absf(j.energy - 15.0) < 0.01 and j.cash_cents == 500, "Finding 6: lodging declines when cash < room_rate")
	# Full gauge -> does not spend cash or report ok.
	j.cash_cents = 2000
	j.food = 100.0
	var full_eat: Dictionary = j.use_service(cafe_stop, "food")
	check(not full_eat.get("ok", false) and j.cash_cents == 2000, "Finding 6: full food gauge does not charge or claim success")

	# Point F next-need fallback: if most urgent need (energy) has no reachable stop ahead, fall through to next urgent need (food).
	j.battery = 90.0
	j.energy = 8.0   # 8 / 34 = 0.235 (most urgent)
	j.food = 12.0    # 12 / 22 = 0.545 (second urgent)
	j.water = 90.0
	j.comfort = 90.0
	var saved_stops := j.service_stops.duplicate(true)
	j.set_service_stops([cafe_stop])
	var best_fall: Dictionary = j.pick_best_service_stop("nepenthe", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0))
	check(str(best_fall.get("need", "")) == "food" and str(best_fall.get("stop", {}).get("id", "")) == "test_cafe", "Point F: when most urgent need (energy) has no stop ahead, falls through to next need (food) (got %s)" % [best_fall])
	j.set_service_stops(saved_stops)

	# 7c. Driven distance + N leg distance never double-count; proximity arrival stamps road stops and resets leg_driven_m.
	var jd := Journey.new()
	check(jd.open("res://data/journey.json"), "Fresh journey opens for double-count test")
	while jd.card_open(): jd.advance_opening()
	jd.pay_order("sm/bubueys")
	for _s in 9: # incline .. gorda + king-city (arrives before mcway)
		jd.advance_cut()
	check(jd.active_pin().id == "julia-pfeiffer" and jd.active_pin().stretch == "mcway" and not jd.active_pin().cut and jd.active_pin().allow_cut, "After king-city, next stop is julia-pfeiffer on mcway")
	var dist_at_plaskett := jd.driven_metres
	# Simulate driving 15,000 m north toward Julia Pfeiffer Burns, save/restore mid-leg, then press N.
	jd.add_driven_metres(15000.0)
	var snap_mid := jd.snapshot()
	var jd_reloaded := Journey.new()
	jd_reloaded.open("res://data/journey.json")
	jd_reloaded.restore(snap_mid)
	check(absf(jd_reloaded.leg_driven_m - 15000.0) < 0.1, "leg_driven_m persists across snapshot/restore")
	var cut_jp := jd_reloaded.advance_cut()
	check(cut_jp.ok and cut_jp.id == "julia-pfeiffer", "N advances to julia-pfeiffer")
	check(absf((jd_reloaded.driven_metres - dist_at_plaskett) - 43229.0) < 1.0, "Driving 15 km + N adds exact 43,229 m total, never double-counting (got %.1f)" % (jd_reloaded.driven_metres - dist_at_plaskett))
	check(absf(jd_reloaded.leg_driven_m) < 0.01, "leg_driven_m resets after checkpoint earned")
	# Driving into Bixby viewpoint radius stamps bixby by proximity without N and prevents later N re-count.
	var arr_bix := jd_reloaded.check_proximity(Vector3(-66.0, 87.0, -166.0), "bixby")
	check(arr_bix.get("ok", false) and arr_bix.id == "bixby" and jd_reloaded.applied_legs.get("cut:bixby", false), "Driving to Bixby viewpoint stamps bixby and marks leg applied")

	# 8. Verify live story scene moves gauges & allows free driving even at 0% battery.
	var save_dir := OS.get_cache_dir().path_join("wanderlust-trip-test-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_dir.path_join("trip")
	root.add_child(scene)
	await process_frame
	while scene.journey.card_open():
		scene.act("skip")
	scene.ride.enter(scene.camera)
	scene.journey.battery = 0.0
	var car_start: Vector3 = scene.ride.car.position
	for _i in 60:
		scene.ride.step(1.0 / 60.0, Vector2(0.0, 0.8), false, 0.0, scene.ride.car.position)
	check(scene.ride.car.position.distance_to(car_start) > 2.0, "Empty battery imposes no gate or speed limit on driving")
	# Pressing R at 0% battery triggers free roadside charge rescue.
	scene.act("rescue")
	check(absf(scene.journey.battery - 8.0) < 1e-3, "R at 0 pct battery restores 8 pct via roadside assistance")
	scene.free()
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)

	if ok:
		print("TRIP STORY OK, %d checks" % checks)
	quit(0 if ok else 1)
