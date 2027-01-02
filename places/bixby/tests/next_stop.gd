extends SceneTree
## Headless end-to-end test for the "Next stop" line of stops and contextual lessons:
## 1. Data & wording checks (17 stops: 8 playable + 9 dormant; never "mission"/"quest"/"objective"; no raw {action} leaks).
## 2. Full in-order playthrough of every step of every playable stop (Dewey, Bubuey's, Incline, PCH,
##    Julia Pfeiffer Burns, Bixby, Fort Point, Bush Street), with unbuilt stops skipped by N.
## 3. Out-of-order steps within stops (Dewey, Bixby, Bush) and out-of-order stops across the trip (PCH before Bubuey's).
## 4. Save & reload mid-stop at each of the 8 playable stops, plus disabling lessons across save/reload.
## 5. Pre-line old save compatibility (v1 halfway at Incline, v2 at Fort Point) keeping all stamps and asking only next open step.
## 6. Skipping stops with N (never asked again).
## 7. Use the real keys, portions, table and car window. servings.gd also reloads between bite and sip.

const Keep := preload("res://addons/anka_world/interface/keep.gd")
const DT := 1.0 / 60.0
const FORBIDDEN := ["mission", "quest", "objective"]

## From beside the bedroom's shut door to the street, in the metres of the house: the venue tells it, and tests/dewey_house.gd walks it too.
var WAY_OUT: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json")).way_out
var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("NEXT STOP TEST FAIL: " + what)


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


func _tick(scene, frames := 3, dt := 0.05) -> void:
	for _i in frames:
		scene._step_line(dt)
		if _i >= frames - 3:
			scene.hud.show_now(dt)
			await process_frame


func _curtain(scene) -> void:
	await process_frame
	while scene.hud.curtain.busy or scene._restoring_road:
		await process_frame
	await process_frame


func _walk(scene, to: Vector3) -> float:
	var left := INF
	for _i in 1200:
		var way := Vector2(to.x - scene.walker.body.x, to.z - scene.walker.body.z)
		left = way.length()
		if left < 0.3:
			break
		scene.walker.step(DT, Vector2(0, 1), atan2(-way.x, -way.y), 1.4)
		scene._step_line(DT)
	return left


func _board(scene) -> void:
	_press(scene, "enter")
	var spent := 0.0
	while scene.state() != "car" and spent < 6.0:
		scene._walk_to_door(DT, Vector2.ZERO)
		scene._show_you(DT)
		spent += DT
	while scene._crossing != "" and spent < 9.0:
		scene.ride.step(DT)
		scene._show_you(DT)
		spent += DT


func _clean_dir(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for f in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(f))
	DirAccess.remove_absolute(dir_path)


func _open_story(save_prefix: String) -> Node3D:
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_prefix
	root.add_child(scene)
	return scene


func _check_clean_hud(scene, tag: String) -> void:
	var combined: String = (str(scene.hud.cue.text) + "\n" + str(scene.hud.card.text) + "\n" + str(scene.hud.hint.text) + "\n" + str(scene.hud.lesson.text)).to_lower()
	for bad in FORBIDDEN:
		check(not combined.contains(bad), "%s: HUD must never say '%s' (got: %s)" % [tag, bad, combined])
	check(not combined.contains("{") and not combined.contains("}"), "%s: HUD must not leak raw {action} placeholder (got: %s)" % [tag, combined])


func _skip_opening(scene) -> void:
	while scene.journey.card_open():
		_press(scene, "skip")
	await _tick(scene)


func run() -> void:
	var base := OS.get_cache_dir().path_join("wanderlust-next-stop-test-%d" % OS.get_process_id())
	_clean_dir(base)
	DirAccess.make_dir_recursive_absolute(base)

	var selected := OS.get_cmdline_user_args()
	if selected.is_empty() or "order" in selected: await test_in_order(base.path_join("in-order"))
	if selected.is_empty() or "explore" in selected: await test_out_of_order(base.path_join("out-of-order"))
	if selected.is_empty() or "save" in selected: await test_saves_at_each_stop(base.path_join("per-stop"))
	if selected.is_empty() or "older" in selected: await test_old_saves(base.path_join("old-saves"))
	if selected.is_empty() or "skip" in selected: await test_skip_by_n(base.path_join("skip-n"))
	if selected.is_empty() or "window" in selected: await test_window(base.path_join("window"))

	_clean_dir(base)
	if ok and checks > 0:
		print("NEXT STOP OK, %d checks" % checks)
	quit(0 if (ok and checks > 0) else 1)


