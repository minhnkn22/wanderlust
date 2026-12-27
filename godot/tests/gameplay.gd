extends SceneTree
const Game = preload("../malibu/game.gd")
const DT := 1.0 / 60
var data: Dictionary
var g: Game
var failed := false
var base := "user://test-malibu-" + str(OS.get_process_id())


func _initialize():
	call_deferred("test")


func check(ok: bool, label: String):
	if not ok and not failed:
		push_error(label)
		failed = true
		quit(1)


func fresh():
	if g:
		g.free()
	g = Game.new()
	g.autosave = false
	g.save_base = base
	root.add_child(g)
	g.setup(data)


func restart(slot: String):
	var before := g.snapshot()
	check(g.save_trip(slot), "save " + slot)
	fresh()
	check(g.load_trip(slot), "load " + slot)
	var after := g.snapshot()
	for field in before:
		check(
			before[field] == after[field],
			"restore " + field + " " + str(before[field]) + " != " + str(after[field])
		)


func walk_to(frame_at: Transform3D, point: Array):
	var target := g.Road.local_point(frame_at, point)
	var steps := ceili((target - g.feet).length() * 60) + 160
	for i in steps:
		var delta := target - g.feet
		var left := Vector2(delta.x, delta.z).length()
		var pace: float = g.foot.velocity.length()
		if left < 0.045 and pace < 0.05:
			g.step(DT)
			return
		g.yaw = atan2(-delta.x, -delta.z)
		# Release the key a stopping distance early, as a player would.
		g.step(DT, 0.0 if left < maxf(0.045, pace / 19.0 + 0.004) else 1.0)
	check(false, "blocked walk to " + str(point) + " at " + str(g.feet * frame_at))


func drive_to(name: String):
	g.destination = name
	g.press(KEY_G)
	check(g.assist, "Assist unavailable")
	for i in 13000:
		var previous := g.car.position
		g.step(DT)
		check(previous.distance_to(g.car.position) < 1.2, "teleported")
		if not g.assist:
			break
	var dest: Dictionary = data.destinations[name]
	var local := g.car.position * g.road.frame(dest.s)
	print("Arrived ", name, " station ", g.station, " local ", local, " mileage ", g.mileage)
	check(
		(
			not g.assist
			and g.speed == 0
			and absf(g.station - dest.s) < 0.65
			and absf(local.x - dest.x) < 0.45
		),
		"Missed " + name + " · " + str(g.station) + " " + g.toast
	)
	check(g.road.body_clear(g.car.transform, g.station), "car intersects obstacle")


