extends SceneTree
## Headless integration test for ALL 9 newly playable coastal & valley attractions:
## 1. Malibu Pier (cross-creek): water spot, pier spot, cold brew order, ocean bench sit & sip.
## 2. Santa Barbara (santa-barbara): Stearns Wharf order, table sit, sip, and short rest.
## 3. Pismo Beach (pismo): pull-over arrival, dune boardwalk surf overlook & sunset/linger.
## 4. Piedras Blancas (piedras-blancas): elephant seal boardwalk lookout & talk with Nora.
## 5. Ragged Point (ragged-point): cliffside bluff trail spot, Ragged Point Inn check-in & sleep.
## 6. Gorda (gorda): morning redwood deck overlook & Gorda Springs store supply order.
## 7. King City Supercharger (king-city): Salinas Valley hub entry, 8 charging posts, plug in,
##    Salinas Valley Diner order & eat, plus save/reload mid-stop & northbound exit back to Big Sur.
## 8. Point Lobos (point-lobos): Monterey cypress grove trail & talk with Lee above Carmel Bay.
## 9. Santa Cruz (santa-cruz): West Cliff arrival, Mark Abbott Lighthouse bluff spot & look.

const DT := 1.0 / 60.0

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("ATTRACTIONS TEST FAIL: " + what)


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
	while scene.hud.curtain.busy or scene._restoring_road:
		await process_frame
	await process_frame


func _tick(scene, frames := 6, dt := 0.05) -> void:
	for _i in frames:
		scene._step_line(dt)
		scene.wayside.step(dt)
		await process_frame


func _gesture(scene, key: String, seconds := 3.2) -> void:
	_press(scene, key)
	for _i in roundi(seconds * 20):
		scene.hands.step(0.05, scene.state() == "car")
		scene._step_line(0.05)


func _place_foot(scene, pt: Vector3) -> void:
	if scene.state() == "car":
		scene.ride.driver.release()
		scene.ride.driver.drive.stop()
		scene.ride.leave()
	var y: float = scene.town.footing.floor_height_at(Vector3(pt.x, pt.y + 1.5, pt.z))
	scene.walker.place(Vector3(pt.x, y if is_finite(y) else pt.y, pt.z))
	scene._ease = 1.0
	scene._sync_camera(0.0)


func _clean_dir(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for f in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(f))
	DirAccess.remove_absolute(dir_path)


func _complete_before(scene, stop_id: String) -> void:
	for s: Dictionary in scene.journey.line.stops:
		if str(s.id) == stop_id:
			break
		scene.journey.line.complete_stop(str(s.id), false)
		var cp_id := str(s.get("checkpoint", s.id))
		if scene.journey.preview_stamps.has(cp_id):
			scene.journey.preview_stamps[cp_id] = true