func _gesture(scene, key: String, seconds := 3.2) -> void:
	_press(scene, key)
	for i in roundi(seconds * 20):
		scene.hands.step(0.05, scene.state() == "car")
		scene._step_line(0.05)


func _leave(scene) -> void:
	if scene.state() == "car": _press(scene, "leave")
	# The player may still have an arm on the sill. This test disables
	# processing, so tick the normal hand-off before the door animation.
	for i in 180:
		if not scene._to_leave: break
		scene._process(DT)
	for i in 150:
		if scene._crossing == "": break
		scene._show_you(DT)
	check(scene._crossing == "" and scene.state() == "foot", "Stepped out on foot")


func _eat_at_court(scene, lessons := false) -> void:
	var line = scene.journey.line
	# A streamed room can be replaced between frames. Keep a position,
	# never the object that owns this particular instance of the table.
	var bench: Vector3 = scene.venue_anchor("sm/bubueys", "seat")
	await _tick(scene, 22)
	check(line.current_step_key() == "berkeley/sit" and not scene.journey.stamps.has("berkeley"), "The receipt leaves the bench to find")
	if lessons: check(line.current_lesson().get("id") == "sit" and scene.hud.lesson.text.contains("E"), "The picnic seat teaches E")
	# The fixture skipped the drive and the walk. Finish the old door camera
	# interpolation too, so the streaming eye is actually back at the table.
	scene.walker.place(Vector3(bench.x, scene.town.footing.floor_height_at(bench), bench.z))
	scene._ease = 1.0
	scene._sync_camera(0.0)
	scene._show_places(scene.walker.body)
	check(not scene._seats("sm/bubueys").is_empty(), "The court is loaded at the seat")
	_press(scene, "use")
	await _tick(scene, 22)
	check(line.current_step_key() == "berkeley/eat" and scene.hands.answers("seated_at_table"), "Sat at the court table")
	if lessons: check(line.current_lesson().get("id") == "eat_sip" and scene.hud.lesson.text.contains("3") and scene.hud.lesson.text.contains("4"), "Breakfast teaches the two portion keys")
	_gesture(scene, "eat")
	check(not line.is_stop_done("berkeley"), "Breakfast still needs a drink")
	_gesture(scene, "sip")
	check(scene.journey.stamps.has("berkeley"), "Breakfast earned a stamp on the first sip")
	_press(scene, "use")
	await _tick(scene, 22)
	check(not scene.hands.answers("seated_at_table"), "Stand and carry the cup")


func _buy_and_eat(scene) -> void:
	scene._place_in_town("sm/bubueys", Vector3.INF)
	_leave(scene)
	scene.walker.place(scene.venue_anchor("sm/bubueys", "order"))
	scene._ease = 1.0
	scene._sync_camera(0.0)
	scene._show_places(scene.walker.body)
	_press(scene, "order")
	await _eat_at_court(scene)


