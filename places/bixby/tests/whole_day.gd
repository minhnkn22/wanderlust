extends "coast_run.gd"
## From bed to window in one fresh session. No N, ride previews, positioning
## commands, pre-filled stamps or clock changes. See tests/coast_run.gd for
## the accelerated highway loop shared with the Incline start.
const WALK_DT := .04
const CAFE := "sm/bubueys"
const HOTEL := "sf/golden-gate"
var walked := 0.


func marker(label: String) -> void:
	print("VISIT %s at %s • %.3f km, %.2f h, %.1f%% • %s" % [label, game.walker.body,
		game.journey.driven_metres/1000., game.journey.hour, game.journey.battery, game.state()])


func problem(text: String) -> bool:
	print("BLOCKED ", text, " • ", game.hud._notice)
	marker("interrupted")
	return false


func walk(to: Vector3, tolerance := .13) -> bool:
	if not to.is_finite() or game.state() != "foot": return problem("Bad walk target " + str(to))
	var stuck := 0
	for i in 1600:
		var body: Vector3 = game.walker.body
		var left := Vector2(to.x-body.x, to.z-body.z)
		if left.length() < tolerance: return true
		game.yaw = atan2(-left.x,-left.y)
		var metres: float = game.walker.step(WALK_DT, Vector2(0,1), game.yaw, clampf(left.length()*3., .35, 1.45))
		if metres > .1: return problem("Unexpected walking step")
		walked += metres
		game.journey.step_trip(WALK_DT, metres/WALK_DT, true, false, 0.)
		game._step_line(WALK_DT)
		if i % 12 == 11:
			game._sync_camera(WALK_DT)
			game._show_places(game.walker.body)
		stuck = stuck+1 if metres < .0001 else 0
		if stuck > 18: break
	return problem("Could not walk to " + str(to))


func gesture(seconds: float) -> void:
	for i in ceili(seconds/.05):
		game.hands.step(.05, game.state()=="car")
		game.journey.step_trip(.05, 0., false, false, 0.)
		game._step_line(.05)


func board() -> bool:
	if not game.ride.near(game.walker.body):
		if not walk(game.ride.car.global_transform * Vector3(1.7,0,0), .24): return false
	game.act("enter")
	for i in 300:
		if game.state() == "car" and game._crossing == "": break
		if game.state() == "car": game.ride.step(WALK_DT)
		else: game._walk_to_door(WALK_DT, Vector2.ZERO)
		game._show_you(WALK_DT)
		game._step_line(WALK_DT)
	gesture(.6)
	if game.state() != "car" or game._crossing != "": return problem("Boarding")
	return true


func get_out() -> bool:
	game.act("leave")
	for i in 180:
		if game.state() == "foot" and game._crossing == "": break
		game._process(WALK_DT)
	if game.state() != "foot" or game._crossing != "": return problem("Could not leave car")
	gesture(.5)
	return true


func set_off() -> bool:
	var home = game.shells["sm/dewey"]
	# Enter acknowledges a story card. It never advances the road.
	for i in 3: game.act("skip")
	if game.journey.card_open(): return problem("Opening cards")
	marker("guest room")
	game.yaw += .65
	gesture(.6)
	# From beside the shut door to the street, as the venue tells it: tests/dewey_house.gd walks it too.
	var way_out: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json")).way_out
	# Round the furniture, as the arrows on the floor lead.
	var path := preload("res://addons/anka_world/walking/footpath.gd").new()
	path.seek(game.walker.ground, game.walker.body, home.frame * Vector3(way_out[0][0],0.,way_out[0][1]))
	while not path.step(100000): pass
	for at in path.way:
		if not walk(at): return false
	game.act("use")
	if not home.door_open(): return problem("Guest room door")
	for at in way_out:
		if not walk(home.frame * Vector3(at[0],0.,at[1])): return false
	if not board(): return false
	marker("at the wheel on Dewey Street")
	return true


func drive_to_breakfast() -> bool:
	# The way to breakfast may have been walked by itself.
	if game.pilot.on: game.pilot.stop(true)
	# The car alone. What the whole autopilot does on foot is for tests/take_time.gd.
	game._drive_on()
	var target: Vector3 = game.venue_anchor(CAFE,"bay")
	# One press of G. Leave both the approach and the final stop to the car.
	if not game.ride.driver.driving_itself(): return problem("No route to breakfast")
	for i in 12500:
		var old: Vector3 = game.ride.car.position
		game.ride.step(DT)
		var now: Vector3 = game.ride.car.position
		var distance := Vector2(now.x-old.x, now.z-old.z).length()
		if not is_finite(distance) or distance > 4.: return problem("Unexpected street displacement")
		game.walker.body = now
		var speed := absf(game.ride.driver.speed())
		game.journey.step_trip(DT, speed, false, false, distance)
		if i % 10 == 0:
			game.camera.position = now + Vector3.UP*1.6
			game.town.follow(game.camera.position)
			game._show_places(now)
			game._step_line(DT)
			await process_frame
		if not game.ride.driver.driving_itself() and speed < .03: break
	game._show_places(game.walker.body)
	marker("by the cafe")
	if game.ride.driver.driving_itself() or absf(game.ride.driver.speed()) >= .03:
		return problem("Did not stop independently")
	if game.walker.body.distance_to(target)>5. or game.journey.driven_metres<2000.:
		return problem("Did not reach the cafe")
	return true