func run() -> void:
	var base := OS.get_cache_dir().path_join("wanderlust-attractions-test-%d" % OS.get_process_id())
	_clean_dir(base)
	DirAccess.make_dir_recursive_absolute(base)

	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = base.path_join("all")
	root.add_child(scene)
	await process_frame
	scene.hud.curtain.seconds = 0.01
	scene.journey.skip_opening()
	scene.journey.cash_cents = 25000
	var line = scene.journey.line

	check(line.stops.size() == 17 and line.playable_stop_count() == 17, "All 17 stops are playable (got %d/%d)" % [line.playable_stop_count(), line.stops.size()])

	# --- 1. Malibu Pier (south_004) ---
	_complete_before(scene, "cross-creek")
	scene._travel("south", "south_004", Vector3(-130.8, 6.6, -134.6))
	await _curtain(scene)
	check(scene._has_attraction_for("cross-creek"), "Malibu Pier attraction mounted on south_004")
	var mw: Vector3 = scene._spot_world("malibu_water")
	var mp: Vector3 = scene._spot_world("malibu_pier")
	var mo: Vector3 = scene.venue_anchor("south/malibu_pier", "order")
	check(mw.is_finite() and mp.is_finite() and mo.is_finite(), "Malibu water, pier, and order points resolved")
	_place_foot(scene, mw)
	await _tick(scene)
	check(line.is_step_done("cross-creek", "water"), "Malibu water spot completed")
	_place_foot(scene, mp)
	await _tick(scene)
	check(line.is_step_done("cross-creek", "pier"), "Malibu pier walk completed")
	_place_foot(scene, mo)
	await _tick(scene)
	check(scene.wayside.find().get("act", "") == "order", "Wayside guides to order cold brew at Malibu")
	_press(scene, "order")
	check(scene.journey.paid_venues.has("south/malibu_pier"), "Ordered cold brew at Malibu Pier")
	var mseats: Dictionary = scene._seats("south/malibu_pier")
	check(mseats.size() >= 1, "Malibu Pier has ocean-view benches (%d)" % mseats.size())
	var ms0: Vector3 = mseats.values()[0].seat.origin
	_place_foot(scene, ms0)
	_press(scene, "use")
	await _tick(scene)
	check(scene.hands.answers("seated_at_table"), "Sat on Malibu Pier bench")
	_gesture(scene, "sip")
	await _tick(scene)
	check(line.is_stop_done("cross-creek"), "Malibu stop completed end-to-end")
	_press(scene, "use")

	# --- 2. Santa Barbara · Stearns Wharf (south_038) ---
	scene._travel("south", "south_038", Vector3(1361.622, 16.502, 676.492))
	await _curtain(scene)
	check(scene._has_attraction_for("santa-barbara"), "Stearns Wharf mounted on south_038")
	var sbo: Vector3 = scene.venue_anchor("south/sb_stearns", "order")
	var sbseats: Dictionary = scene._seats("south/sb_stearns")
	check(sbo.is_finite() and sbseats.size() >= 3, "Stearns Wharf order counter & 3 tables present")
	_place_foot(scene, sbo)
	_press(scene, "order")
	check(scene.journey.paid_venues.has("south/sb_stearns"), "Ordered at Stearns Wharf")
	_place_foot(scene, sbseats.values()[0].seat.origin)
	_press(scene, "use")
	await _tick(scene)
	check(line.is_step_done("santa-barbara", "table"), "Sat at Stearns Wharf table")
	_gesture(scene, "sip")
	# Rest on the wharf bench for 2.2 seconds.
	await _tick(scene, 50, 0.05)
	check(line.is_stop_done("santa-barbara"), "Santa Barbara completed (order, sit, drink, rest)")
	_press(scene, "use")

	# --- 3. Pismo Beach (south_083) ---
	scene._travel("south", "south_083", Vector3(-121.484, 12.588, -498.161))
	await _curtain(scene)
	check(scene._has_attraction_for("pismo"), "Pismo Beach boardwalk mounted on south_083")
	scene.journey.check_proximity(scene.walker.body, "south_083")
	var ps: Vector3 = scene._spot_world("pismo_surf")
	check(ps.is_finite(), "Pismo surf overlook spot resolved")
	_place_foot(scene, ps)
	await _tick(scene, 40, 0.05)
	check(line.is_stop_done("pismo"), "Pismo Beach completed (arrive + boardwalk surf overlook)")

	# --- 4. Piedras Blancas (south_109) ---
	scene._travel("south", "south_109", Vector3(-736.196, 5.175, 331.612))
	await _curtain(scene)
	check(scene._has_attraction_for("piedras-blancas"), "Piedras Blancas rookery mounted on south_109")
	var pbl: Vector3 = scene._spot_world("piedras_lookout")
	var nora: Vector3 = scene._npc_world("nora")
	check(pbl.is_finite() and nora.is_finite(), "Piedras Blancas lookout & Nora resolved")
	_place_foot(scene, pbl)
	await _tick(scene)
	check(line.is_step_done("piedras-blancas", "seals"), "Reached elephant seal lookout")
	_place_foot(scene, nora)
	_press(scene, "use")
	await _tick(scene)
	check(line.is_stop_done("piedras-blancas"), "Talked with Nora and completed Piedras Blancas")

	# --- 5. Ragged Point (south_114) ---
	scene._travel("south", "south_114", Vector3(-472.185, 99.631, -1130.439))
	await _curtain(scene)
	check(scene._has_attraction_for("ragged-point"), "Ragged Point bluff & lodge mounted on south_114")
	var rb: Vector3 = scene._spot_world("ragged_bluff")
	var rci: Vector3 = scene.venue_anchor("south/ragged_lodge", "checkin")
	var rbed: Vector3 = scene.venue_anchor("south/ragged_lodge", "bedside")
	check(rb.is_finite() and rci.is_finite() and rbed.is_finite(), "Ragged Point bluff, check-in & lodge cabin resolved")
	_place_foot(scene, rb)
	await _tick(scene)
	check(line.is_step_done("ragged-point", "bluff"), "Walked Ragged Point bluff trail")
	_place_foot(scene, rci)
	_press(scene, "use")
	check(scene.journey.checked_in_venues.has("south/ragged_lodge"), "Checked in at Ragged Point Inn")
	_place_foot(scene, rbed)
	_press(scene, "use")
	await _tick(scene)
	check(line.is_stop_done("ragged-point"), "Slept at Ragged Point Inn and completed Ragged Point")

	# --- 6. Gorda (big_sur/gorda or central_000) ---
	var has_gorda := FileAccess.file_exists("res://data/stretches/gorda/town/town.json")
	if has_gorda:
		scene._travel("big_sur", "gorda", Vector3(591.314, 102.705, 795.6))
	else:
		scene._travel("central", "central_000", Vector3(302.812, 101.353, 689.351))
	await _curtain(scene)
	check(scene._has_attraction_for("gorda"), "Gorda Springs store & deck mounted")
	var go_spot: Vector3 = scene._spot_world("gorda_overlook")
	var go_ord: Vector3 = scene.venue_anchor("big_sur/gorda_store", "order")
	check(go_spot.is_finite() and go_ord.is_finite(), "Gorda overlook & store counter resolved")
	_place_foot(scene, go_spot)
	await _tick(scene)
	check(line.is_step_done("gorda", "morning"), "Stepped out at Gorda deck")
	_place_foot(scene, go_ord)
	_press(scene, "order")
	await _tick(scene)
	check(line.is_stop_done("gorda"), "Picked up supplies at Gorda Springs store")

	# --- 7. King City Supercharger & Diner (scene: king_city) ---
	check(line.current_stop().id == "king-city", "Next stop after Gorda is king-city (got %s)" % line.current_stop().get("id", ""))
	if has_gorda:
		var dg: Vector3 = scene.route.detour_goal("big_sur", "gorda", "king-city")
		check(dg.is_finite(), "Big Sur Gorda has active detour goal to King City when king-city is next")
		check(not scene.route.detour_goal("big_sur", "gorda", "bixby").is_finite(), "Highway 1 does not detour to King City when heading elsewhere")
	scene._travel("king_city")
	await _curtain(scene)
	check(scene._mounted_scene == "king_city" and scene._has_attraction_for("king-city"), "King City hub scene and plaza mounted")
	var kch: Vector3 = scene._nearest_attraction_charger_world()
	var kord: Vector3 = scene.venue_anchor("king_city/diner", "order")
	var kseats: Dictionary = scene._seats("king_city/diner")
	check(kch.is_finite() and kord.is_finite() and kseats.size() >= 4, "King City chargers, diner counter, and 4 patio tables resolved")
	scene.journey.battery = 42.0
	_place_foot(scene, kch)
	_press(scene, "use")
	await _tick(scene)
	check(scene.journey.trip.is_charging() and line.is_step_done("king-city", "plug"), "Plugged in at King City Supercharger")
	# Save & reload mid-stop at King City!
	scene._save_now()
	var kc_save: String = str(scene.saves)
	scene.free()
	scene = load("res://story.tscn").instantiate()
	scene.saves = kc_save
	root.add_child(scene)
	await process_frame
	await _curtain(scene)
	line = scene.journey.line
	check(scene._mounted_scene == "king_city" and line.current_step_key() == "king-city/eat", "Mid-stop King City reload opens on king-city/eat (got %s / %s)" % [scene._mounted_scene, line.current_step_key()])
	_place_foot(scene, scene.venue_anchor("king_city/diner", "order"))
	if scene.journey.trip.is_charging():
		scene.journey.trip.stop_charge()
	_press(scene, "order")
	check(scene.journey.paid_venues.has("king_city/diner"), "Ordered lunch at Salinas Valley Diner")
	_gesture(scene, "eat")
	await _tick(scene)
	check(line.is_stop_done("king-city"), "Completed King City Supercharger & Diner stop")
	# Verify northbound exit from King City leads back to Big Sur / central!
	var kc_exit: Dictionary = scene.route.find_exit("king_city", "", 1)
	check(not kc_exit.is_empty() and kc_exit.to.scene in ["big_sur", "central"], "King City northbound exit returns to Highway 1 (%s)" % str(kc_exit.get("to", {}).get("scene", "")))

	# --- 8. Point Lobos (north_004) ---
	_complete_before(scene, "point-lobos")
	scene._travel("north", "north_004", Vector3(-702.418, 25.775, 129.075))
	await _curtain(scene)
	check(scene._has_attraction_for("point-lobos"), "Point Lobos cypress grove mounted on north_004")
	var plt: Vector3 = scene._spot_world("point_lobos_trail")
	var lee: Vector3 = scene._npc_world("lee")
	check(plt.is_finite() and lee.is_finite(), "Point Lobos trail & Lee resolved")
	_place_foot(scene, plt)
	await _tick(scene)
	check(line.is_step_done("point-lobos", "cypress"), "Walked under Monterey cypresses")
	_place_foot(scene, lee)
	_press(scene, "use")
	await _tick(scene)
	check(line.is_stop_done("point-lobos"), "Talked with Lee and completed Point Lobos")

	# --- 9. Santa Cruz (north_026) ---
	scene._travel("north", "north_026", Vector3(-311.032, 26.832, 269.92))
	await _curtain(scene)
	check(scene._has_attraction_for("santa-cruz"), "Santa Cruz West Cliff & Lighthouse mounted on north_026")
	scene.journey.check_proximity(scene.walker.body, "north_026")
	var wc: Vector3 = scene._spot_world("west_cliff")
	check(wc.is_finite(), "West Cliff lookout spot resolved")
	_place_foot(scene, wc)
	scene.yaw += 0.7
	await _tick(scene)
	check(line.is_stop_done("santa-cruz"), "Completed Santa Cruz West Cliff & Lighthouse stop")

	scene.free()
	_clean_dir(base)
	if ok:
		print("ATTRACTIONS OK, %d checks" % checks)
	quit(0 if ok else 1)