func test_in_order(prefix: String) -> void:
	var scene := _open_story(prefix)
	await process_frame
	var line = scene.journey.line

	# 1. Data audit: 17 stops (8 playable + 9 dormant), no forbidden terms.
	check(line.stops.size() == 17, "journey.json has all 17 stops (got %d)" % line.stops.size())
	check(line.playable_stop_count() == 8, "Exactly 8 stops are playable today (got %d)" % line.playable_stop_count())
	var playable_ids := []
	var dormant_ids := []
	for s: Dictionary in line.stops:
		var steps: Array = s.get("steps", [])
		check(steps.size() >= 1 and steps.size() <= 4, "Stop %s has 1..4 steps (%d)" % [s.id, steps.size()])
		if bool(s.get("playable", true)):
			playable_ids.append(s.id)
		else:
			dormant_ids.append(s.id)
		var txt := (str(s.name) + " " + " ".join(steps.map(func(st): return str(st.get("text", ""))))).to_lower()
		for bad in FORBIDDEN:
			check(not txt.contains(bad), "Stop %s data never uses '%s'" % [s.id, bad])
	check(playable_ids == ["dewey", "berkeley", "incline", "pch", "julia-pfeiffer", "bixby", "fort-point", "bush"], "Playable stops match specification: %s" % [playable_ids])
	check(dormant_ids.has("king-city") and dormant_ids.size() == 9, "Dormant stops include king-city (9 total): %s" % [dormant_ids])
	for l: Dictionary in line.lessons:
		var lt := str(l.get("text", "")).to_lower()
		for bad in FORBIDDEN:
			check(not lt.contains(bad), "Lesson %s never uses '%s'" % [l.id, bad])

	await _skip_opening(scene)

	# --- Stop 1: Dewey Street (look -> door -> car) ---
	check(line.current_step_key() == "dewey/look", "Starts at dewey/look (got %s)" % line.current_step_key())
	check(scene.hud.cue.text.contains("Next stop") and scene.hud.cue.text.contains("Dewey Street") and scene.hud.cue.text.contains("Look around"), "Cue shows Next stop · Dewey Street · Look around: " + scene.hud.cue.text)
	check(line.current_lesson().get("id", "") == "look" and scene.hud.lesson.text.contains("Look around"), "Look lesson has a card")
	_check_clean_hud(scene, "dewey/look")

	# Look round
	scene.yaw += 0.6
	await _tick(scene, 4, 0.25)
	check(line.is_step_done("dewey", "look") and line.current_step_key() == "dewey/door", "Turning completes dewey/look -> dewey/door")
	check(line.knows_lesson("look"), "Look lesson marked known once done")

	# Open door and walk outside
	var home = scene.shells["sm/dewey"]
	_walk(scene, home.frame * Vector3(WAY_OUT[0][0], 0, WAY_OUT[0][1]))
	await _tick(scene)
	check(line.current_lesson().get("id", "") == "door" and scene.hud.lesson.text.contains("E"), "Door lesson appears beside shut door with resolved key cap")
	_press(scene, "use")
	check(home.door_open(), "Door opened on E")
	for at in WAY_OUT.slice(0, 5):
		_walk(scene, home.frame * Vector3(at[0], 0, at[1]))
		scene._step_line(DT)
	_press(scene, "use")
	for at in WAY_OUT.slice(5):
		_walk(scene, home.frame * Vector3(at[0], 0, at[1]))
		scene._step_line(DT)
	await _tick(scene)
	check(line.is_step_done("dewey", "door") and line.current_step_key() == "dewey/car", "Stepping outside completes dewey/door -> dewey/car")

	# Get into the car
	var beside_car: Vector3 = scene.ride.car.global_transform * Vector3(1.7, 0, 0)
	_walk(scene, beside_car)
	await _tick(scene)
	check(line.current_lesson().get("id", "") == "enter" and scene.hud.lesson.text.contains("F"), "Enter-car lesson appears beside car")
	_board(scene)
	await _tick(scene)
	check(line.is_stop_done("dewey") and line.current_stop().id == "berkeley", "Getting in finishes Dewey Street -> Bubuey's")

	# --- Stop 2: Bubuey's (arrive -> order) ---
	check(line.current_step_key() == "berkeley/arrive", "Next step is berkeley/arrive")
	check(scene.hud.cue.text.contains("Next stop") and scene.hud.cue.text.contains("Bubuey's"), "Cue shows Next stop · Bubuey's")
	_check_clean_hud(scene, "berkeley/arrive")
	# Move to Bubuey's bay
	var bub_bay: Vector3 = scene.venue_anchor("sm/bubueys", "bay")
	scene.ride.set_down(Transform3D(Basis(Vector3.UP, scene.shells["sm/bubueys"].turn("bay")), bub_bay))
	scene.walker.body = bub_bay
	scene._show_places(bub_bay)
	await _tick(scene)
	check(line.is_step_done("berkeley", "arrive") and line.current_step_key() == "berkeley/order", "Arriving at Bubuey's completes arrive -> order")

	# Get out, walk to counter, order breakfast
	_leave(scene)
	var order_pt: Vector3 = scene.venue_anchor("sm/bubueys", "order")
	scene.walker.place(Vector3(order_pt.x, scene.town.footing.floor_height_at(order_pt), order_pt.z))
	await _tick(scene)
	check(line.current_lesson().get("id", "") == "order", "Order lesson appears at Bubuey's counter")
	_press(scene, "order")
	await _eat_at_court(scene, true)
	check(line.is_stop_done("berkeley") and line.current_stop().id == "incline", "Breakfast finishes Bubuey's -> California Incline")
	scene.ride.enter(scene.camera)

	# --- Stop 3: California Incline (reach) ---
	check(line.current_step_key() == "incline/reach", "Next step is incline/reach")
	var incline_at := Vector3(-3975.1, 0.0, 229.9)
	scene._place_in_town("", incline_at)
	scene.journey.check_proximity(scene.walker.body)
	await _tick(scene, 22)
	check(line.current_step_key() == "incline/window" and line.current_lesson().get("id") == "window", "Window lesson comes on the Incline")
	_gesture(scene, "window")
	check(line.is_stop_done("incline") and line.current_stop().id == "pch", "Window down -> Pacific Coast Highway")

	# --- Stop 4: Pacific Coast Highway (reach -> photo) ---
	var pch_at := Vector3(-4451.7, 0.0, -168.3)
	scene._place_in_town("", pch_at)
	scene.journey.check_proximity(scene.walker.body)
	await _tick(scene, 22)
	check(line.current_step_key() == "pch/arm" and line.current_lesson().get("id") == "arm", "K lesson at the first sight of the sea")
	_gesture(scene, "arm")
	await _tick(scene, 22)
	check(line.is_step_done("pch", "reach") and line.current_step_key() == "pch/photo", "Arm on sill -> photo")
	check(line.current_lesson().get("id", "") == "photo" and scene.hud.lesson.text.contains("7"), "Photo lesson shows at PCH")
	_press(scene, "photo")
	await _tick(scene)
	check(line.is_stop_done("pch") and line.current_stop().id == "cross-creek", "Photographing finishes PCH -> Malibu (dormant)")
	check(not bool(line.current_stop().playable) and not scene.hud.cue.text.contains("Ride ahead"), "Malibu offers clean highway cue without Ride ahead")

	# --- Unbuilt stops skipped by N: Malibu -> Santa Barbara -> Pismo -> Piedras Blancas -> Ragged Point -> Gorda (+ dormant King City) ---
	for unbuilt_id in ["cross-creek", "santa-barbara", "pismo", "piedras-blancas", "ragged-point", "gorda"]:
		check(line.current_stop().id == unbuilt_id, "Before N, current stop is %s (got %s)" % [unbuilt_id, line.current_stop().get("id", "")])
		_press(scene, "advance")
		await _curtain(scene)
		await _tick(scene)
		check(line.is_stop_done(unbuilt_id), "N skipped unbuilt stop " + unbuilt_id)
	check(line.is_stop_done("king-city") and line.current_stop().id == "julia-pfeiffer", "King City dormant cut passed cleanly -> Julia Pfeiffer Burns")
	check(scene.journey.active_scene == "big_sur" and scene.road != null, "Entered Highway 1 (big_sur)")

	# --- Stop 5 (playable): Julia Pfeiffer Burns (arrive -> photo) ---
	check(line.current_step_key() == "julia-pfeiffer/arrive", "At julia-pfeiffer/arrive")
	if not scene.road.row("mcway").is_empty():
		scene.road.start("mcway", Vector3(-1232.8, 73.9, -837.2), scene.ROAD_SOON)
		scene._on_road_moved(Vector3.ZERO)
		scene._place_on_road(Vector3(-1232.8, 73.9, -837.2))
		scene.journey.check_proximity(scene.walker.body, scene.road.here.id)
		await _tick(scene)
		check(line.is_step_done("julia-pfeiffer", "arrive") and line.current_step_key() == "julia-pfeiffer/photo", "Julia Pfeiffer arrival moves to photo step")
		_press(scene, "photo")
		await _tick(scene)
	else:
		check(not scene._photo_stop_ids().has("julia-pfeiffer"), "No McWay picture on a different stretch")
		print("Short install, ride past absent McWay")
		_press(scene, "advance")
		await _curtain(scene)
		await _tick(scene)
	check(line.is_stop_done("julia-pfeiffer") and line.current_stop().id == "bixby", "Photographing finishes Julia Pfeiffer Burns -> Bixby Bridge")

	# --- Stop 6 (playable): Bixby Bridge (arrive -> out -> photo) ---
	var bixby_at := Vector3(-66.0, 87.0, -166.0)
	check(scene.road.start("bixby", bixby_at, scene.ROAD_SOON), "Started Bixby stretch")
	scene._on_road_moved(Vector3.ZERO)
	scene.ride.enter(scene.camera)
	scene._place_on_road(bixby_at)
	scene.journey.check_proximity(scene.walker.body, scene.road.here.id)
	await _tick(scene)
	check(line.is_step_done("bixby", "arrive") and line.current_step_key() == "bixby/out", "Arriving at Bixby in car moves to bixby/out (got %s)" % line.current_step_key())
	_leave(scene)
	await _tick(scene)
	check(line.is_step_done("bixby", "out") and line.current_step_key() == "bixby/photo", "Stepping out at Bixby moves to bixby/photo")
	_press(scene, "photo")
	await _tick(scene)
	check(line.is_stop_done("bixby") and line.current_stop().id == "point-lobos", "Photographing car before bridge finishes Bixby -> Point Lobos")

	# --- Unbuilt stops skipped by N: Point Lobos -> Santa Cruz -> San Francisco -> Fort Point ---
	for cut_id in ["point-lobos", "santa-cruz", "san-francisco"]:
		_press(scene, "advance")
		await _curtain(scene)
		await _tick(scene)
	check(scene.journey.active_scene == "sf" and line.current_stop().id == "fort-point", "Arrived at Fort Point (got %s)" % line.current_stop().get("id", ""))

	# --- Stop 7 (playable): Fort Point (arrive -> lights -> photo) ---
	var fp_pos: Vector3 = scene.extra_anchor("sf/fort-point", "viewpoint")
	scene.ride.enter(scene.camera)
	scene._place_on_road(fp_pos)
	scene.journey.check_proximity(scene.walker.body, scene.road.here.id)
	await _tick(scene)
	check(line.is_step_done("fort-point", "arrive") and line.current_step_key() == "fort-point/lights", "Arriving at Fort Point moves to fort-point/lights (got %s)" % line.current_step_key())
	check(line.current_lesson().get("id", "") == "lights" and scene.hud.lesson.text.contains("L"), "Lights lesson shows at Fort Point")
	_press(scene, "lights")
	await _tick(scene)
	check(line.is_step_done("fort-point", "lights") and line.current_step_key() == "fort-point/photo", "Switching headlights on moves to fort-point/photo")
	_leave(scene)
	scene.walker.place(Vector3(fp_pos.x, scene.town.footing.floor_height_at(fp_pos), fp_pos.z + 10.0))
	await _tick(scene)
	check(scene._photo_stop_ids().has("fort-point"), "Standing at the Fort Point viewpoint")
	_press(scene, "photo")
	await _tick(scene)
	check(line.is_stop_done("fort-point") and line.current_stop().id == "bush", "Photographing bridge finishes Fort Point -> Golden Gate Hotel")

	# --- Stop 8 (playable): Golden Gate Hotel, Bush Street (checkin -> upstairs -> view) ---
	_press(scene, "advance")
	await _curtain(scene)
	await _tick(scene)
	check(scene.journey.active_scene == "sf_bush" and line.current_step_key() == "bush/checkin", "Arrived on Bush Street at bush/checkin")
	_leave(scene)
	var desk: Vector3 = scene.venue_anchor("sf/golden-gate", "checkin")
	scene.walker.place(Vector3(desk.x, scene.town.footing.floor_height_at(desk), desk.z))
	_press(scene, "use")
	check(not scene.journey.end_card_open, "The room key leaves the stairs available")
	await _tick(scene)
	check(line.is_step_done("bush", "checkin") and line.current_step_key() == "bush/upstairs", "After check-in, cue asks to go upstairs (got %s)" % line.current_step_key())
	var room_pt: Vector3 = scene.venue_anchor("sf/golden-gate", "room")
	var win_pt: Vector3 = scene.venue_anchor("sf/golden-gate", "window")
	scene.walker.place(room_pt)
	await _tick(scene)
	check(line.is_step_done("bush", "upstairs") and line.current_step_key() == "bush/view", "Reaching guest room moves to bush/view")
	scene.walker.place(room_pt.lerp(Vector3(win_pt.x, room_pt.y, win_pt.z), 0.8))
	await _tick(scene)
	check(line.is_stop_done("bush") and line.current_stop().is_empty() and line.done_stop_count() == 17, "Looking out window finishes all 17 stops!")
	await _tick(scene)
	check(scene.journey.end_card_open, "The end card appears after the room photograph")
	check(not scene.hud.cue.visible, "Next stop sign hides once all stops are complete")
	_check_clean_hud(scene, "complete")
	scene.free()


