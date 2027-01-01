extends SceneTree
## Both figures on a two-level step beside the story, and then the screen on which one of them is chosen, as the page would use it:
## $GODOT --headless --path game --script ../tests/traveller.gd
const Player := preload("res://addons/anka_world/people/player.gd")
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Older := preload("res://older.gd")
const DT := 1.0 / 60.0
var slot := OS.get_cache_dir().path_join("story-traveller-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
var checks := 0
var failed := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	failed += 1
	push_error("TRAVELLER TEST FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var figure := Player.new()
	root.add_child(figure)
	var curb := func(p: Vector3): return 1.0 if p.x < 3.0 else 1.12
	var here := Transform3D(Basis.IDENTITY, Vector3(3, 1, 7))
	for who in ["pf", "pm"]:
		if not figure.open("res://assets/people/players/" + who):
			quit(1)
			return
		for i in 30:
			figure.step(1.0/60, {"how":"foot", "at":here, "floor":curb})
		for side in ["L", "R"]:
			var bone := figure.rig.find_bone("Bip01_" + side + "_Toe0")
			var toe := figure.rig.to_global(figure.rig.get_bone_global_pose(bone).origin)
			if absf(toe.y - curb.call(toe)) > 0.01 or (side == "L") != (toe.x < 3.0):
				printerr(who, " ", side, " off curb ", toe)
				quit(1)
				return
	figure.free()
	screen()
	if failed == 0: print("TRAVELLER OK (%d checks)" % checks)
	quit(1 if failed else 0)


func _story(saves: String, page := true) -> Node3D:
	var game: Node3D = load("res://story.tscn").instantiate()
	game.saves = saves
	root.add_child(game)
	game.set_process(false)
	game.hud.curtain.seconds = 0.01
	game.traveller.page = page
	return game


func _on(game, seconds: float) -> void:
	for i in roundi(seconds / DT): game._process(DT)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func _tint(game, part: String) -> Variant: return game.traveller.look.get(part)


func screen() -> void:
	var game := _story(slot + "-new")
	var t = game.traveller
	var cmd := func(what: String): game._run_page_cmd("traveller:" + what)
	_on(game, 0.2)
	check(not t.open and game.journey.opening_active(), "The title cards come first")
	game._run_page_cmd("film:on")
	_on(game, 0.2)
	check(not t.open, "Nothing opens under the film")
	game._run_page_cmd("film:seen")
	_on(game, 0.5)
	check(t.open and t.for_page().first, "After the film one chooses")
	cmd.call("here")
	var seen: Dictionary = t.for_page()
	check(seen.choices.who == ["pf", "pm"] and seen.choices.keys().size() == (7 if seen.choices.has("face") else 6) and JSON.parse_string(JSON.stringify(seen)) != null, "The page hears what there is")
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/words.json")).traveller.swatches
	for part: String in words:
		check(seen.choices[part].map(func(one): return one.name) == words[part], "The colours of %s lie in the order of their words" % part)
	check(not game.hud.visible and t.look == t.first_look("pf") and not t.look.is_empty(), "The game's own panels are away, and the figure is dressed")
	var hour: float = game.journey.hour
	var at: Vector3 = game.walker.body
	_key(KEY_W)
	_key(KEY_E)
	game.act("use")
	_on(game, 1.0)
	check(t.open and game.walker.body == at and is_equal_approx(hour, game.journey.hour), "Nobody walks and no time goes by")
	_look_at(game)

	# What the page sends is not taken as it is.
	var before: Dictionary = t.look.duplicate()
	for bad in ["look:", "look:{", "look:[1]", "look:{\"skin\":\"green\"}", "look:{\"skin\":3}", "look:{\"hat\":\"red\"}", "look:{\"skin\":\"deep\"," + " ".repeat(700) + "}", "who:", "who:../pf", "nothing", "turn:nan", "turn:inf", "frame:0:0:nan:1", "frame:1", "frame:0.5:0:0.5:1"]: cmd.call(bad)
	check(t.look == before and game.who == "pf" and is_finite(t._spin), "Nonsense changes nothing")
	cmd.call("look:{\"skin\":\"deep\",\"hat\":\"red\",\"top\":\"rust\"}")
	check(_tint(game, "skin") == "deep" and _tint(game, "top") == "rust" and not t.look.has("hat"), "Of what is right it takes that")
	var spin: float = t._spin
	cmd.call("turn:0.2")
	check(is_equal_approx(t._spin, spin + 0.2), "It turns")
	for one in [["  Mi  nh ", "Mi nh"], ["[b]Ann[/b]", "bAnnb"], ["{name}<i>", "namei"], ["Łucja", "Łucja"], ["Nguyễn Văn", "Nguyễn Văn"], ["美咲", "美咲"], ["O'Neil-Ruiz Jr.", "O'Neil-Ruiz Jr."],
			["abcdefghijklmnopqrstuvwxyz", "abcdefghijklmnop"], ["a\nb\tc", "abc"], ["🙂", ""]]:
		cmd.call("name:" + one[0])
		check(t.name == one[1], "%s is called %s (%s)" % [one[0].c_escape(), one[1], t.name])
	check(game.journey.traveller_name == game.journey.data.start.get("name", "traveller"), "Without a name the journey has its own word")
	check(t.line("host.greet") == game.Words.line("host.greet") and t.with_key(game.journey.data.destination, "Ellis · Hello. Up the stairs.") == "Ellis · Hello. Up the stairs.", "and nobody says a name")

	# The other figure, in clothes of its own unless one has chosen some.
	cmd.call("who:pm")
	_on(game, 0.2)
	check(game.who == "pm" and _tint(game, "top") == "rust" and (_tint(game, "skin") == "deep" or t.face != ""), "What was chosen goes over to the other figure")
	cmd.call("reset")
	check(t.look == t.first_look("pm"), "Reset gives back its own clothes")
	cmd.call("who:pf")
	_on(game, 0.2)
	check(game.who == "pf" and t.look == t.first_look("pf"), "which change with the figure")
	for i in 20:
		cmd.call("surprise")
		check(t.look.size() == 5 and t._clean_look(t.look) == t.look and t.look.top != t.look.bottoms, "A surprise can be worn")
	cmd.call("who:pm")
	cmd.call("look:{\"skin\":\"deep\",\"hair\":\"gray\"}")
	cmd.call("name:Łucja")
	var worn: Dictionary = t.look.duplicate()
	cmd.call("done")
	_on(game, 0.3)
	check(not t.open and t.chosen and game.hud.visible and game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Then the trip begins")
	check(game.hud._notice.contains("Łucja"), "with the name (%s)" % game.hud._notice)
	check(t.line("host.greet").contains("Łucja") and t.line("host.goodbye").contains("Łucja"), "Hosts know it")
	var key: String = t.with_key(game.journey.data.destination, "Ellis · Hello. Up the stairs.")
	check(key.contains("Łucja") and key.ends_with("Up the stairs."), "and so does the hotel (%s)" % key)
	_key(KEY_W)
	check(game.state() == "foot" and t.for_page().keys().size() == 4, "A closed screen costs the page nothing")
	check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP, "The window is filled as before")
	_on(game, 1.0)
	check(not t.open, "It does not come again by itself")
	game._save_now()
	game.free()

	game = _story(slot + "-new")
	t = game.traveller
	_on(game, 0.5)
	check(game.who == "pm" and t.look == worn and t.name == "Łucja" and game.journey.traveller_name == "Łucja" and not t.open, "All of it comes back")
	# Later, from the car.
	game.ride.enter(game.camera)
	_on(game, 0.2)
	game._run_page_cmd("traveller:open")
	_on(game, 0.3)
	check(t.open and not t.for_page().first and AudioServer.is_bus_mute(0), "From the car one can change")
	check(t._stand.origin.distance_to(game.ride.car.global_position) < 4.0 and (game.you.rig.global_position - t._stand.origin).slide(Vector3.UP).length() < 0.3, "and stands beside it")
	game._run_page_cmd("traveller:done")
	_on(game, 0.3)
	check(game.state() == "car" and not AudioServer.is_bus_mute(0) and not t.open, "and then sits in it again")
	game.free()

	# A save from before there was a choice.
	var keep := Keep.new(slot + "-new", Older.VERSION, Older.upgrade)
	var old: Dictionary = keep.read("auto")
	check(old.has("traveller"), "It is in the save")
	old.erase("traveller")
	old.journey.traveller_name = "Sam"
	Keep.new(slot + "-old", Older.VERSION, Older.upgrade).write("auto", old)
	game = _story(slot + "-old")
	_on(game, 0.5)
	check(not game.traveller.open and game.traveller.chosen and game.who == "pm" and game.traveller.look.is_empty(), "An old trip goes on with its figure as it was")
	check(game.journey.traveller_name == "Sam", "and is called what it was called")
	game._save_now()
	game.free()
	game = _story(slot + "-old")
	check(game.journey.traveller_name == "Sam", "the next time too")
	game.free()
	old.traveller = {"chosen": "yes", "name": ["x"], "look": {"skin": "nobody", "top": 4}}
	Keep.new(slot + "-bad", Older.VERSION, Older.upgrade).write("auto", old)
	game = _story(slot + "-bad")
	check(game.traveller.name == "" and game.traveller.look.is_empty(), "A spoilt save is read with care")
	game.free()

	# A page without the screen, no page, and a drive.
	game = _story(slot + "-mute")
	game.journey.skip_opening()
	_on(game, 13.0)
	check(not game.traveller.open and game.hud.visible and not game.traveller.chosen, "A page that does not answer is not waited for")
	game.free()
	game = _story(slot + "-none", false)
	game.journey.skip_opening()
	_on(game, 0.5)
	check(not game.traveller.open, "Without a page nothing opens")
	game.free()
	# Only a page can ask for a drive, and then it is this that story.gd does.
	game = _story(slot + "-drive")
	game.traveller.skip()
	game.journey.skip_opening()
	_on(game, 0.5)
	check(not game.traveller.open and game.traveller.chosen, "A drive begins on the road")
	game.free()


# The whole figure is in the part of the window that is free, in any window.
func _look_at(game) -> void:
	var t = game.traveller
	for free in [[0.0, 0.0, 0.62, 1.0], [0.0, 0.0, 1.0, 0.47]]:
		game._run_page_cmd("traveller:frame:%s:%s:%s:%s" % free)
		_on(game, 0.1)
		var size: Vector2 = game.camera.get_viewport().get_visible_rect().size
		var rig: Skeleton3D = game.you.rig
		rig.force_update_all_bone_transforms()
		for bone in ["Head", "L_Toe0", "R_Toe0", "L_Hand", "R_Hand"]:
			var p: Vector2 = game.camera.unproject_position(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Bip01_" + bone)).origin)) / size
			check(p.x > free[0] and p.y > free[1] + 0.02 and p.x < free[2] and p.y < free[3] - 0.005, "%s is seen in %s (%s)" % [bone, free, p])