func breakfast() -> bool:
	if not get_out(): return false
	var cafe = game.shells[CAFE].root
	# Walk around the rear bumper and through the gate, keeping the same
	# clearances and contact as a player. Eat at the table outside the shop.
	var yard := [Vector3(-13.5,0,4.5), Vector3(-13.5,0,10.2), Vector3(-5,0,10.2)]
	for p in yard:
		if not walk(cafe.at(p), .26): return false
	for name in ["yard","door","order"]:
		if not walk(game.venue_anchor(CAFE,name), .97 if name == "order" else .23): return false
	var cash: int = game.journey.cash_cents
	game.act("order")
	if game.journey.cash_cents != cash-2013: return problem("Breakfast bill")
	for name in ["door","yard"]:
		if not walk(game.venue_anchor(CAFE,name), .22): return false
	if not walk(cafe.at(Vector3(-3.5,0,8.58)), .22): return false
	game.act("use")
	gesture(.8)
	if not game.hands.answers("seated_at_table"): return problem("Seat outside")
	game.act("eat")
	gesture(3.6)
	game.act("sip")
	gesture(3.6)
	if not game.journey.stamps.has("berkeley"): return problem("Eat and drink")
	game.act("use")
	marker("after breakfast")
	if not walk(game.venue_anchor(CAFE,"yard"), .24): return false
	yard.reverse()
	for p in yard:
		if not walk(cafe.at(p), .26): return false
	return board()


func finish_visit() -> bool:
	if game._mounted_scene != "sf_bush": return problem("Wrong destination")
	game._show_places(game.ride.car.position)
	if not get_out(): return false
	var f: Transform3D = game.shells[HOTEL].frame
	var back := f.affine_inverse()
	var desk: Vector3 = back * game.venue_anchor(HOTEL,"checkin")
	var door: Vector3 = back * game.venue_anchor(HOTEL,"door")
	var stair: Vector3 = back * game.venue_anchor(HOTEL,"stairs")
	var room: Vector3 = back * game.venue_anchor(HOTEL,"room_door")
	var up: float = (back * game.venue_anchor(HOTEL,"stairs_top")).y
	var bed: Vector3 = back * game.venue_anchor(HOTEL,"bedside")
	# Round the nose of the car before crossing the pavement to the entrance.
	for p in [Vector3(7.35,0.,-9.1),Vector3(7.35,0.,-4.8),Vector3(door.x,0.,-1.2),
			Vector3(door.x,0.,-.2),Vector3(door.x,0.,1.2),back*game.venue_anchor(HOTEL,"lobby"),desk]:
		if not walk(f*p, .115): return false
	game.act("use")
	gesture(.4)
	marker("key at the desk")
	if not game.journey.checked_in_venues.has(HOTEL) or game.journey.end_card_open:
		return problem("The key must come before the view")
	for p in [Vector3(4.3,0,desk.z),Vector3(4.4,0,7.4),Vector3(4.4,0,stair.z),stair,
			back*game.venue_anchor(HOTEL,"stairs_top"),Vector3(room.x,up,7.4),
			back*game.venue_anchor(HOTEL,"room"),bed,Vector3(bed.x,up,1.7),Vector3(4.9,up,1.7)]:
		if not walk(f*p, .115): return false
	for k in 80:
		if game.journey.end_card_open: break
		game._step_line(WALK_DT)
		await process_frame
	if not game.journey.end_card_open or not game.journey.stamps.has("bush"):
		return problem("Guest room view")
	marker("above Bush Street")
	game.act("skip")
	if not game.journey.free_roam or game.journey.end_card_open: return problem("No free roam")
	if game.journey.driven_metres < 737000. or walked < 95.: return problem("Incomplete journey")
	if not (sunset_angle > 0. and sunset_angle < 8.):
		return problem("The assisted trip missed the low sun at the evening viewpoint")
	print("WHOLE DAY OK • walked %.2f m, drove %.3f km, free roam" % [walked, game.journey.driven_metres / 1000.])
	return true


func run() -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("day-run-%d" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.hud.curtain.seconds = .02
	if not set_off() or not await drive_to_breakfast() or not breakfast():
		failure("The first morning")
		return
	marker("return to the car")
	# The walk to breakfast was its own. Now the road is wanted.
	if game.pilot.on: game.pilot.stop(true)
	# The car alone. What the whole autopilot does on foot is for tests/take_time.gd.
	game._drive_on()
	await drive_to_hotel(PackedStringArray())