func test_out_of_order(prefix: String) -> void:
	var scene := _open_story(prefix)
	await process_frame
	await _skip_opening(scene)
	var line = scene.journey.line

	# A. Within Dewey: get into the car BEFORE looking round -> door & car marked done, only look asked!
	scene.ride.enter(scene.camera)
	scene.walker.body = scene.ride.car.position
	await _tick(scene)
	check(line.is_step_done("dewey", "door") and line.is_step_done("dewey", "car"), "Getting in car early marks door and car done")
	check(not line.is_stop_done("dewey") and line.current_step_key() == "dewey/look", "Only remaining step dewey/look is asked")
	scene.yaw += 0.7
	await _tick(scene)
	check(line.is_stop_done("dewey") and line.current_stop().id == "berkeley", "Looking round finishes Dewey without re-asking door or car")

	# B. Across stops: visit PCH and take a photo BEFORE Bubuey's or Incline!
	var pch_at := Vector3(-4451.7, 0.0, -168.3)
	scene._place_in_town("", pch_at)
	scene.journey.check_proximity(scene.walker.body)
	await _tick(scene)
	_gesture(scene, "arm", 4.0)
	_press(scene, "photo")
	await _tick(scene)
	check(line.is_stop_done("pch"), "PCH completes out of order before Bubuey's or Incline")
	check(line.current_stop().id == "berkeley", "Next stop remains Bubuey's")

	# Now finish Bubuey's and Incline -> automatically skips already-done PCH straight to Malibu!
	_gesture(scene, "arm", 1.5)
	await _buy_and_eat(scene)
	check(not scene._photo_stop_ids().has("pch"), "A previous arrival does not turn a café photograph into the PCH")
	scene.ride.enter(scene.camera)
	check(line.is_stop_done("berkeley") and line.current_stop().id == "incline", "Bubuey's done -> Incline")
	scene._place_in_town("", Vector3(-3975.1, 0.0, 229.9))
	scene.journey.check_proximity(scene.walker.body)
	await _tick(scene)
	check(line.is_stop_done("incline") and line.current_stop().id == "cross-creek", "After Incline, already-done PCH is skipped straight to Malibu")

	# C. Within Bush Street: visit upstairs room and window BEFORE checking in at the desk!
	scene._travel("sf_bush")
	await _curtain(scene)
	if scene.state() == "car": _press(scene, "leave")
	await _tick(scene)
	check(scene.state() == "foot", "A guest walks into the lobby on foot")
	var room_pt: Vector3 = scene.venue_anchor("sf/golden-gate", "room")
	var win_pt: Vector3 = scene.venue_anchor("sf/golden-gate", "window")
	scene.walker.place(room_pt)
	await _tick(scene)
	scene.walker.place(room_pt.lerp(Vector3(win_pt.x, room_pt.y, win_pt.z), 0.8))
	await _tick(scene)
	check(line.is_step_done("bush", "upstairs") and line.is_step_done("bush", "view") and not line.is_stop_done("bush"), "Upstairs and window marked done before check-in")
	var desk: Vector3 = scene.venue_anchor("sf/golden-gate", "checkin")
	scene.walker.place(Vector3(desk.x, scene.town.footing.floor_height_at(desk), desk.z))
	_press(scene, "use")
	_press(scene, "skip")
	await _tick(scene)
	check(line.is_stop_done("bush"), "Check-in finishes Bush Street immediately without re-asking upstairs or view")
	scene.free()


