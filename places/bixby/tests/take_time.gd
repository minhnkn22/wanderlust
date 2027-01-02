extends SceneTree
## The traveller's own pace: the speed that the car keeps, the map's way, arrows on foot, the menu, the plate, the panels, and G for the whole trip.
## Everything runs through the game's own _process.
##   godot --headless --fixed-fps 60 --path game --script ../tests/take_time.gd -- controls | morning | cafe | sea | follow | view STOP | restroom | room

const MPH := 0.44704
var ok := true
var count := 0
var game
var base := ""


func check(good: bool, what: String) -> void:
	count += 1
	if good: return
	ok = false
	push_error("TAKE TIME FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func press(id: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = game.hud.keys._row(id)["keys"][0]
	e.pressed = true
	game.hud._unhandled_key_input(e)


func open(name: String) -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = base.path_join(name)
	root.add_child(game)
	await frames(3)
	game.hud.curtain.seconds = .02


func frames(n: int) -> void:
	for i in n: await process_frame


## Goes on until it holds, for so many seconds of the game at most.
func until(what: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if what.call(): return true
		await process_frame
	return what.call()


func told(what: String) -> void:
	print("%s · %s · %s · %s · %.1f m/s · %s · %s" % [what, game.journey.line.current_step_key(), game.state(), game.walker.body.snapped(Vector3.ONE * 0.1),
		game.ride.driver.speed(), game.ride.driver.parking_state(), game.hud._notice])


func run() -> void:
	var args := OS.get_cmdline_user_args()
	base = OS.get_cache_dir().path_join("take-time-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(base)
	match args[0] if args else "controls":
		"controls": await controls()
		"morning": await morning()
		"cafe": await cafe()
		"sea": await sea()
		"follow": await follow()
		"view": await at_view(args[1])
		"restroom": await restroom()
		"room": await room()
	print("TAKE TIME OK, %d checks" % count if ok else "TAKE TIME FAILED")
	for f in DirAccess.get_files_at(base): DirAccess.remove_absolute(base.path_join(f))
	DirAccess.remove_absolute(base)
	quit(0 if ok else 1)


func controls() -> void:
	await open("one")
	check(game.journey.card_open(), "It begins with its cards")
	press("skip_all") if false else game.act("skip_all")
	await frames(30)
	# The way on foot.
	game.yaw += 0.7
	await until(func(): return game.wayside.task.get("step", "") == "door", 3.0)
	check(game.wayside.task.step == "door", "After a look round the door is next: %s" % [game.wayside.task])
	await until(func(): return game.wayside.way.size() > 1, 6.0)
	check(game.wayside.path.whole and game.wayside.arrows.places.size() > 0, "Arrows lead there, also through the shut door: %s" % [game.wayside.way])
	check(game.hud.chart._line.size() == game.wayside.way.size(), "And the map has the same way")
	game.hud.set_hidden(true)
	await frames(5)
	check(game.wayside.arrows.places.is_empty(), "No arrows while everything is hidden")
	game.hud.set_hidden(false)
	# The plate.
	check(game.plate.text == "FRANK", "FRANK to begin with")
	check(game.plate._nodes.size() == game.ride.car.sheet.plates.size() and game.plate._nodes.size() > 0, "On every place for a plate")
	game._run_web_cmd("plate:sea-2 see it all")
	check(game.plate.text == "SEA2SEE", "Seven letters and digits: " + game.plate.text)
	game.plate.show_text("  !! ")
	check(game.plate.text == "FRANK", "And never an empty one")
	game.plate.show_text("PCH 1")
	# Into the car.
	game.hands.clear()
	game.ride.set_down(game.ride.car.transform)
	game.ride.enter()
	await frames(5)
	var line: PackedVector2Array = game.wayside.drive()
	check(line.size() > 5 and line[-1].distance_to(Vector2(game.venue_anchor("sm/bubueys", "bay").x, game.venue_anchor("sm/bubueys", "bay").z)) < 15.0, "The map shows the way to breakfast: %d points" % line.size())
	check(game.hud.chart.text.contains("Bubuey's") and (game.hud.chart.text.contains("AM") or game.hud.chart.text.contains("PM")), "And says where it goes and the time of day: " + game.hud.chart.text)
	check(game.hud.keys._find_row("advance").is_empty(), "No N / Ride ahead key binding")
	# + and -.
	check(game.ride.driver.cruise == 0.0, "By the signs at first")
	press("faster")
	check(game.cruise == 0 or game.cruise == 10 or game.cruise == 5, "A first step: %d" % game.cruise)
	game.set_cruise(30)
	check(game.cruise == 30 and is_equal_approx(game.ride.driver.cruise, 30 * MPH), "30 mph")
	press("faster")
	check(game.cruise == 35, "Five more: %d" % game.cruise)
	press("slower")
	press("slower")
	check(game.cruise == 25, "Ten less: %d" % game.cruise)
	game._run_web_cmd("cruise:set:400")
	check(game.cruise == 155, "No more than the car does: %d" % game.cruise)
	press("faster")
	check(game.cruise == 155 and game.hud._notice.contains("155"), "And it says so: " + game.hud._notice)
	game._run_web_cmd("cruise:set:3")
	check(game.cruise == 0 and game.ride.driver.cruise == 0.0, "Back to the signs")
	# By hand it keeps the speed until the brake.
	game.set_cruise(20)
	await until(func(): return absf(game.ride.driver.speed() - 20 * MPH) < 0.3, 12.0)
	check(absf(game.ride.driver.speed() - 20 * MPH) < 0.5, "By hand the pedal holds 20 mph: %.2f m/s" % game.ride.driver.speed())
	game.ride.driver.cruise_hold = false
	await until(func(): return game.ride.driver.speed() < 0.5, 20.0)
	check(game.ride.driver.speed() < 1.0, "And lets it roll out after the brake: %.2f" % game.ride.driver.speed())
	# Another stop to follow.
	game.track("pch")
	await frames(20)
	check(game.tracked == "pch" and str(game.wayside.tracked().id) == "pch", "Follows the coast instead")
	check(game.hud.chart.text.contains("Pacific Coast Highway"), "On the map too: " + game.hud.chart.text)
	check(game.wayside.task.kind == "car", "Nothing to do here but to drive")
	var far: float = game.wayside.metres()
	check(far > 2500.0, "Some way off: %.0f m" % far)
	# The panels, and a save of it all.
	press("tabs")
	check(game.hud.tuck.away().size() == 6, "All at the edge")
	press("tabs")
	game.hud.tuck.put_away("map", true)
	game.set_cruise(45)
	await frames(2)
	var saved: Dictionary = game.snapshot()
	check(saved.tucked == ["map"] and saved.cruise == 45 and saved.tracked == "pch" and saved.plate == "PCH1", "It is all in the save: %s" % [[saved.tucked, saved.cruise, saved.tracked, saved.plate]])
	game._save_now()
	var at: String = game.saves
	game.queue_free()
	await frames(4)
	game = load("res://story.tscn").instantiate()
	game.saves = at
	root.add_child(game)
	await frames(5)
	check(game.hud.tuck.away() == ["map"] and game.cruise == 45 and game.tracked == "pch" and game.plate.text == "PCH1", "And back again: %s" % [[game.hud.tuck.away(), game.cruise, game.tracked, game.plate.text]])
	check(is_instance_valid(game.dash) and game.plate._nodes.all(func(node): return is_instance_valid(node) and node.is_inside_tree()), "The car still has its screen and its plates")
	check(is_equal_approx(game.ride.driver.cruise, 45 * MPH), "The car keeps it")
	game.track("pch")
	check(game.tracked == "", "The same once more goes back to the next stop")
	# The menu.
	var menu = game.counter
	menu.show_menu("sm/bubueys")
	check(menu.open() and menu._rows.size() == 44, "All 44 things on the menu: %d" % menu._rows.size())
	check(menu._pay.disabled, "Nothing to pay for yet")
	for id in ["chagaccino", "little_gordo"]: menu.choose(id)
	check(not menu._pay.disabled and menu._pay.text.contains("$"), "A bill: " + menu._pay.text)
	menu.choose("little_gordo")
	check(menu.picks == ["chagaccino"], "Put back")
	var cash: int = game.journey.cash_cents
	var bill: int = game.journey.bill("sm/bubueys", ["chagaccino"], 15).total
	menu.pay()
	check(not menu.open() and game.journey.cash_cents == cash - bill and game.journey.trip.serving("sip").name == "Chagaccino", "Paid and carried")
	# Dragging looks round, the wheel comes nearer.
	var yaw: float = game.yaw
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(60, 0)
	game._unhandled_input(drag)
	check(absf(game.yaw - yaw) > 0.1, "A drag looks round")
	drag.button_mask = 0
	yaw = game.yaw
	game._unhandled_input(drag)
	check(game.yaw == yaw, "A bare move does not")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for i in 30: game._unhandled_input(wheel)
	check(game.zoom == 0.5, "No nearer than half")


func morning() -> void:
	await open("two")
	game.act("skip_all")
	await frames(20)
	press("auto")
	check(game.pilot.on, "G takes over on foot")
	check(await until(func(): return game.journey.line.is_step_done("dewey", "door"), 90.0), "It walks out of the house")
	told("outside")
	check(await until(func(): return game.state() == "car", 90.0), "And gets into the car")
	told("in the car")
	check(await until(func(): return game.ride.driver.driving_itself(), 20.0), "And drives")
	var from: Vector3 = game.ride.car.position
	check(await until(func(): return game.ride.car.position.distance_to(from) > 60.0, 60.0), "Out of the bay and down the street")
	told("on its way")


func cafe() -> void:
	await open("cafe")
	game.journey.skip_opening()
	game.journey.line.complete_stop("dewey", false)
	before_goal(220.0)
	told("before the cafe")
	press("auto")
	check(await until(func(): return game.state() == "foot", 120.0), "To breakfast, where it gets out")
	told("at the cafe")
	check(await until(func(): return game.journey.paid_venues.has("sm/bubueys"), 150.0), "It orders")
	told("ordered")
	check(await until(func(): return not game.hands.chair.is_empty(), 150.0), "It sits down")
	told("sat")
	check(await until(func(): return game.journey.line.is_stop_done("berkeley"), 60.0), "It eats and drinks")
	check(await until(func(): return game.state() == "car", 180.0), "It goes back to the car")
	told("back in the car")
	var from: Vector3 = game.ride.car.position
	check(await until(func(): return game.ride.car.position.distance_to(from) > 60.0, 60.0), "And drives on")
	told("on its way")


func sea() -> void:
	await open("sea")
	game.journey.skip_opening()
	for id in ["dewey", "berkeley"]:
		game.journey.line.complete_stop(id, false)
		game.journey.preview_stamps[id] = true
	before_goal(260.0)
	told("before the Incline")
	press("auto")
	check(await until(func(): return game.journey.line.is_step_done("incline", "window"), 120.0), "The window goes down by the sea")
	told("incline")
	check(await until(func(): return game.journey.line.is_step_done("pch", "photo"), 200.0), "An arm in the wind and a picture of the sea")
	told("pch")
	check(game.pilot.on and game.ride.driver.driving_itself(), "Still by itself, and still driving")
	press("auto")
	check(not game.pilot.on and not game.ride.driver.driving_itself(), "G gives the wheel back")


## Whoever follows a later stop leaves out what lies before it, and still gets all of that one.
func follow() -> void:
	await open("follow")
	game.journey.skip_opening()
	game.journey.line.complete_stop("dewey", false)
	game.journey.preview_stamps["dewey"] = true
	check(game.wayside._for_line(PackedStringArray(["ate"]), {"kind": "car"}).is_empty() and game.wayside._for_line(PackedStringArray(["sipped"]), {"kind": "car"}).is_empty(), "Nothing to eat or drink is nothing to do")
	game.ride.enter()
	game.track("pch")
	before_goal(500.0)
	check(str(game.journey.line.current_stop().id) == "berkeley", "Breakfast is still open")
	told("past breakfast")
	press("auto")
	check(await until(func(): return game.tracked == "", 120.0), "It gets there")
	told("there")
	check(str(game.journey.line.current_stop().get("id", "")) == "pch", "and that is the next stop now")
	check(await until(func(): return game.journey.line.is_step_done("pch", "photo"), 200.0), "An arm in the wind and a picture, as for anybody")
	var next: Dictionary = game.journey.next_unearned()
	check(str(next.id) not in ["berkeley", "pch"], "On to %s, and not back to breakfast" % next.get("id", "nothing"))
	check(game.pilot.on and game.ride.driver.driving_itself(), "Still by itself, and still driving")
	# Too far from the car to walk back: it says so and stops.
	press("auto")
	game._let_go()
	game.ride.set_down(game.ride.car.transform)
	press("leave")
	await until(func(): return game.state() == "foot" and game._crossing == "", 20.0)
	game.walker.body += Vector3(300, 0, 0)
	press("auto")
	check(await until(func(): return not game.pilot.on, 20.0), "It does not stand still for ever")


## Into the car, so many metres before its goal on the way there.
func before_goal(left: float) -> void:
	if not game.ride.seated: game.ride.enter()
	var to: Vector3 = game.wayside.goal()
	var way: Dictionary = game.ride.driver.route_to(to)
	check(not way.is_empty(), "A way there")
	var net = game.ride.traffic.net
	var i: int = way.path.size() - 1
	var s: float = way.stop
	while i > 0 and s < left:
		i -= 1
		s += net.length(way.path[i])
	var at := maxf(s - left, 4.0)
	while net.is_turn(way.path[i]) and i > 0:
		i -= 1
		at = net.length(way.path[i]) - 6.0
	game.ride.set_down(Transform3D(Basis.looking_at(net.way(way.path[i], at)), net.point(way.path[i], at)))
	game.walker.body = game.ride.car.position
	game.town.follow(game.walker.body)


## A stop with a restroom some way ahead, and somebody who needs one.
func restroom() -> void:
	await reach("bixby")
	var line = game.journey.line
	line.complete_stop("bixby", false)
	var at: Vector3 = game._vec3([-66.0, 87.0, -166.0])
	var rows: Array = game.journey.service_stops.duplicate(true)
	rows.append({"id": "test_restroom", "name": "Roadside restroom", "stretch": "bixby", "at": [at.x, at.z], "services": ["restroom"], "radius": 60.0})
	game.journey.set_service_stops(rows)
	game.journey.comfort = 12.0
	press("auto")
	await until(func(): return game.state() == "foot", 120.0)
	check(game.state() == "foot", "It pulls in and gets out")
	told("out for a restroom")
	var out: Vector3 = game.walker.body
	check(await until(func(): return game.journey.comfort > 60.0, 60.0), "It goes")
	check(game.walker.body.distance_to(out) > 1.5, "On foot, away from the car")
	check(await until(func(): return game.state() == "car", 60.0), "It comes back to the car")
	var from: Vector3 = game.ride.car.position
	check(await until(func(): return game.ride.car.position.distance_to(from) > 60.0 or game._travelling, 60.0), "And drives on")
	told("on its way")


func at_view(stop: String) -> void:
	await reach(stop)
	var line = game.journey.line
	press("auto")
	check(game.pilot.on and game.ride.driver.driving_itself(), "G drives on")
	game.set_cruise(60)
	# The road of Fort Point has nobody else on it.
	if int(game.journey.scene_spec(game._mounted_scene).get("passing", 0)) > 0:
		check(await until(func(): return game.ride.fleet.cars.size() > 0, 60.0), "Others pass by, %d of them about" % game.ride.traffic.vehicles.size())
	check(await until(func(): return line.is_step_done(stop, "arrive"), 120.0), "It arrives")
	told("arrives")
	check(await until(func(): return game.state() == "foot", 90.0), "It parks and gets out")
	told("out at " + stop)
	check(await until(func(): return line.is_step_done(stop, "photo"), 60.0), "It takes the picture")
	check(await until(func(): return game.state() == "car" and line.is_stop_done(stop), 90.0), "And comes back")
	var before: Vector3 = game.ride.car.position
	check(await until(func(): return game.ride.car.position.distance_to(before) > 60.0 or game._travelling, 60.0), "And drives on")
	told("on from " + stop)


func room() -> void:
	await open("four")
	game.journey.skip_opening()
	var line = game.journey.line
	for one: Dictionary in line.stops:
		if str(one.id) == "bush": break
		line.complete_stop(str(one.id), false)
	for cp: Dictionary in game.journey.checkpoints:
		if str(cp.id) != "bush": game.journey.preview_stamps[str(cp.id)] = true
	game.ride.enter()
	game._travel("sf_bush", "", Vector3.INF, false, "sf/golden-gate")
	await until(func(): return not game.hud.curtain.busy and not game._travelling, 60.0)
	told("Bush Street")
	press("auto")
	# A speed that was set on the highway must not carry the car past the door.
	game.set_cruise(60)
	check(await until(func(): return game.state() == "foot", 60.0), "It gets out")
	check(await until(func(): return game.journey.checked_in_venues.has("sf/golden-gate"), 120.0), "It checks in")
	told("key")
	check(await until(func(): return line.is_step_done("bush", "upstairs"), 200.0), "It climbs the stairs")
	told("upstairs")
	# The browser has less time for it than this machine: a goal that cannot be reached has the whole house searched, and nobody moves meanwhile.
	check(await until(func(): return game.wayside.task.get("step", "") == "view" and game.wayside.path.whole and not game.wayside.path.busy, 10.0), "There is a way to the window")
	check(game.wayside.path.looked < 400, "Found at once, %d places looked at" % game.wayside.path.looked)
	check(await until(func(): return game.journey.end_card_open, 120.0), "And stands at the window")
	check(await until(func(): return not game.pilot.on, 5.0), "There it ends")


# Skips to some way before the stop: how it is reached is for the long run.
func reach(stop: String) -> void:
	await open("three")
	game.journey.skip_opening()
	var line = game.journey.line
	var row := {}
	for cp: Dictionary in game.journey.checkpoints:
		if str(cp.id) == stop: row = cp
	for one: Dictionary in line.stops:
		if str(one.id) == stop: break
		game.journey.preview_stamps[str(one.get("checkpoint", one.id))] = true
		line.complete_stop(str(one.id), false)
	for cp: Dictionary in game.journey.checkpoints:
		if str(cp.id) == stop: break
		game.journey.preview_stamps[str(cp.id)] = true
	game.ride.enter()
	game.journey.active_scene = row.scene
	# From where the road comes in, if that is the same stretch.
	var spec: Dictionary = game.journey.scene_spec(row.scene)
	game._travel(row.scene, row.stretch, game._vec3(spec.start_at if spec.get("start_stretch", "") == row.stretch else {"bixby": [245, 100, 480]}.get(stop, row.at)))
	await until(func(): return not game.hud.curtain.busy and not game._travelling, 60.0)
	# Some way before it, on the road. To Bixby one comes over the bridge, and its turnout is across the other lane.
	if stop != "bixby": before_goal(420.0)
	await frames(10)
	told("before " + stop)
