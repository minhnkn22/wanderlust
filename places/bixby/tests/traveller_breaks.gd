extends SceneTree
## What interrupts the traveller: a jump on the way to the door, half through it and after it, a change of view meanwhile, the
## list of stops over everything, a wall and a car behind them, and a save out of the middle of it. Out of a review, 28 December 2026.
## godot --headless --path game --script ../tests/traveller_breaks.gd

const DT := 1.0 / 60.0
var failed := 0
var checks := 0
var s


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	failed += 1
	printerr("FAIL ", what)


func _initialize() -> void: run.call_deferred()


func press(key: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = key
	e.keycode = key
	s.hud._unhandled_key_input(e)


func steps(count: int) -> void:
	for i in count: s._process(DT)


func jump(to: String) -> void:
	check(s.start_at_stop(to), "Start at " + to)
	await process_frame
	while s.hud.curtain.busy: await process_frame


# Whoever stands somewhere is seen there, and the eye is with them.
func together(when: String) -> void:
	check(not s._to_door and s._door_way.is_empty() and s._crossing == "", when + ": on the way to no door")
	steps(2)
	check(s.you._actor.global_position.distance_to(s.walker.body) < 1.5, when + ": the figure is where they are, %.1f m" % s.you._actor.global_position.distance_to(s.walker.body))
	check(s.camera.position.distance_to(s.walker.body) < 6.0, when + ": and the eye with them, %.1f m" % s.camera.position.distance_to(s.walker.body))
	check(s.ride.car.doors["door-fl"] == 0.0, when + ": the door is shut")


func at_the_door() -> void:
	s.walker.place(s.you.beside(s.ride.car.transform))
	steps(3)


func open_story(saves: String) -> void:
	s = load("res://story.tscn").instantiate()
	s.saves = saves
	root.add_child(s)
	s.set_process(false)


func run() -> void:
	var saves := OS.get_cache_dir().path_join("wanderlust_breaks_%d" % OS.get_process_id())
	open_story(saves)
	s.act("skip_all")
	steps(1)
	s.journey.pay_order("sm/bubueys")

	# Behind an open list nothing else is done.
	at_the_door()
	press(KEY_T)
	var before := [s.over_shoulder, s.who]
	for key in [KEY_V, KEY_8, KEY_F, KEY_N]: press(key)
	check(s.hud.stops_open() and [s.over_shoulder, s.who] == before and not s._to_door and s.state() == "foot", "The list of stops has the keys to itself")
	press(KEY_T)
	check(not s.hud.stops_open(), "and T shuts it")

	# Against the shut door of the room, looking away from it.
	var home = s.shells["sm/dewey"]
	var back: Transform3D = home.frame.affine_inverse()
	var door: Vector3 = back * s.venue_anchor("sm/dewey", "door")
	var out: float = PI * 0.5 + home.frame.basis.get_euler().y
	s.walker.place(home.frame * Vector3(door.x + 0.65, 0, door.z))
	for i in 45: s.walker.step(DT, Vector2(0, 1), out, 1.4)
	s.yaw = out + PI
	s.shoulder.reset()
	steps(60)
	var eye: Vector3 = back * s.camera.position
	check(not home.door_open() and eye.x > door.x, "The eye stays in the room when they lean on its door (%.2f, door %.2f)" % [eye.x, door.x])

	# With the car behind them.
	for off in [1.3, 1.8, 3.2]:
		s.walker.place(s.ride.car.transform * Vector3(off, 0, 0))
		s.yaw = s.ride.car.rotation.y - PI * 0.5
		s.pitch = 0.25
		s.shoulder.reset()
		steps(40)
		eye = s.ride.car.transform.affine_inverse() * s.camera.position
		check(absf(eye.x) > 0.9 or eye.y > 1.4, "The eye stays out of the car behind them, %.1f m (%s)" % [off, eye])
	s.pitch = 0.0

	# On the way to the door, and away.
	s.walker.place(s.ride.car.transform * Vector3(1.6, 0, 0))
	steps(3)
	press(KEY_F)
	steps(8)
	check(s._to_door, "Round the car to the driver's door")
	await jump("dewey")
	together("Set down on the way to the door")
	steps(400)
	check(s.state() == "foot", "and nobody is taken into the seat later")

	# In, and seen to be.
	at_the_door()
	press(KEY_F)
	steps(25)
	check(s.state() == "car" and s._crossing == "in" and s.ride.car.doors["door-fl"] > 0.0, "Half through the door")
	s.ride.view = "wide"
	s.over_shoulder = false
	press(KEY_8)
	check(s.who == "pm", "Somebody else gets in")
	s._save_now()
	s.free()
	open_story(saves)
	steps(2)
	check(s.state() == "car" and s._crossing == "" and s.ride.view == "wide" and not s.over_shoulder and s.who == "pm", "A save out of the middle of it opens in the seat, with the view, the eyes and the traveller that were chosen")
	check(s.ride.car.doors["door-fl"] == 0.0, "and the door shut")

	# Out, through their eyes, and away: the eye does not come from the old place later.
	press(KEY_F)
	steps(2)
	check(s.state() == "foot", "Out again")
	await jump("berkeley")
	steps(5)
	press(KEY_C)
	steps(1)
	check(s.over_shoulder, "Over the shoulder")
	together("Another view after a jump")

	# Half out, and away.
	at_the_door()
	press(KEY_F)
	steps(200)
	check(s.state() == "car" and s._crossing == "", "In the seat")
	press(KEY_F)
	steps(20)
	check(s._crossing == "out", "Half out")
	await jump("dewey")
	together("Set down half out of the car")
	s.free()
	for one in DirAccess.get_files_at(saves.get_base_dir()):
		if one.begins_with(saves.get_file()): DirAccess.remove_absolute(saves.get_base_dir().path_join(one))
	if failed == 0: print("TRAVELLER BREAKS OK, %d checks" % checks)
	quit(mini(failed, 1))