func test_saves_at_each_stop(prefix: String) -> void:
	# Save mid-stop at every one of the 8 playable stops, reload, verify next open step, and finish it.
	var cases := [
		{"id": "dewey", "done": ["dewey/look", "dewey/door"], "expect": "dewey/car", "scene": "sm"},
		{"id": "berkeley", "done": ["berkeley/arrive"], "expect": "berkeley/order", "scene": "sm"},
		{"id": "incline", "done": [], "expect": "incline/reach", "scene": "sm"},
		{"id": "pch", "done": ["pch/reach", "pch/arm"], "expect": "pch/photo", "scene": "sm"},
		{"id": "julia-pfeiffer", "done": ["julia-pfeiffer/arrive"], "expect": "julia-pfeiffer/photo", "scene": "big_sur"},
		{"id": "bixby", "done": ["bixby/arrive", "bixby/out"], "expect": "bixby/photo", "scene": "big_sur"},
		{"id": "fort-point", "done": ["fort-point/arrive", "fort-point/lights"], "expect": "fort-point/photo", "scene": "sf"},
		{"id": "bush", "done": ["bush/checkin", "bush/upstairs"], "expect": "bush/view", "scene": "sf_bush"},
	]
	for c in cases:
		print("Reopen · ", c.id)
		if c.id == "julia-pfeiffer" and not FileAccess.file_exists("res://data/stretches/mcway/town/network.json"):
			print("Short install, McWay pack absent")
			continue
		var slot := prefix + "-" + str(c.id)
		var scene := _open_story(slot)
		await process_frame
		await _skip_opening(scene)
		var line = scene.journey.line
		# Mark all stops before c.id done.
		for s: Dictionary in line.stops:
			if str(s.id) == str(c.id):
				break
			line.complete_stop(str(s.id), false)
			var cp_id := str(s.get("checkpoint", ""))
			if scene.journey.preview_stamps.has(cp_id):
				scene.journey.preview_stamps[cp_id] = true
		for dk in c.done:
			line.done_steps[str(dk)] = true
		if c.id == "bush":
			scene.journey.checked_in_venues["sf/golden-gate"] = true
		# Move into the stop's scene so the save is a real save at that stop.
		if str(c.scene) == "big_sur":
			var sid := "bixby" if c.id == "bixby" else "mcway"
			var pt := Vector3(-66.0, 87.0, -166.0) if c.id == "bixby" else Vector3(-1232.8, 73.9, -837.2)
			scene._travel("big_sur", sid, pt, false)
			await _curtain(scene)
		elif c.id == "fort-point":
			scene._travel("sf", "fort_point", Vector3(-157.5, 3.6, -139.0), false)
			await _curtain(scene)
		elif str(c.scene) != "sm":
			scene._travel(str(c.scene), "", Vector3.INF, false)
			await _curtain(scene)
		if c.id == "fort-point":
			_leave(scene)
			var at: Vector3 = scene.extra_anchor("sf/fort-point", "viewpoint")
			scene.walker.place(Vector3(at.x, scene.town.footing.floor_height_at(at), at.z + 10.0))
		if c.id == "pch":
			scene._place_in_town("", Vector3(-4451.7, 0.0, -168.3))
			scene.journey.preview_stamps["pch"] = true
		if c.id == "bush":
			_leave(scene)
			scene.walker.place(scene.venue_anchor("sf/golden-gate", "room"))
		if c.id == "dewey":
			scene.journey.set_lessons_enabled(false)
		scene._save_now()
		scene.free()

		# Reopen from that save!
		var reloaded := _open_story(slot)
		await process_frame
		await _curtain(reloaded)
		await _tick(reloaded)
		check(reloaded.journey.line.current_step_key() == str(c.expect), "Reload at %s asks for %s (got %s)" % [c.id, c.expect, reloaded.journey.line.current_step_key()])
		if c.id == "dewey":
			check(not reloaded.journey.line.lessons_enabled and reloaded.journey.line.current_lesson().is_empty(), "Reload preserved lessons_enabled=false")
		# Complete the remaining open step from the reloaded save!
		match str(c.id):
			"dewey":
				reloaded.ride.enter(reloaded.camera)
				reloaded.walker.body = reloaded.ride.car.position
			"berkeley":
				await _buy_and_eat(reloaded)
			"incline":
				reloaded.ride.enter(reloaded.camera)
				reloaded._place_in_town("", Vector3(-3975.1, 0.0, 229.9))
				reloaded.journey.check_proximity(reloaded.walker.body)
				_gesture(reloaded, "window")
			"pch", "julia-pfeiffer", "bixby", "fort-point":
				_press(reloaded, "photo")
			"bush":
				var rpt: Vector3 = reloaded.venue_anchor("sf/golden-gate", "room")
				var wpt: Vector3 = reloaded.venue_anchor("sf/golden-gate", "window")
				reloaded.walker.place(rpt.lerp(Vector3(wpt.x, rpt.y, wpt.z), 0.8))
		await _tick(reloaded)
		check(reloaded.journey.line.is_stop_done(str(c.id)), "Completed %s from reloaded save" % c.id)
		reloaded.free()


