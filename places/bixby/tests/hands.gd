extends SceneTree
## What hands do on the way, played with keys: $GODOT --headless --path game --script ../tests/hands.gd

const DT := 1.0 / 60.0
const SAVES := "user://test-hands"
var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	ok = false
	push_error("HANDS TEST FAIL: " + what)


func _initialize() -> void: run.call_deferred()


func _key(scene, id: String, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = scene.hud.keys._row(id)["keys"][0]
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(scene, id: String) -> void:
	_key(scene, id)
	scene._process(DT)
	_key(scene, id, false)


func _on(scene, seconds: float) -> void:
	for i in roundi(seconds / DT): scene._process(DT)


func _open_story() -> Node3D:
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = SAVES
	root.add_child(scene)
	# Time goes on only when the test says so.
	scene.set_process(false)
	if scene.journey.opening_active(): scene.journey.skip_opening()
	return scene


func _bone(scene, name: String) -> Vector3:
	var rig: Skeleton3D = scene.you.rig
	rig.force_update_all_bone_transforms()
	return scene.ride.car.global_transform.affine_inverse() * rig.global_transform * rig.get_bone_global_pose(rig.find_bone(name)).origin


func run() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test-hands"): DirAccess.remove_absolute("user://" + f)
	var scene := _open_story()
	var hands = scene.hands
	check(hands.words().keys() == hands.WORDS, "Every word has an answer")
	_key(scene, "window")
	check(not hands.window.wanted, "On foot J opens no window")
	scene.ride.enter(scene.camera)
	scene.ride.view = "seat"
	_on(scene, 1.0)
	var left := _bone(scene, "Bip01_L_Hand")
	var right := _bone(scene, "Bip01_R_Hand")
	var shut: float = scene.ears.car.loss
	check(shut > 20.0 and not hands.answers("window_open"), "Behind shut glass it is quiet (%.0f dB)" % shut)

	_tap(scene, "window")
	check(scene.hud._notice == "Window down", "J lets it down and says so")
	_on(scene, 1.0)
	check(scene.ears.car.loss < shut - 5.0 and scene.ears.car.loss > 8.0, "The street comes in as it opens (%.0f dB)" % scene.ears.car.loss)
	_on(scene, 1.6)
	check(hands.answers("window_open") and scene.ride.car.windows.values().max() == 1.0 and scene.ears.car.loss < 6.0, "and is there when it is open (%.0f dB)" % scene.ears.car.loss)
	check(_bone(scene, "Bip01_L_Hand").distance_to(left) < 0.01, "Both hands stayed on the wheel")

	_tap(scene, "arm")
	_on(scene, 2.0)
	check(hands.answers("arm_out") and _bone(scene, "Bip01_L_Hand").x < left.x - 0.2, "K lays the arm on the sill (%s)" % _bone(scene, "Bip01_L_Hand"))
	check(_bone(scene, "Bip01_R_Hand").distance_to(right) < 0.01, "and the other hand steers on")
	var sill := _bone(scene, "Bip01_L_Hand")
	_key(scene, "arm")
	_on(scene, 2.0)
	check(_bone(scene, "Bip01_L_Hand").x < -scene.ride.car.sheet.size[1] * 0.5, "Held, the wrist goes out past the side of the car (%s of %.2f)" % [_bone(scene, "Bip01_L_Hand"), scene.ride.car.sheet.size[1] * 0.5])
	_key(scene, "arm", false)
	_on(scene, 2.0)
	check(_bone(scene, "Bip01_L_Hand").distance_to(sill) < 0.02, "and comes back to the sill")

	# A figure can change at any time.
	scene._be("pm")
	_on(scene, 0.1)
	check(scene.who == "pm" and _bone(scene, "Bip01_L_Hand").x < left.x - 0.2, "The other traveller has the arm there too")

	var saved: Dictionary = scene.snapshot()
	check(saved.hands.window and saved.hands.arm == 1, "The saved game knows (%s)" % saved.hands)
	scene.keep.write("auto", saved)
	_tap(scene, "leave")
	check(scene.state() == "car", "Whoever gets out takes the arm in first")
	var took := 0.0
	while scene.state() == "car" and took < 3.0:
		scene._process(DT)
		took += DT
	check(scene.state() == "foot" and took < 1.6, "and stands beside the car then (%.1f s)" % took)
	check(hands.answers("window_open") and not hands.answers("arm_out"), "The window stays as it was left")
	scene.free()

	var again := _open_story()
	_on(again, 0.1)
	check(again.state() == "car" and again.hands.answers("window_open") and again.hands.answers("arm_out") and again.who == "pm", "So it opens again")
	# Shutting it takes the arm in.
	_tap(again, "window")
	_on(again, 4.0)
	check(not again.hands.answers("arm_out") and again.hands.window.down == 0.0, "J with the arm out: arm in, then the glass up")
	# From before there were hands.
	var older: Dictionary = again.snapshot()
	older.erase("hands")
	again.hands.window.press()
	_on(again, 3.0)
	again.kept = {}
	again._restore(older)
	check(again.hands.window.down == 0.0 and again.state() == "car", "A saved game of yesterday opens, with the window shut")
	again.keep.write("auto", again.snapshot())

	# The bay is heard beside it, and louder with the window down.
	var stop: Dictionary = again.journey.data.checkpoints.filter(func(c): return c.id == "pch")[0] if again.journey.data.has("checkpoints") else {}
	if stop: await _the_sea(again, again._vec3(stop.at))
	again.free()
	print("HANDS OK: %d checks" % checks if ok else "HANDS FAIL")
	quit(0 if ok else 1)


func _the_sea(scene, at: Vector3) -> void:
	scene._place_in_town("", at)
	scene.extra_shells["sm/streets"].root.coast.arrive(at)
	_on(scene, 0.5)
	var ears = scene.ears
	check(ears.coast.roar > 40.0 and ears.coast.roar < 62.0, "At the highway one hears the bay (%.0f dB(A))" % ears.coast.roar)
	# The bay lies to the south-west of the highway.
	check(ears.coast.from.x < 0.0, "from where it lies (%s)" % ears.coast.from)
	var before: float = ears.car.loss
	_tap(scene, "window")
	_on(scene, 3.0)
	check(ears.car.loss < before - 20.0, "and it comes in through the window")