func test():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	fresh()
	g.hour=8.
	for target in [12.,17.5,17.85,18.35,21.,6.43,8.]:
		g.press(KEY_L)
		check(is_equal_approx(g.hour,target),"Time cycle at "+str(target))
	g.flow.density = 0
	g.flow.place(g)
	g.car.transform = g.traffic[0].transform
	g.station = g.flow.actors[0].s
	g.flow.density = 2
	g.flow.place(g)
	for other in g.traffic:
		check(not other.visible or not g.Flow.overlaps(other.transform, g.car.transform), "traffic reactivation")
	for index in range(1, 6):
		g.preset(index)
		check(g.driving == (index in [1, 3]) and g.seated == (index == 5), "preset")
		check(g.road.body_clear(g.car.transform, g.station), "preset body")
		check(g.camera.position.is_finite(), "camera")
		if not g.seated:
			check(g.clear_foot(g.feet), "preset feet")
	g.preset(1)
	check(g.driver_view, "driver view")
	g.press(KEY_C)
	check(not g.driver_view and g.camera.position.distance_to(g.car.position) > 6, "chase")
	g.look(0.4, 0.2)
	g.refresh()
	check(g.camera.position.is_finite(), "look")
	g._process(DT)
	var pose := g.car.transform
	g.press(KEY_B)
	g.press(KEY_1)
	check(not g.bag and g.snacks == 2 and g.serving == "food", "snack in hand")
	g.press(KEY_2)
	check(g.serving == "food", "one hand, one thing")
	for i in 180: g.step(DT)
	check(g.snacks == 1 and g.food > 99 and g.sip_time == 0, "snack")
	g.press(KEY_2)
	for i in 180: g.step(DT)
	check(g.quarters == 11 and g.water > 70, "water")
	g.press(KEY_4)
	check(g.sip_time == 0 and g.car.transform == pose and "counter" in g.toast, "no coffee yet, and no jump")
	for i in 3:
		g.press(KEY_1)
		for j in 180: g.step(DT)
	check(g.snacks == 0 and "shelves" in g.toast, "empty bag")
	# The lamp switch, the stalk and the hazards.
	g.press(KEY_5)
	check(g.lamp_mode == 1, "headlights on")
	g.press(KEY_5)
	g.press(KEY_5)
	check(g.lamp_mode == 0, "headlights automatic")
	for turn in [[KEY_Q, -1, 0.2], [KEY_E, 1, -0.2]]:
		g.press(turn[0])
		check(g.signal_side == turn[1], "signal")
		g.wheel_angle = turn[2]
		g.settle_signal()
		check(g.signal_side == turn[1], "signal through the turn")
		g.wheel_angle = 0
		g.settle_signal()
		check(g.signal_side == 0, "signal cancels itself")
	g.press(KEY_BACKSLASH)
	check(g.hazard, "hazards")
	g.press(KEY_E)
	check(not g.hazard and g.signal_side == 1, "signal replaces hazards")
	g.preset(3)
	g.press(KEY_G)
	for i in 100:
		g.step(DT)
	g.step(DT, 1, -1)
	check(not g.assist and g.speed > 1 and g.steer > 0, "manual takeover")
	g.press(KEY_F)
	check(g.driving, "moving exit")
	for i in 100:
		g.step(DT, 0, 0, false, true)
	check(absf(g.speed) < 0.01, "handbrake")
	g.step(DT, -1)
	check(g.speed < 0, "reverse")
	g.preset(1)
	# Begin at the browser regression's only shortcut, 105 m before the shop.
	g.station = data.destinations.dunes.s
	g.car.transform = g.road.pose(g.station, data.mainLane)
	g.heading = g.car.rotation.y
	g.flow.reset(g)
	drive_to("shop")
	var parked := g.car.transform
	g.press(KEY_F)
	check(not g.driving and not g.clear_foot(parked.origin), "F and car contact")
	var shop := g.road.shop
	var deck := g.road.deck
	check(g.road.blocked(shop * Vector3(10.89, 0, 3.05), 0.245), "charger contact")
	check(g.road.blocked(shop * Vector3(14.8, 0, 2.0), 0.245), "glass contact")
	check(g.road.blocked(deck * Vector3(5.5, 0, 36), 0.245), "rail contact")
	check(g.road.blocked(deck * Vector3(3.9, 0, 46), 0.245), "bench contact")
	check(g.road.blocked(deck * Vector3(0, 0, 222), 0.245), "deck end")
	check(g.road.blocked(deck * Vector3(0, 0, 1), 1.02), "cars on deck")
	for pt in [[-1.78, -3.35], [1.65, -3.35], [1.65, 0]]:
		walk_to(parked, pt)
	walk_to(shop, data.shop.pump)
	g.press(KEY_E)
	check(g.charging, "connect")
	for i in 60:
		g.step(DT)
	check(g.battery > 78, "charge")
	restart("auto")
	g.press(KEY_F)
	check(not g.driving, "charging lock")
	for i in 750:
		g.step(DT)
	check(g.battery == 100 and g.charging, "full charge")
	g.press(KEY_E)
	check(not g.charging, "unplug")
	walk_to(shop, [10, 0])
	walk_to(shop, data.shop.entrance)
	walk_to(shop, data.shop.counter)
	g.press(KEY_E)
	check(g.order == "cart" and g.cash == 5000, "order")
	g.press(KEY_E)
	check(g.order == "paid" and g.cash == 4650 and g.sips == 0, "pay")
	restart("auto")
	# The hand with the bottle in it cannot also take the cup.
	g.press(KEY_2)
	g.press(KEY_E)
	check(g.sip_time > 0 and g.order == "paid" and g.pickup_time == 0, "coffee waits for the water")
	for i in 180: g.step(DT)
	g.press(KEY_E)
	check(g.order == "" and g.sips == 3 and g.cash == 4650, "pickup")
	g.press(KEY_E)
	check(g.cash == 4650 and g.order == "", "double purchase")
	walk_to(shop, data.shop.entrance)
	for pt in [[1.65, 0], [1.65, -3.35], [-1.78, -3.35], data.vehicle.landing]:
		walk_to(parked, pt)
	g.press(KEY_F)
	check(g.driving and g.cupholder and g.car.transform == parked, "board shop")
	drive_to("pier")
	check(g.mileage > 2300 and g.battery < 100 and g.food < 78, "needs and charge")
	parked = g.car.transform
	g.press(KEY_F)
	check(not g.driving and not g.cupholder and g.sips == 3, "carry")
	for pt in [[0, -2], [0, 46], [3.0, 46]]:
		walk_to(deck, pt)
	g.press(KEY_E)
	check(g.seated, "east bench")
	g.press(KEY_4)
	for i in 180:
		g.step(DT)
	check(g.sips == 2 and g.seated and g.caffeine > 0, "first sip")
	var seat := g.feet
	restart("manual")
	g.press(KEY_E)
	walk_to(deck, [-3.0, 46])
	g.press(KEY_E)
	check(g.seated and (g.feet * deck).x < 0, "opposite bench")
	g.press(KEY_E)
	for pt in [[0, 46], [0, -2]]:
		walk_to(deck, pt)
	walk_to(parked, data.vehicle.landing)
	g.press(KEY_F)
	check(g.driving and g.cupholder and g.sips == 2 and g.car.transform == parked, "board pier")
	g.rain = 0.75
	drive_to("shop")
	check(g.sips == 2 and g.cash == 4650, "return trip")
	for i in 2:
		g.press(KEY_4)
		for j in 180:
			g.step(DT)
	check(g.sips == 0 and not g.cupholder, "three sips")
	restart("auto")
	check(g.load_trip() and g.seated and g.feet == seat and g.sips == 2, "manual slot isolation")
	# Trips saved before the benches moved: sitting with the old standing spot,
	# or standing on it, now inside the bench.
	for sitting in [true, false]:
		var old := g.snapshot()
		var inside := deck * Vector3(3.8, 0, 46)
		old.stand_at = inside
		old.seated = sitting
		old.feet = deck * Vector3(4.1, 0, 46.61) if sitting else inside
		var file := FileAccess.open(base + ".old", FileAccess.WRITE)
		file.store_var(old)
		file.close()
		check(g.load_trip("old") and g.seated == sitting, "old bench trip")
		if sitting: g.press(KEY_E)
		check(not g.seated and g.clear_foot(g.feet), "off the moved bench")
		check(g.feet.distance_to(inside) < 0.8, "beside the bench")
		walk_to(deck, [0, 46])
	# Half the turn within a tenth of a second of the key, nine tenths within three, as in the older game; and the drawn wheel neither jumps nor lags for long.
	g.preset(3)
	g.speed = 20.0
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var turned := []
	var jump := 0.0
	for i in 60:
		var drawn: float = g.wheel_turn()
		g._process(1.0 / 60.0)
		jump = maxf(jump, absf(g.wheel_turn() - drawn))
		turned.append(g.steer)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	check(turned[6] > 0.5 and turned[18] > 0.9, "the car answers the key: %.2f after 0.12 s, %.2f after 0.32 s" % [turned[6], turned[18]])
	check(jump < 0.12 and absf(g.wheel_turn() - g.rim_goal()) < 0.02, "the drawn wheel moves softly: %.2f rad in a frame" % jump)
	# Hands and photographs belong to the moment, not to the trip.
	g.preset(3)
	g.rim = 1.0
	g.preset(3)
	check(is_equal_approx(g.wheel_turn(), g.rim_goal()), "fresh hands")
	check(g.save_trip("old"), "save driving")
	g.rim = 1.0
	check(g.load_trip("old") and is_equal_approx(g.wheel_turn(), g.rim_goal()), "loaded hands")
	g.posing = true
	g.press(KEY_B)
	g.advance(DT)
	check(not g.hud.visible, "nothing over a photograph")
	g.posing = false
	g.press(KEY_B)
	check(g.hud.visible, "display returns")
	g.press(KEY_4, true)
	check(not g.seated and not g.driving and not g.sips, "force pier preset")
	g.press(KEY_R)
	for i in 60: g.step(DT)
	g.press(KEY_F)
	drive_to("point")
	# Choose a destination behind a car already at cruise speed.
	for dir in [1, -1]:
		g.preset(3)
		g.car.transform = g.road.pose(g.station, dir * data.mainLane, dir)
		g.heading = g.car.rotation.y
		g.destination = "point" if dir > 0 else "dunes"
		g.press(KEY_G)
		for i in 540:
			g.step(DT)
		check(g.speed > 0.9 * g.cruise_mph * 0.44704, "cruise before turn: %.1f" % g.speed)
		g.press(KEY_G)
		drive_to("shop" if dir > 0 else "pier")
	# Traverse Carbon Beach from the actual highway entrance.
	g.preset(1)
	g.press(KEY_F)
	var gate: float = data.destinations.dunes.s
	g.feet = g.road.pose(gate,-g.road.kerb-1.).origin
	g.foot_s = gate
	g.yaw = g.road.frame(gate).basis.get_euler().y+PI*.5
	for i in 1250:
		g.step(DT,1.,0.,true)
	check((g.feet*g.road.frame(g.foot_s)).x < -25., "Carbon beach access")
	check(g.feet.y < -0.5, "Shore elevation")
	print("Beach walk ",g.feet," station ",g.foot_s)
	g.capture = true
	g.preset(5)
	check(not g.hud.visible and not g.save_trip(), "capture isolation")
	for slot in [".auto", ".manual", ".old"]:
		DirAccess.remove_absolute(base + slot)
	if not failed:
		print("Malibu gameplay passed")
		quit(0)