func test_old_saves(prefix: String) -> void:
	# 1. Pre-line v1 save halfway through (dewey, berkeley, incline stamped; no "line" key).
	var v1_prefix := prefix + "-v1"
	var k1 := Keep.new(v1_prefix, 1)
	var v1_body := {
		"at": Vector3(441.5, 13.73, 1226.5),
		"yaw": 0.4,
		"doors": {"sm/dewey": true},
		"ride": {},
		"journey": {
			"active_scene": "sm",
			"traveller_name": "Nadia",
			"hour": 10.5,
			"day": 1,
			"cash_cents": 2987,
			"food": 82.0,
			"water": 64.0,
			"energy": 91.0,
			"comfort": 77.0,
			"battery": 71.0,
			"driven_metres": 4200.0,
			"photos": 2,
			"preview_stamps": {"dewey": true, "berkeley": true, "incline": true},
			"stamps": {},
			"paid_venues": {"sm/bubueys": {"total": 2013}},
			"checked_in_venues": {},
			"card_index": -1,
			"end_card_open": false,
			"free_roam": false,
		},
	}
	check(k1.write("auto", v1_body), "Wrote pre-line v1 save fixture")
	var scene := _open_story(v1_prefix)
	await process_frame
	await _tick(scene)
	check(scene.journey.cash_cents == 2987 and scene.journey.earned_preview_count() == 3, "Old v1 save kept cash and all 3 stamps")
	check(scene.journey.line.is_stop_done("dewey") and scene.journey.line.is_stop_done("berkeley") and scene.journey.line.is_stop_done("incline"), "Old v1 save reconciled completed stops")
	check(scene.journey.line.current_stop().id == "pch" and scene.journey.line.current_step_key() == "pch/reach", "Old v1 save asks only for next open step pch/reach (got %s)" % scene.journey.line.current_step_key())
	scene.free()

	# 2. Pre-line v2 save at Fort Point (16 stamps, no "line" key) -> asks only for bush/checkin.
	var v2_prefix := prefix + "-v2"
	var k2 := Keep.new(v2_prefix, 2)
	var all16 := {}
	for cid in ["dewey", "berkeley", "incline", "pch", "cross-creek", "santa-barbara", "pismo", "piedras-blancas", "ragged-point", "gorda", "julia-pfeiffer", "bixby", "point-lobos", "santa-cruz", "san-francisco", "fort-point"]:
		all16[cid] = true
	var v2_body := {
		"at": Vector3(-88.0, 51.9, 37.8),
		"yaw": -1.4,
		"doors": {},
		"ride": {},
		"journey": {
			"active_scene": "sf_bush",
			"hour": 17.5,
			"day": 1,
			"cash_cents": 8200,
			"preview_stamps": all16,
			"paid_venues": {"sm/bubueys": {"total": 2013}},
			"checked_in_venues": {},
			"applied_legs": {},
			"card_index": -1,
			"end_card_open": false,
			"free_roam": false,
		},
	}
	check(k2.write("auto", v2_body), "Wrote pre-line v2 save fixture at Bush Street")
	scene = _open_story(v2_prefix)
	await process_frame
	await _tick(scene)
	check(scene.journey.earned_preview_count() == 16 and scene.journey.line.current_step_key() == "bush/checkin", "Old v2 save at 16 stamps asks only for bush/checkin (got %s)" % scene.journey.line.current_step_key())
	scene.free()


