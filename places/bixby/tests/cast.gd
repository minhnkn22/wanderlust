extends SceneTree
## Private people (CAST.md) in the story, without packs and with packs of somebody who is nobody: the house, the café, the one who travels, and a saved trip.
## $GODOT --headless --path game --script ../tests/cast.gd
const Cast := preload("res://story/cast.gd")
const DT := 1.0 / 60.0
const HOME := "sm/dewey"
const HOTEL := "res://story/places/sf_golden_gate.tscn"
const CAFE := "sm/bubueys"
var slot := OS.get_cache_dir().path_join("story-cast-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
var packs := slot + "-packs"
var checks := 0
var failed := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	failed += 1
	push_error("CAST TEST FAIL: " + what)


func _initialize() -> void: run.call_deferred()


func run() -> void:
	create_timer(240.0, true, false, true).timeout.connect(func() -> void:
		printerr("CAST TEST FAIL: too long")
		quit(1))
	OS.unset_environment("WANDERLUST_CAST")
	await _without()
	var made := ProjectSettings.globalize_path("res://").path_join("../atum/tools/people/made_up.gd").simplify_path()
	if not ResourceLoader.exists(Cast.PERFORMER) or not FileAccess.file_exists(made):
		print("This engine has no performers: only the game without them was tried.")
	else:
		await _with(load(made))
	print("CAST OK (%d checks)" % checks if failed == 0 else "%d of %d checks failed" % [failed, checks])
	quit(1 if failed else 0)


func _story(saves: String) -> Node3D:
	var game: Node3D = load("res://story.tscn").instantiate()
	game.saves = saves
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.hud.curtain.seconds = 0.01
	game.traveller.page = true
	return game


func _until(game: Node3D, ready: Callable) -> bool:
	for i in 900:
		if ready.call(): return true
		game._process(DT)
		await process_frame
	return ready.call()


func _wait(game: Node3D, frames: int) -> void:
	for i in frames:
		game._process(DT)
		await process_frame


# What an orderly person would say about the sheet, packs or not.
func _sheet() -> void:
	var sheet: Dictionary = Cast.sheet()
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/traveller.json"))
	check(sheet.travellers.size() >= 4 and ["pf", "pm"].all(func(who): return sheet.travellers.filter(func(one): return one.of == who).size() >= 2), "At least two faces for either figure")
	var number := RegEx.create_from_string("^p\\d{3}$")
	for one: Dictionary in sheet.parts.values() + sheet.travellers: check(number.search(one.who) != null, "%s is not a number" % one.who)
	for one: Dictionary in sheet.travellers:
		for part: String in ["skin", "hair"]: check(looks.parts[part].colours.any(func(c): return c.id == one.own[part]), "%s has a %s that nobody can choose" % [one.who, part])


func _without() -> void:
	check(not Cast.here() and Cast.faces().is_empty(), "Nobody has packs")
	_sheet()
	var game := _story(slot + "-plain")
	var t = game.traveller
	game.journey.skip_opening()
	await _wait(game, 70)
	var house = game.shells[HOME].root
	check(house._host is MeshInstance3D and house._close == null, "The host of the repository stands at his laptop")
	check(not house.has_meta(&"close_ups") and Cast.worn(game.you) == "", "Nobody is waited for")
	if not t.open: t.run("open")
	check(t.open and not t.for_page().has("face") and not t.for_page().choices.has("face"), "The page hears of no faces")
	t.run("face:p061")
	check(t.face == "" and t.snapshot().get("face", "") == "", "and can choose none")
	var hotel: Node3D = load(HOTEL).instantiate()
	root.add_child(hotel)
	Cast.tend(game.later, [hotel])
	await _wait(game, 30)
	check(hotel.staff == null, "Nobody at the hotel's desk")
	hotel.free()
	game.free()
	await process_frame


func _with(made: GDScript) -> void:
	var sheet: Dictionary = Cast.sheet()
	for one: Dictionary in sheet.parts.values() + sheet.travellers: check(made.write(packs, one), "a pack for " + one.who)
	OS.set_environment("WANDERLUST_CAST", packs)
	check(Cast.here() and Cast.faces("pf").size() >= 2 and Cast.faces("pm").size() >= 2, "Now there are faces")
	var saves := slot + "-close"
	var game := _story(saves)
	var t = game.traveller
	game._run_page_cmd("film:seen")
	var first: Dictionary = Cast.faces("pf")[0]
	check(await _until(game, func(): return t.open and Cast.worn(game.you) == first.who), "Whoever begins has the first face")
	for part: String in ["skin", "hair"]: check(t.look.get(part) == first.own[part], "with its own %s" % part)
	t.run("here")
	var seen: Dictionary = t.for_page()
	check(seen.face == first.who and seen.choices.face == Cast.faces("pf").map(func(one): return {"id": one.who}) and JSON.parse_string(JSON.stringify(seen)) != null, "The page hears of the faces")
	# The house.
	var house = game.shells[HOME].root
	check(await _until(game, func(): return house._close != null), "The host comes")
	await process_frame
	check(house._host == house._close and house._hall.visible == house._host.visible and house.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.has_meta(&"own_look")).is_empty(), "in the place of the other, who is gone")
	check(house._host.global_position.distance_to(house.get_node("Anchors/host").global_position) < 0.01, "where the other one stood")
	house._hall.visible = true   # from the bedroom it is not drawn
	house.host_says(1.0)
	house._mind_host(house.to_global(house._host.position + Vector3(0, 1.6, 0)), DT)
	check(house._close.speaking == 1.0, "His mouth moves when he speaks")
	for i in 70: house._mind_host(Vector3(1000, 0, 0), DT)
	check(house._close.speaking == 0.0 and house._close.mood == "busy", "and then no more")
	# Another face, other colours, another figure.
	var second: Dictionary = Cast.faces("pf")[1]
	t.run("face:" + second.who)
	check(await _until(game, func(): return Cast.worn(game.you) == second.who), "Another face comes")
	t.run("look:{\"top\":\"rust\",\"skin\":\"deep\"}")
	var rust := Color(t._colour("top", "rust").colour).srgb_to_linear()
	check(game.you.close.body.material_override.get_shader_parameter("top").is_equal_approx(Vector3(rust.r, rust.g, rust.b)), "Colours are there at once")
	check(game.you.close.head.material_override.get_shader_parameter("tint") != Vector3.ONE, "and another skin")
	t.run("look:{\"skin\":\"%s\"}" % second.own.skin)
	check(game.you.close.head.material_override.get_shader_parameter("tint") == Vector3.ONE, "Their own skin is left as it is")
	for wrong in ["face:", "face:p999", "face:../p061", "face:" + Cast.faces("pm")[0].who]: t.run(wrong)
	check(t.face == second.who, "Nobody has a face that is not theirs")
	t.run("who:pm")
	check(await _until(game, func(): return game.who == "pm" and Cast.worn(game.you) == t.face and t.face != second.who), "The other figure has a face of his own")
	check(t.look.top == "rust" and Cast.face(t.face).of == "pm", "and the clothes that were chosen")
	t.run("surprise")
	check(await _until(game, func(): return Cast.worn(game.you) == t.face) and Cast.face(t.face).of == "pm", "A surprise stays with the figure")
	# One of the faces to choose is also a guest's at the café.
	var guests: Array = sheet.parts.values().map(func(one): return one.who)
	for one: Dictionary in Cast.faces("pm"): if one.who in guests: t.run("face:" + one.who)
	check(t.face in guests and await _until(game, func(): return Cast.worn(game.you) == t.face), "Somebody has the face of a guest")
	var chosen: String = t.face
	t.run("done")
	await _wait(game, 30)
	# The café.
	game._place_in_town(CAFE, Vector3.INF)
	var cafe = game.shells[CAFE].root
	var parts: Array = sheet.parts.keys().filter(func(part): return part.begins_with("bubueys_") and sheet.parts[part].who != chosen)
	var before: int = cafe.people.size() + cafe.guests.size() + cafe.close.size()
	check(await _until(game, func(): return cafe.close.size() == parts.size()), "%d of %d come to the café" % [cafe.close.size(), parts.size()])
	check(cafe.people.size() + cafe.guests.size() + cafe.close.size() == before, "and as many others are gone. Nobody meets themselves")
	check(cafe.close.any(func(one): return one.name == cafe.SERVES), "One of them takes the order")
	for one: Node3D in cafe.close: check(one.global_position.distance_to(cafe.court.global_position) < 40.0 and one.head.mesh != null, "%s is in the café" % one.name)
	# The hotel, where nobody stands without packs.
	var hotel: Node3D = load(HOTEL).instantiate()
	root.add_child(hotel)
	Cast.tend(game.later, [hotel])
	check(await _until(game, func(): return hotel.staff != null), "Somebody receives at the hotel")
	var desk: Vector3 = hotel.get_node("Anchors/staff").position
	check(hotel.staff.position.distance_to(desk) < 0.01, "behind the desk")
	if hotel.lobby: hotel.lobby.visible = true   # nor is it drawn from Santa Monica
	for i in 60: hotel._mind_staff(DT, hotel.at(desk + Vector3(0.2, 1.6, -1.6)))
	check(hotel.staff.doing == "stand" and hotel.staff.mood == "friendly" and hotel.staff.speaking == 1.0, "and greets who comes")
	for i in 60: hotel._mind_staff(DT, hotel.at(desk + Vector3(0, 1.6, -40.0)))
	check(hotel.staff.mood == "neutral" and hotel.staff.speaking == 0.0, "but nobody in the street")
	hotel.free()
	# A saved trip, and one from somebody who has no packs or had other ones.
	var kept: Dictionary = t.snapshot()
	check(kept.face == chosen, "The face is saved")
	game.free()
	await process_frame
	var again := _story(saves + "-2")
	kept.face = "p999"
	again.traveller.restore(kept)
	check(Cast.faces(again.who).any(func(one): return one.who == again.traveller.face), "An unknown face becomes one that there is")
	# The game may end while somebody is still on the way.
	again.free()
	for i in 3: await process_frame