func test_skip_by_n(prefix: String) -> void:
	var scene := _open_story(prefix)
	await process_frame
	await _skip_opening(scene)
	var line = scene.journey.line
	line.complete_stop("dewey", false)
	await _buy_and_eat(scene)
	check(line.current_stop().id == "incline", "Ready to skip from Incline with N")
	for expected_id in ["incline", "pch", "cross-creek", "santa-barbara", "pismo", "piedras-blancas", "ragged-point", "gorda", "julia-pfeiffer", "bixby", "point-lobos", "santa-cruz", "san-francisco"]:
		_press(scene, "advance")
		await _curtain(scene)
		await _tick(scene)
		check(scene.journey.preview_stamps.get(expected_id, false), "N skipped checkpoint " + expected_id)
		if not line.stop_by_id(expected_id).is_empty():
			check(line.is_stop_done(expected_id), "N marked stop %s done so it is never asked again" % expected_id)
	check(line.current_stop().id == "fort-point" and scene.journey.active_scene == "sf", "After skipping with N, Fort Point is next")
	scene.free()


## Follow exactly the five browser actions. The window anchor describes
## the view outside the glass. A guest should still be inside the room.
func test_window(save_prefix: String) -> void:
	var scene := _open_story(save_prefix)
	await _curtain(scene)
	await _skip_opening(scene)
	scene._travel("sf_bush")
	await _curtain(scene)
	if scene.state() == "car": _press(scene, "leave")
	await _tick(scene)
	var line = scene.journey.line
	for at in ["checkin", "stairs", "stairs_top", "room", "window"]:
		scene._run_web_cmd("anchor:sf/golden-gate:" + at)
		await _tick(scene, 8)
		if at == "checkin":
			_press(scene, "use")
			await _tick(scene)
			check(line.is_step_done("bush", "checkin"), "Ellis hands over a key")
		if at == "room":
			check(line.is_step_done("bush", "upstairs"), "Reached the guest room at %s" % [scene.walker.body])
	var win: Vector3 = scene.venue_anchor("sf/golden-gate", "window")
	check(line.is_stop_done("bush"), "View from %s at %s did not register" % [scene.walker.body, win])
	var floor_at: Vector3 = scene.venue_anchor("sf/golden-gate", "room")
	check(absf(scene.walker.body.y - floor_at.y) < 0.15, "Stay upstairs at the window")
	await _tick(scene, 10)
	check(scene.journey.end_card_open, "Hotel card opens after the photograph")
	_press(scene, "skip")
	scene.walker.place(scene.venue_anchor("sf/golden-gate", "bedside"))
	var bedside: Vector3 = scene.walker.body
	_press(scene, "use")
	await _tick(scene)
	var door: Vector3 = scene.venue_anchor("sf/golden-gate", "room_door")
	check(_walk(scene, door) < 0.32 and scene.walker.body.distance_to(bedside) > 1.4, "Clear way from bed to room door")
	scene.free()
